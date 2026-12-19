import RuffEngine
import SwiftUI

/// Ansage mit großen Zahlenknöpfen in der Tischmitte – die eigene Hand bleibt darunter sichtbar.
/// Die wegen der Sticheregel verbotene Zahl ist durchgestrichen, mit kurzem Grund statt Fehlermeldung.
struct BidPanel: View {
    let view: PlayerView
    let names: [String]
    /// Querformat: eine Zahlenreihe, Knopf daneben. Hochformat: Zahlenraster, Knopf darunter.
    var compact = true
    let onBid: (Int) -> Void

    @State private var selection: Int?

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Deine Ansage").font(.app(20, .heavy))
                Spacer()
                Text(othersSummary)
                    .font(.app(13, .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            if compact {
                GeometryReader { geometry in
                    let count = CGFloat(view.cardsThisRound + 1)
                    let size = min(50, (geometry.size.width - (count - 1) * 8) / count)
                    HStack(spacing: 8) {
                        ForEach(0...view.cardsThisRound, id: \.self) { numberButton($0, size: size) }
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(height: 50)
                HStack(spacing: 12) {
                    hint.frame(maxWidth: .infinity, alignment: .leading)
                    confirmButton.frame(width: 200)
                }
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 54), spacing: 10)], spacing: 10) {
                    ForEach(0...view.cardsThisRound, id: \.self) { numberButton($0, size: 54) }
                }
                hint.frame(maxWidth: .infinity, alignment: .leading)
                confirmButton
            }
        }
        .panel(padding: 12, radius: 22)
    }

    private func numberButton(_ value: Int, size: CGFloat) -> some View {
        let forbidden = value == view.myForbiddenBid
        let selected = value == selection
        return Button {
            selection = value
        } label: {
            Text("\(value)")
                .font(.app(size * 0.45, .heavy).monospacedDigit())
                .strikethrough(forbidden, color: Theme.danger)
                .frame(width: size, height: size)
                .foregroundStyle(selected ? Theme.onYellow : .white)
                .background(selected ? Theme.yellow : Theme.raised, in: .circle)
        }
        .buttonStyle(.plain)
        .disabled(forbidden)
        .opacity(forbidden ? 0.35 : 1)
        .accessibilityLabel(forbidden ? "\(value), gesperrt" : "\(value)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private var hint: some View {
        if let forbidden = view.myForbiddenBid {
            Label("\(forbidden) gesperrt: Sonst gingen alle Ansagen genau auf.", systemImage: "info.circle.fill")
                .font(.app(13, .medium))
                .foregroundStyle(Theme.secondaryText)
        } else {
            Text("Wie viele Stiche machst du?")
                .font(.app(13, .medium))
                .foregroundStyle(Theme.secondaryText)
        }
    }

    private var confirmButton: some View {
        Button {
            if let selection { onBid(selection) }
        } label: {
            Text(selection.map { "\($0) ansagen" } ?? String(localized: "Zahl wählen"))
        }
        .buttonStyle(PrimaryButtonStyle(height: 46))
        .disabled(selection == nil)
    }

    private var othersSummary: String {
        let order = (1...view.playerCount).map { view.seat(after: view.dealer, by: $0) }
        let parts = order.filter { $0 != view.seat }.map { seat in
            "\(names[seat]) \(view.bids[seat].map(String.init) ?? "–")"
        }
        return String(localized: "\(view.bidSum) von \(view.cardsThisRound) · ") + parts.joined(separator: " · ")
    }
}

/// Hausregel „Trumpf vom Geber gewählt“.
struct TrumpChooserView: View {
    let naming: DeckNaming
    let onChoose: (Suit?) -> Void

    @Environment(\.cardStyle) private var style

    var body: some View {
        VStack(spacing: 12) {
            Text("Trumpf wählen").font(.app(20, .heavy))
            HStack(spacing: 10) {
                ForEach(Suit.allCases) { suit in
                    Button {
                        onChoose(suit)
                    } label: {
                        VStack(spacing: 4) {
                            SuitSymbol(suit: suit, naming: naming)
                                .frame(width: 30, height: 30)
                                .foregroundStyle(style.ink(suit))
                            Text(naming.suitName(suit))
                                .font(.app(13, .bold))
                                .foregroundStyle(Theme.onYellow)
                        }
                        .frame(maxWidth: .infinity, minHeight: 70)
                        .background(.white, in: .rect(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    onChoose(nil)
                } label: {
                    Text("Ohne")
                        .font(.app(15, .bold))
                        .frame(maxWidth: .infinity, minHeight: 70)
                        .background(Theme.raised, in: .rect(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
        }
        .panel(padding: 14)
    }
}

/// Rundenabschluss: pro Person Ansage, Stiche, Punkte mit Haken oder Kreuz.
struct RoundSummaryView: View {
    let view: PlayerView
    let names: [String]
    let canContinue: Bool
    var onLeave: (() -> Void)?
    var onShowTricks: (() -> Void)?
    let onContinue: () -> Void

    var body: some View {
        if let result = view.results.last {
            VStack(spacing: 12) {
                Text("Runde \(result.roundIndex + 1) · \(result.cards) \(result.cards == 1 ? "Karte" : "Karten")")
                    .font(.app(22, .heavy))

                Grid(alignment: .trailing, horizontalSpacing: 18, verticalSpacing: 6) {
                    GridRow {
                        Text("").gridColumnAlignment(.leading)
                        Text("Ansage")
                        Text("Stiche")
                        Text("Punkte")
                        Text("Gesamt")
                    }
                    .font(.app(13, .semibold))
                    .foregroundStyle(Theme.secondaryText)

                    ForEach(0..<view.playerCount, id: \.self) { seat in
                        GridRow {
                            HStack(spacing: 8) {
                                Image(systemName: result.hit(seat) ? "checkmark.circle.fill" : "xmark.circle.fill")
                                    .foregroundStyle(result.hit(seat) ? Theme.success : Theme.danger)
                                    .accessibilityLabel(result.hit(seat) ? "getroffen" : "daneben")
                                Text(seat == view.seat ? String(localized: "Du") : names[seat])
                                    .foregroundStyle(seat == view.seat ? Theme.yellow : .white)
                                    .lineLimit(1)
                            }
                            Text("\(result.bids[seat])")
                            Text("\(result.tricks[seat])")
                            Text(result.points[seat] > 0 ? "+\(result.points[seat])" : "\(result.points[seat])")
                                .foregroundStyle(result.points[seat] > 0 ? Theme.success : Theme.secondaryText)
                            Text("\(view.totals[seat])").fontWeight(.heavy)
                        }
                        .font(.app(17, .bold).monospacedDigit())
                    }
                }

                if canContinue {
                    HStack(spacing: 12) {
                        if let onShowTricks {
                            Button(action: onShowTricks) {
                                Label("Stiche", systemImage: "rectangle.stack.fill")
                                    .font(.app(18, .bold))
                                    .frame(maxWidth: .infinity, minHeight: 56)
                                    .background(Theme.raised, in: .capsule)
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                        }
                        Button("Weiter", action: onContinue)
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    .frame(maxWidth: 420)
                } else {
                    Label("Warte auf den Gastgeber …", systemImage: "hourglass")
                        .font(.app(16, .semibold))
                        .foregroundStyle(Theme.secondaryText)
                    if let onLeave {
                        Button("Partie verlassen", action: onLeave)
                            .font(.app(16, .bold))
                            .foregroundStyle(Theme.yellow)
                    }
                }
            }
            .panel(padding: 20, radius: 28)
            .frame(maxWidth: 560)
        }
    }
}
