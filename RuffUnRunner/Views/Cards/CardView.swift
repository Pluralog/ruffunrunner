import RuffEngine
import SwiftUI
import UIKit

/// Spielkarte. `card == nil` zeigt den Kartenrücken.
struct CardView: View {
    let card: Card?
    var width: CGFloat = 64

    @Environment(\.cardStyle) private var style
    @Environment(\.cardBack) private var back

    static let aspectRatio: CGFloat = 1.45

    /// Nie negativ: Beim ersten Layout ist der verfügbare Platz oft noch 0.
    private var safeWidth: CGFloat { max(0, width.isFinite ? width : 0) }
    private var height: CGFloat { safeWidth * Self.aspectRatio }
    private var radius: CGFloat { width * 0.1 }

    var body: some View {
        Group {
            if let card {
                face(card)
            } else {
                CardBackView(style: back, cornerRadius: radius)
            }
        }
        .frame(width: safeWidth, height: height)
        .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(card.map(style.naming.cardName) ?? String(localized: "Verdeckte Karte"))
    }

    @ViewBuilder
    private func face(_ card: Card) -> some View {
        if let prefix = style.assetPrefix,
           let image = UIImage(named: "\(prefix)_\(card.suit)_\(card.rank)") {
            Image(uiImage: image).resizable().clipShape(.rect(cornerRadius: radius))
        } else {
            drawnFace(card)
        }
    }

    private func drawnFace(_ card: Card) -> some View {
        let ink = style.ink(card.suit)
        return ZStack {
            RoundedRectangle(cornerRadius: radius)
                .fill(style.face)
                .strokeBorder(style.border, lineWidth: 0.75)

            center(card, ink: ink)

            corner(card, ink: ink)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(width * 0.06)
            corner(card, ink: ink)
                .rotationEffect(.degrees(180))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(width * 0.06)
                .opacity(style.cardSet == .largePrint ? 0 : 1)
        }
    }

    private func corner(_ card: Card, ink: Color) -> some View {
        VStack(spacing: 0) {
            Text(style.naming.rankShort(card.rank))
                .font(.system(size: width * 0.24 * style.cornerScale, weight: .bold, design: style.fontDesign))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            SuitSymbol(suit: card.suit, naming: style.naming)
                .frame(width: width * 0.15 * style.cornerScale, height: width * 0.15 * style.cornerScale)
        }
        .foregroundStyle(ink)
    }

    @ViewBuilder
    private func center(_ card: Card, ink: Color) -> some View {
        let isFigure = [.jack, .queen, .king].contains(card.rank)
        if style.center == .figures && isFigure {
            RoundedRectangle(cornerRadius: radius * 0.5)
                .strokeBorder(ink.opacity(0.6), lineWidth: 1)
                .background(RoundedRectangle(cornerRadius: radius * 0.5).fill(ink.opacity(0.08)))
                .overlay {
                    VStack(spacing: width * 0.02) {
                        Text(style.naming.rankShort(card.rank))
                            .font(.system(size: width * 0.34, weight: .heavy, design: .serif))
                        SuitSymbol(suit: card.suit, naming: style.naming)
                            .frame(width: width * 0.2, height: width * 0.2)
                    }
                    .foregroundStyle(ink)
                }
                .padding(.horizontal, width * 0.24)
                .padding(.vertical, width * 0.3)
        } else {
            SuitSymbol(suit: card.suit, naming: style.naming)
                .frame(width: width * (style.center == .bigSymbol ? 0.5 : 0.42),
                       height: width * (style.center == .bigSymbol ? 0.5 : 0.42))
                .foregroundStyle(ink)
                .offset(y: style.cardSet == .largePrint ? width * 0.18 : 0)
        }
    }
}

struct CardBackView: View {
    let style: CardBackStyle
    var cornerRadius: CGFloat = 6

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(style.color)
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
                    context.stroke(path, with: .color(.white.opacity(0.18)), lineWidth: 1)
                }
                .clipShape(.rect(cornerRadius: cornerRadius * 0.6))
                .padding(4)
            }
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius * 0.6)
                    .strokeBorder(.white.opacity(0.7), lineWidth: 1.5)
                    .padding(3)
            }
    }
}

/// Farbsymbol – französisch per SF Symbols, deutsch mit eigener Eichel-Form.
struct SuitSymbol: View {
    let suit: Suit
    var naming: DeckNaming = .french

    var body: some View {
        switch (naming, suit) {
        case (.german, .clubs):
            AcornShape().aspectRatio(0.8, contentMode: .fit)
        default:
            Image(systemName: Self.systemName(suit, naming: naming))
                .resizable()
                .scaledToFit()
        }
    }

    static func systemName(_ suit: Suit, naming: DeckNaming = .french) -> String {
        switch (naming, suit) {
        case (.french, .clubs), (.german, .clubs): "suit.club.fill"
        case (.french, .spades): "suit.spade.fill"
        case (.french, .hearts): "suit.heart.fill"
        case (.french, .diamonds): "suit.diamond.fill"
        case (.german, .spades): "leaf.fill"
        case (.german, .hearts): "heart.fill"
        case (.german, .diamonds): "bell.fill"
        }
    }
}

struct AcornShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width, h = rect.height
        // Frucht
        path.addEllipse(in: CGRect(x: rect.minX + w * 0.18, y: rect.minY + h * 0.32, width: w * 0.64, height: h * 0.64))
        // Hütchen
        path.addRoundedRect(in: CGRect(x: rect.minX + w * 0.08, y: rect.minY + h * 0.2, width: w * 0.84, height: h * 0.3),
                            cornerSize: CGSize(width: w * 0.2, height: h * 0.12))
        // Stiel
        path.addRect(CGRect(x: rect.midX - w * 0.05, y: rect.minY, width: w * 0.1, height: h * 0.24))
        return path
    }
}

#Preview("Kartensets") {
    ScrollView {
        ForEach(CardSetID.allCases) { set in
            HStack {
                ForEach([Card(.ace, of: .clubs), Card(.queen, of: .spades), Card(.ten, of: .hearts), Card(.seven, of: .diamonds)]) {
                    CardView(card: $0, width: 70)
                }
                CardView(card: nil, width: 70)
            }
            .environment(\.cardStyle, set.style(for: .piquet32))
            .padding(8)
            .background(set == .night ? Color.black : Color.green.opacity(0.4))
        }
    }
}
