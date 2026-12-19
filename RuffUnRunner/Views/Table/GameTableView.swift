import RuffEngine
import SwiftUI

/// Spieltisch für Hoch- und Querformat – das iPhone kann jederzeit gedreht werden.
///
/// Querformat: oben die Gegner, Mitte Rundeninfo · Stich/Ansage · eigener Platz, unten die Hand.
/// Hochformat: oben Rundeninfo, darunter die Gegner, Mitte Stich/Ansage, unten eigener Platz und Hand.
/// Die Hand ist in jeder Phase sichtbar – auch beim Ansagen.
struct GameTableView<Driver: TableDriver>: View {
    let driver: Driver
    let onExit: () -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Namespace private var cardSpace
    @State private var showScorePad = false
    @State private var showTricks = false
    @State private var confirmExit = false
    @State private var clearedTrick = TrickKey(round: -1, count: 0)
    @State private var collecting = false

    struct TrickKey: Hashable {
        let round: Int
        let count: Int
    }

    private var isLandscape: Bool { verticalSizeClass == .compact }

    var body: some View {
        let view = driver.view
        ZStack {
            Rectangle().fill(settings.table.background).ignoresSafeArea()

            Group {
                if isLandscape {
                    landscapeLayout(view)
                } else {
                    portraitLayout(view)
                }
            }
            .animation(.snappy, value: isLandscape)

            overlays(view)
        }
        .environment(\.cardStyle, settings.cardSet.style(for: view.deckKind))
        .environment(\.cardBack, settings.cardBack)
        .sheet(isPresented: $showScorePad) {
            ScorePadView(names: driver.playerNames, results: view.results, schedule: view.schedule,
                         highlightSeat: view.seat, currentBids: view.bids, currentRound: view.roundIndex)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showTricks) {
            TrickHistoryView(view: view, names: driver.playerNames)
                .environment(\.cardStyle, settings.cardSet.style(for: view.deckKind))
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .confirmationDialog("Partie verlassen?", isPresented: $confirmExit, titleVisibility: .visible) {
            Button("Verlassen", role: .destructive) {
                driver.leave()
                onExit()
            }
            Button("Weiterspielen", role: .cancel) {}
        } message: {
            Text("Solo-Partien werden gespeichert und lassen sich später fortsetzen.")
        }
        .task(id: TrickKey(round: view.roundIndex, count: view.completedTricks.count)) {
            await collectTrick(view)
        }
        .onChange(of: view.playedCards.count) { old, new in
            guard new > old, let play = view.currentTrick.last ?? view.completedTricks.last?.plays.last else { return }
            let name = driver.playerNames[play.seat]
            let card = settings.cardSet.style(for: view.deckKind).naming.cardName(play.card)
            AccessibilityNotification.Announcement("\(name): \(card)").post()
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: view.tricksWon[view.seat]) { old, new in
            settings.hapticsEnabled && new > old
        }
        .sensoryFeedback(.success, trigger: view.results.count) { old, new in
            settings.hapticsEnabled && new > old && view.results.last?.hit(view.seat) == true
        }
        .onAppear { Orientation.allowRotation() }
        .onDisappear { Orientation.lockPortrait() }
        .statusBarHidden(isLandscape)
        .persistentSystemOverlays(.hidden)
    }

    // MARK: Layouts

    private func landscapeLayout(_ view: PlayerView) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                exitButton
                HStack(spacing: 8) {
                    ForEach(opponents(view), id: \.self) { seat in
                        OpponentChip(view: view, seat: seat, name: driver.playerNames[seat], avatarSymbol: driver.avatarSymbols[seat])
                    }
                }
                .frame(maxWidth: .infinity)
                tricksButton(view)
                scorePadButton
            }
            HStack(alignment: .center, spacing: 12) {
                RoundInfoPanel(view: view, dealerName: driver.playerNames[view.dealer])
                    .frame(width: 150)
                centerArea(view, compact: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                MySeatPanel(view: view, name: driver.playerNames[view.seat])
                    .frame(width: 150)
            }
            .frame(maxHeight: .infinity)
            hand(view)
                .frame(height: 124)
        }
        .padding(.horizontal, 8)
        .padding(.top, 6)
    }

    private func portraitLayout(_ view: PlayerView) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                exitButton
                RoundInfoBar(view: view)
                    .frame(maxWidth: .infinity)
                tricksButton(view)
                scorePadButton
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(opponents(view), id: \.self) { seat in
                    OpponentChip(view: view, seat: seat, name: driver.playerNames[seat], avatarSymbol: driver.avatarSymbols[seat])
                }
            }
            centerArea(view, compact: false)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            MySeatBar(view: view, name: driver.playerNames[view.seat])
            hand(view)
                .frame(height: 150)
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    private func opponents(_ view: PlayerView) -> [Int] {
        (1..<view.playerCount).map { view.seat(after: view.seat, by: $0) }
    }

    private var exitButton: some View {
        CircleIconButton(systemImage: "chevron.left", size: 48, label: "Partie verlassen") {
            confirmExit = true
        }
    }

    /// Letzten Stich / alle Stiche dieser Runde ansehen.
    private func tricksButton(_ view: PlayerView) -> some View {
        CircleIconButton(systemImage: "rectangle.stack.fill", size: 48, label: "Stiche ansehen") {
            showTricks = true
        }
        .disabled(view.completedTricks.isEmpty)
        .opacity(view.completedTricks.isEmpty ? 0.4 : 1)
    }

    private var scorePadButton: some View {
        CircleIconButton(systemImage: "list.number", size: 48, label: "Punkteblock") {
            showScorePad = true
        }
    }

    // MARK: Mitte

    @ViewBuilder
    private func centerArea(_ view: PlayerView, compact: Bool) -> some View {
        switch view.phase {
        case .bidding where view.isMyTurn:
            BidPanel(view: view, names: driver.playerNames, compact: compact) { value in
                withAnimation(.snappy) { driver.perform(.bid(seat: view.seat, value: value)) }
            }
            .id(view.roundIndex)
            .frame(maxHeight: .infinity, alignment: compact ? .center : .bottom)
            .transition(.scale(scale: 0.95).combined(with: .opacity))
        case .choosingTrump where view.isMyTurn:
            TrumpChooserView(naming: settings.cardSet.style(for: view.deckKind).naming) { suit in
                driver.perform(.chooseTrump(seat: view.seat, suit: suit))
            }
        default:
            VStack(spacing: 8) {
                trickRow(view)
                    .frame(maxHeight: compact ? .infinity : 170)
                StatusLine(view: view, names: driver.playerNames, message: driver.statusMessage)
            }
            .frame(maxHeight: .infinity)
        }
    }

    /// Zuletzt abgeschlossener Stich wird kurz gezeigt und dann zum Gewinner geschoben.
    private func displayedTrick(_ view: PlayerView) -> (plays: [Play], winner: Int?) {
        if !view.currentTrick.isEmpty { return (view.currentTrick, nil) }
        let key = TrickKey(round: view.roundIndex, count: view.completedTricks.count)
        if let last = view.completedTricks.last, key != clearedTrick {
            return (last.plays, last.winner)
        }
        return ([], nil)
    }

    private func isTrickCleared(_ view: PlayerView) -> Bool {
        view.completedTricks.isEmpty || clearedTrick == TrickKey(round: view.roundIndex, count: view.completedTricks.count)
    }

    private func collectTrick(_ view: PlayerView) async {
        guard !view.completedTricks.isEmpty else { return }
        let key = TrickKey(round: view.roundIndex, count: view.completedTricks.count)
        try? await Task.sleep(for: .milliseconds(1000))
        guard !Task.isCancelled else { return }
        withAnimation(.easeIn(duration: 0.3)) { collecting = true }
        try? await Task.sleep(for: .milliseconds(320))
        clearedTrick = key
        collecting = false
    }

    private func trickRow(_ view: PlayerView) -> some View {
        let trick = displayedTrick(view)
        let winnerIsMe = trick.winner == view.seat
        return GeometryReader { geometry in
            let cardWidth = max(0, min(80, (geometry.size.height - 24) / CardView.aspectRatio,
                                       (geometry.size.width - 8 * 5) / CGFloat(view.playerCount)))
            HStack(spacing: 8) {
                ForEach(trick.plays, id: \.card.id) { play in
                    let isWinner = trick.winner == play.seat
                    VStack(spacing: 4) {
                        CardView(card: play.card, width: cardWidth)
                            .overlay {
                                if isWinner && !collecting {
                                    RoundedRectangle(cornerRadius: cardWidth * 0.1)
                                        .strokeBorder(Theme.yellow, lineWidth: 4)
                                }
                            }
                            .matchedGeometryEffect(id: play.card.id, in: cardSpace)
                        Text(play.seat == view.seat ? String(localized: "Du") : driver.playerNames[play.seat])
                            .font(.app(13, isWinner ? .heavy : .semibold))
                            .foregroundStyle(isWinner ? Theme.yellow : Theme.secondaryText)
                            .lineLimit(1)
                    }
                    .offset(y: collecting ? (winnerIsMe ? 160 : -160) : 0)
                    .scaleEffect(collecting ? 0.5 : 1)
                    .opacity(collecting ? 0 : 1)
                    .transition(.asymmetric(
                        insertion: play.seat == view.seat ? .identity : .move(edge: .top).combined(with: .opacity),
                        removal: .opacity
                    ))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(duration: 0.35), value: view.currentTrick)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Stich")
    }

    // MARK: Hand

    @ViewBuilder
    private func hand(_ view: PlayerView) -> some View {
        if view.isBlindRound && [.choosingTrump, .bidding, .playing].contains(view.phase) {
            BlindHandView(view: view) {
                withAnimation(.spring(duration: 0.4)) { driver.perform(.playHidden(seat: view.seat)) }
            }
        } else {
            HandView(
                cards: sortedHand(view),
                legal: Set(view.legalCards),
                isActive: view.isMyTurn && view.phase == .playing,
                namespace: cardSpace
            ) { card in
                withAnimation(.spring(duration: 0.4)) { driver.perform(.play(seat: view.seat, card: card)) }
            }
        }
    }

    private func sortedHand(_ view: PlayerView) -> [Card] {
        view.hand.sortedForDisplay(rules: view.rules)
    }

    // MARK: Overlays

    @ViewBuilder
    private func overlays(_ view: PlayerView) -> some View {
        switch view.phase {
        case .roundOver where isTrickCleared(view):
            ZStack {
                // Abdunkeln, aber Zurück- und Punkteblock-Knopf bleiben bedienbar.
                Color.black.opacity(0.45).ignoresSafeArea().allowsHitTesting(false)
                RoundSummaryView(view: view, names: driver.playerNames, canContinue: driver.canStartNextRound,
                                 onLeave: { confirmExit = true },
                                 onShowTricks: { showTricks = true }) {
                    withAnimation { driver.perform(.startNextRound) }
                }
                .padding(.horizontal, 12)
            }
            .transition(.opacity)
        case .gameOver where isTrickCleared(view):
            FinalStandingsView(view: view, names: driver.playerNames, achievements: driver.newAchievements) {
                driver.leave()
                onExit()
            }
            .transition(.opacity)
        default:
            EmptyView()
        }
    }
}
