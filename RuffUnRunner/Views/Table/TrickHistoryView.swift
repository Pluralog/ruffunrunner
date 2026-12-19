import RuffEngine
import SwiftUI

/// „Letzter Stich“ und „Alle Stiche“ der laufenden Runde: wer was gespielt hat,
/// wer ausgespielt und wer den Stich bekommen hat.
struct TrickHistoryView: View {
    enum Mode: Hashable {
        case last, all
    }

    let view: PlayerView
    let names: [String]
    @State var mode: Mode = .last

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cardStyle) private var style

    private var tricks: [Trick] { view.completedTricks }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                ScrollView {
                    VStack(spacing: 16) {
                        Picker("Ansicht", selection: $mode) {
                            Text("Letzter Stich").tag(Mode.last)
                            Text("Alle Stiche").tag(Mode.all)
                        }
                        .pickerStyle(.segmented)

                        Text(header)
                            .font(.app(15, .medium))
                            .foregroundStyle(Theme.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        if tricks.isEmpty {
                            ContentUnavailableView("Noch kein Stich", systemImage: "rectangle.stack",
                                                   description: Text("Sobald ein Stich komplett ist, kannst du ihn hier ansehen."))
                        } else if mode == .last, let last = tricks.last {
                            TrickPanel(trick: last, number: tricks.count, view: view, names: names,
                                       cardWidth: cardWidth(for: geometry.size.width, maximum: 96))
                        } else {
                            ForEach(Array(tricks.enumerated()).reversed(), id: \.offset) { index, trick in
                                TrickPanel(trick: trick, number: index + 1, view: view, names: names,
                                           cardWidth: cardWidth(for: geometry.size.width, maximum: 64))
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Stiche dieser Runde")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                        .fontWeight(.bold)
                        .foregroundStyle(Theme.yellow)
                }
            }
        }
    }

    private var header: String {
        let trump = view.trump.map { String(localized: "Trumpf: \(style.naming.suitName($0))") } ?? String(localized: "Kein Trumpf")
        return String(localized: "Runde \(view.roundIndex + 1) · \(view.cardsThisRound) Karten · \(trump) · \(tricks.count) von \(view.cardsThisRound) Stichen gespielt")
    }

    private func cardWidth(for width: CGFloat, maximum: CGFloat) -> CGFloat {
        let count = CGFloat(view.playerCount)
        let available = width - 32 - 28 - (count - 1) * 8
        return max(40, min(maximum, available / count))
    }
}

private struct TrickPanel: View {
    let trick: Trick
    let number: Int
    let view: PlayerView
    let names: [String]
    let cardWidth: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Stich \(number)").font(.app(18, .heavy))
                Spacer()
                Label(String(localized: "geht an \(displayName(trick.winner))"), systemImage: "trophy.fill")
                    .font(.app(15, .bold))
                    .foregroundStyle(Theme.yellow)
            }
            HStack(alignment: .top, spacing: 8) {
                ForEach(Array(trick.plays.enumerated()), id: \.element.card.id) { order, play in
                    let isWinner = play.seat == trick.winner
                    VStack(spacing: 4) {
                        CardView(card: play.card, width: cardWidth)
                            .overlay {
                                if isWinner {
                                    RoundedRectangle(cornerRadius: cardWidth * 0.1)
                                        .strokeBorder(Theme.yellow, lineWidth: 3)
                                }
                            }
                        Text(play.seat == view.seat ? String(localized: "Du") : names[play.seat])
                            .font(.app(13, isWinner ? .heavy : .semibold))
                            .foregroundStyle(isWinner ? Theme.yellow : .white)
                            .lineLimit(1)
                        if order == 0 {
                            Text("spielt aus")
                                .font(.app(11, .medium))
                                .foregroundStyle(Theme.secondaryText)
                        }
                    }
                    .frame(width: cardWidth)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .panel(padding: 14)
        .accessibilityElement(children: .combine)
    }

    private func displayName(_ seat: Int) -> String {
        seat == view.seat ? String(localized: "dich") : names[seat]
    }
}
