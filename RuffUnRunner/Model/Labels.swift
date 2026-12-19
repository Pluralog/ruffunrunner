import Foundation
import RuffEngine

/// Namen der Karten (französisches Blatt).
enum DeckNaming: Sendable {
    case french

    func suitName(_ suit: Suit) -> String {
        switch suit {
        case .clubs: String(localized: "Kreuz")
        case .spades: String(localized: "Pik")
        case .hearts: String(localized: "Herz")
        case .diamonds: String(localized: "Karo")
        }
    }

    func rankShort(_ rank: Rank) -> String {
        switch rank {
        case .ace: "A"
        case .king: "K"
        case .queen: "D"
        case .jack: "B"
        default: String(rank.rawValue)
        }
    }

    func rankName(_ rank: Rank) -> String {
        switch rank {
        case .ace: String(localized: "Ass")
        case .king: String(localized: "König")
        case .queen: String(localized: "Dame")
        case .jack: String(localized: "Bube")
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
        case .easy: ["Kim", "Luca", "Eike", "Bente", "Kai"]
        case .normal: ["Quinn", "Mika", "Bilge", "Jesse", "Chris"]
        case .pro: ["Alex", "Jamie", "Deniz", "Robin", "Loki"]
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
