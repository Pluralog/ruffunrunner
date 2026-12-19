import Foundation
import Observation
import RuffEngine

/// App-weite Einstellungen, in UserDefaults gespeichert.
@Observable
@MainActor
final class AppSettings {
    @ObservationIgnored private let defaults: UserDefaults

    var playerName: String { didSet { defaults.set(playerName, forKey: Keys.playerName) } }
    var cardSet: CardSetID { didSet { defaults.set(cardSet.rawValue, forKey: Keys.cardSet) } }
    var cardBack: CardBackStyle { didSet { defaults.set(cardBack.rawValue, forKey: Keys.cardBack) } }
    var table: TableStyle { didSet { defaults.set(table.rawValue, forKey: Keys.table) } }
    var hapticsEnabled: Bool { didSet { defaults.set(hapticsEnabled, forKey: Keys.haptics) } }
    var playerCount: Int { didSet { defaults.set(playerCount, forKey: Keys.playerCount) } }
    var botSpeed: BotSpeed { didSet { defaults.set(botSpeed.rawValue, forKey: Keys.botSpeed) } }
    var lastRules: RuleSet {
        didSet { defaults.set(try? JSONEncoder().encode(lastRules), forKey: Keys.lastRules) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        playerName = defaults.string(forKey: Keys.playerName) ?? String(localized: "Du")
        cardSet = defaults.string(forKey: Keys.cardSet).flatMap(CardSetID.init(rawValue:)) ?? .classic
        cardBack = defaults.string(forKey: Keys.cardBack).flatMap(CardBackStyle.init(rawValue:)) ?? .blue
        table = defaults.string(forKey: Keys.table).flatMap(TableStyle.init(rawValue:)) ?? .slate
        hapticsEnabled = defaults.object(forKey: Keys.haptics) as? Bool ?? true
        playerCount = (defaults.object(forKey: Keys.playerCount) as? Int).flatMap { RuleSet.playerRange.contains($0) ? $0 : nil } ?? 4
        botSpeed = defaults.string(forKey: Keys.botSpeed).flatMap(BotSpeed.init(rawValue:)) ?? .normal
        lastRules = defaults.data(forKey: Keys.lastRules)
            .flatMap { try? JSONDecoder().decode(RuleSet.self, from: $0) } ?? .standard

        // Version 2: Standard ist jetzt „Maximum doppelt“ (gerade Rundenzahl).
        if defaults.integer(forKey: Keys.rulesVersion) < 2 {
            var migrated = lastRules
            if migrated.progression == .upAndDown { migrated.progression = .maxTwice }
            lastRules = migrated
            defaults.set(2, forKey: Keys.rulesVersion)
        }
    }

    private enum Keys {
        static let playerName = "playerName"
        static let cardSet = "cardSet"
        static let cardBack = "cardBack"
        static let table = "table"
        static let haptics = "haptics"
        static let botSpeed = "botSpeed"
        static let playerCount = "playerCount"
        static let lastRules = "lastRules"
        static let rulesVersion = "rulesVersion"
    }
}

enum BotSpeed: String, CaseIterable, Identifiable, Sendable {
    case slow, normal, fast
    var id: Self { self }

    var moveDelay: Duration {
        switch self {
        case .slow: .milliseconds(1100)
        case .normal: .milliseconds(650)
        case .fast: .milliseconds(250)
        }
    }

    var trickPause: Duration {
        switch self {
        case .slow: .milliseconds(1800)
        case .normal: .milliseconds(1300)
        case .fast: .milliseconds(800)
        }
    }

    var label: String {
        switch self {
        case .slow: String(localized: "Gemütlich")
        case .normal: String(localized: "Normal")
        case .fast: String(localized: "Schnell")
        }
    }
}
