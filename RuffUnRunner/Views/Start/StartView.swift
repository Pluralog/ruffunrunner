import GameKit
import RuffEngine
import SwiftData
import SwiftUI

struct StartView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(GameCenterManager.self) private var gameCenter
    @Environment(\.modelContext) private var context

    @Query(filter: #Predicate<SavedGame> { !$0.isFinished }, sort: \SavedGame.updatedAt, order: .reverse)
    private var unfinished: [SavedGame]
    @Query(sort: \GameRecord.date, order: .reverse) private var records: [GameRecord]
    @Query(sort: \RulePreset.name) private var presets: [RulePreset]

    @State private var activeGame: ActiveGame?
    @State private var path = NavigationPath()
    @State private var showRules = false
    @State private var showMatchmaker = false
    @State private var width: CGFloat = 0

    enum Destination: Hashable {
        case block, statistics, settings
    }

    var body: some View {
        @Bindable var settings = settings
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 28) {
                    header
                    sections
                        .padding(.horizontal, 16)
                        .padding(.bottom, 32)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .readableWidth(isWide ? 1080 : 640)
            .scrollIndicators(.hidden)
            .background(GemTableBackground())
            .ignoresSafeArea(edges: .top)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .block: BlockSetupView { start($0) }
                case .statistics: StatisticsView()
                case .settings: SettingsView()
                }
            }
        }
        .demoCanvas()
        .fullScreenCover(item: $activeGame) { game in
            Group {
                switch game {
                case let .solo(controller):
                    GameTableView(driver: controller) { activeGame = nil }
                case let .online(controller):
                    OnlineGameView(controller: controller) { activeGame = nil }
                case let .block(model):
                    BlockModeView(model: model) { activeGame = nil }
                }
            }
            .demoCanvas()
            .environment(settings)
            .environment(\.cardStyle, settings.cardSet.style)
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showRules) {
            RuleSheetView(rules: $settings.lastRules, playerCount: settings.playerCount)
        }
        .sheet(isPresented: $showMatchmaker) {
            MatchmakerView(source: .request(playerCount: settings.playerCount)) { match in
                showMatchmaker = false
                startOnline(match)
            } onCancel: {
                showMatchmaker = false
            }
            .ignoresSafeArea()
        }
        .sheet(item: Binding(
            get: { gameCenter.authenticationController.map(IdentifiedController.init) },
            set: { if $0 == nil { gameCenter.authenticationController = nil } }
        )) { item in
            GameCenterAuthView(controller: item.controller)
        }
        .sheet(isPresented: Binding(
            get: { gameCenter.pendingInvite != nil },
            set: { if !$0 { gameCenter.pendingInvite = nil } }
        )) {
            if let invite = gameCenter.pendingInvite {
                MatchmakerView(source: .invite(invite)) { match in
                    gameCenter.pendingInvite = nil
                    startOnline(match)
                } onCancel: {
                    gameCenter.pendingInvite = nil
                }
                .ignoresSafeArea()
            }
        }
        .task { gameCenter.authenticate() }
        #if DEBUG
        .task { startDemoIfRequested() }
        #endif
    }

    /// Breite Fenster (iPad quer, große Stage-Manager-Fenster): zwei Spalten.
    private var isWide: Bool { width >= 860 }

    @ViewBuilder
    private var sections: some View {
        if isWide {
            HStack(alignment: .top, spacing: 28) {
                VStack(spacing: 28) {
                    if let saved = unfinished.first {
                        continueSection(saved)
                    }
                    computerSection
                }
                .frame(maxWidth: .infinity)
                VStack(spacing: 28) {
                    friendsSection
                    rulesSection
                    statisticsSection
                }
                .frame(maxWidth: .infinity)
            }
        } else {
            VStack(spacing: 28) {
                if let saved = unfinished.first {
                    continueSection(saved)
                }
                computerSection
                friendsSection
                rulesSection
                statisticsSection
            }
        }
    }

    // MARK: Kopfbereich

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(.logoCard)
                .resizable()
                .scaledToFit()
                .frame(height: 70)
                .shadow(color: GemTable.amberShadow.opacity(0.35), radius: 14, x: 8, y: 12)
                .background {
                    Circle()
                        .fill(GemTable.accent.opacity(0.22))
                        .frame(width: 110, height: 110)
                        .blur(radius: 26)
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Ruff un Runner")
                    .font(.app(30, .heavy))
                    .foregroundStyle(GemTable.text)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                Text("Rauf und Runter · Sticheraten")
                    .font(.app(13, .semibold))
                    .foregroundStyle(GemTable.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 4)

            NavigationLink(value: Destination.settings) {
                IconBadge(systemImage: "gearshape.fill", size: 44)
            }
            .accessibilityLabel("Einstellungen")
        }
        .padding(.horizontal, 20)
        .padding(.top, 72)
        .padding(.bottom, 4)
    }

    // MARK: Abschnitte

    private func continueSection(_ saved: SavedGame) -> some View {
        VStack(spacing: 12) {
            SectionTitle("Weiterspielen")
            MenuRow(title: saved.kind == .block ? "Block-Modus" : "Solo-Partie",
                    subtitle: saved.title,
                    detail: saved.updatedAt.formatted(.relative(presentation: .named)),
                    icon: saved.kind == .block ? "square.and.pencil" : "suit.spade.fill",
                    actionImage: "play.fill",
                    prominent: true) {
                resume(saved)
            }
        }
    }

    private var computerSection: some View {
        @Bindable var settings = settings
        return VStack(spacing: 12) {
            SectionTitle("Gegen Computer")
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Personen am Tisch")
                        .font(.app(15, .semibold))
                        .foregroundStyle(GemTable.text)
                    Spacer()
                    HStack(spacing: -6) {
                        ForEach(0..<settings.playerCount, id: \.self) { seat in
                            StoneView(gem: Gem(colorIndex: seat), size: 22, shadow: false)
                        }
                    }
                    .animation(.snappy, value: settings.playerCount)
                    .accessibilityHidden(true)
                }
                ChipPicker(values: Array(RuleSet.playerRange), selection: $settings.playerCount) { "\($0)" }
                Text(settings.playerCount <= 4 ? "32er-Blatt" : "52er-Blatt · große Variante")
                    .font(.app(13, .medium))
                    .foregroundStyle(GemTable.textSecondary)
            }
            .panel()

            VStack(spacing: 0) {
                ForEach(Array(BotLevel.allCases.enumerated()), id: \.element) { index, level in
                    if index > 0 { Hairline().padding(.leading, 74) }
                    let games = records.filter { $0.mode == .solo && $0.botLevel == level }
                    MenuRow(title: LocalizedStringKey(level.label),
                            subtitle: level.tagline,
                            detail: games.isEmpty ? String(localized: "Noch nicht gespielt")
                                : String(localized: "\(games.filter(\.won).count) von \(games.count) gewonnen"),
                            icon: level.symbol,
                            actionImage: "play.fill",
                            grouped: true) {
                        startSolo(level)
                    }
                }
            }
            .groupedPanel()
        }
    }

    private var friendsSection: some View {
        VStack(spacing: 12) {
            SectionTitle("Mit Freunden")
            VStack(spacing: 0) {
                MenuRow(title: "Online spielen",
                        subtitle: gameCenter.isAuthenticated
                            ? String(localized: "Über Game Center einladen")
                            : String(localized: "Braucht Game Center"),
                        icon: "person.3.fill",
                        actionImage: "paperplane.fill",
                        isEnabled: gameCenter.isAuthenticated,
                        grouped: true) {
                    showMatchmaker = true
                }
                Hairline().padding(.leading, 74)
                MenuRow(title: "Block-Modus",
                        subtitle: String(localized: "Echte Karten am Tisch, die App rechnet"),
                        icon: "square.and.pencil",
                        actionImage: "chevron.right",
                        grouped: true) {
                    path.append(Destination.block)
                }
            }
            .groupedPanel()
        }
    }

    private var rulesSection: some View {
        VStack(spacing: 12) {
            SectionTitle("Regeln")
            MenuRow(title: LocalizedStringKey(presetName),
                    subtitle: rulesSummary,
                    icon: "slider.horizontal.3",
                    actionImage: "pencil") {
                showRules = true
            }
        }
    }

    private var statisticsSection: some View {
        let stats = PlayerStatistics(records: records)
        return VStack(spacing: 12) {
            HStack {
                SectionTitle("Statistik")
                NavigationLink(value: Destination.statistics) {
                    HStack(spacing: 4) {
                        Text("Alle")
                        Image(systemName: "chevron.right")
                    }
                    .font(.app(15, .bold))
                    .foregroundStyle(GemTable.text)
                    .frame(minHeight: 44)
                }
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                StatTile(value: "\(stats.games)", title: "Partien")
                StatTile(value: "\(stats.wins)", title: "Gewonnen")
                StatTile(value: stats.hitRate.formatted(.percent.precision(.fractionLength(0))), title: "Ansagen getroffen")
                StatTile(value: "\(stats.longestStreak)", title: "Längste Serie")
            }
        }
    }

    private var presetName: String {
        let rules = settings.lastRules
        if rules == .standard { return String(localized: "Standardregeln") }
        return presets.first { $0.rules == rules }?.name ?? String(localized: "Eigene Regeln")
    }

    private var rulesSummary: String {
        let rules = settings.lastRules
        var parts = [rules.progression.label]
        if rules.forbidMatchingSum { parts.append(String(localized: "Sticheregel")) }
        if rules.blindRounds != .off { parts.append(String(localized: "Blinde Runde")) }
        return parts.joined(separator: " · ")
    }

    // MARK: Aktionen

    #if DEBUG
    /// Nur Debug-Build, für Screenshots im Simulator:
    /// `-demoTable 4` startet direkt eine Solo-Partie mit 4 Personen, `-demoAutoplay YES` lässt einen Bot deinen Platz spielen,
    /// `-demoNoBlind YES` ohne Blinde Runde, `-demoLandscape YES` im Querformat,
    /// `-demoScreen settings|stats|block|rules` öffnet einen Bereich, `-demoWindow 1032x1376` setzt die Fenstergröße (iPad).
    private func startDemoIfRequested() {
        let defaults = UserDefaults.standard
        if let size = defaults.string(forKey: "demoWindow")?.split(separator: "x").compactMap({ Double($0) }), size.count == 2 {
            // iPad: Fenstergröße festlegen, z. B. `-demoWindow 1376x1032` für Vollbild quer (iPad Pro 13").
            for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                scene.sizeRestrictions?.minimumSize = CGSize(width: size[0], height: size[1])
                scene.sizeRestrictions?.maximumSize = CGSize(width: size[0], height: size[1])
            }
        }
        switch defaults.string(forKey: "demoScreen") {
        case "settings": path.append(Destination.settings)
        case "stats": path.append(Destination.statistics)
        case "block": path.append(Destination.block)
        case "rules": showRules = true
        default: break
        }
        let count = defaults.integer(forKey: "demoTable")
        guard RuleSet.playerRange.contains(count), activeGame == nil else { return }
        var rules = settings.lastRules
        if defaults.bool(forKey: "demoNoBlind") { rules.blindRounds = .off }
        let controller = SoloGameController.newGame(
            rules: rules, playerCount: count, level: .easy,
            playerName: settings.playerName, context: context, speed: settings.botSpeed
        )
        activeGame = .solo(controller)
        if defaults.bool(forKey: "demoLandscape") {
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.5))
                for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                    scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscapeRight)) { _ in }
                }
            }
        }
        guard defaults.bool(forKey: "demoAutoplay") else { return }
        controller.session.replaceSeat(SoloGameController.humanSeat, with: .bot(.easy))
        Task { @MainActor in
            while activeGame != nil {
                try? await Task.sleep(for: .seconds(3))
                if controller.view.phase == .roundOver, !defaults.bool(forKey: "demoHold") {
                    controller.perform(.startNextRound)
                }
            }
        }
    }
    #endif


    private func startSolo(_ level: BotLevel) {
        activeGame = .solo(SoloGameController.newGame(
            rules: settings.lastRules, playerCount: settings.playerCount, level: level,
            playerName: settings.playerName, context: context, speed: settings.botSpeed
        ))
    }

    private func resume(_ saved: SavedGame) {
        switch saved.kind {
        case .solo:
            if let controller = SoloGameController.resume(saved, context: context, speed: settings.botSpeed) {
                activeGame = .solo(controller)
            }
        case .block:
            if let model = BlockGameModel.resume(saved, context: context) {
                activeGame = .block(model)
            }
        }
    }

    private func start(_ game: ActiveGame) {
        path = NavigationPath()
        activeGame = game
    }

    private func startOnline(_ match: GKMatch) {
        activeGame = .online(OnlineMatchController(match: match, rules: settings.lastRules,
                                                   context: context, speed: settings.botSpeed))
    }
}

private struct IdentifiedController: Identifiable {
    let controller: UIViewController
    var id: ObjectIdentifier { ObjectIdentifier(controller) }
}

extension BotLevel {
    var symbol: String {
        switch self {
        case .easy: "tortoise.fill"
        case .normal: "hare.fill"
        case .pro: "crown.fill"
        }
    }

    var tagline: String {
        switch self {
        case .easy: String(localized: "Spielt nach Faustregeln")
        case .normal: String(localized: "Rechnet mögliche Verteilungen durch")
        case .pro: String(localized: "Liest Ansagen und stört gezielt")
        }
    }
}

/// Listenzeile: Symbol, Titel, Untertitel, runder Aktionsknopf.
/// `prominent` (gelb) nur für das, was jetzt wichtig ist, z. B. „Weiterspielen“.
struct MenuRow: View {
    let title: LocalizedStringKey
    var subtitle: String
    var detail: String?
    let icon: String
    let actionImage: String
    var isEnabled = true
    var prominent = false
    /// Teil einer gruppierten Fläche (ohne eigenen Rahmen).
    var grouped = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                IconBadge(systemImage: icon, size: 46, tint: prominent ? GemTable.accent : GemTable.text)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.app(19, .bold))
                        .foregroundStyle(GemTable.text)
                    Text(subtitle)
                        .font(.app(14, .medium))
                        .foregroundStyle(GemTable.textSecondary)
                        .lineLimit(2)
                    if let detail {
                        Text(detail)
                            .font(.app(12, .semibold))
                            .foregroundStyle(GemTable.textSecondary.opacity(0.8))
                    }
                }
                Spacer(minLength: 8)
                IconBadge(systemImage: actionImage, size: 48, prominent: prominent)
                    .amberShadow(prominent ? 0.3 : 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background {
                if !grouped {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(prominent ? GemTable.accent.opacity(0.05) : GemTable.controlFill)
                        .overlay(RoundedRectangle(cornerRadius: 20)
                            .strokeBorder(prominent ? GemTable.accent.opacity(0.6) : GemTable.hairline, lineWidth: prominent ? 1.5 : 1))
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.5)
    }
}

extension View {
    /// Mehrere Listenzeilen in einer Fläche mit Haarlinie.
    func groupedPanel() -> some View {
        background(GemTable.controlFill, in: .rect(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(GemTable.hairline, lineWidth: 1))
    }
}

/// Große Zahl mit Beschriftung darunter.
struct StatTile: View {
    let value: String
    let title: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.app(36, .heavy).monospacedDigit())
                .foregroundStyle(GemTable.text)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(title)
                .font(.app(14, .semibold))
                .foregroundStyle(GemTable.textSecondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 84, alignment: .leading)
        .panel(padding: 16)
        .accessibilityElement(children: .combine)
    }
}
