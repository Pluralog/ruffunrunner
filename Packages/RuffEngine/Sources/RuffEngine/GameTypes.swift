public struct Play: Codable, Hashable, Sendable {
    public let seat: Int
    public let card: Card

    public init(seat: Int, card: Card) {
        self.seat = seat
        self.card = card
    }
}

public struct Trick: Codable, Hashable, Sendable {
    public let plays: [Play]
    public let winner: Int
}

public struct RoundResult: Codable, Hashable, Sendable {
    public let roundIndex: Int
    public let cards: Int
    public let dealer: Int
    public let trump: Suit?
    public let isBlind: Bool
    public let bids: [Int]
    public let tricks: [Int]
    public let points: [Int]

    public func hit(_ seat: Int) -> Bool { bids[seat] == tricks[seat] }
}

public enum Phase: String, Codable, Hashable, Sendable {
    /// Nur bei Hausregel „Trumpf vom Geber gewählt“.
    case choosingTrump
    case bidding
    case playing
    case roundOver
    case gameOver
}

public enum Action: Codable, Hashable, Sendable {
    case chooseTrump(seat: Int, suit: Suit?)
    case bid(seat: Int, value: Int)
    case play(seat: Int, card: Card)
    /// Blinde Runde: Die Person spielt ihre einzige, ihr unbekannte Karte.
    case playHidden(seat: Int)
    case startNextRound

    public var seat: Int? {
        switch self {
        case let .chooseTrump(seat, _), let .bid(seat, _), let .play(seat, _), let .playHidden(seat): seat
        case .startNextRound: nil
        }
    }
}

public enum RuleViolation: Error, Hashable, Sendable {
    case wrongPhase
    case notYourTurn
    case invalidBid
    case forbiddenBid(Int)
    case cardNotInHand
    case mustFollowSuit(Suit)
    case mustTrump(Suit)
    case notBlind
}

// MARK: - Gemeinsame Sicht auf den Tisch

/// Gemeinsame Eigenschaften von vollständigem Zustand (`GameState`) und
/// der eingeschränkten Sicht einer Person (`PlayerView`).
public protocol TableSnapshot {
    var rules: RuleSet { get }
    var playerCount: Int { get }
    var schedule: [Int] { get }
    var roundIndex: Int { get }
    var dealer: Int { get }
    var phase: Phase { get }
    var trumpCard: Card? { get }
    var trump: Suit? { get }
    var bids: [Int?] { get }
    var tricksWon: [Int] { get }
    var currentTrick: [Play] { get }
    var completedTricks: [Trick] { get }
    var currentPlayer: Int { get }
    var results: [RoundResult] { get }
}

extension TableSnapshot {
    public var roundCount: Int { schedule.count }
    public var cardsThisRound: Int { schedule[roundIndex] }
    public var isBlindRound: Bool { rules.isBlind(roundIndex: roundIndex, schedule: schedule) }
    public var isLastRound: Bool { roundIndex == schedule.count - 1 }
    public var leadSuit: Suit? { currentTrick.first?.card.suit }
    public var deckKind: DeckKind { DeckKind.forPlayers(playerCount) }

    public func seat(after seat: Int, by offset: Int = 1) -> Int {
        (seat + offset) % playerCount
    }

    /// Wer zuerst ansagt und ausspielt: links vom Geber.
    public var firstSeat: Int { seat(after: dealer) }

    /// Trumpf wurde ausgelost, weil nach dem Geben keine Karte zum Aufdecken übrig war.
    public var isTrumpDrawn: Bool {
        rules.trumpMode == .turnUp && trumpCard == nil && trump != nil
    }

    public var bidSum: Int { bids.compactMap(\.self).reduce(0, +) }

    public var totals: [Int] {
        results.reduce(into: Array(repeating: 0, count: playerCount)) { totals, result in
            for seat in totals.indices { totals[seat] += result.points[seat] }
        }
    }

    /// Verbotene Ansage für die letzte ansagende Person (den Geber), falls sie gerade dran wäre.
    public var forbiddenBidForDealer: Int? {
        let others = bids.enumerated().filter { $0.offset != dealer }.compactMap(\.element).reduce(0, +)
        return rules.forbiddenBid(cards: cardsThisRound, sumOfOtherBids: others)
    }

    public func forbiddenBid(for seat: Int) -> Int? {
        seat == dealer ? forbiddenBidForDealer : nil
    }

    public func legalBids(for seat: Int) -> [Int] {
        let forbidden = forbiddenBid(for: seat)
        return (0...cardsThisRound).filter { $0 != forbidden }
    }

    /// Alle in dieser Runde bereits gespielten Karten.
    public var playedCards: [Card] {
        completedTricks.flatMap { $0.plays.map(\.card) } + currentTrick.map(\.card)
    }

    /// Farben, die eine Person nachweislich nicht mehr hat (weil sie nicht bedient hat).
    public var knownVoids: [Int: Set<Suit>] {
        var voids: [Int: Set<Suit>] = [:]
        let tricks = completedTricks.map(\.plays) + [currentTrick]
        for plays in tricks {
            guard let lead = plays.first?.card.suit else { continue }
            for play in plays.dropFirst() where play.card.suit != lead {
                voids[play.seat, default: []].insert(lead)
                if rules.followRule == .mustTrump, let trump, play.card.suit != trump {
                    voids[play.seat, default: []].insert(trump)
                }
            }
        }
        return voids
    }

    /// Ranking nach Gesamtpunkten; gleiche Punkte = gleicher Platz.
    public var placements: [Int] {
        let totals = totals
        return totals.map { score in totals.filter { $0 > score }.count + 1 }
    }
}
