// Vorschlag aus der Design-Übergabe „Spieltisch – Edelstein (C3)“.
// Liegt bewusst unter Design/ und wird NICHT automatisch kompiliert.
// Zum Einbauen nach RuffUnRunner/Views/Theme/ kopieren und anpassen.
// Ungetestet – die Werte sind die maßgebliche Quelle, nicht der Code.

import RuffEngine
import SwiftUI

// MARK: - Farben des Tisches

enum GemTable {
    /// Hintergrund: senkrechter Verlauf, darüber zwei weiche Lichter (siehe `GemTableBackground`).
    static let backgroundTop = Color(hex: 0x23181A)
    static let backgroundBottom = Color(hex: 0x0B0708)
    /// Warmes Licht oben links (Citrin-Weiß), 22 % Deckkraft im Zentrum.
    static let keyLight = Color(red: 253 / 255, green: 214 / 255, blue: 120 / 255)
    /// Rubin-Glimmen unten rechts, 30 % Deckkraft im Zentrum.
    static let rimLight = Color(red: 203 / 255, green: 44 / 255, blue: 48 / 255)

    static let text = Color(hex: 0xF4EFE6)
    static let textSecondary = Color(hex: 0xF4EFE6).opacity(0.62)
    static let hairline = Color.white.opacity(0.08)
    static let controlBorder = Color.white.opacity(0.14)
    static let controlFill = Color.white.opacity(0.03)

    /// „Du“, „am Zug“, „führt“, Auswahl. Unverändert aus Theme.yellow.
    static let accent = Color(hex: 0xFDBE21)
    static let onAccent = Color(hex: 0x1F1D1A)
    static let success = Color(hex: 0x7FE0B2)   // Ansage erfüllt, NULL
    static let danger = Color(hex: 0xFF8A80)    // überzogen, Stich fehlt

    /// Kartenfarbe der Eckzeichen (Rang) auf den Edelstein-Kartensets.
    static func rankColor(_ suit: Suit, twoColor: Bool = false) -> Color {
        if twoColor {
            return (suit == .hearts || suit == .diamonds) ? Color(hex: 0xB8202A) : Color(hex: 0x24201C)
        }
        return switch suit {
        case .hearts: Color(hex: 0xB8202A)
        case .diamonds: Color(hex: 0xB9520C)
        case .spades: Color(hex: 0x0F5E34)
        case .clubs: Color(hex: 0x24201C)
        }
    }

    /// Asset-Namen der facettierten Farbsymbole (Spieltisch.xcassets).
    /// twoColor: „Edelsteine Zweifarbig“ – Karo rot, Pik schwarz.
    static func suitImage(_ suit: Suit, twoColor: Bool = false) -> String {
        switch suit {
        case .hearts: "SuitHearts"
        case .diamonds: twoColor ? "SuitDiamondsRed" : "SuitDiamonds"
        case .spades: twoColor ? "SuitSpadesBlack" : "SuitSpades"
        case .clubs: "SuitClubs"
        }
    }
}

// MARK: - Steine der Mitspieler

/// Ein Stein pro Platz. Reihenfolge = Reihenfolge von `Theme.avatarColors`,
/// damit bestehende Farbzuordnungen (colorIndex) weiter gelten.
enum Gem: Int, CaseIterable, Identifiable, Sendable {
    case amber, sapphire, aquamarine, ruby, amethyst, emerald
    var id: Int { rawValue }

    init(colorIndex: Int) { self = Gem(rawValue: colorIndex % Gem.allCases.count)! }

    var name: LocalizedStringKey {
        switch self {
        case .amber: "Bernstein"
        case .sapphire: "Saphir"
        case .aquamarine: "Aquamarin"
        case .ruby: "Rubin"
        case .amethyst: "Amethyst"
        case .emerald: "Smaragd"
        }
    }

    /// Asset in Spieltisch.xcassets (natürliche Wuchsform, kein Schliff).
    var imageName: String {
        switch self {
        case .amber: "StoneAmber"
        case .sapphire: "StoneSapphire"
        case .aquamarine: "StoneAquamarine"
        case .ruby: "StoneRuby"
        case .amethyst: "StoneAmethyst"
        case .emerald: "StoneEmerald"
        }
    }

    /// Kernfarbe: farbiger Schatten, Rahmen der Kartenplätze.
    var glow: Color {
        switch self {
        case .amber: Color(red: 245 / 255, green: 140 / 255, blue: 20 / 255)
        case .sapphire: Color(red: 40 / 255, green: 90 / 255, blue: 230 / 255)
        case .aquamarine: Color(red: 20 / 255, green: 200 / 255, blue: 230 / 255)
        case .ruby: Color(red: 225 / 255, green: 25 / 255, blue: 60 / 255)
        case .amethyst: Color(red: 160 / 255, green: 70 / 255, blue: 220 / 255)
        case .emerald: Color(red: 20 / 255, green: 190 / 255, blue: 90 / 255)
        }
    }

    /// HSL-Grundwerte für den runden Standardstein (Stich-Punkt).
    var hsl: (h: Double, s: Double, l: Double) {
        switch self {
        case .amber: (32, 1.0, 0.50)
        case .sapphire: (224, 0.88, 0.52)
        case .aquamarine: (190, 0.90, 0.50)
        case .ruby: (350, 0.88, 0.52)
        case .amethyst: (276, 0.72, 0.56)
        case .emerald: (145, 0.88, 0.42)
        }
    }
}

// MARK: - Farbige Schatten („Licht von oben links“)

extension View {
    /// Schatten eines Steins: lang nach unten rechts, in Steinfarbe.
    func gemShadow(_ gem: Gem, scale: CGFloat = 1) -> some View {
        shadow(color: gem.glow.opacity(0.6), radius: 3 * scale, x: 5 * scale, y: 7 * scale)
    }

    /// Schatten einer Karte: farbig nach der Person, die sie gespielt hat (Hand: eigener Stein),
    /// plus kurzer dunkler Kontaktschatten.
    func cardShadow(_ gem: Gem) -> some View {
        self
            .shadow(color: .black.opacity(0.45), radius: 4, x: 4, y: 6)
            .shadow(color: gem.glow.opacity(0.42), radius: 11, x: 12, y: 16)
    }
}

struct GemTableBackground: View {
    var body: some View {
        GeometryReader { geo in
            ZStack {
                LinearGradient(colors: [GemTable.backgroundTop, GemTable.backgroundBottom],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [GemTable.keyLight.opacity(0.22), .clear],
                               center: UnitPoint(x: 0.1, y: -0.08), startRadius: 0,
                               endRadius: max(geo.size.width, geo.size.height) * 0.6)
                RadialGradient(colors: [GemTable.rimLight.opacity(0.30), .clear],
                               center: UnitPoint(x: 0.95, y: 1.05), startRadius: 0,
                               endRadius: max(geo.size.width, geo.size.height) * 0.5)
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - Stich-Punkt (runder Standardstein)

/// Runder Stein mit 12 Facetten und achteckiger, glänzender Tafel.
/// filled: Stich gemacht · !filled: offen (dunkler Onyx) · over: überzählig (Onyx mit rotem Ring).
struct GemPip: View {
    let gem: Gem
    var filled: Bool
    var over: Bool = false
    var size: CGFloat = 11

    var body: some View {
        Canvas { ctx, sz in
            let base = (filled && !over) ? gem.hsl : (h: 30.0, s: 0.06, l: 0.22)
            let c = CGPoint(x: sz.width / 2, y: sz.height / 2)
            let r = min(sz.width, sz.height) / 2
            for k in 0..<12 {
                let a0 = Angle.degrees(-15 + 30 * Double(k) - 90)
                let a1 = Angle.degrees(-15 + 30 * Double(k + 1) - 90)
                let mid = (a0.radians + a1.radians) / 2
                // Licht von oben links: (-0.6, -0.8)
                let d = -0.6 * cos(mid) + -0.8 * sin(mid)
                var p = Path()
                p.move(to: c)
                p.addArc(center: c, radius: r, startAngle: a0, endAngle: a1, clockwise: false)
                p.closeSubpath()
                ctx.fill(p, with: .color(Color.hsl(base.h, base.s, base.l + 0.2 * d)))
            }
            let t = r * 0.54
            var oct = Path()
            for i in 0..<8 {
                let a = Angle.degrees(22.5 + 45 * Double(i)).radians
                let pt = CGPoint(x: c.x + t * cos(a), y: c.y + t * sin(a))
                i == 0 ? oct.move(to: pt) : oct.addLine(to: pt)
            }
            oct.closeSubpath()
            ctx.fill(oct, with: .color(Color.hsl(base.h, base.s, base.l + 0.1)))
            ctx.fill(oct, with: .linearGradient(Gradient(colors: [.white.opacity(0.42), .clear]),
                                                startPoint: CGPoint(x: c.x - t, y: c.y - t),
                                                endPoint: c))
        }
        .frame(width: size, height: size)
        .overlay(Circle().strokeBorder(over ? GemTable.danger : .white.opacity(0.22), lineWidth: over ? 1.5 : 1))
        .accessibilityHidden(true)
    }
}

extension Color {
    /// HSL wie im Entwurf: Sättigung steigt leicht, wenn die Helligkeit sinkt.
    static func hsl(_ h: Double, _ s: Double, _ l: Double) -> Color {
        let L = min(0.95, max(0.04, l))
        let S = min(1, max(0, s + (0.45 - L) * 0.3))
        let c = (1 - abs(2 * L - 1)) * S
        let hp = (h.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) / 60
        let x = c * (1 - abs(hp.truncatingRemainder(dividingBy: 2) - 1))
        let (r1, g1, b1): (Double, Double, Double) = switch hp {
        case 0..<1: (c, x, 0)
        case 1..<2: (x, c, 0)
        case 2..<3: (0, c, x)
        case 3..<4: (0, x, c)
        case 4..<5: (x, 0, c)
        default: (c, 0, x)
        }
        let m = L - c / 2
        return Color(red: r1 + m, green: g1 + m, blue: b1 + m)
    }
}
