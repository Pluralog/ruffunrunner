import RuffEngine
import SwiftUI

/// Spielkarte. `card == nil` zeigt die (rote) Rückseite.
/// Maße relativ zur Breite `w`, Seitenverhältnis 1 : 1,42 (Design „Edelstein“, Abschnitt 4).
struct CardView: View {
    let card: Card?
    var width: CGFloat = 64
    /// Gelbe Trumpf-Ecke oben rechts.
    var isTrump = false

    @Environment(\.cardStyle) private var style
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    nonisolated static let aspectRatio: CGFloat = 1.42

    /// Nie negativ: Beim ersten Layout ist der verfügbare Platz oft noch 0.
    private var w: CGFloat { max(0, width.isFinite ? width : 0) }
    private var height: CGFloat { w * Self.aspectRatio }
    private var radius: CGFloat { w * style.cornerRadiusFactor }
    /// Ab den Bedienungshilfen-Schriftgrößen wachsen die Eckzeichen.
    private var cornerScale: CGFloat { dynamicTypeSize.isAccessibilitySize ? 1.3 : 1 }

    var body: some View {
        Group {
            if let card {
                face(card)
            } else {
                CardBackView(cornerRadius: radius)
            }
        }
        .frame(width: w, height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        guard let card else { return String(localized: "Verdeckte Karte") }
        let name = style.naming.cardName(card)
        return isTrump ? String(localized: "\(name), Trumpf") : name
    }

    private func face(_ card: Card) -> some View {
        let ink = style.ink(card.suit)
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return ZStack(alignment: .topLeading) {
            if style.isGem {
                Image("CardFaceGem").resizable()
            } else {
                Color.white
            }

            if isTrump {
                TrumpCorner()
                    .frame(width: w * 0.30, height: w * 0.30)
                    .frame(maxWidth: .infinity, alignment: .topTrailing)
            }

            Text(style.naming.rankShort(card.rank))
                .font(.system(size: w * 0.32 * cornerScale, weight: .heavy, design: style.rankFont))
                .tracking(-w * 0.32 * 0.04)
                .foregroundStyle(ink)
                .lineLimit(1)
                .fixedSize()
                .frame(height: w * 0.32 * cornerScale, alignment: .center)
                .offset(x: w * 0.10, y: w * 0.09)

            SuitGlyph(suit: card.suit)
                .frame(width: w * 0.24 * cornerScale, height: w * 0.24 * cornerScale)
                .offset(x: w * 0.10, y: w * (0.44 + 0.10 * (cornerScale - 1)))

            SuitGlyph(suit: card.suit)
                .frame(width: w * 0.54, height: w * 0.54)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, w * 0.07)
                .padding(.bottom, w * 0.08)
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(style.isGem ? Color(hex: 0xC9A25A).opacity(0.35) : Color.black.opacity(0.12),
                                    lineWidth: 1))
    }
}

/// Farbsymbol im gewählten Set: facettiert (Edelsteine) oder flaches SF-Symbol in Setfarbe (Basic).
struct SuitGlyph: View {
    let suit: Suit
    @Environment(\.cardStyle) private var style

    var body: some View {
        if style.isGem {
            Image(style.suitImage(suit)).resizable().scaledToFit()
        } else {
            Image(systemName: SuitGlyph.systemName(suit))
                .resizable()
                .scaledToFit()
                .foregroundStyle(style.ink(suit))
        }
    }

    static func systemName(_ suit: Suit) -> String {
        switch suit {
        case .clubs: "suit.club.fill"
        case .spades: "suit.spade.fill"
        case .hearts: "suit.heart.fill"
        case .diamonds: "suit.diamond.fill"
        }
    }
}

/// Trumpf-Symbol außerhalb der Karte (Info-Leiste, Trumpf wählen, Übersicht).
/// Edelsteine: facettiert ohne Hintergrund. Basic: Symbol in Setfarbe auf weißem Kreis.
struct TrumpSymbol: View {
    let suit: Suit
    var size: CGFloat = 30

    @Environment(\.cardStyle) private var style

    var body: some View {
        Group {
            if style.isGem {
                // Dunkle Symbole (Kreuz, Onyx-Pik) sind auf dem Tisch kontrastarm: 1 pt helle Kontur.
                let outline: Color = (suit == .clubs || (suit == .spades && style.isTwoColor))
                    ? .white.opacity(0.35) : .clear
                SuitGlyph(suit: suit)
                    .frame(width: size, height: size)
                    .shadow(color: outline, radius: 0, x: 1, y: 0)
                    .shadow(color: outline, radius: 0, x: -1, y: 0)
                    .shadow(color: outline, radius: 0, x: 0, y: 1)
                    .shadow(color: outline, radius: 0, x: 0, y: -1)
            } else {
                Image(systemName: SuitGlyph.systemName(suit))
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(style.ink(suit))
                    .frame(width: size * 0.66, height: size * 0.66)
                    .frame(width: size * 1.07, height: size * 1.07)
                    .background(.white, in: .circle)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Gelbes Dreieck mit drei Facettenbändern für Trumpfkarten.
private struct TrumpCorner: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            func tri(_ f: CGFloat) -> Path {
                var p = Path()
                p.move(to: CGPoint(x: w - w * f, y: 0))
                p.addLine(to: CGPoint(x: w, y: 0))
                p.addLine(to: CGPoint(x: w, y: w * f))
                p.closeSubpath()
                return p
            }
            ctx.fill(tri(1), with: .color(Color(hex: 0xD89A0C)))
            ctx.fill(tri(0.78), with: .color(Color(hex: 0xFDBE21)))
            ctx.fill(tri(0.42), with: .color(Color(hex: 0xFFE7A0)))
        }
        .accessibilityHidden(true)
    }
}

struct CardBackView: View {
    var cornerRadius: CGFloat = 6

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(LinearGradient(colors: [Color(red: 0.74, green: 0.16, blue: 0.19), CardBack.color,
                                          Color(red: 0.45, green: 0.07, blue: 0.10)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                Canvas { context, size in
                    let step: CGFloat = 7
                    var path = Path()
                    var x: CGFloat = -size.height
                    while x < size.width {
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                        path.move(to: CGPoint(x: x + size.height, y: 0))
                        path.addLine(to: CGPoint(x: x, y: size.height))
                        x += step
                    }
                    context.stroke(path, with: .color(.white.opacity(0.16)), lineWidth: 1)
                }
                .clipShape(.rect(cornerRadius: cornerRadius * 0.6))
                .padding(4)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius * 0.6, style: .continuous)
                    .strokeBorder(Color(hex: 0xF4EFE6).opacity(0.75), lineWidth: 1.5)
                    .padding(3)
            }
            .accessibilityHidden(true)
    }
}

#Preview("Kartensets") {
    ScrollView {
        ForEach(CardSetID.allCases) { set in
            HStack {
                ForEach([Card(.ace, of: .clubs), Card(.queen, of: .spades), Card(.ten, of: .hearts), Card(.seven, of: .diamonds)]) {
                    CardView(card: $0, width: 70, isTrump: $0.suit == .spades)
                }
                CardView(card: nil, width: 70)
            }
            .environment(\.cardStyle, set.style)
            .padding(8)
        }
    }
    .background(GemTableBackground())
}
