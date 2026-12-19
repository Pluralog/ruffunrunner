import RuffEngine
import SwiftUI

/// Mitgelieferte Kartensets. Alle Sets werden selbst gezeichnet – keine nachgebauten
/// kommerziellen Kartenbilder. Neue Sets können als Asset-Paket ergänzt werden
/// (siehe `assetPrefix` und README).
enum CardSetID: String, CaseIterable, Identifiable, Codable, Sendable {
    case classic, tournament, german, modern, largePrint, night
    var id: Self { self }

    var label: String {
        switch self {
        case .classic: String(localized: "Klassisch")
        case .tournament: String(localized: "Turnierbild")
        case .german: String(localized: "Deutsches Blatt")
        case .modern: String(localized: "Modern")
        case .largePrint: String(localized: "Großdruck")
        case .night: String(localized: "Nacht")
        }
    }

    var subtitle: String {
        switch self {
        case .classic: String(localized: "Traditionell, schwarz und rot")
        case .tournament: String(localized: "Vierfarbig – Farben auf einen Blick")
        case .german: String(localized: "Eichel, Grün, Herz, Schellen (nur 32er-Blatt)")
        case .modern: String(localized: "Flach, große Eckzeichen")
        case .largePrint: String(localized: "Extra große Werte und Symbole")
        case .night: String(localized: "Dunkle Karten, passend zum Dark Mode")
        }
    }

    /// Das deutsche Blatt gibt es nur mit 32 Karten; bei 52 Karten wird Klassisch verwendet.
    func style(for deck: DeckKind) -> CardStyle {
        let effective = (self == .german && deck == .full52) ? .classic : self
        return CardStyle(cardSet: effective)
    }
}

struct CardStyle: Sendable {
    enum Center: Sendable { case figures, bigSymbol }

    let cardSet: CardSetID

    var naming: DeckNaming { cardSet == .german ? .german : .french }
    var center: Center { cardSet == .modern || cardSet == .largePrint ? .bigSymbol : .figures }
    var cornerScale: CGFloat {
        switch cardSet {
        case .largePrint: 1.45
        case .modern: 1.2
        default: 1
        }
    }
    var fontDesign: Font.Design {
        switch cardSet {
        case .classic, .german: .serif
        case .modern, .largePrint: .rounded
        default: .default
        }
    }

    /// Optionales Asset-Paket: Bilder „<prefix>_<suit>_<rank>“ im Asset-Katalog.
    var assetPrefix: String? { nil }

    var face: Color {
        switch cardSet {
        case .night: Color(red: 0.13, green: 0.14, blue: 0.18)
        case .german: Color(red: 0.99, green: 0.97, blue: 0.91)
        default: .white
        }
    }

    var border: Color {
        cardSet == .night ? Color.white.opacity(0.25) : Color.black.opacity(0.2)
    }

    func ink(_ suit: Suit) -> Color {
        switch cardSet {
        case .classic, .modern:
            switch suit {
            case .clubs, .spades: Color(red: 0.1, green: 0.1, blue: 0.12)
            case .hearts, .diamonds: Color(red: 0.8, green: 0.1, blue: 0.15)
            }
        case .tournament, .largePrint:
            switch suit {
            case .clubs: Color(red: 0.1, green: 0.1, blue: 0.12)
            case .spades: Color(red: 0.05, green: 0.5, blue: 0.2)
            case .hearts: Color(red: 0.82, green: 0.1, blue: 0.15)
            case .diamonds: Color(red: 0.95, green: 0.5, blue: 0.0)
            }
        case .german:
            switch suit {
            case .clubs: Color(red: 0.45, green: 0.28, blue: 0.1)
            case .spades: Color(red: 0.15, green: 0.5, blue: 0.15)
            case .hearts: Color(red: 0.8, green: 0.1, blue: 0.12)
            case .diamonds: Color(red: 0.85, green: 0.6, blue: 0.0)
            }
        case .night:
            switch suit {
            case .clubs: Color(white: 0.95)
            case .spades: Color(red: 0.45, green: 0.9, blue: 0.75)
            case .hearts: Color(red: 1.0, green: 0.45, blue: 0.55)
            case .diamonds: Color(red: 1.0, green: 0.75, blue: 0.3)
            }
        }
    }
}

enum CardBackStyle: String, CaseIterable, Identifiable, Sendable {
    case blue, red, green, dark
    var id: Self { self }

    var label: String {
        switch self {
        case .blue: String(localized: "Blau")
        case .red: String(localized: "Rot")
        case .green: String(localized: "Grün")
        case .dark: String(localized: "Dunkel")
        }
    }

    var color: Color {
        switch self {
        case .blue: Color(red: 0.12, green: 0.3, blue: 0.62)
        case .red: Color(red: 0.65, green: 0.12, blue: 0.15)
        case .green: Color(red: 0.1, green: 0.42, blue: 0.28)
        case .dark: Color(red: 0.15, green: 0.15, blue: 0.18)
        }
    }
}

enum TableStyle: String, CaseIterable, Identifiable, Sendable {
    case slate, midnight, felt
    var id: Self { self }

    var label: String {
        switch self {
        case .slate: String(localized: "Schiefer")
        case .midnight: String(localized: "Nacht")
        case .felt: String(localized: "Filzgrün")
        }
    }

    var background: LinearGradient {
        let colors: [Color] = switch self {
        case .slate: [Color(hex: 0x1D3139), Theme.background]
        case .midnight: [Color(hex: 0x161A2E), Color(hex: 0x0C0F1C)]
        case .felt: [Color(hex: 0x1F5A3E), Color(hex: 0x113224)]
        }
        return LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)
    }
}

extension EnvironmentValues {
    @Entry var cardStyle = CardStyle(cardSet: .classic)
    @Entry var cardBack: CardBackStyle = .blue
}
