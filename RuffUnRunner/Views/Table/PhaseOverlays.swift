import RuffEngine
import SwiftUI

/// „Deine Ansage“: Zahlen 0 bis Kartenzahl im 4er-Raster, gewählte Zahl gelb.
/// Die für den Geber verbotene Zahl ist durchgestrichen und nicht tippbar.
struct BidPanel: View {
    let view: PlayerView
    @Binding var selection: Int?
    /// Querformat: niedrigere Knöpfe, mehr Spalten.
    var compact = false
    let onBid: (Int) -> Void

    @Environment(\.cardStyle) private var style

    private var columns: Int {
        if compact { return view.cardsThisRound + 1 > 12 ? 6 : 4 }
        return view.cardsThisRound + 1 > 12 ? 5 : 4
    }

    private var buttonHeight: CGFloat {
        if compact { return 40 }
        return view.cardsThisRound + 1 > 12 ? 44 : 52
    }

    var body: some View {
        VStack(spacing: compact ? 8 : 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Deine Ansage")
                    .font(.app(compact ? 18 : 22, .heavy))
                    .foregroundStyle(GemTable.text)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(handHint)
                    .font(.app(13, .semibold))
                    .foregroundStyle(GemTable.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: columns), spacing: 10) {
                ForEach(0...view.cardsThisRound, id: \.self) { numberButton($0) }
            }

            if let forbidden = view.myForbiddenBid {
                Text("Summe darf nicht \(view.cardsThisRound) ergeben – \(forbidden) ist gesperrt")
                    .font(.app(12, .semibold))
                    .foregroundStyle(GemTable.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button {
                if let selection { onBid(selection) }
            } label: {
                Text(confirmTitle)
            }
            .buttonStyle(PrimaryButtonStyle(height: compact ? 44 : 52))
            .keyboardShortcut(.defaultAction)
            .disabled(selection == nil)
        }
    }

    private func numberButton(_ value: Int) -> some View {
        let forbidden = value == view.myForbiddenBid
        let selected = value == selection
        let shape = RoundedRectangle(cornerRadius: compact ? 13 : 16)
        return Button {
            selection = value
        } label: {
            Text("\(value)")
                .font(.app(compact ? 18 : 22, .heavy).monospacedDigit())
                .strikethrough(forbidden, color: GemTable.danger)
                .frame(maxWidth: .infinity, minHeight: buttonHeight)
                .foregroundStyle(selected ? GemTable.onAccent : GemTable.text)
                .background(selected ? GemTable.accent : GemTable.controlFill, in: shape)
                .overlay(shape.strokeBorder(selected ? .clear : GemTable.controlBorder, lineWidth: 1.5))
                .amberShadow(selected ? 0.3 : 0)
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .modifier(DigitShortcut(value: value))
        .hoverEffect(.highlight)
        .disabled(forbidden)
        .opacity(forbidden ? 0.35 : 1)
        .accessibilityLabel(forbidden ? "\(value), gesperrt" : "\(value)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var confirmTitle: String {
        switch selection {
        case nil: String(localized: "Zahl wählen")
        case 0: String(localized: "Null ansagen")
        case 1: String(localized: "1 Stich ansagen")
        case let value?: String(localized: "\(value) Stiche ansagen")
        }
    }

    /// Kurzer Blick auf die eigene Hand: Trümpfe und Asse.
    private var handHint: String {
        guard !view.hand.isEmpty else { return "" }
        var parts: [String] = []
        if let trump = view.trump {
            let trumps = view.hand.filter { $0.suit == trump }.count
            parts.append(trumps == 1 ? String(localized: "1 Trumpf") : String(localized: "\(trumps) Trümpfe"))
        }
        let aces = view.hand.filter { $0.rank == .ace }.count
        if aces > 0 { parts.append(aces == 1 ? String(localized: "1 Ass") : String(localized: "\(aces) Asse")) }
        return parts.joined(separator: " · ")
    }
}

/// Hausregel „Trumpf vom Geber gewählt“: vier große facettierte Farbsymbole, Auswahl mit gelbem Ring.
struct TrumpChooserView: View {
    let onChoose: (Suit?) -> Void

    @Environment(\.cardStyle) private var style
    @State private var selection: Suit??

    var body: some View {
        VStack(spacing: 14) {
            Text("Trumpf wählen")
                .font(.app(22, .heavy))
                .foregroundStyle(GemTable.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 10) {
                ForEach(Suit.allCases) { suit in
                    choice(.some(suit)) {
                        TrumpSymbol(suit: suit, size: 52)
                        Text(style.naming.suitName(suit)).font(.app(13, .bold))
                    }
                }
                choice(.none) {
                    Image(systemName: "nosign").font(.system(size: 30, weight: .bold)).frame(height: 52)
                    Text("Ohne").font(.app(13, .bold))
                }
            }
            Button(confirmTitle) {
                if let selection { onChoose(selection) }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(selection == nil)
        }
    }

    private var confirmTitle: String {
        switch selection {
        case nil: String(localized: "Farbe wählen")
        case .some(nil): String(localized: "Ohne Trumpf spielen")
        case let .some(suit?): String(localized: "\(style.naming.suitName(suit)) ist Trumpf")
        }
    }

    private func choice(_ value: Suit?, @ViewBuilder label: () -> some View) -> some View {
        let selected = selection == .some(value)
        let shape = RoundedRectangle(cornerRadius: 16)
        return Button {
            selection = .some(value)
        } label: {
            VStack(spacing: 6) { label() }
                .foregroundStyle(GemTable.text)
                .frame(maxWidth: .infinity, minHeight: 92)
                .background(selected ? GemTable.accent.opacity(0.08) : GemTable.controlFill, in: shape)
                .overlay(shape.strokeBorder(selected ? GemTable.accent : GemTable.controlBorder, lineWidth: selected ? 2 : 1.5))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Rundenübersicht über dem abgedunkelten Tisch: pro Person Stein, Ansage, Stiche, Punkte.
struct RoundSummaryView: View {
    let view: PlayerView
    let names: [String]
    let canContinue: Bool
    var onLeave: (() -> Void)?
    var onShowTricks: (() -> Void)?
    let onContinue: () -> Void

    var body: some View {
        if let result = view.results.last {
            VStack(spacing: 14) {
                VStack(spacing: 2) {
                    Text("Runde \(result.roundIndex + 1) von \(view.roundCount)")
                        .font(.app(22, .heavy))
                        .foregroundStyle(GemTable.text)
                    Text(subtitle(result))
                        .font(.app(13, .semibold))
                        .foregroundStyle(GemTable.textSecondary)
                }

                Grid(alignment: .trailing, horizontalSpacing: 10, verticalSpacing: 0) {
                    GridRow {
                        Text("").gridColumnAlignment(.leading)
                        Text("Ansage")
                        Text("Stiche")
                        Text("Punkte")
                        Text("Gesamt")
                    }
                    .font(.app(11, .semibold))
                    .foregroundStyle(GemTable.textSecondary)
                    .padding(.bottom, 6)

                    ForEach(0..<view.playerCount, id: \.self) { seat in
                        Hairline().gridCellColumns(5)
                        GridRow {
                            HStack(spacing: 8) {
                                StoneView(gem: Gem(colorIndex: seat), size: 24)
                                Text(seat == view.seat ? String(localized: "Du") : names[seat])
                                    .foregroundStyle(seat == view.seat ? GemTable.accent : GemTable.text)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .layoutPriority(1)
                                Image(systemName: result.hit(seat) ? "checkmark" : "xmark")
                                    .font(.system(size: 11, weight: .heavy))
                                    .foregroundStyle(result.hit(seat) ? GemTable.success : GemTable.danger)
                                    .accessibilityLabel(result.hit(seat) ? "getroffen" : "daneben")
                            }
                            Text("\(result.bids[seat])")
                            Text("\(result.tricks[seat])")
                                .foregroundStyle(result.hit(seat) ? GemTable.success : GemTable.danger)
                            Text(result.points[seat] > 0 ? "+\(result.points[seat])" : "\(result.points[seat])")
                                .foregroundStyle(result.points[seat] > 0 ? GemTable.success : GemTable.textSecondary)
                            Text("\(view.totals[seat])").fontWeight(.heavy)
                        }
                        .font(.app(16, .bold).monospacedDigit())
                        .foregroundStyle(GemTable.text)
                        .padding(.vertical, 7)
                    }
                }

                if canContinue {
                    HStack(spacing: 12) {
                        if let onShowTricks {
                            Button(action: onShowTricks) {
                                Label("Stiche", systemImage: "rectangle.stack")
                            }
                            .buttonStyle(SecondaryButtonStyle())
                        }
                        Button(view.isLastRound ? "Zum Endstand" : "Nächste Runde", action: onContinue)
                            .buttonStyle(PrimaryButtonStyle())
                            .keyboardShortcut(.defaultAction)
                    }
                    .frame(maxWidth: 420)
                } else {
                    Label("Warte auf den Gastgeber …", systemImage: "hourglass")
                        .font(.app(15, .semibold))
                        .foregroundStyle(GemTable.textSecondary)
                    if let onLeave {
                        Button("Partie verlassen", action: onLeave)
                            .buttonStyle(SecondaryButtonStyle())
                            .frame(maxWidth: 260)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 20)
            .background {
                RoundedRectangle(cornerRadius: 28)
                    .fill(LinearGradient(colors: [GemTable.backgroundTop, GemTable.backgroundBottom],
                                         startPoint: .top, endPoint: .bottom))
                    .overlay(RoundedRectangle(cornerRadius: 28).strokeBorder(GemTable.hairline, lineWidth: 1))
                    .shadow(color: .black.opacity(0.5), radius: 24, x: 10, y: 16)
            }
            .frame(maxWidth: 560)
        }
    }

    private func subtitle(_ result: RoundResult) -> String {
        let cards = result.cards == 1 ? String(localized: "1 Karte") : String(localized: "\(result.cards) Karten")
        let hits = (0..<view.playerCount).filter(result.hit).count
        return String(localized: "\(cards) · \(hits) von \(view.playerCount) getroffen")
    }
}

/// Hardware-Tastatur (iPad mit Tastatur): Ziffern 0–9 wählen die Ansage, Return sagt an.
private struct DigitShortcut: ViewModifier {
    let value: Int

    func body(content: Content) -> some View {
        if (0...9).contains(value), let digit = String(value).first {
            content.keyboardShortcut(KeyEquivalent(digit), modifiers: [])
        } else {
            content
        }
    }
}
