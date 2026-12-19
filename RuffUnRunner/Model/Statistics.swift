import Foundation
import RuffEngine

/// Eigene Werte über alle Partien.
struct PlayerStatistics {
    struct CardBucket: Identifiable {
        let cards: Int
        let rounds: Int
        let hits: Int
        var id: Int { cards }
        var rate: Double { rounds == 0 ? 0 : Double(hits) / Double(rounds) }
    }

    struct LevelRecord: Identifiable {
        let level: BotLevel
        let games: Int
        let wins: Int
        var id: BotLevel { level }
        var rate: Double { games == 0 ? 0 : Double(wins) / Double(games) }
    }

    let games: Int
    let wins: Int
    let averagePoints: Double
    let roundsPlayed: Int
    let hits: Int
    let byCards: [CardBucket]
    let byLevel: [LevelRecord]
    let longestStreak: Int
    let blindRounds: Int
    let blindHits: Int

    var hitRate: Double { roundsPlayed == 0 ? 0 : Double(hits) / Double(roundsPlayed) }

    init(records: [GameRecord]) {
        let sorted = records.sorted { $0.date < $1.date }
        let rounds = sorted.flatMap(\.rounds)

        games = sorted.count
        wins = sorted.filter(\.won).count
        averagePoints = sorted.isEmpty ? 0 : Double(sorted.map(\.points).reduce(0, +)) / Double(sorted.count)
        roundsPlayed = rounds.count
        hits = rounds.filter(\.hit).count

        byCards = Dictionary(grouping: rounds, by: \.cards)
            .map { CardBucket(cards: $0.key, rounds: $0.value.count, hits: $0.value.filter(\.hit).count) }
            .sorted { $0.cards < $1.cards }

        byLevel = BotLevel.allCases.map { level in
            let games = sorted.filter { $0.mode == .solo && $0.botLevel == level }
            return LevelRecord(level: level, games: games.count, wins: games.filter(\.won).count)
        }

        var best = 0
        var current = 0
        for round in rounds {
            current = round.hit ? current + 1 : 0
            best = max(best, current)
        }
        longestStreak = best

        let blind = rounds.filter(\.isBlind)
        blindRounds = blind.count
        blindHits = blind.filter(\.hit).count
    }
}

/// Kleine Abzeichen ohne Einfluss aufs Spiel.
enum Achievement: String, CaseIterable, Identifiable, Sendable {
    case firstWin, nullnummer, allOrNothing, clairvoyant, blindTrust, proSlayer, marathon

    var id: Self { self }

    var title: String {
        switch self {
        case .firstWin: String(localized: "Erster Sieg")
        case .nullnummer: String(localized: "Nullnummer")
        case .allOrNothing: String(localized: "Alles oder nichts")
        case .clairvoyant: String(localized: "Hellseher")
        case .blindTrust: String(localized: "Blindes Vertrauen")
        case .proSlayer: String(localized: "Profi-Schreck")
        case .marathon: String(localized: "Stammtisch")
        }
    }

    var detail: String {
        switch self {
        case .firstWin: String(localized: "Eine Partie gewonnen")
        case .nullnummer: String(localized: "5 Nullen in Folge getroffen")
        case .allOrNothing: String(localized: "In der Maximalrunde alle Stiche angesagt und gemacht")
        case .clairvoyant: String(localized: "Eine Partie ohne Fehlansage")
        case .blindTrust: String(localized: "Alle Blinden Runden einer Partie getroffen")
        case .proSlayer: String(localized: "Gegen Profi-Bots gewonnen")
        case .marathon: String(localized: "10 Partien gespielt")
        }
    }

    var systemImage: String {
        switch self {
        case .firstWin: "trophy.fill"
        case .nullnummer: "circle.dashed"
        case .allOrNothing: "flame.fill"
        case .clairvoyant: "eye.fill"
        case .blindTrust: "eye.slash.fill"
        case .proSlayer: "bolt.shield.fill"
        case .marathon: "figure.run"
        }
    }

    func isEarned(in records: [GameRecord]) -> Bool {
        switch self {
        case .marathon: records.count >= 10
        default: records.contains { isEarned(by: $0) }
        }
    }

    private func isEarned(by record: GameRecord) -> Bool {
        let rounds = record.rounds
        switch self {
        case .firstWin:
            return record.won
        case .nullnummer:
            var streak = 0
            for round in rounds {
                streak = (round.bid == 0 && round.hit) ? streak + 1 : 0
                if streak >= 5 { return true }
            }
            return false
        case .allOrNothing:
            return rounds.contains { $0.cards == $0.maxCards && $0.bid == $0.cards && $0.hit }
        case .clairvoyant:
            return !rounds.isEmpty && rounds.allSatisfy(\.hit)
        case .blindTrust:
            let blind = rounds.filter(\.isBlind)
            return !blind.isEmpty && blind.allSatisfy(\.hit)
        case .proSlayer:
            return record.won && record.botLevel == .pro
        case .marathon:
            return false
        }
    }

    static func newlyEarned(before: [GameRecord], after: [GameRecord]) -> [Achievement] {
        allCases.filter { !$0.isEarned(in: before) && $0.isEarned(in: after) }
    }
}
