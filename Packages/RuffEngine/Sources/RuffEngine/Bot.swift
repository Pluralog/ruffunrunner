import Foundation

public enum BotLevel: String, Codable, CaseIterable, Hashable, Sendable, Identifiable {
    /// Faustregeln: Ansage nach Kartenstärke und Trumpfanzahl, zielgerichtetes Spiel.
    case easy
    /// Monte-Carlo-Simulation über mögliche Verteilungen der unbekannten Karten.
    case normal
    /// Wie Normal, aber mit mehr Rechenzeit, liest die Ansagen der anderen
    /// und spielt auch gegen fremde Ansagen.
    case pro

    public var id: Self { self }
}

/// Computergegner. Sieht ausschließlich die `PlayerView` – also nie fremde Karten.
public struct Bot: Sendable {
    public let level: BotLevel

    public init(level: BotLevel) {
        self.level = level
    }

    private var profile: MonteCarlo.Profile? {
        switch level {
        case .easy: nil
        case .normal: .classic
        case .pro: .pro
        }
    }

    public func decide(_ view: PlayerView, rng: inout SplitMix64) -> Action {
        switch view.phase {
        case .choosingTrump:
            let suit = level == .pro
                ? MonteCarlo.bestTrump(view, profile: .pro, rng: &rng)
                : Heuristics.preferredTrump(view, rng: &rng)
            return .chooseTrump(seat: view.seat, suit: suit)
        case .bidding:
            return .bid(seat: view.seat, value: bid(view, rng: &rng))
        case .playing:
            if view.isBlindRound { return .playHidden(seat: view.seat) }
            return .play(seat: view.seat, card: card(view, rng: &rng))
        case .roundOver, .gameOver:
            return .startNextRound
        }
    }

    func bid(_ view: PlayerView, rng: inout SplitMix64) -> Int {
        if view.isBlindRound {
            return Heuristics.nearestLegal(Heuristics.blindWinProbability(view) >= 0.5 ? 1 : 0, in: view)
        }
        guard let profile else { return Heuristics.normalBid(view) }
        return MonteCarlo.bestBid(view, profile: profile, rng: &rng)
    }

    func card(_ view: PlayerView, rng: inout SplitMix64) -> Card {
        let legal = view.legalCards
        if legal.count == 1 { return legal[0] }
        guard let profile else { return Heuristics.normalCard(view) }
        return MonteCarlo.bestCard(view, profile: profile, rng: &rng)
    }
}

// MARK: - Heuristiken (Stufe Locker, Grundlage der Simulationen)

enum Heuristics {
    static func power(_ card: Card, _ view: some TableSnapshot) -> Int {
        view.rules.rankValue(card.rank) + (card.suit == view.trump ? 100 : 0)
    }

    static func nearestLegal(_ wanted: Int, in view: PlayerView) -> Int {
        let legal = view.myLegalBids
        let clamped = min(max(wanted, 0), view.cardsThisRound)
        return legal.min { abs($0 - clamped) < abs($1 - clamped) } ?? clamped
    }

    static func normalBid(_ view: PlayerView) -> Int {
        let estimate = estimatedTricks(view)
        let legal = view.myLegalBids
        // Bei Gleichstand eher vorsichtig (tiefer) ansagen.
        return legal.min { abs(Double($0) - estimate) < abs(Double($1) - estimate) } ?? 0
    }

    /// Erwartete Stiche aus Kartenstärke, Trumpfanzahl und unbekannten höheren Karten.
    static func estimatedTricks(_ view: PlayerView) -> Double {
        estimatedTricks(hand: view.hand, unseen: view.unseenCards, trump: view.trump, rules: view.rules,
                        playerCount: view.playerCount, cards: view.cardsThisRound, deckKind: view.deckKind)
    }

    /// Dieselbe Schätzung für eine beliebige Hand – damit kann der Profi auch
    /// nachrechnen, welche Hände zur Ansage einer anderen Person passen.
    static func estimatedTricks(
        hand: [Card], unseen: [Card], trump: Suit?, rules: RuleSet,
        playerCount: Int, cards: Int, deckKind: DeckKind
    ) -> Double {
        let otherCount = playerCount - 1
        let dealtToOthers = Double(cards * otherCount)
        let dealtFraction = min(1, dealtToOthers / Double(max(unseen.count, 1)))
        let suitSize = Double(deckKind.ranks.count)

        var total = 0.0
        for card in hand {
            let higher = unseen.filter {
                $0.suit == card.suit && rules.rankValue($0.rank) > rules.rankValue(card.rank)
            }.count
            let expectedHigher = Double(higher) * dealtFraction
            var probability = pow(0.42, expectedHigher)

            if let trump, card.suit != trump {
                // Risiko, abgestochen zu werden: steigt mit eigener Farblänge und Rundengröße.
                let ownLength = Double(hand.filter { $0.suit == card.suit }.count)
                let ruffRisk = min(0.85, (ownLength / suitSize) * Double(otherCount) * 0.35
                    + Double(cards) * 0.025)
                probability *= 1 - ruffRisk
            } else if card.suit == trump, cards > 2 {
                // Kleine Trümpfe stechen oft, wenn andere Farben ausgehen.
                probability = max(probability, 0.3)
            }
            total += probability
        }
        return total
    }

    /// Blinde Runde: Wahrscheinlichkeit, dass die eigene (unbekannte) Karte den Stich gewinnt.
    static func blindWinProbability(_ view: PlayerView) -> Double {
        let pool = view.unseenCards
        guard !pool.isEmpty else { return 0 }
        var wins = 0
        for candidate in pool {
            let plays = (0..<view.playerCount).map { offset -> Play in
                let seat = view.seat(after: view.firstSeat, by: offset)
                let card = seat == view.seat ? candidate : (view.visibleHands[seat]?.first ?? candidate)
                return Play(seat: seat, card: card)
            }
            if view.rules.winningPlay(of: plays, trump: view.trump)?.seat == view.seat {
                wins += 1
            }
        }
        return Double(wins) / Double(pool.count)
    }

    static func preferredTrump(_ view: PlayerView, rng: inout SplitMix64) -> Suit? {
        guard !view.hand.isEmpty else { return Suit.allCases.randomElement(using: &rng) }
        return Suit.allCases.max { lhs, rhs in
            strength(of: lhs, in: view) < strength(of: rhs, in: view)
        }
    }

    private static func strength(of suit: Suit, in view: PlayerView) -> Int {
        view.hand.filter { $0.suit == suit }.reduce(0) { $0 + 10 + view.rules.rankValue($1.rank) }
    }

    /// Spielt auf die eigene Ansage hin: fehlen Stiche → gewinnen, sonst → drunterbleiben.
    static func normalCard(_ view: PlayerView) -> Card {
        let legal = view.legalCards
        precondition(!legal.isEmpty, "normalCard ohne spielbare Karte")
        if legal.count == 1 { return legal[0] }

        let rules = view.rules
        let trump = view.trump
        let need = (view.myBid ?? 0) - view.tricksWon[view.seat]
        let byPower: (Card, Card) -> Bool = { power($0, view) < power($1, view) }

        guard let best = rules.winningPlay(of: view.currentTrick, trump: trump) else {
            // Ausspielen
            if need > 0 {
                let unseen = view.unseenCards
                let sureWinners = legal.filter { card in
                    !unseen.contains { $0.suit == card.suit && rules.rankValue($0.rank) > rules.rankValue(card.rank) }
                }
                let nonTrumpWinner = sureWinners.filter { $0.suit != trump }.max(by: byPower)
                return nonTrumpWinner ?? sureWinners.max(by: byPower) ?? legal.max(by: byPower)!
            }
            return legal.filter { $0.suit != trump }.min(by: byPower) ?? legal.min(by: byPower)!
        }

        let winners = legal.filter { rules.beats($0, best.card, trump: trump) }
        let losers = legal.filter { !winners.contains($0) }
        let isLast = view.currentTrick.count == view.playerCount - 1

        if need > 0 {
            if !winners.isEmpty {
                return isLast ? winners.min(by: byPower)! : winners.max(by: byPower)!
            }
            return legal.min(by: byPower)!
        }
        if !losers.isEmpty {
            return losers.max(by: byPower)!
        }
        return isLast ? winners.max(by: byPower)! : winners.min(by: byPower)!
    }
}
