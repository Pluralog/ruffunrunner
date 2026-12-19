import Foundation
import Testing
@testable import RuffEngine

@Suite("Spielablauf")
struct GameStateTests {
    @Test("Geben: richtige Kartenzahl, Trumpf aufgedeckt")
    func dealing() {
        let state = GameState(playerCount: 4, seed: 1)
        #expect(state.hands.allSatisfy { $0.count == 1 })
        #expect(state.trumpCard != nil)
        #expect(state.phase == .bidding)
        #expect(state.currentPlayer == 1)
        #expect(state.isBlindRound)
    }

    @Test("4 Personen, 8 Karten: keine Karte übrig, Trumpf wird ausgelost")
    func noTrumpInMaxRoundForFour() throws {
        var state = GameState(playerCount: 4, seed: 7)
        let bots = Array(repeating: Bot(level: .normal), count: 4)
        var rng = SplitMix64(seed: 1)
        while state.cardsThisRound < 8 {
            try play(&state, bots: bots, rng: &rng, untilPhase: .roundOver)
            try state.apply(.startNextRound)
        }
        #expect(state.trump != nil)
        #expect(state.trumpCard == nil)
        #expect(state.isTrumpDrawn)
    }

    @Test("Sticheregel wird für den Geber durchgesetzt")
    func dealerCannotMatchSum() throws {
        var state = GameState(playerCount: 3, seed: 3)
        try state.apply(.bid(seat: 1, value: 0))
        try state.apply(.bid(seat: 2, value: 0))
        #expect(state.view(for: 0).myForbiddenBid == 1)
        #expect(throws: RuleViolation.forbiddenBid(1)) {
            try state.apply(.bid(seat: 0, value: 1))
        }
        try state.apply(.bid(seat: 0, value: 0))
        #expect(state.phase == .playing)
    }

    @Test("Nicht dran / falsche Phase")
    func turnOrder() {
        var state = GameState(playerCount: 3, seed: 3)
        #expect(throws: RuleViolation.notYourTurn) { try state.apply(.bid(seat: 0, value: 0)) }
        #expect(throws: RuleViolation.wrongPhase) { try state.apply(.startNextRound) }
    }

    @Test("Blinde Runde: eigene Karte verborgen, fremde sichtbar")
    func blindView() {
        let state = GameState(playerCount: 4, seed: 9)
        let view = state.view(for: 2)
        #expect(view.hand.isEmpty)
        #expect(view.visibleHands.count == 3)
        #expect(view.visibleHands[2] == nil)
        #expect(view.unseenCards.count == 32 - 3 - 1)
    }

    @Test("Normale Runde: nur eigene Hand sichtbar")
    func normalView() throws {
        var state = GameState(playerCount: 4, seed: 9)
        var rng = SplitMix64(seed: 2)
        try play(&state, bots: Array(repeating: Bot(level: .easy), count: 4), rng: &rng, untilPhase: .roundOver)
        try state.apply(.startNextRound)
        let view = state.view(for: 0)
        #expect(view.hand.count == 2)
        #expect(view.visibleHands.isEmpty)
        #expect(view.dealer == 1)
    }

    @Test("Deterministisch bei gleichem Seed")
    func determinism() {
        #expect(GameState(playerCount: 5, seed: 42) == GameState(playerCount: 5, seed: 42))
        #expect(GameState(playerCount: 5, seed: 42).hands != GameState(playerCount: 5, seed: 43).hands)
    }

    @Test("Komplette Partie mit Bots", arguments: [3, 4, 5, 6], BotLevel.allCases)
    func fullGame(players: Int, level: BotLevel) throws {
        var state = GameState(playerCount: players, seed: UInt64(players * 100))
        var rng = SplitMix64(seed: 5)
        let bots = Array(repeating: Bot(level: level), count: players)
        while state.phase != .gameOver {
            try play(&state, bots: bots, rng: &rng, untilPhase: .roundOver)
            if state.phase == .roundOver { try state.apply(.startNextRound) }
        }
        #expect(state.results.count == state.schedule.count)
        for result in state.results {
            #expect(result.tricks.reduce(0, +) == result.cards)
            #expect(result.bids.reduce(0, +) != result.cards, "Sticheregel verletzt")
        }
        #expect(state.totals.reduce(0, +) == state.results.flatMap(\.points).reduce(0, +))
    }

    @Test("Hausregeln: Geber wählt Trumpf, Trumpfzwang, Minuspunkte")
    func houseRules() throws {
        let rules = RuleSet(
            progression: .maxTwice, rankOrder: .skat, trumpMode: .dealerChooses,
            followRule: .mustTrump, forbidMatchingSum: false, blindRounds: .off,
            hitBase: 10, pointsPerTrick: 3, missScoring: .minusPerTrick
        )
        var state = GameState(rules: rules, playerCount: 3, seed: 11)
        #expect(state.phase == .choosingTrump)
        var rng = SplitMix64(seed: 5)
        let bots = Array(repeating: Bot(level: .normal), count: 3)
        while state.phase != .gameOver {
            try play(&state, bots: bots, rng: &rng, untilPhase: .roundOver)
            if state.phase == .roundOver { try state.apply(.startNextRound) }
        }
        #expect(state.results.count == 20)
    }

    @Test("Codable-Rundreise")
    func codable() throws {
        let state = GameState(playerCount: 6, seed: 99)
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(GameState.self, from: data) == state)
        let view = state.view(for: 3)
        #expect(try JSONDecoder().decode(PlayerView.self, from: JSONEncoder().encode(view)) == view)
    }

    @Test("Profi schlägt Locker im Schnitt")
    func proBeatsEasy() throws {
        var proTotal = 0
        var easyTotal = 0
        for seed in 0..<4 {
            var state = GameState(playerCount: 4, seed: UInt64(seed))
            var rng = SplitMix64(seed: UInt64(seed))
            let bots = [Bot(level: .pro), Bot(level: .easy), Bot(level: .pro), Bot(level: .easy)]
            while state.phase != .gameOver {
                try play(&state, bots: bots, rng: &rng, untilPhase: .roundOver)
                if state.phase == .roundOver { try state.apply(.startNextRound) }
            }
            proTotal += state.totals[0] + state.totals[2]
            easyTotal += state.totals[1] + state.totals[3]
        }
        #expect(proTotal > easyTotal)
    }

    // MARK: Helfer

    private func play(_ state: inout GameState, bots: [Bot], rng: inout SplitMix64, untilPhase: Phase) throws {
        while [.choosingTrump, .bidding, .playing].contains(state.phase) {
            let seat = state.currentPlayer
            let action = bots[seat].decide(state.view(for: seat), rng: &rng)
            try state.apply(action)
        }
    }
}

@Suite("Spielblock")
struct ScoreSheetTests {
    @Test("Runde eintragen und werten")
    func commitRound() throws {
        var sheet = ScoreSheet(playerCount: 4)
        #expect(sheet.biddingOrder == [1, 2, 3, 0])
        sheet.bids = [nil, 0, 1, 0]
        #expect(sheet.forbiddenBidForDealer == 0)
        sheet.bids[0] = 0
        sheet.tricks = [1, 0, 0, 0]
        #expect(sheet.validate() == .forbiddenBid(seat: 0, value: 0))
        sheet.bids[0] = 1
        let result = try sheet.commitRound()
        #expect(result.points == [3, 2, 0, 2])
        #expect(sheet.dealer == 1)
        #expect(sheet.cardsThisRound == 2)
    }

    @Test("Stichsumme muss stimmen")
    func trickSum() {
        var sheet = ScoreSheet(playerCount: 3)
        sheet.bids = [1, 1, 1]
        sheet.tricks = [1, 1, 0]
        #expect(sheet.validate() == .trickSumMismatch(expected: 1, actual: 2))
    }
}
