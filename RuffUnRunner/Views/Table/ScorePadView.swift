import RuffEngine
import SwiftUI

/// Punkteblock: Tabelle Runde × Person mit Ansage, Stichen und Punkten.
struct ScorePadView: View {
    let names: [String]
    let results: [RoundResult]
    let schedule: [Int]
    var highlightSeat: Int?
    var currentBids: [Int?] = []
    var currentRound: Int?

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView([.horizontal, .vertical]) {
                Grid(alignment: .center, horizontalSpacing: 0, verticalSpacing: 0) {
                    GridRow {
                        headerCell("Runde", width: 64)
                        ForEach(names.indices, id: \.self) { seat in
                            headerCell(names[seat], width: 76, highlighted: seat == highlightSeat)
                        }
                    }

                    ForEach(schedule.indices, id: \.self) { index in
                        GridRow {
                            VStack(spacing: 0) {
                                Text("\(index + 1)").font(.caption.bold())
                                Text("\(schedule[index]) K.").font(.caption2).foregroundStyle(.secondary)
                            }
                            .frame(width: 64, height: 44)
                            ForEach(names.indices, id: \.self) { seat in
                                cell(round: index, seat: seat)
                            }
                        }
                        .background(index == currentRound ? Theme.yellow.opacity(0.08) : .clear)
                        Divider().gridCellColumns(names.count + 1)
                    }

                    GridRow {
                        headerCell("Summe", width: 64)
                        ForEach(names.indices, id: \.self) { seat in
                            Text("\(total(seat))")
                                .font(.headline.monospacedDigit())
                                .frame(width: 76, height: 40)
                                .background(seat == highlightSeat ? Theme.yellow.opacity(0.15) : .clear)
                        }
                    }
                }
                .padding()
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Punkteblock")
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

    private func total(_ seat: Int) -> Int {
        results.map { $0.points[seat] }.reduce(0, +)
    }

    @ViewBuilder
    private func cell(round: Int, seat: Int) -> some View {
        if let result = results.first(where: { $0.roundIndex == round }) {
            VStack(spacing: 1) {
                Text("\(result.bids[seat]) / \(result.tricks[seat])")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                Text("\(result.points[seat])")
                    .font(.subheadline.monospacedDigit().bold())
                    .foregroundStyle(result.hit(seat) ? Theme.success : Theme.danger)
            }
            .frame(width: 76, height: 44)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Ansage \(result.bids[seat]), Stiche \(result.tricks[seat]), \(result.points[seat]) Punkte")
        } else if round == currentRound, currentBids.indices.contains(seat), let bid = currentBids[seat] {
            Text("\(bid)")
                .font(.caption.monospacedDigit())
                .frame(width: 76, height: 44)
        } else {
            Color.clear.frame(width: 76, height: 44)
        }
    }

    private func headerCell(_ text: String, width: CGFloat, highlighted: Bool = false) -> some View {
        Text(text)
            .font(.caption.bold())
            .lineLimit(1)
            .frame(width: width, height: 36)
            .background(highlighted ? Theme.yellow.opacity(0.15) : Theme.panel)
    }
}
