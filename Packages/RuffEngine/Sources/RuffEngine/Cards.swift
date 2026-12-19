/// Kartenfarbe. Die Engine arbeitet mit französischen Namen; das deutsche Blatt
/// wird nur in der Darstellung umbenannt (Kreuz → Eichel, Pik → Grün, Karo → Schellen).
public enum Suit: Int, CaseIterable, Codable, Hashable, Sendable, Comparable, Identifiable {
    case clubs, spades, hearts, diamonds

    public var id: Self { self }

    public static func < (lhs: Suit, rhs: Suit) -> Bool { lhs.rawValue < rhs.rawValue }
}

public enum Rank: Int, CaseIterable, Codable, Hashable, Sendable, Comparable {
    case two = 2, three, four, five, six, seven, eight, nine, ten, jack, queen, king, ace

    public static func < (lhs: Rank, rhs: Rank) -> Bool { lhs.rawValue < rhs.rawValue }
}

public struct Card: Hashable, Codable, Sendable, Identifiable, CustomStringConvertible {
    public let suit: Suit
    public let rank: Rank

    public init(_ rank: Rank, of suit: Suit) {
        self.rank = rank
        self.suit = suit
    }

    /// Stabile ID (0…51), z. B. für Animationen.
    public var id: Int { suit.rawValue * 13 + (rank.rawValue - 2) }

    public var description: String {
        let suitSymbol = switch suit {
        case .clubs: "♣"
        case .spades: "♠"
        case .hearts: "♥"
        case .diamonds: "♦"
        }
        let rankSymbol = switch rank {
        case .ace: "A"
        case .king: "K"
        case .queen: "Q"
        case .jack: "J"
        default: String(rank.rawValue)
        }
        return suitSymbol + rankSymbol
    }
}

/// 32er-Blatt (7 bis Ass) für 3–4 Personen, 52er-Blatt für 5–6 Personen.
public enum DeckKind: String, Codable, Hashable, Sendable {
    case piquet32
    case full52

    public static func forPlayers(_ count: Int) -> DeckKind {
        count <= 4 ? .piquet32 : .full52
    }

    public var ranks: [Rank] {
        switch self {
        case .piquet32: Rank.allCases.filter { $0 >= .seven }
        case .full52: Rank.allCases
        }
    }

    public var cards: [Card] {
        Suit.allCases.flatMap { suit in ranks.map { Card($0, of: suit) } }
    }

    public var count: Int { ranks.count * Suit.allCases.count }
}

/// Kleiner, deterministischer Zufallsgenerator (SplitMix64), damit Partien
/// reproduzierbar sind und sich speichern lassen.
public struct SplitMix64: RandomNumberGenerator, Codable, Hashable, Sendable {
    public private(set) var state: UInt64

    public init(seed: UInt64) {
        state = seed
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Erzeugt einen unabhängigen Generator, z. B. für einen Bot-Zug im Hintergrund.
    public mutating func split() -> SplitMix64 {
        SplitMix64(seed: next())
    }
}
