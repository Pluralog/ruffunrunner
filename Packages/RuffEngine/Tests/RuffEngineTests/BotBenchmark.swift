import Foundation
import Testing
@testable import RuffEngine

/// Stärkevergleich der Stufen. Nur bei Bedarf:
/// `RUFF_BENCH=1 swift test -c release --filter BotBenchmark`
@Suite("Bot-Benchmark", .enabled(if: ProcessInfo.processInfo.environment["RUFF_BENCH"] != nil))
struct BotBenchmark {
    static let pairings: [(BotLevel, BotLevel, Int)] = [3, 4, 5, 6].flatMap { players in
        [(BotLevel.pro, BotLevel.normal, players), (.normal, .easy, players)]
    }

    @Test("Stufe gegen Stufe", arguments: pairings.indices)
    func compare(index: Int) throws {
        let (strong, weak, players) = Self.pairings[index]
        let games = Int(ProcessInfo.processInfo.environment["RUFF_GAMES"] ?? "") ?? 12
        var strongPoints = 0.0, weakPoints = 0.0, strongWins = 0.0
        var hits = [BotLevel: Int](), bids = [BotLevel: Int]()
        for seed in 0..<games {
            // Plätze abwechselnd, Startplatz rotiert, damit kein Sitzvorteil entsteht.
            let bots = (0..<players).map { Bot(level: ($0 + seed) % 2 == 0 ? strong : weak) }
            var state = GameState(playerCount: players, seed: UInt64(5000 + seed))
            var rng = SplitMix64(seed: UInt64(seed))
            while state.phase != .gameOver {
                if state.phase == .roundOver { try state.apply(.startNextRound); continue }
                let seat = state.currentPlayer
                try state.apply(bots[seat].decide(state.view(for: seat), rng: &rng))
            }
            for result in state.results {
                for seat in 0..<players {
                    let level = bots[seat].level
                    bids[level, default: 0] += 1
                    if result.bids[seat] == result.tricks[seat] { hits[level, default: 0] += 1 }
                }
            }
            func average(_ level: BotLevel) -> Double {
                let seats = (0..<players).filter { bots[$0].level == level }
                return Double(seats.map { state.totals[$0] }.reduce(0, +)) / Double(seats.count)
            }
            strongPoints += average(strong)
            weakPoints += average(weak)
            let best = state.totals.max()!
            let winners = (0..<players).filter { state.totals[$0] == best }
            strongWins += Double(winners.filter { bots[$0].level == strong }.count) / Double(winners.count)
        }
        func rate(_ level: BotLevel) -> Int { 100 * hits[level, default: 0] / max(bids[level, default: 0], 1) }
        print("VS \(players) Personen: \(strong) Ø \(strongPoints / Double(games)) (\(rate(strong)) % Treffer), \(weak) Ø \(weakPoints / Double(games)) (\(rate(weak)) % Treffer), \(strong) gewinnt \(strongWins)/\(games)")
    }
}

@Suite("Bot-Bedenkzeit", .serialized, .enabled(if: ProcessInfo.processInfo.environment["RUFF_BENCH"] != nil))
struct BotTiming {
    @Test("Längste Entscheidung", arguments: [BotLevel.normal, .pro], [3, 6])
    func slowestDecision(level: BotLevel, players: Int) throws {
        let clock = ContinuousClock()
        var slowest = Duration.zero
        var total = Duration.zero
        var decisions = 0
        var state = GameState(playerCount: players, seed: 77)
        var rng = SplitMix64(seed: 1)
        while state.phase != .gameOver {
            if state.phase == .roundOver { try state.apply(.startNextRound); continue }
            let view = state.view(for: state.currentPlayer)
            let start = clock.now
            let action = Bot(level: level).decide(view, rng: &rng)
            let elapsed = clock.now - start
            slowest = max(slowest, elapsed); total += elapsed; decisions += 1
            try state.apply(action)
        }
        print("TIME \(level) \(players) Personen: längste \(slowest), Schnitt \(total / decisions)")
    }
}
