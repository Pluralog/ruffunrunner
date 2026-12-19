import Foundation
import Testing
@testable import RuffEngine

@Suite("Regeln")
struct RuleTests {
    @Test("Maximale Kartenzahl je Spielerzahl", arguments: [(3, 10), (4, 8), (5, 10), (6, 8)])
    func maxCards(players: Int, expected: Int) {
        #expect(RuleSet.maxCards(playerCount: players) == expected)
    }

    @Test("Standard: Maximum doppelt, gerade Rundenzahl", arguments: [(3, 20), (4, 16), (5, 20), (6, 16)])
    func scheduleStandard(players: Int, rounds: Int) {
        let schedule = RuleSet.standard.schedule(playerCount: players)
        #expect(schedule.count == rounds)
        #expect(schedule.count.isMultiple(of: 2))
        let max = RuleSet.maxCards(playerCount: players)
        #expect(schedule.filter { $0 == max }.count == 2)
    }

    @Test("Standard-Verlauf zu viert")
    func scheduleFour() {
        #expect(RuleSet.standard.schedule(playerCount: 4) == [1, 2, 3, 4, 5, 6, 7, 8, 8, 7, 6, 5, 4, 3, 2, 1])
    }

    @Test("Hausregeln für den Kartenverlauf")
    func scheduleVariants() {
        #expect(RuleSet(progression: .upOnly).schedule(playerCount: 4) == Array(1...8))
        #expect(RuleSet(progression: .downOnly).schedule(playerCount: 4) == Array((1...8).reversed()))
        #expect(RuleSet(progression: .upAndDown).schedule(playerCount: 4) == [1, 2, 3, 4, 5, 6, 7, 8, 7, 6, 5, 4, 3, 2, 1])
    }

    @Test("Blinde Runden")
    func blindRounds() {
        let schedule = RuleSet.standard.schedule(playerCount: 4)
        #expect(RuleSet.standard.isBlind(roundIndex: 0, schedule: schedule))
        #expect(RuleSet.standard.isBlind(roundIndex: 15, schedule: schedule))
        #expect(!RuleSet.standard.isBlind(roundIndex: 1, schedule: schedule))
        #expect(!RuleSet(blindRounds: .firstOnly).isBlind(roundIndex: 15, schedule: schedule))
        #expect(!RuleSet(blindRounds: .lastOnly).isBlind(roundIndex: 0, schedule: schedule))
        #expect(!RuleSet(blindRounds: .off).isBlind(roundIndex: 0, schedule: schedule))
    }

    @Test("Wertung aus dem Konzept-Beispiel", arguments: [(2, 2, 4), (0, 0, 2), (1, 2, 0), (1, 1, 3)])
    func scoring(bid: Int, tricks: Int, points: Int) {
        #expect(RuleSet.standard.score(bid: bid, tricks: tricks) == points)
    }

    @Test("Minuspunkte je Stich Abweichung")
    func scoringPenalty() {
        let rules = RuleSet(hitBase: 5, pointsPerTrick: 2, missScoring: .minusPerTrick)
        #expect(rules.score(bid: 1, tricks: 3) == -2)
        #expect(rules.score(bid: 2, tricks: 2) == 9)
    }

    @Test("Sticheregel")
    func forbiddenBid() {
        #expect(RuleSet.standard.forbiddenBid(cards: 5, sumOfOtherBids: 4) == 1)
        #expect(RuleSet.standard.forbiddenBid(cards: 5, sumOfOtherBids: 6) == nil)
        #expect(RuleSet(forbidMatchingSum: false).forbiddenBid(cards: 5, sumOfOtherBids: 4) == nil)
    }

    @Test("Stichgewinner: Trumpf, Farbe, Abwurf")
    func trickWinner() {
        let rules = RuleSet.standard
        let trick = [
            Play(seat: 0, card: Card(.king, of: .hearts)),
            Play(seat: 1, card: Card(.ace, of: .spades)),
            Play(seat: 2, card: Card(.ace, of: .hearts)),
        ]
        #expect(rules.winningPlay(of: trick, trump: nil)?.seat == 2)
        #expect(rules.winningPlay(of: trick, trump: .spades)?.seat == 1)
        #expect(rules.winningPlay(of: trick, trump: .clubs)?.seat == 2)
    }

    @Test("Skat-Reihenfolge und Ass tief")
    func rankOrders() {
        let ten = Card(.ten, of: .hearts)
        let king = Card(.king, of: .hearts)
        let ace = Card(.ace, of: .hearts)
        let seven = Card(.seven, of: .hearts)
        #expect(!RuleSet.standard.beats(ten, king, trump: nil))
        #expect(RuleSet(rankOrder: .skat).beats(ten, king, trump: nil))
        #expect(RuleSet(rankOrder: .skat).beats(ace, ten, trump: nil))
        #expect(RuleSet(rankOrder: .aceLow).beats(seven, ace, trump: nil))
    }

    @Test("Bedienen und Trumpfzwang")
    func followRules() {
        let hand = [Card(.seven, of: .clubs), Card(.ace, of: .diamonds), Card(.eight, of: .spades)]
        #expect(RuleSet.standard.legalCards(in: hand, leadSuit: .clubs, trump: .spades) == [Card(.seven, of: .clubs)])
        #expect(RuleSet.standard.legalCards(in: hand, leadSuit: .hearts, trump: .spades).count == 3)
        #expect(RuleSet(followRule: .mustTrump).legalCards(in: hand, leadSuit: .hearts, trump: .spades)
            == [Card(.eight, of: .spades)])
    }
}
