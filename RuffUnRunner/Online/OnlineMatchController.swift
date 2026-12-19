import Foundation
import GameKit
import Observation
import RuffEngine
import SwiftData

/// Nachrichten zwischen den Geräten. Der Gastgeber mischt und rechnet; jedes Gerät
/// bekommt nur seine eigene `PlayerView` – in der Blinden Runde also alle Karten außer der eigenen.
enum NetMessage: Codable, Sendable {
    case view(PlayerView)
    case intent(Action)
}

/// Echtzeit-Partie über Game Center (GKMatch).
@Observable
@MainActor
final class OnlineMatchController: TableDriver {
    private(set) var latestView: PlayerView?
    private(set) var playerNames: [String] = []
    private(set) var statusMessage: String?
    private(set) var newAchievements: [Achievement] = []
    private(set) var localSeat = 0
    private(set) var isHost = false

    @ObservationIgnored private let match: GKMatch
    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private let rules: RuleSet
    @ObservationIgnored private let speed: BotSpeed
    @ObservationIgnored private var proxy: MatchDelegateProxy?
    @ObservationIgnored private var playerIDs: [String] = []
    @ObservationIgnored private var session: GameSession?
    @ObservationIgnored private var recorded = false

    init(match: GKMatch, rules: RuleSet, context: ModelContext, speed: BotSpeed) {
        self.match = match
        self.rules = rules
        self.context = context
        self.speed = speed

        let proxy = MatchDelegateProxy(
            onData: { [weak self] data, playerID in self?.receive(data, from: playerID) },
            onStateChange: { [weak self] playerID, connected in self?.connectionChanged(playerID, connected: connected) }
        )
        self.proxy = proxy
        match.delegate = proxy
        statusMessage = String(localized: "Warte auf alle Mitspielenden …")
        startIfReady()
    }

    /// Plätze werden auf allen Geräten gleich vergeben: sortiert nach Game-Center-ID.
    /// Der erste Platz ist Gastgeber.
    private func startIfReady() {
        guard match.expectedPlayerCount == 0, session == nil, playerIDs.isEmpty else { return }
        let local = GKLocalPlayer.local
        let everyone = ([local] + match.players).sorted { $0.gamePlayerID < $1.gamePlayerID }
        playerIDs = everyone.map(\.gamePlayerID)
        playerNames = everyone.map(\.displayName)
        localSeat = playerIDs.firstIndex(of: local.gamePlayerID) ?? 0
        isHost = localSeat == 0
        statusMessage = nil

        guard isHost else {
            statusMessage = String(localized: "Gastgeber teilt aus …")
            return
        }
        var seats = Array(repeating: SeatController.remote, count: everyone.count)
        seats[localSeat] = .local
        var generator = SystemRandomNumberGenerator()
        let state = GameState(rules: rules, playerCount: everyone.count, seed: generator.next(),
                              firstDealer: Int.random(in: 0..<everyone.count))
        let session = GameSession(state: state, names: playerNames, seats: seats,
                                  rng: SplitMix64(seed: generator.next()), speed: speed)
        session.onChange = { [weak self] state, _ in self?.broadcast(state) }
        self.session = session
        broadcast(state)
    }

    // MARK: TableDriver

    var view: PlayerView {
        latestView ?? GameState(playerCount: 3, seed: 0).view(for: 0)
    }

    var canStartNextRound: Bool { isHost }

    func perform(_ action: Action) {
        if let session {
            session.submit(action)
        } else if let host = player(for: 0) {
            send(.intent(action), to: [host])
        }
    }

    func leave() {
        session?.stop()
        match.disconnect()
    }

    // MARK: Gastgeber

    private func broadcast(_ state: GameState) {
        latestView = state.view(for: localSeat)
        for (seat, id) in playerIDs.enumerated() where seat != localSeat {
            guard let player = match.players.first(where: { $0.gamePlayerID == id }) else { continue }
            send(.view(state.view(for: seat)), to: [player])
        }
        recordIfFinished()
    }

    private func receive(_ data: Data, from playerID: String) {
        guard let message = try? JSONDecoder().decode(NetMessage.self, from: data) else { return }
        switch message {
        case let .view(view):
            // Gast: Sicht vom Gastgeber übernehmen, aber selbst prüfen, dass sie zu uns gehört.
            guard !isHost, view.seat == localSeat, playerID == playerIDs.first else { return }
            statusMessage = nil
            latestView = view
            recordIfFinished()
        case let .intent(action):
            // Gastgeber: Zug mit derselben Engine prüfen; Gäste dürfen nur für ihren Platz ziehen.
            guard isHost, let session, let seat = playerIDs.firstIndex(of: playerID),
                  action.seat == seat, session.seats[seat] == .remote else { return }
            if !session.submit(action), let player = player(for: seat) {
                send(.view(session.state.view(for: seat)), to: [player])
            }
        }
    }

    private func connectionChanged(_ playerID: String, connected: Bool) {
        if connected {
            startIfReady()
            return
        }
        guard let seat = playerIDs.firstIndex(of: playerID) else { return }
        let name = playerNames[seat]
        if isHost, let session {
            session.replaceSeat(seat, with: .bot(.normal))
            statusMessage = String(localized: "\(name) ist raus und wird vom Bot vertreten.")
        } else if seat == 0 {
            statusMessage = String(localized: "Der Gastgeber hat die Partie verlassen.")
        }
    }

    // MARK: Hilfen

    private func player(for seat: Int) -> GKPlayer? {
        guard playerIDs.indices.contains(seat) else { return nil }
        return match.players.first { $0.gamePlayerID == playerIDs[seat] }
    }

    private func send(_ message: NetMessage, to players: [GKPlayer]) {
        guard let data = try? JSONEncoder().encode(message) else { return }
        try? match.send(data, to: players, dataMode: .reliable)
    }

    private func recordIfFinished() {
        guard !recorded, let view = latestView, view.phase == .gameOver else { return }
        recorded = true
        let earlier = (try? context.fetch(FetchDescriptor<GameRecord>())) ?? []
        let record = GameRecord(
            mode: .online, botLevel: nil, playerNames: playerNames, totals: view.totals,
            placement: view.placements[localSeat], points: view.totals[localSeat],
            rounds: RoundStat.from(results: view.results, seat: localSeat, schedule: view.schedule)
        )
        context.insert(record)
        try? context.save()
        newAchievements = Achievement.newlyEarned(before: earlier, after: earlier + [record])
    }
}

/// Übersetzt GKMatchDelegate-Callbacks in Main-Actor-Aufrufe mit Sendable-Werten.
private final class MatchDelegateProxy: NSObject, GKMatchDelegate {
    let onData: @MainActor (Data, String) -> Void
    let onStateChange: @MainActor (String, Bool) -> Void

    init(onData: @escaping @MainActor (Data, String) -> Void,
         onStateChange: @escaping @MainActor (String, Bool) -> Void) {
        self.onData = onData
        self.onStateChange = onStateChange
    }

    func match(_ match: GKMatch, didReceive data: Data, fromRemotePlayer player: GKPlayer) {
        let id = player.gamePlayerID
        Task { @MainActor [onData] in onData(data, id) }
    }

    func match(_ match: GKMatch, player: GKPlayer, didChange state: GKPlayerConnectionState) {
        let id = player.gamePlayerID
        let connected = state == .connected
        Task { @MainActor [onStateChange] in onStateChange(id, connected) }
    }
}
