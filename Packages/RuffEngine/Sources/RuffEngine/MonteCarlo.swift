import Foundation

/// Normal und Profi: Verteilt die unbekannten Karten zufällig (unter Beachtung bekannter
/// Fehlfarben), spielt die Runde mit Normal-Heuristik zu Ende und wählt den Zug
/// mit dem besten erwarteten Ergebnis.
///
/// Normal nutzt die reine Simulation (Profil `classic`). Was den Profi stärker macht:
/// - **Ansagen lesen:** Verteilungen, die nicht zu den Ansagen der anderen passen,
///   zählen weniger. Wer 3 ansagt, hat wahrscheinlich hohe Karten oder Trümpfe.
/// - **Gegen fremde Ansagen spielen:** Neben den eigenen Punkten zählt etwas mit,
///   wie viele Punkte die anderen holen. Ist das eigene Ziel sicher, wird gestört.
/// - **Alle sinnvollen Ansagen prüfen** statt nur die Nachbarn der Faustregel.
/// - **Rechenbudget nach Lage:** Mit wenig Karten bleiben mehr Durchläufe übrig.
enum MonteCarlo {
    struct Profile: Sendable {
        /// Wie stark die Punkte der anderen gegen die eigenen gerechnet werden.
        var spite: Double
        /// Verteilungen nach den Ansagen der anderen gewichten?
        var readsBids: Bool
        /// Wie weit um die Faustregel herum Ansagen geprüft werden.
        var bidSpread: Int
        /// Rechenbudget pro Entscheidung, gemessen in simulierten Kartenzügen.
        var playBudget: Int
        var minWorlds: Int
        var maxWorlds: Int

        /// Reine Simulation mit fester Anzahl Verteilungen (Stufe Normal).
        static let classic = Profile(spite: 0, readsBids: false, bidSpread: 1, playBudget: 0, minWorlds: 40, maxWorlds: 40)
        static let pro = Profile(spite: 0.3, readsBids: true, bidSpread: 2, playBudget: 150_000, minWorlds: 40, maxWorlds: 400)
    }

    /// Toleranz beim Ansagen-Lesen (in Stichen).
    static let bidTolerance = 1.1

    struct World {
        var state: GameState
        var weight: Double
    }

    // MARK: Karte spielen

    static func bestCard(_ view: PlayerView, profile: Profile, rng: inout SplitMix64) -> Card {
        let legal = view.legalCards
        guard legal.count > 1 else { return legal[0] }

        let remainingPlays = view.handCounts.reduce(0, +)
        let count = worldCount(profile, branches: legal.count, playsPerBranch: remainingPlays)
        var scores = Array(repeating: 0.0, count: legal.count)
        for world in worlds(view, profile: profile, count: count, rng: &rng) {
            for (index, card) in legal.enumerated() {
                guard var state = try? world.state.applying(.play(seat: view.seat, card: card)) else { continue }
                playout(&state)
                scores[index] += world.weight * utility(state, for: view.seat, spite: profile.spite)
            }
        }
        let best = scores.max()!
        // Fast gleich gut: lieber den Zug, den auch die Faustregel wählt (vermeidet Rauschen).
        let fallback = Heuristics.normalCard(view)
        if let index = legal.firstIndex(of: fallback), scores[index] >= best - 1e-9 * abs(best) {
            return fallback
        }
        return legal[scores.indices.max { scores[$0] < scores[$1] }!]
    }

    // MARK: Ansagen

    static func bestBid(_ view: PlayerView, profile: Profile, rng: inout SplitMix64) -> Int {
        let heuristic = Heuristics.normalBid(view)
        let candidates = view.myLegalBids.filter { abs($0 - heuristic) <= profile.bidSpread }
        guard candidates.count > 1 else { return candidates.first ?? heuristic }

        let plays = view.cardsThisRound * view.playerCount
        let count = worldCount(profile, branches: candidates.count, playsPerBranch: plays)
        var scores = Array(repeating: 0.0, count: candidates.count)
        for world in worlds(view, profile: profile, count: count, rng: &rng) {
            for (index, candidate) in candidates.enumerated() {
                var state = world.state
                // Restliche Ansagen: eigene Kandidatenzahl, andere per Faustregel.
                while state.phase == .bidding {
                    let seat = state.currentPlayer
                    let value = seat == view.seat ? candidate : Heuristics.normalBid(state.view(for: seat))
                    do { try state.apply(.bid(seat: seat, value: value)) } catch { break }
                }
                playout(&state)
                scores[index] += world.weight * utility(state, for: view.seat, spite: profile.spite)
            }
        }
        return candidates[scores.indices.max { scores[$0] < scores[$1] }!]
    }

    // MARK: Trumpf wählen (Hausregel „Geber wählt“)

    static func bestTrump(_ view: PlayerView, profile: Profile, rng: inout SplitMix64) -> Suit? {
        let suits = Suit.allCases
        let plays = view.cardsThisRound * view.playerCount
        let count = worldCount(profile, branches: suits.count, playsPerBranch: plays)
        var scores = Array(repeating: 0.0, count: suits.count)
        for world in worlds(view, profile: profile, count: count, rng: &rng) {
            for (index, suit) in suits.enumerated() {
                guard var state = try? world.state.applying(.chooseTrump(seat: view.seat, suit: suit)) else { continue }
                while state.phase == .bidding {
                    let seat = state.currentPlayer
                    do { try state.apply(.bid(seat: seat, value: Heuristics.normalBid(state.view(for: seat)))) } catch { break }
                }
                playout(&state)
                scores[index] += world.weight * utility(state, for: view.seat, spite: profile.spite)
            }
        }
        return suits[scores.indices.max { scores[$0] < scores[$1] }!]
    }

    // MARK: Bausteine

    /// Eigene Rundenpunkte minus ein Anteil dessen, was die anderen im Schnitt holen.
    static func utility(_ state: GameState, for seat: Int, spite: Double) -> Double {
        let points = (0..<state.playerCount).map {
            Double(state.rules.score(bid: state.bids[$0] ?? 0, tricks: state.tricksWon[$0]))
        }
        let others = (points.reduce(0, +) - points[seat]) / Double(state.playerCount - 1)
        return points[seat] - spite * others
    }

    static func worldCount(_ profile: Profile, branches: Int, playsPerBranch: Int) -> Int {
        let raw = profile.playBudget / max(1, branches * max(1, playsPerBranch))
        return min(profile.maxWorlds, max(profile.minWorlds, raw))
    }

    /// Spielt die laufende Runde mit Normal-Heuristik für alle zu Ende.
    static func playout(_ state: inout GameState) {
        while state.phase == .playing {
            let seat = state.currentPlayer
            let view = state.view(for: seat)
            let action: Action = view.isBlindRound
                ? .playHidden(seat: seat)
                : .play(seat: seat, card: Heuristics.normalCard(view))
            do { try state.apply(action) } catch { return }
        }
    }

    /// Mögliche Verteilungen samt Gewicht: Wie gut passen sie zu den bisherigen Ansagen?
    static func worlds(_ view: PlayerView, profile: Profile, count: Int, rng: inout SplitMix64) -> [World] {
        var result = (0..<count).map { _ in
            let state = determinize(view, rng: &rng)
            return World(state: state, weight: profile.readsBids ? plausibility(of: state, from: view) : 1)
        }
        let total = result.reduce(0) { $0 + $1.weight }
        if total <= 0 {
            for index in result.indices { result[index].weight = 1 }
        }
        return result
    }

    /// Je näher die Schätzung für die angenommene Hand an der tatsächlichen Ansage liegt,
    /// desto plausibler ist diese Verteilung.
    static func plausibility(of state: GameState, from view: PlayerView) -> Double {
        guard !view.isBlindRound else { return 1 }
        var logWeight = 0.0
        for seat in 0..<state.playerCount where seat != view.seat {
            guard let bid = state.bids[seat] else { continue }
            // Hand zum Zeitpunkt der Ansage = jetzige Hand + in dieser Runde gespielte Karten.
            let ownPlays = (state.completedTricks.flatMap(\.plays) + state.currentTrick)
                .filter { $0.seat == seat }.map(\.card)
            let original = state.hands[seat] + ownPlays
            var known = Set(original)
            if let trumpCard = state.trumpCard { known.insert(trumpCard) }
            let unseen = view.deckKind.cards.filter { !known.contains($0) }
            let estimate = Heuristics.estimatedTricks(
                hand: original, unseen: unseen, trump: state.trump, rules: state.rules,
                playerCount: state.playerCount, cards: state.cardsThisRound, deckKind: view.deckKind
            )
            // Der Geber darf manche Zahl nicht sagen – dort ist die Ansage weniger aussagekräftig.
            let tolerance = seat == state.dealer ? bidTolerance * 1.5 : bidTolerance
            let distance = estimate - Double(bid)
            logWeight -= distance * distance / (2 * tolerance * tolerance)
        }
        return exp(logWeight)
    }

    /// Erzeugt einen vollständigen Zustand, der zur Sicht passt.
    static func determinize(_ view: PlayerView, rng: inout SplitMix64) -> GameState {
        var hands = Array(repeating: [Card](), count: view.playerCount)
        hands[view.seat] = view.hand
        for (seat, cards) in view.visibleHands { hands[seat] = cards }

        let unknownSeats = (0..<view.playerCount).filter { hands[$0].isEmpty && view.handCounts[$0] > 0 }
        let voids = view.knownVoids
        let pool = view.unseenCards

        var dealt: [Int: [Card]]?
        for attempt in 0..<30 {
            dealt = deal(pool.shuffled(using: &rng), to: unknownSeats, counts: view.handCounts,
                         voids: attempt < 29 ? voids : [:])
            if dealt != nil { break }
        }
        for (seat, cards) in dealt ?? [:] { hands[seat] = cards }

        return GameState(
            rules: view.rules, playerCount: view.playerCount, schedule: view.schedule,
            roundIndex: view.roundIndex, dealer: view.dealer, phase: view.phase, hands: hands,
            trumpCard: view.trumpCard, trump: view.trump, bids: view.bids, tricksWon: view.tricksWon,
            currentTrick: view.currentTrick, completedTricks: view.completedTricks,
            currentPlayer: view.currentPlayer, results: view.results, rng: rng.split()
        )
    }

    private static func deal(_ pool: [Card], to seats: [Int], counts: [Int], voids: [Int: Set<Suit>]) -> [Int: [Card]]? {
        var remaining = pool
        var result: [Int: [Card]] = [:]
        // Personen mit den meisten Einschränkungen zuerst.
        for seat in seats.sorted(by: { voids[$0, default: []].count > voids[$1, default: []].count }) {
            let excluded = voids[seat, default: []]
            var hand: [Card] = []
            var index = 0
            while hand.count < counts[seat], index < remaining.count {
                if excluded.contains(remaining[index].suit) {
                    index += 1
                } else {
                    hand.append(remaining.remove(at: index))
                }
            }
            guard hand.count == counts[seat] else { return nil }
            result[seat] = hand
        }
        return result
    }
}
