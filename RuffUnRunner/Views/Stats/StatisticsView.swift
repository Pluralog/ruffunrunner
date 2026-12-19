import Charts
import RuffEngine
import SwiftData
import SwiftUI

struct StatisticsView: View {
    @Query(sort: \GameRecord.date) private var records: [GameRecord]

    /// Zwei Kacheln nebeneinander auf dem iPhone, drei auf dem iPad.
    private let columns = [GridItem(.adaptive(minimum: 160), spacing: 12)]

    var body: some View {
        let stats = PlayerStatistics(records: records)
        ScrollView {
            VStack(spacing: 28) {
                if records.isEmpty {
                    ContentUnavailableView("Noch keine Partien", systemImage: "chart.bar",
                                           description: Text("Spiel eine Partie – danach erscheinen hier deine Werte."))
                        .panel()
                } else {
                    VStack(spacing: 12) {
                        SectionTitle("Überblick")
                        LazyVGrid(columns: columns, spacing: 12) {
                            StatTile(value: "\(stats.games)", title: "Partien")
                            StatTile(value: "\(stats.wins)", title: "Gewonnen")
                            StatTile(value: stats.hitRate.formatted(.percent.precision(.fractionLength(0))), title: "Ansagen getroffen")
                            StatTile(value: stats.averagePoints.formatted(.number.precision(.fractionLength(1))), title: "Ø Punkte pro Partie")
                            StatTile(value: "\(stats.longestStreak)", title: "Längste Serie")
                            StatTile(value: "\(stats.blindHits)/\(stats.blindRounds)", title: "Blinde Runden getroffen")
                        }
                    }

                    VStack(spacing: 12) {
                        SectionTitle("Treffer je Kartenzahl")
                        Chart(stats.byCards) { bucket in
                            BarMark(x: .value("Karten", "\(bucket.cards)"), y: .value("Quote", bucket.rate))
                                .foregroundStyle(GemTable.accent)
                                .cornerRadius(6)
                        }
                        .chartYScale(domain: 0...1)
                        .chartYAxis { AxisMarks(format: FloatingPointFormatStyle<Double>.Percent()) }
                        .frame(height: 180)
                        .panel()
                    }

                    VStack(spacing: 12) {
                        SectionTitle("Gegen Computer")
                        ForEach(stats.byLevel) { level in
                            HStack(spacing: 14) {
                                IconBadge(systemImage: level.level.symbol, size: 44)
                                Text(level.level.label).font(.app(18, .bold)).foregroundStyle(GemTable.text)
                                Spacer()
                                Text(level.games == 0 ? "–" : level.rate.formatted(.percent.precision(.fractionLength(0))))
                                    .font(.app(22, .heavy).monospacedDigit())
                                    .foregroundStyle(GemTable.text)
                                Text("\(level.wins)/\(level.games)")
                                    .font(.app(14, .medium))
                                    .foregroundStyle(GemTable.textSecondary)
                            }
                            .panel(padding: 12)
                        }
                    }
                }

                VStack(spacing: 12) {
                    SectionTitle("Erfolge")
                    ForEach(Achievement.allCases) { achievement in
                        let earned = achievement.isEarned(in: records)
                        HStack(spacing: 14) {
                            IconBadge(systemImage: achievement.systemImage, size: 44, prominent: earned,
                                      tint: GemTable.textSecondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(achievement.title).font(.app(17, .bold)).foregroundStyle(GemTable.text)
                                Text(achievement.detail).font(.app(14, .medium)).foregroundStyle(GemTable.textSecondary)
                            }
                            Spacer()
                        }
                        .panel(padding: 12)
                        .opacity(earned ? 1 : 0.55)
                        .accessibilityElement(children: .combine)
                        .accessibilityValue(earned ? "erreicht" : "noch nicht erreicht")
                    }
                }
            }
            .padding(16)
        }
        .readableWidth(900)
        .background(GemTableBackground())
        .navigationTitle("Statistik")
    }
}
