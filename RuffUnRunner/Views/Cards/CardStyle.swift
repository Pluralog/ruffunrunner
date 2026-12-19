import RuffEngine
import SwiftUI

/// Die vier Kartensets. Alle werden selbst gezeichnet (Edelsteine mit Assets aus `Spieltisch.xcassets`).
enum CardSetID: String, CaseIterable, Identifiable, Codable, Sendable {
    case gemClassic, gemColor, basicClassic, basicColor
    var id: Self { self }

    static let standard: CardSetID = .gemClassic

    /// Gespeicherten Wert lesen, alte Sets übernehmen: Turnierbild (vierfarbig) → Edelsteine Bunt,
    /// alle anderen alten und unbekannten Werte → Standard.
    init(storedValue: String?) {
        if let storedValue, let value = CardSetID(rawValue: storedValue) {
            self = value
        } else if storedValue == "tournament" {
            self = .gemColor
        } else {
            self = .standard
        }
    }

    var label: String {
        switch self {
        case .gemClassic: String(localized: "Edelsteine Zweifarbig")
        case .gemColor: String(localized: "Edelsteine Bunt")
        case .basicClassic: String(localized: "Basic Zweifarbig")
        case .basicColor: String(localized: "Basic Bunt")
        }
    }

    var style: CardStyle { CardStyle(cardSet: self) }
}

struct CardStyle: Sendable {
    let cardSet: CardSetID

    /// Am Tisch immer französische Farben.
    var naming: DeckNaming { .french }
    var isGem: Bool { cardSet == .gemClassic || cardSet == .gemColor }
    var isTwoColor: Bool { cardSet == .gemClassic || cardSet == .basicClassic }

    /// Eckenradius relativ zur Kartenbreite.
    var cornerRadiusFactor: CGFloat { isGem ? 0.10 : 0.15 }

    /// Farbe des Rangs (und bei Basic auch des Symbols).
    func ink(_ suit: Suit) -> Color {
        let red = suit == .hearts || suit == .diamonds
        if isGem {
            if isTwoColor { return red ? Color(hex: 0xB8202A) : Color(hex: 0x24201C) }
            return switch suit {
            case .hearts: Color(hex: 0xB8202A)
            case .diamonds: Color(hex: 0xB9520C)
            case .spades: Color(hex: 0x0F5E34)
            case .clubs: Color(hex: 0x24201C)
            }
        }
        if isTwoColor { return red ? Color(hex: 0xD62839) : Color(hex: 0x16181A) }
        return switch suit {
        case .hearts: Color(hex: 0xD62839)
        case .diamonds: Color(hex: 0xE06A00)
        case .spades: Color(hex: 0x1D7A46)
        case .clubs: Color(hex: 0x16181A)
        }
    }

    /// Asset der facettierten Farbsymbole (nur Edelstein-Sets).
    func suitImage(_ suit: Suit) -> String {
        switch suit {
        case .hearts: "SuitHearts"
        case .diamonds: isTwoColor ? "SuitDiamondsRed" : "SuitDiamonds"
        case .spades: isTwoColor ? "SuitSpadesBlack" : "SuitSpades"
        case .clubs: "SuitClubs"
        }
    }

    var rankFont: Font.Design { isGem ? .default : .rounded }
}

/// Rückseite: immer rot.
enum CardBack {
    static let color = Color(red: 0.65, green: 0.12, blue: 0.15)
}

extension EnvironmentValues {
    @Entry var cardStyle = CardStyle(cardSet: .standard)
}
