import Foundation
import Observation
import RuffEngine
import SwiftData

/// Gespeicherter Stand einer Solo-Partie.
struct SoloSnapshot: Codable, Sendable {
    var state: GameState
    var names: [String]
    var botLevel: BotLevel
    var rng: SplitMix64
}

/// Solo-Partie: Person an Platz 0 gegen 2–5 Computergegner. Offline, jederzeit pausierbar.
@Observable
@MainActor
final class SoloGameController: TableDriver {
    static let humanSeat = 0

    let session: GameSession
    let botLevel: BotLevel
    private(set) var newAchievements: [Achievement] = []

    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private var savedGame: SavedGame?

    init(snapshot: SoloSnapshot, savedGame: SavedGame?, context: ModelContext, speed: BotSpeed) {
        var seats = Array(repeating: SeatController.bot(snapshot.botLevel), count: snapshot.state.playerCount)
        seats[Self.humanSeat] = .local
        self.session = GameSession(state: snapshot.state, names: snapshot.names, seats: seats,
                                   rng: snapshot.rng, speed: speed)
        self.botLevel = snapshot.botLevel
        self.context = context
        self.savedGame = savedGame
        session.onChange = { [weak self] _, _ in self?.persist() }
        if savedGame == nil { persist() }
        session.resume()
    }

    static func newGame(
        rules: RuleSet, playerCount: Int, level: BotLevel, playerName: String,
        context: ModelContext, speed: BotSpeed
    ) -> SoloGameController {
        var seedSource = SystemRandomNumberGenerator()
        let seed = seedSource.next()
        let names = [playerName] + level.botNames.shuffled().prefix(playerCount - 1)
        let firstDealer = Int.random(in: 0..<playerCount)
        var state = GameState(rules: rules, playerCount: playerCount, seed: seed, firstDealer: firstDealer)
        #if DEBUG
        // Startargument `-demoRound N` (Screenshots): Bots spielen bis zum Beginn von Runde N vor.
        let demoRound = UserDefaults.standard.integer(forKey: "demoRound")
        if demoRound > 1 {
            var botRNG = SplitMix64(seed: seed)
            let bot = Bot(level: level)
            var steps = 0
            while state.roundIndex < min(demoRound, state.schedule.count) - 1, steps < 5000 {
                steps += 1
                let action: Action = state.phase == .roundOver
                    ? .startNextRound
                    : bot.decide(state.view(for: state.currentPlayer), rng: &botRNG)
                try? state.apply(action)
            }
        }
        #endif
        let snapshot = SoloSnapshot(
            state: state,
            names: names, botLevel: level, rng: SplitMix64(seed: seedSource.next())
        )
        return SoloGameController(snapshot: snapshot, savedGame: nil, context: context, speed: speed)
    }

    static func resume(_ saved: SavedGame, context: ModelContext, speed: BotSpeed) -> SoloGameController? {
        guard let snapshot = try? JSONDecoder().decode(SoloSnapshot.self, from: saved.payload) else { return nil }
        return SoloGameController(snapshot: snapshot, savedGame: saved, context: context, speed: speed)
    }

    // MARK: TableDriver

    var view: PlayerView { session.state.view(for: Self.humanSeat) }
    var playerNames: [String] { session.names }
    var canStartNextRound: Bool { true }
    var statusMessage: String? { nil }

    func perform(_ action: Action) {
        session.submit(action)
    }

    func leave() {
        session.stop()
        persist()
    }

    // MARK: Speichern & Statistik

    private func persist() {
        let state = session.state
        let snapshot = SoloSnapshot(state: state, names: session.names, botLevel: botLevel, rng: session.rngState)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }

        let saved: SavedGame
        if let savedGame {
            saved = savedGame
        } else {
            saved = SavedGame(kind: .solo, title: "", payload: data)
            context.insert(saved)
            savedGame = saved
        }
        saved.payload = data
        saved.updatedAt = .now
        saved.title = String(localized: "Solo · \(state.playerCount) Personen · \(botLevel.label)")

        if state.phase == .gameOver, !saved.isFinished {
            saved.isFinished = true
            recordResult(state)
        }
        try? context.save()
    }

    private func recordResult(_ state: GameState) {
        let earlier = (try? context.fetch(FetchDescriptor<GameRecord>())) ?? []
        let record = GameRecord(
            mode: .solo, botLevel: botLevel, playerNames: session.names, totals: state.totals,
            placement: state.placements[Self.humanSeat], points: state.totals[Self.humanSeat],
            rounds: RoundStat.from(results: state.results, seat: Self.humanSeat, schedule: state.schedule)
        )
        context.insert(record)
        newAchievements = Achievement.newlyEarned(before: earlier, after: earlier + [record])
    }
}
