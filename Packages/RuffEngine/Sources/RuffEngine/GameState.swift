/// Vollständiger, deterministischer Spielzustand: Zustand + Zug → neuer Zustand.
public struct GameState: TableSnapshot, Codable, Hashable, Sendable {
    public let rules: RuleSet
    public let playerCount: Int
    public let schedule: [Int]
    public internal(set) var roundIndex: Int
    public internal(set) var dealer: Int
    public internal(set) var phase: Phase
    public internal(set) var hands: [[Card]]
    public internal(set) var trumpCard: Card?
    public internal(set) var trump: Suit?
    public internal(set) var bids: [Int?]
    public internal(set) var tricksWon: [Int]
    public internal(set) var currentTrick: [Play]
    public internal(set) var completedTricks: [Trick]
    public internal(set) var currentPlayer: Int
    public internal(set) var results: [RoundResult]
    var rng: SplitMix64

    public init(rules: RuleSet = .standard, playerCount: Int, seed: UInt64, firstDealer: Int = 0) {
        precondition(RuleSet.playerRange.contains(playerCount), "3 bis 6 Personen")
        self.rules = rules
        self.playerCount = playerCount
        self.schedule = rules.schedule(playerCount: playerCount)
        self.roundIndex = 0
        self.dealer = firstDealer % playerCount
        self.phase = .bidding
        self.hands = []
        self.bids = []
        self.tricksWon = []
        self.currentTrick = []
        self.completedTricks = []
        self.currentPlayer = 0
        self.results = []
        self.rng = SplitMix64(seed: seed)
        startRound()
    }

    /// Interner Initialisierer für Simulationen (Monte-Carlo-Bot).
    init(
        rules: RuleSet, playerCount: Int, schedule: [Int], roundIndex: Int, dealer: Int, phase: Phase,
        hands: [[Card]], trumpCard: Card?, trump: Suit?, bids: [Int?], tricksWon: [Int],
        currentTrick: [Play], completedTricks: [Trick], currentPlayer: Int, results: [RoundResult], rng: SplitMix64
    ) {
        self.rules = rules
        self.playerCount = playerCount
        self.schedule = schedule
        self.roundIndex = roundIndex
        self.dealer = dealer
        self.phase = phase
        self.hands = hands
        self.trumpCard = trumpCard
        self.trump = trump
        self.bids = bids
        self.tricksWon = tricksWon
        self.currentTrick = currentTrick
        self.completedTricks = completedTricks
        self.currentPlayer = currentPlayer
        self.results = results
        self.rng = rng
    }

    // MARK: Abfragen

    public func legalCards(for seat: Int) -> [Card] {
        guard phase == .playing, seat == currentPlayer else { return [] }
        return rules.legalCards(in: hands[seat], leadSuit: leadSuit, trump: trump)
    }

    public func isLegal(_ action: Action) -> Bool {
        (try? applying(action)) != nil
    }

    // MARK: Züge

    public func applying(_ action: Action) throws(RuleViolation) -> GameState {
        var copy = self
        try copy.apply(action)
        return copy
    }

    public mutating func apply(_ action: Action) throws(RuleViolation) {
        switch action {
        case let .chooseTrump(seat, suit):
            guard phase == .choosingTrump else { throw .wrongPhase }
            guard seat == currentPlayer else { throw .notYourTurn }
            trump = suit
            beginBidding()

        case let .bid(seat, value):
            guard phase == .bidding else { throw .wrongPhase }
            guard seat == currentPlayer else { throw .notYourTurn }
            guard (0...cardsThisRound).contains(value) else { throw .invalidBid }
            if let forbidden = forbiddenBid(for: seat), forbidden == value {
                throw .forbiddenBid(forbidden)
            }
            bids[seat] = value
            if bids.allSatisfy({ $0 != nil }) {
                phase = .playing
                currentPlayer = firstSeat
            } else {
                currentPlayer = self.seat(after: seat)
            }

        case let .play(seat, card):
            guard phase == .playing else { throw .wrongPhase }
            guard seat == currentPlayer else { throw .notYourTurn }
            guard hands[seat].contains(card) else { throw .cardNotInHand }
            guard legalCards(for: seat).contains(card) else {
                if let leadSuit, hands[seat].contains(where: { $0.suit == leadSuit }) {
                    throw .mustFollowSuit(leadSuit)
                }
                throw .mustTrump(trump ?? card.suit)
            }
            play(card, by: seat)

        case let .playHidden(seat):
            guard phase == .playing else { throw .wrongPhase }
            guard seat == currentPlayer else { throw .notYourTurn }
            guard isBlindRound, hands[seat].count == 1 else { throw .notBlind }
            play(hands[seat][0], by: seat)

        case .startNextRound:
            guard phase == .roundOver else { throw .wrongPhase }
            roundIndex += 1
            dealer = seat(after: dealer)
            startRound()
        }
    }

    // MARK: Ablauf

    mutating func startRound() {
        var deck = deckKind.cards
        deck.shuffle(using: &rng)
        let cards = cardsThisRound
        hands = Array(repeating: [], count: playerCount)
        for index in 0..<(cards * playerCount) {
            hands[seat(after: dealer, by: 1 + index)].append(deck[index])
        }
        let rest = deck.dropFirst(cards * playerCount)
        bids = Array(repeating: nil, count: playerCount)
        tricksWon = Array(repeating: 0, count: playerCount)
        currentTrick = []
        completedTricks = []
        trumpCard = nil
        trump = nil

        switch rules.trumpMode {
        case .turnUp:
            if let card = rest.first {
                trumpCard = card
                trump = card.suit
            } else {
                // Keine Karte übrig zum Aufdecken: Trumpffarbe wird ausgelost.
                trump = Suit.allCases.randomElement(using: &rng)
            }
            beginBidding()
        case .dealerChooses:
            phase = .choosingTrump
            currentPlayer = dealer
        case .none:
            beginBidding()
        }
    }

    mutating func beginBidding() {
        phase = .bidding
        currentPlayer = firstSeat
    }

    mutating func play(_ card: Card, by seat: Int) {
        hands[seat].removeAll { $0 == card }
        currentTrick.append(Play(seat: seat, card: card))

        guard currentTrick.count == playerCount else {
            currentPlayer = self.seat(after: seat)
            return
        }

        let winner = rules.winningPlay(of: currentTrick, trump: trump)!.seat
        tricksWon[winner] += 1
        completedTricks.append(Trick(plays: currentTrick, winner: winner))
        currentTrick = []
        currentPlayer = winner

        if hands.allSatisfy(\.isEmpty) {
            finishRound()
        }
    }

    mutating func finishRound() {
        let finalBids = bids.map { $0 ?? 0 }
        let points = (0..<playerCount).map { rules.score(bid: finalBids[$0], tricks: tricksWon[$0]) }
        results.append(RoundResult(
            roundIndex: roundIndex, cards: cardsThisRound, dealer: dealer, trump: trump,
            isBlind: isBlindRound, bids: finalBids, tricks: tricksWon, points: points
        ))
        phase = isLastRound ? .gameOver : .roundOver
    }
}
