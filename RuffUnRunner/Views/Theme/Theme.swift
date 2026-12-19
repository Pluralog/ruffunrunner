import SwiftUI

/// Farben und Bausteine des App-Designs: flach, dunkel, große runde Schrift.
enum Theme {
    static let yellow = Color(hex: 0xFDBE21)
    static let slate = Color(hex: 0x395765)

    /// Seitenhintergrund (dunkel, aus dem Schiefer-Ton abgeleitet).
    static let background = Color(hex: 0x15242B)
    /// Flächen / Karten-Panels.
    static let panel = Color(hex: 0x223841)
    /// Hervorgehobene Flächen, Chips, Zahlenknöpfe.
    static let raised = slate
    /// Dunkle Schrift auf Gelb.
    static let onYellow = Color(hex: 0x15242B)
    static let secondaryText = Color.white.opacity(0.62)
    static let success = Color(hex: 0x5BD49B)
    static let danger = Color(hex: 0xFF6B6B)

    static let avatarColors: [Color] = [
        Color(hex: 0xF08A4B), Color(hex: 0x7B8CDE), Color(hex: 0x4FC1B9),
        Color(hex: 0xE5679B), Color(hex: 0xA77BD8), Color(hex: 0x8BBF5A),
    ]
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

extension Font {
    static func app(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

// MARK: - Bausteine

extension View {
    /// Abgerundete Fläche wie in den Listen.
    func panel(padding: CGFloat = 16, radius: CGFloat = 22, color: Color = Theme.panel) -> some View {
        self.padding(padding)
            .background(color, in: .rect(cornerRadius: radius))
    }

    /// Dunkler Seitenhintergrund für Formulare und Listen.
    func themedList() -> some View {
        scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
    }
}

/// Großbuchstaben-Überschrift in Gelb, z. B. „GEGEN COMPUTER“.
struct SectionTitle: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .font(.app(17, .semibold))
            .textCase(.uppercase)
            .foregroundStyle(Theme.yellow)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
    }
}

/// Großer gelber Hauptknopf.
struct PrimaryButtonStyle: ButtonStyle {
    var height: CGFloat = 56
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.app(20))
            .foregroundStyle(Theme.onYellow)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(Theme.yellow.opacity(isEnabled ? 1 : 0.35), in: .capsule)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

/// Runder Symbolknopf (z. B. Zurück, Punkteblock, Abspielen).
struct CircleIconButton: View {
    let systemImage: String
    var size: CGFloat = 48
    var prominent = false
    var label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(prominent ? Theme.onYellow : .white)
                .frame(width: size, height: size)
                .background(prominent ? Theme.yellow : Theme.raised, in: .circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Rundes Avatar mit Initiale oder Symbol.
struct Avatar: View {
    let name: String
    let colorIndex: Int
    var systemImage: String?
    var size: CGFloat = 48
    var isActive = false

    var body: some View {
        Circle()
            .fill(Theme.avatarColors[colorIndex % Theme.avatarColors.count].gradient)
            .overlay {
                if let systemImage {
                    Image(systemName: systemImage).font(.system(size: size * 0.45, weight: .bold))
                } else {
                    Text(String(name.prefix(1))).font(.app(size * 0.45, .heavy))
                }
            }
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .overlay(Circle().strokeBorder(Theme.yellow, lineWidth: isActive ? 4 : 0))
            .padding(isActive ? 0 : 0)
            .accessibilityHidden(true)
    }
}

/// Segment-Auswahl als große Chips (z. B. Spielerzahl).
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
                        .font(.app(18))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(selected ? Theme.onYellow : .white)
                        .background(selected ? Theme.yellow : Theme.raised, in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}
