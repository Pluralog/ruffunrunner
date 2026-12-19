import SwiftUI

/// Design „Edelstein“: dunkler Tisch mit Licht von oben links, Haarlinien statt grauer Kästen,
/// farbige Schatten, Systemschrift. Werte aus `Design/Spieltisch/README.md`.
enum GemTable {
    static let backgroundTop = Color(hex: 0x23181A)
    static let backgroundBottom = Color(hex: 0x0B0708)
    /// Warmes Licht oben links, 22 % im Zentrum.
    static let keyLight = Color(hex: 0xFDD678)
    /// Rubin-Glimmen unten rechts, 30 % im Zentrum.
    static let rimLight = Color(hex: 0xCB2C30)

    static let text = Color(hex: 0xF4EFE6)
    static let textSecondary = Color(hex: 0xF4EFE6).opacity(0.62)
    static let hairline = Color.white.opacity(0.08)
    static let controlBorder = Color.white.opacity(0.14)
    static let controlFill = Color.white.opacity(0.03)

    /// „Du“, „am Zug“, „führt“, Auswahl – sonst kein Gelb.
    static let accent = Color(hex: 0xFDBE21)
    static let onAccent = Color(hex: 0x1F1D1A)
    /// Bernstein für Schatten unter gelben Flächen.
    static let amberShadow = Color(red: 245 / 255, green: 140 / 255, blue: 20 / 255)
    static let success = Color(hex: 0x7FE0B2)
    static let danger = Color(hex: 0xFF8A80)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }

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

extension Font {
    /// Systemschrift (SF Pro), nicht gerundet.
    static func app(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .default)
    }
}

// MARK: - Hintergrund

struct GemTableBackground: View {
    var body: some View {
        GeometryReader { geo in
            let extent = max(geo.size.width, geo.size.height)
            ZStack {
                LinearGradient(colors: [GemTable.backgroundTop, GemTable.backgroundBottom],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [GemTable.keyLight.opacity(0.22), .clear],
                               center: UnitPoint(x: 0.1, y: -0.08), startRadius: 0, endRadius: extent * 0.6)
                RadialGradient(colors: [GemTable.rimLight.opacity(0.30), .clear],
                               center: UnitPoint(x: 0.95, y: 1.05), startRadius: 0, endRadius: extent * 0.5)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Steine

/// Ein Stein pro Platz; Reihenfolge entspricht dem bisherigen `colorIndex`.
enum Gem: Int, CaseIterable, Identifiable, Sendable {
    case amber, sapphire, aquamarine, ruby, amethyst, emerald
    var id: Int { rawValue }

    init(colorIndex: Int) {
        let count = Gem.allCases.count
        self = Gem(rawValue: ((colorIndex % count) + count) % count)!
    }

    var name: String {
        switch self {
        case .amber: String(localized: "Bernstein")
        case .sapphire: String(localized: "Saphir")
        case .aquamarine: String(localized: "Aquamarin")
        case .ruby: String(localized: "Rubin")
        case .amethyst: String(localized: "Amethyst")
        case .emerald: String(localized: "Smaragd")
        }
    }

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

    /// Kernfarbe: farbiger Schatten, Kartenplätze, Diagramm-Linien.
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

    /// Hellere Variante für Text auf dunklem Grund (z. B. „Jakob nimmt den Stich“).
    var textColor: Color {
        let (h, s, _) = hsl
        return .hsl(h, s, 0.66)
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

/// Spielerstein (natürliche Wuchsform) mit farbigem Schatten nach unten rechts.
struct StoneView: View {
    let gem: Gem
    var size: CGFloat = 44
    var shadow = true

    var body: some View {
        Image(gem.imageName)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .shadow(color: shadow ? gem.glow.opacity(0.6) : .clear,
                    radius: 3 * size / 44, x: 5 * size / 44, y: 7 * size / 44)
            .accessibilityHidden(true)
    }
}

// MARK: - Farbige Schatten („Licht von oben links“)

extension View {
    /// Schatten einer Karte: farbig nach der Person, dazu kurzer dunkler Kontaktschatten.
    func cardShadow(_ gem: Gem?, scale: CGFloat = 1) -> some View {
        self
            .shadow(color: .black.opacity(0.45), radius: 4 * scale, x: 4 * scale, y: 6 * scale)
            .shadow(color: (gem?.glow ?? .black).opacity(gem == nil ? 0.3 : 0.42),
                    radius: 11 * scale, x: 12 * scale, y: 16 * scale)
    }

    /// Bernstein-Schein unter gelben Flächen (Hauptknopf, Auswahl).
    func amberShadow(_ opacity: Double = 0.3) -> some View {
        shadow(color: GemTable.amberShadow.opacity(opacity), radius: 11, x: 8, y: 12)
    }
}

// MARK: - Stich-Punkt (runder Standardstein)

/// Runder Stein mit 12 Facetten und achteckiger Tafel.
/// filled: Stich gemacht · sonst dunkler Onyx · over: überzählig (Onyx mit rotem Ring).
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
                if i == 0 { oct.move(to: pt) } else { oct.addLine(to: pt) }
            }
            oct.closeSubpath()
            ctx.fill(oct, with: .color(Color.hsl(base.h, base.s, base.l + 0.1)))
            ctx.fill(oct, with: .linearGradient(Gradient(colors: [.white.opacity(0.42), .clear]),
                                                startPoint: CGPoint(x: c.x - t, y: c.y - t), endPoint: c))
        }
        .frame(width: size, height: size)
        .overlay(Circle().strokeBorder(over ? GemTable.danger : .white.opacity(0.22), lineWidth: over ? 1.5 : 1))
        .accessibilityHidden(true)
    }
}

// MARK: - Bausteine

extension View {
    /// Fläche ohne grauen Kasten: Hauch von Licht und Haarlinie.
    func panel(padding: CGFloat = 16, radius: CGFloat = 20) -> some View {
        self.padding(padding)
            .background(GemTable.controlFill, in: .rect(cornerRadius: radius))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(GemTable.hairline, lineWidth: 1))
    }

    /// Edelstein-Hintergrund für Formulare und Listen.
    func themedList() -> some View {
        scrollContentBackground(.hidden)
            .background(GemTableBackground())
            .listRowSeparatorTint(GemTable.hairline)
    }

    /// Begrenzt die Inhaltsbreite von ScrollView, List und Form auf großen Flächen (iPad, breite Fenster).
    /// Hintergrund und Rollbalken bleiben am Rand, nur der Inhalt rückt in die Mitte.
    func readableWidth(_ maxWidth: CGFloat = 680) -> some View {
        modifier(ReadableWidth(maxWidth: maxWidth))
    }

    /// Zeilenhintergrund in Formularen: kein grauer Kasten, nur ein Hauch.
    func gemRow() -> some View {
        listRowBackground(Color.white.opacity(0.04))
    }
}

/// Haarlinie, waagerecht.
struct Hairline: View {
    var body: some View {
        Rectangle().fill(GemTable.hairline).frame(height: 1).accessibilityHidden(true)
    }
}

/// Abschnittsüberschrift, z. B. „GEGEN COMPUTER“.
struct SectionTitle: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .font(.app(13, .bold))
            .tracking(0.8)
            .textCase(.uppercase)
            .foregroundStyle(GemTable.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Großer gelber Hauptknopf (Kapsel, Höhe 52).
struct PrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 52
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(18, .heavy))
            .foregroundStyle(isEnabled ? GemTable.onAccent : GemTable.textSecondary)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(isEnabled ? GemTable.accent : GemTable.controlFill, in: .capsule)
            .overlay(Capsule().strokeBorder(isEnabled ? .clear : GemTable.controlBorder, lineWidth: 1.5))
            .amberShadow(isEnabled ? 0.3 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

/// Zweitknopf: Kapsel mit Haarlinie.
struct SecondaryButtonStyle: ButtonStyle {
    var height: CGFloat = 52

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(18, .bold))
            .foregroundStyle(GemTable.text)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(GemTable.controlFill, in: .capsule)
            .overlay(Capsule().strokeBorder(GemTable.controlBorder, lineWidth: 1.5))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

/// Runder Symbolknopf 44 × 44 (Zurück, Stiche, Punkteblock).
struct CircleIconButton: View {
    let systemImage: String
    var size: CGFloat = 44
    var prominent = false
    var label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            IconBadge(systemImage: systemImage, size: size, prominent: prominent)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Rundes Symbol im Stil der Knöpfe: Haarlinie, Hauch Füllung. `prominent` = gelb.
struct IconBadge: View {
    let systemImage: String
    var size: CGFloat = 44
    var prominent = false
    var tint: Color = GemTable.text

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.38, weight: .bold))
            .foregroundStyle(prominent ? GemTable.onAccent : tint)
            .frame(width: size, height: size)
            .background(prominent ? GemTable.accent : GemTable.controlFill, in: .circle)
            .overlay(Circle().strokeBorder(prominent ? .clear : GemTable.controlBorder, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

/// Plakette, z. B. „gibt“ (gelb) oder „NULL“ (Rahmen).
struct Plaque: View {
    let text: String
    var style: Style = .accent

    enum Style { case accent, null, light }

    var body: some View {
        switch style {
        case .accent:
            Text(text)
                .font(.app(10, .heavy))
                .foregroundStyle(GemTable.onAccent)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(GemTable.accent, in: .capsule)
                .fixedSize()
        case .null:
            Text(text)
                .font(.app(9, .heavy))
                .tracking(0.36)
                .foregroundStyle(GemTable.success)
                .padding(.horizontal, 5)
                .padding(.vertical, 1.5)
                .overlay(Capsule().strokeBorder(GemTable.success, lineWidth: 1.2))
                .fixedSize()
        case .light:
            Text(text)
                .font(.app(12, .heavy))
                .foregroundStyle(GemTable.onAccent)
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(GemTable.text, in: .capsule)
                .fixedSize()
        }
    }
}

/// Segment-Auswahl als Chips (z. B. Spielerzahl).
struct ChipPicker<Value: Hashable>: View {
    let values: [Value]
    @Binding var selection: Value
    let label: (Value) -> String

    var body: some View {
        HStack(spacing: 8) {
            ForEach(values, id: \.self) { value in
                let selected = value == selection
                Button {
                    selection = value
                } label: {
                    Text(label(value))
                        .font(.app(18, .heavy).monospacedDigit())
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? GemTable.onAccent : GemTable.text)
                        .background(selected ? GemTable.accent : GemTable.controlFill, in: .rect(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14)
                            .strokeBorder(selected ? .clear : GemTable.controlBorder, lineWidth: 1.5))
                        .amberShadow(selected ? 0.3 : 0)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

// MARK: - Große Flächen

private struct ReadableWidth: ViewModifier {
    let maxWidth: CGFloat
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .contentMargins(.horizontal, max(0, (width - maxWidth) / 2), for: .scrollContent)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
}

#if DEBUG
/// Nur Debug-Build: `-demoCanvas 1376x1032` zeigt die App in genau dieser logischen Größe, verkleinert auf das Fenster.
/// So lassen sich Querformat und schmale Split-View-Breiten im Simulator prüfen, ohne das Gerät zu drehen.
struct DemoCanvas: ViewModifier {
    private let size: CGSize? = {
        guard let parts = UserDefaults.standard.string(forKey: "demoCanvas")?.split(separator: "x").compactMap({ Double($0) }),
              parts.count == 2 else { return nil }
        return CGSize(width: parts[0], height: parts[1])
    }()

    /// `-demoRotate YES`: Die Fläche wird um 90° gedreht gezeigt (z. B. `-demoCanvas 1376x1032` auf einem iPad im
    /// Hochformat). Das Bildschirmfoto danach mit `sips -r 90` zurückdrehen – ergibt Querformat-Screenshots,
    /// ohne den Simulator zu drehen. Statusleiste aus, Ränder wie im Querformat.
    private let rotate = UserDefaults.standard.bool(forKey: "demoRotate")

    func body(content: Content) -> some View {
        if let size, rotate {
            GeometryReader { geometry in
                content
                    .safeAreaPadding(.top, 24)
                    .safeAreaPadding(.bottom, 20)
                    .frame(width: size.width, height: size.height)
                    .clipped()
                    .rotationEffect(.degrees(-90))
                    .frame(width: size.height, height: size.width)
                    .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
            }
            .ignoresSafeArea()
            .background(.black)
            .statusBarHidden()
        } else if let size {
            GeometryReader { geometry in
                let scale = min(geometry.size.width / size.width, geometry.size.height / size.height, 1)
                content
                    .frame(width: size.width, height: size.height)
                    .clipped()
                    .scaleEffect(scale)
                    .frame(width: geometry.size.width, height: geometry.size.height)
            }
            .ignoresSafeArea()
            .background(.black)
        } else {
            content
        }
    }
}
#endif

extension View {
    /// Siehe `DemoCanvas`; im Release ohne Wirkung.
    @ViewBuilder
    func demoCanvas() -> some View {
        #if DEBUG
        modifier(DemoCanvas())
        #else
        self
        #endif
    }
}
