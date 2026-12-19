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

    private let roundWidth: CGFloat = 60
    private let cellWidth: CGFloat = 74

    var body: some View {
        NavigationStack {
            ScrollView([.horizontal, .vertical]) {
                Grid(alignment: .center, horizontalSpacing: 0, verticalSpacing: 0) {
                    GridRow {
                        Text("Runde")
                            .font(.app(11, .semibold))
                            .foregroundStyle(GemTable.textSecondary)
                            .frame(width: roundWidth, height: 64)
                        ForEach(names.indices, id: \.self) { seat in
                            VStack(spacing: 4) {
                                StoneView(gem: Gem(colorIndex: seat), size: 26)
                                Text(names[seat])
                                    .font(.app(12, .bold))
                                    .foregroundStyle(seat == highlightSeat ? GemTable.accent : GemTable.text)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .frame(width: cellWidth, height: 64)
                        }
                    }
                    Hairline().gridCellColumns(names.count + 1)

                    ForEach(schedule.indices, id: \.self) { index in
                        GridRow {
                            VStack(spacing: 0) {
                                Text("\(index + 1)")
                                    .font(.app(13, .heavy).monospacedDigit())
                                    .foregroundStyle(index == currentRound ? GemTable.accent : GemTable.text)
                                Text("\(schedule[index]) K.")
                                    .font(.app(10, .semibold))
                                    .foregroundStyle(GemTable.textSecondary)
                            }
                            .frame(width: roundWidth, height: 44)
                            ForEach(names.indices, id: \.self) { seat in
                                cell(round: index, seat: seat)
                            }
                        }
                        .background(index == currentRound ? GemTable.accent.opacity(0.06) : .clear)
                        Hairline().gridCellColumns(names.count + 1)
                    }

                    GridRow {
                        Text("Summe")
                            .font(.app(11, .semibold))
                            .foregroundStyle(GemTable.textSecondary)
                            .frame(width: roundWidth, height: 44)
                        ForEach(names.indices, id: \.self) { seat in
                            Text("\(total(seat))")
                                .font(.app(17, .heavy).monospacedDigit())
                                .foregroundStyle(seat == highlightSeat ? GemTable.accent : GemTable.text)
                                .frame(width: cellWidth, height: 44)
                        }
                    }
                }
                .padding()
            }
            .background(GemTableBackground())
            .navigationTitle("Punkteblock")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                        .fontWeight(.bold)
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
                    .font(.app(10, .semibold).monospacedDigit())
                    .foregroundStyle(GemTable.textSecondary)
                Text("\(result.points[seat])")
                    .font(.app(15, .heavy).monospacedDigit())
                    .foregroundStyle(result.hit(seat) ? GemTable.success : GemTable.danger)
            }
            .frame(width: cellWidth, height: 44)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(names[seat]): Ansage \(result.bids[seat]), Stiche \(result.tricks[seat]), \(result.points[seat]) Punkte")
        } else if round == currentRound, currentBids.indices.contains(seat), let bid = currentBids[seat] {
            Text("sagt \(bid)")
                .font(.app(11, .semibold))
                .foregroundStyle(GemTable.text)
                .frame(width: cellWidth, height: 44)
        } else {
            Color.clear.frame(width: cellWidth, height: 44)
        }
    }
}
