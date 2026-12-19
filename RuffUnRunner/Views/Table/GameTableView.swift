import RuffEngine
import SwiftUI

/// Koordinatenraum des Tisches (Ziel für den abgeräumten Stich).
private let gemTableRootSpace = "gem-table-root"

/// Spieltisch „Edelstein“ für Hoch- und Querformat – das iPhone kann jederzeit gedreht werden.
///
/// Jede Person hat einen festen Platz: Du sitzt unten, die anderen im Uhrzeigersinn auf einem Bogen darüber.
/// Eine gespielte Karte liegt vor dem Platz der Person, die sie gespielt hat.
/// Hochformat: Kopfzeile · Info-Leiste · Tisch · Statuszeile · Hand · Du-Leiste.
/// Querformat: links Knöpfe, Info und Du-Box; rechts Tisch und Hand.
struct GameTableView<Driver: TableDriver>: View {
    let driver: Driver
    let onExit: () -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var cardSpace
    @State private var showScorePad = false
    @State private var showTricks = false
    @State private var confirmExit = false
    @State private var clearedTrick = TrickKey(round: -1, count: 0)
    @State private var collectStage = CollectStage.none
    @State private var winnerPulse = false
    @State private var bidSelection: Int?
    @State private var tableFrame: CGRect = .zero
    @State private var myBarFrame: CGRect = .zero

    struct TrickKey: Hashable {
        let round: Int
        let count: Int
    }

    /// Abräumen eines entschiedenen Stichs: halten → in der Mitte sammeln → zum Gewinner.
    enum CollectStage {
        case none, gather, fly
    }

    /// Querformat nach Seitenverhältnis – so bekommt auch das iPad quer das Querformat-Layout.
    @State private var screenSize: CGSize = .zero
    /// Seitlicher Sicherheitsrand (Notch/Dynamic Island im Querformat). Auf dem iPad 0 – dann braucht der Tisch eigenen Rand.
    @State private var sideSafeInset: CGFloat = 0
    private var isLandscape: Bool { screenSize.width > screenSize.height }

    /// iPad und große Fenster: Der Tisch wird für höchstens 700 pt an der kurzen Seite angeordnet und dann
    /// gleichmäßig vergrößert – Schrift, Steine, Knöpfe und Tippflächen wachsen mit, die Proportionen bleiben.
    /// iPhone und schmale Fenster (Split View, Slide Over) bleiben bei 1.
    static func uiScale(for size: CGSize) -> CGFloat {
        let short = min(size.width, size.height)
        guard short > 0 else { return 1 }
        return min(1.45, max(1, short / 700))
    }

    /// Fläche, für die der Tisch angeordnet wird (vor dem Vergrößern).
    private var layoutSize: CGSize {
        let scale = Self.uiScale(for: screenSize)
        return CGSize(width: screenSize.width / scale, height: screenSize.height / scale)
    }

    /// Innerhalb der angeordneten Fläche wachsen Hand und Tisch zusätzlich mit.
    private var growth: CGFloat {
        guard screenSize != .zero else { return 1 }
        let short = min(layoutSize.width, layoutSize.height)
        return min(1.5, max(1, short / (isLandscape ? 390 : 400)))
    }

    /// Tisch (Steine, Kartenplätze) darf auf großen Flächen etwas stärker wachsen als die Hand.
    private var tableGrowth: CGFloat {
        guard screenSize != .zero else { return 1 }
        let short = min(layoutSize.width, layoutSize.height)
        return min(1.75, max(1, short / (isLandscape ? 390 : 400)))
    }
    private var style: CardStyle { settings.cardSet.style }

    var body: some View {
        let view = driver.view
        feedback(chrome(view), view: view)
            .onAppear { Orientation.allowRotation() }
            .onDisappear { Orientation.lockPortrait() }
            .statusBarHidden(verticalSizeClass == .compact)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { screenSize = $0 }
            .onGeometryChange(for: CGFloat.self) {
                min($0.safeAreaInsets.leading, $0.safeAreaInsets.trailing)
            } action: { sideSafeInset = $0 }
            .persistentSystemOverlays(.hidden)
    }

    private func chrome(_ view: PlayerView) -> some View {
        ZStack {
            GemTableBackground()

            GeometryReader { geometry in
                let scale = Self.uiScale(for: geometry.size)
                Group {
                    if isLandscape {
                        landscapeLayout(view)
                    } else {
                        portraitLayout(view)
                    }
                }
                .animation(.snappy, value: isLandscape)
                .animation(.snappy, value: view.phase)
                // Im gleichen (unvergrößerten) Raum wie Tisch und Du-Leiste messen, sonst landet der Stich daneben.
                .coordinateSpace(.named(gemTableRootSpace))
                .frame(width: geometry.size.width / scale, height: geometry.size.height / scale)
                .scaleEffect(scale)
                .frame(width: geometry.size.width, height: geometry.size.height)
            }

            overlays(view)
        }
        .environment(\.cardStyle, style)
        .sheet(isPresented: $showScorePad) {
            ScorePadView(names: driver.playerNames, results: view.results, schedule: view.schedule,
                         highlightSeat: view.seat, currentBids: view.bids, currentRound: view.roundIndex)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showTricks) {
            TrickHistoryView(view: view, names: driver.playerNames)
                .environment(\.cardStyle, style)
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
    }

    private func feedback(_ content: some View, view: PlayerView) -> some View {
        content
        .onChange(of: view.roundIndex) { bidSelection = nil }
        .onChange(of: view.playedCards.count) { old, new in
            if new > old { announceLastPlay(view) }
        }
        // Haptik: leichter Impuls beim eigenen Ausspielen, Warnung beim Überziehen,
        // Erfolg, wenn die eigene Ansage am Rundenende erfüllt ist.
        .sensoryFeedback(.impact(weight: .light), trigger: view.playedCards.count) { old, new in
            settings.hapticsEnabled && new > old && lastPlay(view)?.seat == view.seat
        }
        .sensoryFeedback(.warning, trigger: view.tricksWon[view.seat]) { old, new in
            isOverbid(view, old: old, new: new)
        }
        .sensoryFeedback(.success, trigger: view.results.count) { old, new in
            settings.hapticsEnabled && new > old && view.results.last?.hit(view.seat) == true
        }
    }

    private func isOverbid(_ view: PlayerView, old: Int, new: Int) -> Bool {
        guard settings.hapticsEnabled, new > old, let bid = view.myBid else { return false }
        return new == bid + 1
    }

    private func announceLastPlay(_ view: PlayerView) {
        guard let play = lastPlay(view) else { return }
        let name: String = play.seat == view.seat ? String(localized: "Du") : driver.playerNames[play.seat]
        var text: String = name + ": " + style.naming.cardName(play.card)
        if view.currentTrick.count > 1, view.leadingSeat == play.seat {
            text += String(localized: ", führt")
        }
        AccessibilityNotification.Announcement(text).post()
    }

    private func lastPlay(_ view: PlayerView) -> Play? {
        view.currentTrick.last ?? view.completedTricks.last?.plays.last
    }

    private var myBidding: Bool { driver.view.phase == .bidding && driver.view.isMyTurn }
    private var myTrumpChoice: Bool { driver.view.phase == .choosingTrump && driver.view.isMyTurn }

    // MARK: Hochformat

    private func portraitLayout(_ view: PlayerView) -> some View {
        VStack(spacing: 0) {
            header(view)
                .padding(.horizontal, 16)
                .padding(.top, 4)
            InfoBar(view: view)
                .padding(.horizontal, 16)
                .padding(.top, 12)

            if myBidding || myTrumpChoice {
                tableArea(view, showsCards: false, compact: true)
                    .frame(minHeight: 180, maxHeight: 228 * growth)
                    .layoutPriority(1)
                Group {
                    if myBidding {
                        BidPanel(view: view, selection: $bidSelection) { value in
                            withAnimation(.snappy) { driver.perform(.bid(seat: view.seat, value: value)) }
                        }
                    } else {
                        TrumpChooserView { suit in
                            withAnimation(.snappy) { driver.perform(.chooseTrump(seat: view.seat, suit: suit)) }
                        }
                    }
                }
                .frame(maxWidth: 520)
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                Spacer(minLength: 8)
                // iPad hochkant: genug Höhe, die Hand darf bei der Ansage größer sein.
                hand(view, cardWidth: 56 * growth * (Self.uiScale(for: screenSize) > 1 ? 1.25 : 1), maxStep: 44 * growth)
                    .padding(.horizontal, 16)
                orderNote(view)
                    .padding(.vertical, 8)
            } else {
                tableArea(view, showsCards: view.phase != .bidding && view.phase != .choosingTrump)
                    .frame(maxHeight: .infinity)
                StatusLine(status: status(view))
                    .padding(.horizontal, 16)
                hand(view, cardWidth: 74 * growth, maxStep: 42 * growth)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                MySeatBar(view: view)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(gemTableRootSpace)) } action: { myBarFrame = $0 }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 4)
            }
        }
    }

    private func header(_ view: PlayerView) -> some View {
        ZStack {
            HStack(spacing: 10) {
                backButton
                Spacer()
                tricksButton(view)
                scorePadButton
            }
            VStack(spacing: 1) {
                Text("Runde \(view.roundIndex + 1) / \(view.roundCount)")
                    .font(.app(18, .heavy))
                    .foregroundStyle(GemTable.text)
                Text(phaseSubtitle(view))
                    .font(.app(12, .semibold))
                    .foregroundStyle(GemTable.textSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }
        .frame(height: 44)
    }

    private func phaseSubtitle(_ view: PlayerView) -> String {
        switch view.phase {
        case .choosingTrump: String(localized: "Trumpf wählen")
        case .bidding: String(localized: "Ansage")
        case .playing: String(localized: "Stich \(min(view.completedTricks.count + 1, view.cardsThisRound)) von \(view.cardsThisRound)")
        case .roundOver, .gameOver: String(localized: "Rundenende")
        }
    }

    /// „Du bist als Zweites dran“ – unter der Hand während der Ansage.
    private func orderNote(_ view: PlayerView) -> some View {
        let order = view.biddingOrder
        let position = order.firstIndex(of: view.seat) ?? 0
        let text: String = if view.phase == .choosingTrump {
            String(localized: "Du gibst und wählst Trumpf")
        } else if view.seat == view.dealer {
            String(localized: "Du sagst als Letztes an")
        } else {
            String(localized: "Du bist als \(Self.ordinal(position)) dran")
        }
        return HStack(spacing: 8) {
            StoneView(gem: Gem(colorIndex: view.seat), size: 20)
            Text(text)
                .font(.app(13, .semibold))
                .foregroundStyle(GemTable.textSecondary)
        }
    }

    private static func ordinal(_ index: Int) -> String {
        switch index {
        case 0: String(localized: "Erstes")
        case 1: String(localized: "Zweites")
        case 2: String(localized: "Drittes")
        case 3: String(localized: "Viertes")
        case 4: String(localized: "Fünftes")
        default: String(localized: "Sechstes")
        }
    }

    // MARK: Querformat

    /// Feste Flächen: Was in der linken Spalte passiert (Statuszeilen, Bilanz), verschiebt den Tisch nie.
    private func landscapeLayout(_ view: PlayerView) -> some View {
        GeometryReader { geometry in
            let leftWidth = 156 * min(growth, 1.25)
            let spacing: CGFloat = 12
            let rightWidth = max(0, geometry.size.width - leftWidth - spacing)
            let handHeight = HandView.height(cardWidth: 66 * growth)
            let tableHeight = max(0, geometry.size.height - handHeight)
            HStack(alignment: .top, spacing: spacing) {
                leftColumn(view)
                    .frame(width: leftWidth, height: geometry.size.height, alignment: .top)
                VStack(spacing: 0) {
                    Group {
                        if myBidding || myTrumpChoice {
                            HStack(alignment: .center, spacing: 12) {
                                tableArea(view, showsCards: false, compact: true, landscape: true)
                                Group {
                                    if myBidding {
                                        BidPanel(view: view, selection: $bidSelection, compact: layoutSize.height < 560) { value in
                                            withAnimation(.snappy) { driver.perform(.bid(seat: view.seat, value: value)) }
                                        }
                                    } else {
                                        TrumpChooserView { suit in
                                            withAnimation(.snappy) { driver.perform(.chooseTrump(seat: view.seat, suit: suit)) }
                                        }
                                    }
                                }
                                .frame(width: (myTrumpChoice ? 330 : 280) * min(growth, 1.3))
                                .transition(.move(edge: .trailing).combined(with: .opacity))
                            }
                        } else {
                            tableArea(view, showsCards: view.phase != .bidding && view.phase != .choosingTrump, landscape: true)
                        }
                    }
                    .frame(width: rightWidth, height: tableHeight)
                    hand(view, cardWidth: 66 * growth, maxStep: 50 * growth)
                        .padding(.horizontal, 20)
                        .frame(width: rightWidth)
                }
                .frame(width: rightWidth, height: geometry.size.height, alignment: .top)
            }
        }
        .padding(.horizontal, sideSafeInset > 8 ? 4 : 20)
        .padding(.top, 10)
    }

    private func leftColumn(_ view: PlayerView) -> some View {
        let current = status(view)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                backButton
                tricksButton(view)
                scorePadButton
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("Runde \(view.roundIndex + 1) / \(view.roundCount)")
                    .font(.app(18, .heavy))
                    .foregroundStyle(GemTable.text)
                Text(phaseSubtitle(view))
                    .font(.app(12, .semibold))
                    .foregroundStyle(GemTable.textSecondary)
            }
            .accessibilityElement(children: .combine)
            RoundMountain(schedule: view.schedule, current: view.roundIndex, maxWidth: 150)
                .accessibilityHidden(true)
            Hairline()
            TrumpCell(view: view)
            BalanceCell(view: view, alignment: .leading)
            Spacer(minLength: 4)
            MySeatBar(view: view, compact: true, statusTitle: current?.title, statusDetail: current?.detail)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(gemTableRootSpace)) } action: { myBarFrame = $0 }
                .padding(.bottom, 6)
        }
    }

    // MARK: Knöpfe

    private var backButton: some View {
        CircleIconButton(systemImage: "chevron.left", label: "Zurück") {
            confirmExit = true
        }
        .keyboardShortcut(.cancelAction)
    }

    private func tricksButton(_ view: PlayerView) -> some View {
        CircleIconButton(systemImage: "rectangle.stack", label: "Gespielte Stiche") {
            showTricks = true
        }
        .disabled(view.completedTricks.isEmpty)
        .opacity(view.completedTricks.isEmpty ? 0.4 : 1)
    }

    private var scorePadButton: some View {
        CircleIconButton(systemImage: "list.bullet", label: "Punkteblock") {
            showScorePad = true
        }
    }

    // MARK: Tisch

    private func opponents(_ view: PlayerView) -> [Int] {
        (1..<view.playerCount).map { view.seat(after: view.seat, by: $0) }
    }

    private func status(_ view: PlayerView) -> TableStatus? {
        let trick = displayedTrick(view)
        let decided = trick.winner.flatMap { _ in view.completedTricks.last }
        return TableStatus.make(view: view, names: driver.playerNames, decidedTrick: decided,
                                message: driver.statusMessage, style: style)
    }

    /// - Parameters:
    ///   - showsCards: Kartenplätze und gespielte Karten zeigen (nicht während der Ansage).
    ///   - compact: Nur die Plätze auf einem flachen Bogen – wenn das Ansage-Panel Platz braucht.
    private func tableArea(_ view: PlayerView, showsCards: Bool, compact: Bool = false, landscape: Bool = false) -> some View {
        GeometryReader { geometry in
            let layout = TableLayout.make(size: geometry.size, me: view.seat, opponents: opponents(view),
                                          landscape: landscape, showsCards: !compact, growth: tableGrowth)
            ZStack {
                if showsCards {
                    ForEach(Array(layout.cardPoints.keys).sorted(), id: \.self) { seat in
                        CardSlot(gem: Gem(colorIndex: seat), width: layout.cardWidth)
                            .position(layout.cardPoints[seat]!)
                    }
                }

                ForEach(opponents(view), id: \.self) { seat in
                    if let point = layout.seatPoints[seat] {
                        SeatView(view: view, seat: seat, name: driver.playerNames[seat], layout: layout)
                            .position(point)
                    }
                }

                if !showsCards && view.phase == .bidding {
                    TrickAllocationBar(view: view, preview: view.isMyTurn ? bidSelection : nil,
                                       maxWidth: max(80, min(200, geometry.size.width - layout.seatWidth * 2 - 16)))
                        .position(layout.focus)
                        .transition(.opacity)
                }

                if showsCards {
                    trickCards(view, layout: layout, size: geometry.size)
                }
            }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(gemTableRootSpace)) } action: { tableFrame = $0 }
        .accessibilityElement(children: .contain)
    }

    /// Gespielte Karten vor den Plätzen; ein entschiedener Stich wandert danach zum Gewinner.
    private func trickCards(_ view: PlayerView, layout: TableLayout, size: CGSize) -> some View {
        let trick = displayedTrick(view)
        let decided = trick.winner != nil
        let leader = trick.winner ?? view.leadingSeat
        let stage = decided ? collectStage : .none
        let middle = CGFloat(trick.plays.count - 1) / 2
        let target = collectTarget(for: trick.winner, view: view, layout: layout, size: size)

        return ZStack {
            ForEach(Array(trick.plays.enumerated()), id: \.element.card.id) { index, play in
                let slot = layout.cardPoints[play.seat] ?? layout.center
                let isLeader = play.seat == leader
                let fan = CGFloat(index) - middle
                let position: CGPoint = switch stage {
                case .none: slot
                case .gather: CGPoint(x: layout.focus.x + fan * layout.cardWidth * 0.14, y: layout.focus.y + abs(fan) * 2)
                case .fly: target
                }
                PlayedCardView(card: play.card, width: layout.cardWidth, isTrump: play.card.suit == view.trump,
                               gem: Gem(colorIndex: play.seat), isLeader: isLeader && stage == .none,
                               pulse: isLeader && decided && winnerPulse)
                    .matchedGeometryEffect(id: play.card.id, in: cardSpace)
                    .rotationEffect(.degrees(stage == .none ? 0 : Double(fan) * 4))
                    .scaleEffect(stage == .fly ? layout.stoneSize / max(layout.cardWidth, 1) * 0.8 : 1)
                    .opacity(stage == .fly ? 0 : 1)
                    .position(position)
                    .zIndex(isLeader && stage == .none ? 50 : Double(index))
                    .transition(insertion(for: play, slot: slot, layout: layout, view: view))
            }
        }
        .animation(.easeOut(duration: 0.3), value: view.currentTrick)
        .animation(.easeInOut(duration: 0.2), value: leader)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(trickAccessibilityText(trick, leader: leader, view: view))
    }

    private func insertion(for play: Play, slot: CGPoint, layout: TableLayout, view: PlayerView) -> AnyTransition {
        if reduceMotion { return .opacity }
        if play.seat == view.seat { return .opacity.animation(.spring(response: 0.35, dampingFraction: 0.85)) }
        let from = layout.seatPoints[play.seat] ?? slot
        return .asymmetric(
            insertion: .modifier(active: FlyIn(offset: CGSize(width: from.x - slot.x, height: from.y - slot.y), scale: 0.6, opacity: 0),
                                 identity: FlyIn(offset: .zero, scale: 1, opacity: 1)),
            removal: .opacity
        )
    }

    /// Ziel des abgeräumten Stapels: der Stein der Person, die den Stich gemacht hat, bzw. deine Du-Leiste.
    private func collectTarget(for winner: Int?, view: PlayerView, layout: TableLayout, size: CGSize) -> CGPoint {
        guard let winner else { return layout.center }
        if winner != view.seat, let point = layout.seatPoints[winner] {
            return CGPoint(x: point.x, y: point.y - layout.seatWidth * 0.12)
        }
        if myBarFrame != .zero, tableFrame != .zero {
            let anchor = isLandscape ? CGPoint(x: myBarFrame.minX + 30, y: myBarFrame.minY + 30)
                : CGPoint(x: myBarFrame.minX + 36, y: myBarFrame.midY)
            return CGPoint(x: anchor.x - tableFrame.minX, y: anchor.y - tableFrame.minY)
        }
        return CGPoint(x: layout.center.x, y: size.height + 120)
    }

    private func trickAccessibilityText(_ trick: (plays: [Play], winner: Int?), leader: Int?, view: PlayerView) -> String {
        guard !trick.plays.isEmpty else { return String(localized: "Stich: noch keine Karte") }
        let parts = trick.plays.map { play in
            let name = play.seat == view.seat ? String(localized: "Du") : driver.playerNames[play.seat]
            var text = "\(name) \(style.naming.cardName(play.card))"
            if play.seat == leader { text += trick.winner == nil ? String(localized: ", führt") : String(localized: ", nimmt den Stich") }
            return text
        }
        return String(localized: "Stich: ") + parts.joined(separator: ". ")
    }

    // MARK: Stich abräumen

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

    /// Gewinnerkarte 0,6 s halten (Rand pulsiert einmal), Karten in der Mitte sammeln (0,25 s),
    /// dann zum Platz der Person, die den Stich gemacht hat (0,45 s). Beim schnellen Bot-Tempo kürzer,
    /// damit die Bewegung fertig ist, bevor der nächste Stich beginnt.
    private func collectTrick(_ view: PlayerView) async {
        collectStage = .none
        winnerPulse = false
        guard !view.completedTricks.isEmpty else { return }
        let key = TrickKey(round: view.roundIndex, count: view.completedTricks.count)
        let scale = settings.botSpeed.trickAnimationScale
        func pause(_ seconds: Double) async -> Bool {
            try? await Task.sleep(for: .milliseconds(Int(seconds * scale * 1000)))
            return !Task.isCancelled
        }

        if reduceMotion {
            guard await pause(0.9) else { return }
            withAnimation(.easeOut(duration: 0.2)) { clearedTrick = key }
            return
        }

        withAnimation(.easeOut(duration: 0.15 * scale)) { winnerPulse = true }
        guard await pause(0.15) else { return }
        withAnimation(.easeIn(duration: 0.2 * scale)) { winnerPulse = false }
        guard await pause(0.45) else { return }
        withAnimation(.easeInOut(duration: 0.25 * scale)) { collectStage = .gather }
        guard await pause(0.25) else { return }
        withAnimation(.easeInOut(duration: 0.45 * scale)) { collectStage = .fly }
        guard await pause(0.45) else { return }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            clearedTrick = key
            collectStage = .none
        }
    }

    // MARK: Hand

    @ViewBuilder
    private func hand(_ view: PlayerView, cardWidth: CGFloat, maxStep: CGFloat) -> some View {
        Group {
            if view.isBlindRound && view.isLivePhase {
                BlindHandView(view: view, cardWidth: cardWidth) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { driver.perform(.playHidden(seat: view.seat)) }
                }
            } else {
                HandView(
                    cards: view.hand.sortedForDisplay(rules: view.rules),
                    legal: Set(view.legalCards),
                    isActive: view.isMyTurn && view.phase == .playing,
                    trump: view.trump,
                    gem: Gem(colorIndex: view.seat),
                    cardWidth: cardWidth,
                    maxStep: maxStep,
                    namespace: cardSpace
                ) { card in
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { driver.perform(.play(seat: view.seat, card: card)) }
                }
            }
        }
        .frame(height: HandView.height(cardWidth: cardWidth))
    }

    // MARK: Overlays

    @ViewBuilder
    private func overlays(_ view: PlayerView) -> some View {
        switch view.phase {
        case .roundOver where isTrickCleared(view):
            ZStack {
                // Abdunkeln, aber Zurück- und Punkteblock-Knopf bleiben bedienbar.
                Color.black.opacity(0.5).ignoresSafeArea().allowsHitTesting(false)
                ScrollView {
                    RoundSummaryView(view: view, names: driver.playerNames, canContinue: driver.canStartNextRound,
                                     onLeave: { confirmExit = true },
                                     onShowTricks: { showTricks = true }) {
                        withAnimation { driver.perform(.startNextRound) }
                    }
                    .frame(maxWidth: 560)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
                .defaultScrollAnchor(.center)
            }
            .transition(.opacity.animation(.easeOut(duration: 0.3)))
        case .gameOver where isTrickCleared(view):
            FinalStandingsView(view: view, names: driver.playerNames, achievements: driver.newAchievements) {
                driver.leave()
                onExit()
            }
            .transition(.opacity.animation(.easeOut(duration: 0.3)))
        default:
            EmptyView()
        }
    }
}

/// Karte auf dem Tisch: farbiger Schatten der Person; die führende Karte mit gelbem Rand und „führt“.
private struct PlayedCardView: View {
    let card: Card
    let width: CGFloat
    let isTrump: Bool
    let gem: Gem
    let isLeader: Bool
    var pulse = false

    @Environment(\.cardStyle) private var style

    var body: some View {
        CardView(card: card, width: width, isTrump: isTrump)
            .overlay {
                RoundedRectangle(cornerRadius: width * style.cornerRadiusFactor + 1, style: .continuous)
                    .strokeBorder(GemTable.accent, lineWidth: pulse ? 3.5 : 2)
                    .padding(-2)
                    .opacity(isLeader ? 1 : 0)
            }
            .overlay(alignment: .top) {
                Text("führt")
                    .font(.app(11, .heavy))
                    .foregroundStyle(GemTable.accent)
                    .fixedSize()
                    .offset(y: -TableLayout.leadLabelHeight)
                    .opacity(isLeader ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .scaleEffect(pulse ? 1.06 : 1)
            .cardShadow(gem, scale: width / 60)
    }
}

/// Einflug einer Karte vom Stein des Platzes auf den Kartenplatz.
private struct FlyIn: ViewModifier {
    let offset: CGSize
    let scale: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .offset(offset)
            .opacity(opacity)
    }
}
