import Foundation
import Observation
import RuffEngine
import SwiftData

struct BlockSnapshot: Codable, Sendable {
    var names: [String]
    var sheet: ScoreSheet
}

/// Block-Modus: echte Karten am Tisch, ein iPhone schreibt mit.
@Observable
@MainActor
final class BlockGameModel {
    let names: [String]
    var sheet: ScoreSheet { didSet { persist() } }

    @ObservationIgnored private let context: ModelContext
    @ObservationIgnored private var savedGame: SavedGame?

    init(snapshot: BlockSnapshot, savedGame: SavedGame?, context: ModelContext) {
        self.names = snapshot.names
        self.sheet = snapshot.sheet
        self.context = context
        self.savedGame = savedGame
        if savedGame == nil { persist() }
    }

    static func newGame(names: [String], rules: RuleSet, firstDealer: Int, context: ModelContext) -> BlockGameModel {
        let sheet = ScoreSheet(rules: rules, playerCount: names.count, firstDealer: firstDealer)
        return BlockGameModel(snapshot: BlockSnapshot(names: names, sheet: sheet), savedGame: nil, context: context)
    }

    static func resume(_ saved: SavedGame, context: ModelContext) -> BlockGameModel? {
        guard let snapshot = try? JSONDecoder().decode(BlockSnapshot.self, from: saved.payload) else { return nil }
        return BlockGameModel(snapshot: snapshot, savedGame: saved, context: context)
    }

    func commitRound() -> ScoreSheet.EntryError? {
        do {
            try sheet.commitRound()
            return nil
        } catch {
            return error
        }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(BlockSnapshot(names: names, sheet: sheet)) else { return }
        let saved: SavedGame
        if let savedGame {
            saved = savedGame
        } else {
            saved = SavedGame(kind: .block, title: "", payload: data)
            context.insert(saved)
            savedGame = saved
        }
        saved.payload = data
        saved.updatedAt = .now
        saved.title = String(localized: "Block · \(names.joined(separator: ", "))")
        saved.isFinished = sheet.isFinished
        try? context.save()
    }
}
