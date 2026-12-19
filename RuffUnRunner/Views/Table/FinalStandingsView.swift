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

    @State private var size: CGSize = .zero

    /// Nebeneinander, wenn die Fläche breit genug ist: iPhone quer, iPad quer, breite Fenster.
    private var sideBySide: Bool { size.width >= 640 && size.width > size.height * 0.9 }
    /// iPhone quer: wenig Höhe – engere Zeilen, damit Rangliste und Knöpfe ohne Scrollen passen.
    private var compact: Bool { sideBySide && size.height < 500 }

    var body: some View {
        ZStack {
            GemTableBackground()
            ScrollView {
                VStack(spacing: compact ? 12 : 20) {
                    VStack(spacing: 2) {
                        Text("Endstand")
                            .font(.app(compact ? 26 : 32, .heavy))
                            .foregroundStyle(GemTable.text)
                        Text(winnerLine)
                            .font(.app(15, .semibold))
                            .foregroundStyle(GemTable.textSecondary)
                    }
                    .padding(.top, compact ? 0 : 8)

                    if sideBySide {
                        // Diagramm so hoch wie die Rangliste.
                        HStack(alignment: .top, spacing: 16) {
                            standings.frame(maxWidth: .infinity)
                            chartPanel.frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        standings
                        chartPanel
                    }

                    if !achievements.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionTitle("Neue Erfolge")
                            ForEach(achievements) { achievement in
                                HStack(spacing: 12) {
                                    IconBadge(systemImage: achievement.systemImage, size: 44, prominent: true)
                                    VStack(alignment: .leading) {
                                        Text(achievement.title).font(.app(17, .bold)).foregroundStyle(GemTable.text)
                                        Text(achievement.detail).font(.app(13, .medium)).foregroundStyle(GemTable.textSecondary)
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
                            }
                            .buttonStyle(SecondaryButtonStyle())
                        }
                        Button("Fertig", action: onDone)
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    .frame(maxWidth: 520)
                }
                .padding(compact ? 14 : 20)
                .frame(maxWidth: sideBySide ? 1000 : 640)
                .frame(maxWidth: .infinity)
                // Auf großen Flächen (iPad) mittig statt oben angeklebt; scrollt weiterhin, wenn es nicht passt.
                .frame(minHeight: size.height)
            }
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
        .task { renderShareImage() }
    }

    private var winnerLine: String {
        let winners = ranking.filter { $0.place == 1 }.map(\.seat)
        if winners == [highlightSeat] { return String(localized: "Du hast gewonnen!") }
        let list = winners.map { $0 == highlightSeat ? String(localized: "Du") : names[$0] }
            .formatted(.list(type: .and))
        return winners.count == 1 ? String(localized: "\(list) gewinnt") : String(localized: "\(list) gewinnen gemeinsam")
    }

    private var standings: some View {
        StandingsList(names: names, ranking: ranking, totals: totals, highlightSeat: highlightSeat, compact: compact)
    }

    private var chartPanel: some View {
        ScoreChart(names: names, results: results)
            .frame(minHeight: 200, maxHeight: sideBySide ? .infinity : 200)
            .panel()
    }

    private func renderShareImage() {
        let card = VStack(spacing: 14) {
            HStack(spacing: 10) {
                Image(.logoCard).resizable().scaledToFit().frame(height: 40)
                Text("Ruff un Runner").font(.app(28, .heavy)).foregroundStyle(GemTable.text)
            }
            StandingsList(names: names, ranking: ranking, totals: totals, highlightSeat: highlightSeat)
            ScoreChart(names: names, results: results).frame(height: 180)
        }
        .padding(24)
        .frame(width: 420)
        .background(GemTableBackground())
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
    var compact = false

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(ranking.enumerated()), id: \.element.seat) { index, entry in
                if index > 0 { Hairline() }
                let isMe = entry.seat == highlightSeat
                HStack(spacing: 12) {
                    Text("\(entry.place).")
                        .font(.app(17, .heavy).monospacedDigit())
                        .foregroundStyle(entry.place == 1 ? GemTable.accent : GemTable.textSecondary)
                        .frame(width: 28, alignment: .leading)
                    StoneView(gem: Gem(colorIndex: entry.seat), size: (entry.place == 1 ? 36 : 30) * (compact ? 0.75 : 1))
                        .frame(width: 36)
                    Text(isMe ? String(localized: "Du") : names[entry.seat])
                        .font(.app(compact ? 17 : 19, isMe ? .heavy : .semibold))
                        .foregroundStyle(isMe ? GemTable.accent : GemTable.text)
                        .lineLimit(1)
                    Spacer()
                    Text("\(totals[entry.seat])")
                        .font(.app(compact ? 20 : 24, .heavy).monospacedDigit())
                        .foregroundStyle(GemTable.text)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, compact ? 5 : 10)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 4)
        .background(GemTable.controlFill, in: .rect(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(GemTable.hairline, lineWidth: 1))
    }
}

/// Punkteverlauf als Linie pro Person, in der Farbe ihres Steins.
struct ScoreChart: View {
    let names: [String]
    let results: [RoundResult]

    private struct Point: Identifiable {
        let round: Int
        let seat: Int
        let name: String
        let total: Int
        var id: String { "\(seat)-\(round)" }
    }

    private var points: [Point] {
        var running = Array(repeating: 0, count: names.count)
        var points = names.indices.map { Point(round: 0, seat: $0, name: names[$0], total: 0) }
        for result in results {
            for seat in names.indices {
                running[seat] += result.points[seat]
                points.append(Point(round: result.roundIndex + 1, seat: seat, name: names[seat], total: running[seat]))
            }
        }
        return points
    }

    /// Gleiche Namen würden im Diagramm zusammenfallen – deshalb mit Platznummer, falls nötig.
    private var labels: [String] {
        names.enumerated().map { index, name in
            names.filter { $0 == name }.count > 1 ? "\(name) (\(index + 1))" : name
        }
    }

    var body: some View {
        let labels = labels
        Chart(points) { point in
            LineMark(x: .value("Runde", point.round), y: .value("Punkte", point.total))
                .foregroundStyle(by: .value("Person", labels[point.seat]))
                .interpolationMethod(.monotone)
                .lineStyle(StrokeStyle(lineWidth: 2.5))
        }
        .chartForegroundStyleScale(domain: labels, range: names.indices.map { Gem(colorIndex: $0).textColor })
        .chartXAxisLabel("Runde")
        .chartLegend(position: .bottom)
    }
}
