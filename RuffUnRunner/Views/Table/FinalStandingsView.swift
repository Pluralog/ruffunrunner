import Charts
import RuffEngine
import SwiftUI

/// Endstand mit Platzierung, Punkteverlauf und Teilen-Knopf.
struct FinalStandingsView: View {
    let names: [String]
    let results: [RoundResult]
    var highlightSeat: Int?
    var achievements: [Achievement] = []
    let onDone: () -> Void

    @State private var shareImage: Image?

    init(view: PlayerView, names: [String], achievements: [Achievement], onDone: @escaping () -> Void) {
        self.names = names
        self.results = view.results
        self.highlightSeat = view.seat
        self.achievements = achievements
        self.onDone = onDone
    }

    init(names: [String], results: [RoundResult], onDone: @escaping () -> Void) {
        self.names = names
        self.results = results
        self.highlightSeat = nil
        self.onDone = onDone
    }

    private var totals: [Int] {
        names.indices.map { seat in results.map { $0.points[seat] }.reduce(0, +) }
    }

    private var ranking: [(seat: Int, place: Int)] {
        let totals = totals
        return names.indices
            .map { seat in (seat, totals.filter { $0 > totals[seat] }.count + 1) }
            .sorted { $0.1 < $1.1 }
    }

    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        ZStack {
            Theme.background.opacity(0.96).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    Text("Endstand")
                        .font(.app(34, .heavy))
                        .foregroundStyle(Theme.yellow)

                    if verticalSizeClass == .compact {
                        HStack(alignment: .top, spacing: 16) {
                            standings.frame(maxWidth: .infinity)
                            chartPanel.frame(maxWidth: .infinity)
                        }
                    } else {
                        standings
                        chartPanel
                    }

                    if !achievements.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionTitle("Neue Erfolge")
                            ForEach(achievements) { achievement in
                                HStack(spacing: 12) {
                                    Avatar(name: "", colorIndex: 0, systemImage: achievement.systemImage, size: 44)
                                    VStack(alignment: .leading) {
                                        Text(achievement.title).font(.app(18, .bold))
                                        Text(achievement.detail).font(.app(14, .medium)).foregroundStyle(Theme.secondaryText)
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .panel()
                    }

                    HStack(spacing: 12) {
                        if let shareImage {
                            ShareLink(item: shareImage, preview: SharePreview("Ruff un Runner – Endstand", image: shareImage)) {
                                Label("Teilen", systemImage: "square.and.arrow.up")
                                    .font(.app(20))
                                    .frame(maxWidth: .infinity, minHeight: 56)
                                    .background(Theme.raised, in: .capsule)
                                    .foregroundStyle(.white)
                            }
                        }
                        Button("Fertig", action: onDone)
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    .frame(maxWidth: 520)
                }
                .padding(20)
            }
        }
        .task { renderShareImage() }
    }

    private var standings: some View {
        StandingsList(names: names, ranking: ranking, totals: totals, highlightSeat: highlightSeat)
    }

    private var chartPanel: some View {
        ScoreChart(names: names, results: results)
            .frame(height: 200)
            .panel()
    }

    private func renderShareImage() {
        let card = VStack(spacing: 12) {
            Text("Ruff un Runner").font(.app(30, .heavy)).foregroundStyle(Theme.yellow)
            StandingsList(names: names, ranking: ranking, totals: totals, highlightSeat: highlightSeat)
            ScoreChart(names: names, results: results).frame(height: 180)
        }
        .padding(24)
        .frame(width: 420)
        .background(Theme.background)
        .environment(\.colorScheme, .dark)

        let renderer = ImageRenderer(content: card)
        renderer.scale = 3
        if let image = renderer.uiImage {
            shareImage = Image(uiImage: image)
        }
    }
}

private struct StandingsList: View {
    let names: [String]
    let ranking: [(seat: Int, place: Int)]
    let totals: [Int]
    let highlightSeat: Int?

    var body: some View {
        VStack(spacing: 6) {
            ForEach(ranking, id: \.seat) { entry in
                HStack(spacing: 12) {
                    Text(medal(entry.place)).font(.app(26)).frame(width: 40)
                    Text(names[entry.seat])
                        .font(.app(20, entry.seat == highlightSeat ? .heavy : .semibold))
                        .foregroundStyle(entry.seat == highlightSeat ? Theme.yellow : .white)
                    Spacer()
                    Text("\(totals[entry.seat])").font(.app(24, .heavy).monospacedDigit())
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Theme.panel, in: .rect(cornerRadius: 18))
            }
        }
    }

    private func medal(_ place: Int) -> String {
        switch place {
        case 1: "🥇"
        case 2: "🥈"
        case 3: "🥉"
        default: "\(place)."
        }
    }
}

/// Punkteverlauf als Linie pro Person.
struct ScoreChart: View {
    let names: [String]
    let results: [RoundResult]

    private struct Point: Identifiable {
        let round: Int
        let name: String
        let total: Int
        var id: String { "\(name)-\(round)" }
    }

    private var points: [Point] {
        var running = Array(repeating: 0, count: names.count)
        var points = names.map { Point(round: 0, name: $0, total: 0) }
        for result in results {
            for seat in names.indices {
                running[seat] += result.points[seat]
                points.append(Point(round: result.roundIndex + 1, name: names[seat], total: running[seat]))
            }
        }
        return points
    }

    var body: some View {
        Chart(points) { point in
            LineMark(x: .value("Runde", point.round), y: .value("Punkte", point.total))
                .foregroundStyle(by: .value("Person", point.name))
                .interpolationMethod(.monotone)
        }
        .chartXAxisLabel("Runde")
        .chartLegend(position: .bottom)
    }
}
