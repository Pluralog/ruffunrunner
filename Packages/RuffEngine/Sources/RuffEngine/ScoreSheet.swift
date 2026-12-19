/// Spielblock für den Block-Modus: echte Karten am Tisch, die App schreibt nur mit.
public struct ScoreSheet: Codable, Hashable, Sendable {
    public enum EntryError: Error, Hashable, Sendable {
        case finished
        case missingBid(seat: Int)
        case forbiddenBid(seat: Int, value: Int)
        case missingTricks(seat: Int)
        case trickSumMismatch(expected: Int, actual: Int)
    }

    public let rules: RuleSet
    public let playerCount: Int
    public let schedule: [Int]
    public let firstDealer: Int
    public private(set) var results: [RoundResult] = []
    public var bids: [Int?]
    public var tricks: [Int?]

    public init(rules: RuleSet = .standard, playerCount: Int, firstDealer: Int = 0) {
        precondition(RuleSet.playerRange.contains(playerCount))
        self.rules = rules
        self.playerCount = playerCount
        self.schedule = rules.schedule(playerCount: playerCount)
        self.firstDealer = firstDealer % playerCount
        self.bids = Array(repeating: nil, count: playerCount)
        self.tricks = Array(repeating: nil, count: playerCount)
    }

    public var roundIndex: Int { results.count }
    public var isFinished: Bool { results.count == schedule.count }
    public var cardsThisRound: Int { schedule[min(roundIndex, schedule.count - 1)] }
    public var dealer: Int { (firstDealer + roundIndex) % playerCount }
    public var isBlindRound: Bool { rules.isBlind(roundIndex: roundIndex, schedule: schedule) }
    public var hasTrump: Bool { rules.trumpMode != .none }

    /// Alle Karten sind verteilt, keine bleibt zum Aufdecken: Trumpf wird ausgelost.
    public var needsTrumpDraw: Bool {
        rules.trumpMode == .turnUp && cardsThisRound * playerCount >= DeckKind.forPlayers(playerCount).count
    }

    /// Ansagereihenfolge: links vom Geber beginnend, Geber zuletzt.
    public var biddingOrder: [Int] {
        (1...playerCount).map { (dealer + $0) % playerCount }
    }

    public var bidSum: Int { bids.compactMap(\.self).reduce(0, +) }
    public var trickSum: Int { tricks.compactMap(\.self).reduce(0, +) }

    /// Verbotene Zahl für den Geber (sobald alle anderen angesagt haben).
    public var forbiddenBidForDealer: Int? {
        let others = biddingOrder.dropLast()
        guard others.allSatisfy({ bids[$0] != nil }) else { return nil }
        let sum = others.compactMap { bids[$0] }.reduce(0, +)
        return rules.forbiddenBid(cards: cardsThisRound, sumOfOtherBids: sum)
    }

    public var totals: [Int] {
        results.reduce(into: Array(repeating: 0, count: playerCount)) { totals, result in
            for seat in totals.indices { totals[seat] += result.points[seat] }
        }
    }

    public func validate() -> EntryError? {
        if isFinished { return .finished }
        for seat in biddingOrder {
            guard let bid = bids[seat] else { return .missingBid(seat: seat) }
            if seat == dealer, bid == forbiddenBidForDealer { return .forbiddenBid(seat: seat, value: bid) }
        }
        for seat in 0..<playerCount where tricks[seat] == nil {
            return .missingTricks(seat: seat)
        }
        if trickSum != cardsThisRound { return .trickSumMismatch(expected: cardsThisRound, actual: trickSum) }
        return nil
    }

    @discardableResult
    public mutating func commitRound() throws(EntryError) -> RoundResult {
        if let error = validate() { throw error }
        let finalBids = bids.map { $0 ?? 0 }
        let finalTricks = tricks.map { $0 ?? 0 }
        let result = RoundResult(
            roundIndex: roundIndex, cards: cardsThisRound, dealer: dealer, trump: nil,
            isBlind: isBlindRound, bids: finalBids, tricks: finalTricks,
            points: (0..<playerCount).map { rules.score(bid: finalBids[$0], tricks: finalTricks[$0]) }
        )
        results.append(result)
        bids = Array(repeating: nil, count: playerCount)
        tricks = Array(repeating: nil, count: playerCount)
        return result
    }

    /// Letzte Runde zurücknehmen, um Tippfehler zu korrigieren.
    public mutating func undoLastRound() {
        guard let last = results.popLast() else { return }
        bids = last.bids.map(Optional.some)
        tricks = last.tricks.map(Optional.some)
    }
}
