import Foundation
import Observation
import RuffEngine

/// Wer einen Platz am Tisch steuert.
enum SeatController: Codable, Hashable, Sendable {
    case local
    case bot(BotLevel)
    case remote
}

/// Hält den maßgeblichen Spielzustand und lässt Bots ziehen.
/// Wird vom Solo-Spiel und vom Online-Gastgeber verwendet.
@Observable
@MainActor
final class GameSession {
    private(set) var state: GameState
    let names: [String]
    private(set) var seats: [SeatController]
    var speed: BotSpeed
    private(set) var lastViolation: RuleViolation?

    @ObservationIgnored private var rng: SplitMix64
    @ObservationIgnored private var pumpTask: Task<Void, Never>?
    /// Wird nach jedem gültigen Zug aufgerufen (Speichern, Übertragen …).
    @ObservationIgnored var onChange: ((GameState, Action) -> Void)?

    init(state: GameState, names: [String], seats: [SeatController], rng: SplitMix64, speed: BotSpeed) {
        precondition(names.count == state.playerCount && seats.count == state.playerCount)
        self.state = state
        self.names = names
        self.seats = seats
        self.rng = rng
        self.speed = speed
    }

    var rngState: SplitMix64 { rng }

    /// Führt einen Zug aus. Gibt `false` zurück, wenn er gegen die Regeln verstößt.
    @discardableResult
    func submit(_ action: Action) -> Bool {
        do {
            try state.apply(action)
        } catch {
            lastViolation = error
            return false
        }
        lastViolation = nil
        onChange?(state, action)
        resume()
        return true
    }

    func replaceSeat(_ seat: Int, with controller: SeatController) {
        seats[seat] = controller
        resume()
    }

    /// Startet die Bot-Schleife, falls ein Bot dran ist.
    func resume() {
        guard pumpTask == nil else { return }
        pumpTask = Task { [weak self] in
            await self?.runBots()
            self?.pumpTask = nil
        }
    }

    func stop() {
        pumpTask?.cancel()
        pumpTask = nil
    }

    var isBotTurn: Bool {
        guard [.choosingTrump, .bidding, .playing].contains(state.phase) else { return false }
        if case .bot = seats[state.currentPlayer] { return true }
        return false
    }

    private func runBots() async {
        while !Task.isCancelled, isBotTurn, case let .bot(level) = seats[state.currentPlayer] {
            let seat = state.currentPlayer
            let trickJustEnded = state.phase == .playing && state.currentTrick.isEmpty && !state.completedTricks.isEmpty
            try? await Task.sleep(for: trickJustEnded ? speed.trickPause : speed.moveDelay)
            guard !Task.isCancelled else { return }

            let view = state.view(for: seat)
            let botRng = rng.split()
            // Profi-Bots rechnen Monte-Carlo – deshalb abseits des Main Actors.
            let action = await Task.detached(priority: .userInitiated) {
                var generator = botRng
                return Bot(level: level).decide(view, rng: &generator)
            }.value

            // Zustand hat sich zwischenzeitlich geändert (z. B. Partie verlassen)?
            guard !Task.isCancelled, state.view(for: seat) == view else { continue }
            submitFromBot(action)
        }
    }

    private func submitFromBot(_ action: Action) {
        do {
            try state.apply(action)
            onChange?(state, action)
        } catch {
            assertionFailure("Bot hat ungültigen Zug gemacht: \(error)")
            lastViolation = error
        }
    }
}

/// Gemeinsame Schnittstelle des Spieltischs für Solo- und Online-Partien.
@MainActor
protocol TableDriver: AnyObject, Observable {
    var view: PlayerView { get }
    var playerNames: [String] { get }
    /// Darf dieses Gerät die nächste Runde starten?
    var canStartNextRound: Bool { get }
    var statusMessage: String? { get }
    var newAchievements: [Achievement] { get }
    /// Einfache Avatare für Computergegner (SF Symbol), `nil` = Initiale.
    var avatarSymbols: [String?] { get }
    func perform(_ action: Action)
    func leave()
}

extension TableDriver {
    var avatarSymbols: [String?] { playerNames.map { _ in nil } }
}
