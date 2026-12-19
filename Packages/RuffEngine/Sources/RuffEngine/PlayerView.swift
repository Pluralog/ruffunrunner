/// Was eine Person am Tisch sehen darf. Wird an die UI, an Bots und
/// im Online-Spiel an das jeweilige Gerät gegeben – nie der volle Zustand.
///
/// Normale Runde: nur die eigene Hand.
/// Blinde Runde: alle Karten außer der eigenen.
public struct PlayerView: TableSnapshot, Codable, Hashable, Sendable {
    public let seat: Int
    public let rules: RuleSet
    public let playerCount: Int
    public let schedule: [Int]
    public let roundIndex: Int
    public let dealer: Int
    public let phase: Phase
    /// Eigene Hand (leer in der Blinden Runde).
    public let hand: [Card]
    public let handCounts: [Int]
    /// In der Blinden Runde: die Karten der anderen.
    public let visibleHands: [Int: [Card]]
    public let trumpCard: Card?
    public let trump: Suit?
    public let bids: [Int?]
    public let tricksWon: [Int]
    public let currentTrick: [Play]
    public let completedTricks: [Trick]
    public let currentPlayer: Int
    public let results: [RoundResult]

    public var isMyTurn: Bool {
        currentPlayer == seat && [.choosingTrump, .bidding, .playing].contains(phase)
    }

    public var myBid: Int? { bids[seat] }
    public var myLegalBids: [Int] { legalBids(for: seat) }
    public var myForbiddenBid: Int? { forbiddenBid(for: seat) }

    /// Spielbare Karten der eigenen Hand (leer, wenn nicht dran).
    public var legalCards: [Card] {
        guard phase == .playing, isMyTurn else { return [] }
        return rules.legalCards(in: hand, leadSuit: leadSuit, trump: trump)
    }

    /// Karten, die noch bei anderen sein können (oder im Stapel liegen).
    public var unseenCards: [Card] {
        var known = Set(hand)
        known.formUnion(visibleHands.values.flatMap(\.self))
        known.formUnion(playedCards)
        if let trumpCard { known.insert(trumpCard) }
        return deckKind.cards.filter { !known.contains($0) }
    }
}

extension GameState {
    public func view(for seat: Int) -> PlayerView {
        let blindActive = isBlindRound && [.choosingTrump, .bidding, .playing].contains(phase)
        var visible: [Int: [Card]] = [:]
        if blindActive {
            for other in 0..<playerCount where other != seat {
                visible[other] = hands[other]
            }
        }
        return PlayerView(
            seat: seat, rules: rules, playerCount: playerCount, schedule: schedule,
            roundIndex: roundIndex, dealer: dealer, phase: phase,
            hand: blindActive ? [] : hands[seat],
            handCounts: hands.map(\.count),
            visibleHands: visible,
            trumpCard: trumpCard, trump: trump, bids: bids, tricksWon: tricksWon,
            currentTrick: currentTrick, completedTricks: completedTricks,
            currentPlayer: currentPlayer, results: results
        )
    }
}
