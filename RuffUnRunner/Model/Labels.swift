import Foundation
import RuffEngine

/// Benennung nach gewähltem Blatt: „Ober“ im deutschen, „Dame“ im französischen Blatt.
enum DeckNaming: Sendable {
    case french, german

    func suitName(_ suit: Suit) -> String {
        switch (self, suit) {
        case (.french, .clubs): String(localized: "Kreuz")
        case (.french, .spades): String(localized: "Pik")
        case (.french, .hearts): String(localized: "Herz")
        case (.french, .diamonds): String(localized: "Karo")
        case (.german, .clubs): String(localized: "Eichel")
        case (.german, .spades): String(localized: "Grün")
        case (.german, .hearts): String(localized: "Herz")
        case (.german, .diamonds): String(localized: "Schellen")
        }
    }

    func rankShort(_ rank: Rank) -> String {
        switch (self, rank) {
        case (_, .ace): "A"
        case (_, .king): "K"
        case (.french, .queen): "D"
        case (.french, .jack): "B"
        case (.german, .queen): "O"
        case (.german, .jack): "U"
        default: String(rank.rawValue)
        }
    }

    func rankName(_ rank: Rank) -> String {
        switch (self, rank) {
        case (_, .ace): String(localized: "Ass")
        case (_, .king): String(localized: "König")
        case (.french, .queen): String(localized: "Dame")
        case (.french, .jack): String(localized: "Bube")
        case (.german, .queen): String(localized: "Ober")
        case (.german, .jack): String(localized: "Unter")
        default: String(rank.rawValue)
        }
    }

    func cardName(_ card: Card) -> String {
        "\(suitName(card.suit)) \(rankName(card.rank))"
    }
}

extension Array where Element == Card {
    /// Feste Anzeige-Reihenfolge: Herz, Kreuz, Karo, Pik – innerhalb der Farbe
    /// von schwach nach stark (nach der gewählten Rangfolge, z. B. Skat oder Ass tief).
    func sortedForDisplay(rules: RuleSet) -> [Card] {
        let suitOrder: [Suit] = [.hearts, .clubs, .diamonds, .spades]
        return sorted {
            if $0.suit != $1.suit {
                return suitOrder.firstIndex(of: $0.suit)! < suitOrder.firstIndex(of: $1.suit)!
            }
            return rules.rankValue($0.rank) < rules.rankValue($1.rank)
        }
    }
}

extension BotLevel {
    var label: String {
        switch self {
        case .easy: String(localized: "Locker")
        case .normal: String(localized: "Normal")
        case .pro: String(localized: "Profi")
        }
    }

    var botNames: [String] {
        switch self {
        case .easy: ["Anna", "Ben", "Clara", "Emil", "Frida"]
        case .normal: ["Greta", "Hannes", "Ida", "Jakob", "Karla"]
        case .pro: ["Lotte", "Moritz", "Nele", "Oskar", "Paula"]
        }
    }
}

extension BotLevel {
    /// Jeder Computergegner hat ein festes, einfaches Avatar:
    /// Locker = Haustiere, Normal = kleine Tiere, Profi = Elemente.
    static let avatars: [String: String] = [
        "Anna": "cat.fill", "Ben": "dog.fill", "Clara": "hare.fill", "Emil": "tortoise.fill", "Frida": "bird.fill",
        "Greta": "fish.fill", "Hannes": "lizard.fill", "Ida": "ladybug.fill", "Jakob": "ant.fill", "Karla": "teddybear.fill",
        "Lotte": "moon.stars.fill", "Moritz": "flame.fill", "Nele": "star.fill", "Oskar": "snowflake", "Paula": "sun.max.fill",
    ]

    static func avatarSymbol(for name: String) -> String {
        avatars[name] ?? "pawprint.fill"
    }
}

extension GameMode {
    var label: String {
        switch self {
        case .solo: String(localized: "Solo")
        case .online: String(localized: "Online")
        case .block: String(localized: "Block")
        }
    }
}

extension RuleSet.Progression {
    var label: String {
        switch self {
        case .maxTwice: String(localized: "1 → Max → 1, Max doppelt")
        case .upAndDown: String(localized: "1 → Max → 1, Max einmal")
        case .upOnly: String(localized: "Nur rauf")
        case .downOnly: String(localized: "Nur runter")
        }
    }
}

extension RuleSet.RankOrder {
    var label: String {
        switch self {
        case .standard: String(localized: "A, K, D, B, 10 …")
        case .skat: String(localized: "Skat: A, 10, K, D, B …")
        case .aceLow: String(localized: "Ass tief")
        }
    }
}

extension RuleSet.TrumpMode {
    var label: String {
        switch self {
        case .turnUp: String(localized: "Karte aufdecken")
        case .dealerChooses: String(localized: "Geber wählt")
        case .none: String(localized: "Nie Trumpf")
        }
    }
}

extension RuleSet.FollowRule {
    var label: String {
        switch self {
        case .followSuit: String(localized: "Farbe bedienen")
        case .mustTrump: String(localized: "Trumpfzwang")
        }
    }
}

extension RuleSet.BlindRounds {
    var label: String {
        switch self {
        case .both: String(localized: "Beide 1-Karten-Runden")
        case .firstOnly: String(localized: "Nur erste")
        case .lastOnly: String(localized: "Nur letzte")
        case .off: String(localized: "Aus")
        }
    }
}

extension RuleSet.MissScoring {
    var label: String {
        switch self {
        case .zero: String(localized: "0 Punkte")
        case .minusPerTrick: String(localized: "−1 je Stich Abweichung")
        }
    }
}
