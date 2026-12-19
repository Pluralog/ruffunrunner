import Foundation
import RuffEngine
import SwiftData

// Alle Attribute haben Standardwerte und es gibt keine Unique-Constraints,
// damit die Modelle mit iCloud-Sync (CloudKit) kompatibel sind.

/// Laufende oder unterbrochene Partie (Solo oder Block-Modus).
@Model
final class SavedGame {
    enum Kind: String, Codable {
        case solo, block
    }

    var kindRaw: String = Kind.solo.rawValue
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    var isFinished: Bool = false
    var title: String = ""
    @Attribute(.externalStorage) var payload: Data = Data()

    init(kind: Kind, title: String, payload: Data) {
        self.kindRaw = kind.rawValue
        self.title = title
        self.payload = payload
    }

    var kind: Kind { Kind(rawValue: kindRaw) ?? .solo }
}

/// Gespeicherte Hausregeln, z. B. „Omas Regeln“.
@Model
final class RulePreset {
    var name: String = ""
    var createdAt: Date = Date.now
    var rulesData: Data = Data()

    init(name: String, rules: RuleSet) {
        self.name = name
        self.rulesData = (try? JSONEncoder().encode(rules)) ?? Data()
    }

    var rules: RuleSet {
        get { (try? JSONDecoder().decode(RuleSet.self, from: rulesData)) ?? .standard }
        set { rulesData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }
}

/// Abgeschlossene Partie aus Sicht der eigenen Person – Grundlage für Statistik und Erfolge.
@Model
final class GameRecord {
    var date: Date = Date.now
    var modeRaw: String = GameMode.solo.rawValue
    var botLevelRaw: String?
    var playerCount: Int = 4
    var placement: Int = 1
    var points: Int = 0
    var playerNames: [String] = []
    var totals: [Int] = []
    var roundsData: Data = Data()

    init(
        mode: GameMode, botLevel: BotLevel?, playerNames: [String], totals: [Int],
        placement: Int, points: Int, rounds: [RoundStat]
    ) {
        self.modeRaw = mode.rawValue
        self.botLevelRaw = botLevel?.rawValue
        self.playerCount = playerNames.count
        self.playerNames = playerNames
        self.totals = totals
        self.placement = placement
        self.points = points
        self.roundsData = (try? JSONEncoder().encode(rounds)) ?? Data()
    }

    var mode: GameMode { GameMode(rawValue: modeRaw) ?? .solo }
    var botLevel: BotLevel? { botLevelRaw.flatMap(BotLevel.init(rawValue:)) }
    var won: Bool { placement == 1 }
    var rounds: [RoundStat] { (try? JSONDecoder().decode([RoundStat].self, from: roundsData)) ?? [] }
}

/// Eine Runde aus Sicht der eigenen Person.
struct RoundStat: Codable, Hashable, Sendable {
    var cards: Int
    var maxCards: Int
    var bid: Int
    var tricks: Int
    var isBlind: Bool
    var hit: Bool { bid == tricks }
}

enum GameMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case solo, online, block
    var id: Self { self }
}

extension RoundStat {
    static func from(results: [RoundResult], seat: Int, schedule: [Int]) -> [RoundStat] {
        let maxCards = schedule.max() ?? 1
        return results.map {
            RoundStat(cards: $0.cards, maxCards: maxCards, bid: $0.bids[seat], tricks: $0.tricks[seat], isBlind: $0.isBlind)
        }
    }
}
