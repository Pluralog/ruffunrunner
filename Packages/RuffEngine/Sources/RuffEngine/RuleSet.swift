/// Alle Regeln einer Partie als reine Konfiguration. Standardwerte = Standardregeln aus dem Konzept.
public struct RuleSet: Codable, Hashable, Sendable {
    public enum Progression: String, Codable, CaseIterable, Sendable, Identifiable {
        /// 1 → Maximum, Maximum → 1: Das Maximum wird zweimal gespielt, die Rundenzahl ist gerade (Standard).
        case maxTwice
        /// 1 → Maximum → 1 mit nur einer Maximalrunde
        case upAndDown
        case upOnly
        case downOnly
        public var id: Self { self }
    }

    public enum RankOrder: String, Codable, CaseIterable, Sendable, Identifiable {
        /// A, K, D, B, 10, 9, …
        case standard
        /// A, 10, K, D, B, 9, …
        case skat
        /// K, D, B, 10, …, A
        case aceLow
        public var id: Self { self }
    }

    public enum TrumpMode: String, Codable, CaseIterable, Sendable, Identifiable {
        /// Nächste Karte vom Stapel; ohne Restkarte kein Trumpf.
        case turnUp
        case dealerChooses
        case none
        public var id: Self { self }
    }

    public enum FollowRule: String, Codable, CaseIterable, Sendable, Identifiable {
        case followSuit
        /// Wer nicht bedienen kann, muss trumpfen, falls möglich.
        case mustTrump
        public var id: Self { self }
    }

    public enum BlindRounds: String, Codable, CaseIterable, Sendable, Identifiable {
        case both, firstOnly, lastOnly, off
        public var id: Self { self }
    }

    public enum MissScoring: String, Codable, CaseIterable, Sendable, Identifiable {
        case zero
        case minusPerTrick
        public var id: Self { self }
    }

    public var progression: Progression
    public var rankOrder: RankOrder
    public var trumpMode: TrumpMode
    public var followRule: FollowRule
    /// Sticheregel: Die Summe aller Ansagen darf nicht der Zahl der Stiche entsprechen.
    public var forbidMatchingSum: Bool
    public var blindRounds: BlindRounds
    /// Grundwert bei getroffener Ansage (0–10).
    public var hitBase: Int
    /// Punkte je Stich bei getroffener Ansage (1–3).
    public var pointsPerTrick: Int
    public var missScoring: MissScoring

    public init(
        progression: Progression = .maxTwice,
        rankOrder: RankOrder = .standard,
        trumpMode: TrumpMode = .turnUp,
        followRule: FollowRule = .followSuit,
        forbidMatchingSum: Bool = true,
        blindRounds: BlindRounds = .both,
        hitBase: Int = 2,
        pointsPerTrick: Int = 1,
        missScoring: MissScoring = .zero
    ) {
        self.progression = progression
        self.rankOrder = rankOrder
        self.trumpMode = trumpMode
        self.followRule = followRule
        self.forbidMatchingSum = forbidMatchingSum
        self.blindRounds = blindRounds
        self.hitBase = hitBase
        self.pointsPerTrick = pointsPerTrick
        self.missScoring = missScoring
    }

    public static let standard = RuleSet()

    public static let playerRange = 3...6
    public static let hitBaseRange = 0...10
    public static let pointsPerTrickRange = 1...3
}

// MARK: - Rundenplan

extension RuleSet {
    /// 3 Personen: 10, 4: 8, 5: 10, 6: 8.
    public static func maxCards(playerCount: Int) -> Int {
        DeckKind.forPlayers(playerCount).count / playerCount
    }

    /// Kartenzahl je Runde.
    public func schedule(playerCount: Int) -> [Int] {
        let max = Self.maxCards(playerCount: playerCount)
        let up = Array(1...max)
        return switch progression {
        case .upAndDown: up + up.dropLast().reversed()
        case .upOnly: up
        case .downOnly: up.reversed()
        case .maxTwice: up + up.reversed()
        }
    }

    public func isBlind(roundIndex: Int, schedule: [Int]) -> Bool {
        guard schedule.indices.contains(roundIndex), schedule[roundIndex] == 1 else { return false }
        let isFirst = roundIndex == 0
        let isLast = roundIndex == schedule.count - 1
        return switch blindRounds {
        case .both: isFirst || isLast
        case .firstOnly: isFirst
        case .lastOnly: isLast
        case .off: false
        }
    }
}

// MARK: - Stiche

extension RuleSet {
    /// Vergleichswert eines Rangs innerhalb einer Farbe (größer = stärker).
    public func rankValue(_ rank: Rank) -> Int {
        switch rankOrder {
        case .standard: rank.rawValue * 2
        case .skat: rank == .ten ? Rank.king.rawValue * 2 + 1 : rank.rawValue * 2
        case .aceLow: rank == .ace ? 1 : rank.rawValue * 2
        }
    }

    /// Schlägt `challenger` die bisher beste Karte `best`?
    public func beats(_ challenger: Card, _ best: Card, trump: Suit?) -> Bool {
        if challenger.suit == best.suit {
            return rankValue(challenger.rank) > rankValue(best.rank)
        }
        return challenger.suit == trump
    }

    public func winningPlay(of trick: [Play], trump: Suit?) -> Play? {
        guard var best = trick.first else { return nil }
        for play in trick.dropFirst() where beats(play.card, best.card, trump: trump) {
            best = play
        }
        return best
    }

    public func legalCards(in hand: [Card], leadSuit: Suit?, trump: Suit?) -> [Card] {
        guard let leadSuit else { return hand }
        let following = hand.filter { $0.suit == leadSuit }
        if !following.isEmpty { return following }
        if followRule == .mustTrump, let trump {
            let trumps = hand.filter { $0.suit == trump }
            if !trumps.isEmpty { return trumps }
        }
        return hand
    }
}

// MARK: - Ansagen & Wertung

extension RuleSet {
    /// Die Zahl, die die letzte ansagende Person (Geber) wegen der Sticheregel nicht sagen darf.
    public func forbiddenBid(cards: Int, sumOfOtherBids: Int) -> Int? {
        guard forbidMatchingSum else { return nil }
        let forbidden = cards - sumOfOtherBids
        return (0...cards).contains(forbidden) ? forbidden : nil
    }

    public func score(bid: Int, tricks: Int) -> Int {
        if bid == tricks {
            return hitBase + pointsPerTrick * tricks
        }
        return switch missScoring {
        case .zero: 0
        case .minusPerTrick: -abs(bid - tricks)
        }
    }
}
