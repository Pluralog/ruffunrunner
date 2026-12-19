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

    enum Destination: Hashable {
        case block, statistics, settings
    }

    var body: some View {
        @Bindable var settings = settings
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 28) {
                    header

                    VStack(spacing: 28) {
                        if let saved = unfinished.first {
                            continueSection(saved)
                        }
                        computerSection
                        friendsSection
                        rulesSection
                        statisticsSection
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 32)
                }
            }
            .scrollIndicators(.hidden)
            .background(Theme.background.ignoresSafeArea())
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
            .environment(settings)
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
    }

    // MARK: Kopfbereich

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(.logoCard)
                .resizable()
                .scaledToFit()
                .frame(height: 64)
                .shadow(color: .black.opacity(0.25), radius: 4, y: 3)
                .accessibilityHidden(true)

            Text("Ruff un Runner")
                .font(.app(32, .heavy))
                .foregroundStyle(Theme.onYellow)
                .minimumScaleFactor(0.7)
                .lineLimit(1)

            Spacer()

            NavigationLink(value: Destination.settings) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.onYellow)
                    .frame(width: 52, height: 52)
                    .background(.white, in: .circle)
            }
            .accessibilityLabel("Einstellungen")
        }
        .padding(.horizontal, 20)
        .padding(.top, 70)
        .padding(.bottom, 24)
        .background(Theme.yellow)
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 28, bottomTrailingRadius: 28))
    }

    // MARK: Abschnitte

    private func continueSection(_ saved: SavedGame) -> some View {
        VStack(spacing: 12) {
            SectionTitle("Weiterspielen")
            MenuRow(title: saved.kind == .block ? "Block-Modus" : "Solo-Partie",
                    subtitle: saved.title,
                    detail: saved.updatedAt.formatted(.relative(presentation: .named)),
                    avatar: Avatar(name: "", colorIndex: 2, systemImage: saved.kind == .block ? "square.and.pencil" : "suit.spade.fill"),
                    actionImage: "play.fill") {
                resume(saved)
            }
        }
    }

    private var computerSection: some View {
        @Bindable var settings = settings
        return VStack(spacing: 12) {
            SectionTitle("Gegen Computer")
            VStack(alignment: .leading, spacing: 10) {
                Text("Personen am Tisch")
                    .font(.app(15, .medium))
                    .foregroundStyle(Theme.secondaryText)
                ChipPicker(values: Array(RuleSet.playerRange), selection: $settings.playerCount) { "\($0)" }
                Text(settings.playerCount <= 4 ? "32er-Blatt" : "52er-Blatt · große Variante")
                    .font(.app(13, .medium))
                    .foregroundStyle(Theme.secondaryText)
            }
            .panel()

            ForEach(BotLevel.allCases) { level in
                let games = records.filter { $0.mode == .solo && $0.botLevel == level }
                MenuRow(title: LocalizedStringKey(level.label),
                        subtitle: level.tagline,
                        detail: games.isEmpty ? String(localized: "Noch nicht gespielt")
                            : String(localized: "\(games.filter(\.won).count) von \(games.count) gewonnen"),
                        avatar: Avatar(name: level.label, colorIndex: level.colorIndex, systemImage: level.symbol),
                        actionImage: "play.fill") {
                    startSolo(level)
                }
            }
        }
    }

    private var friendsSection: some View {
        VStack(spacing: 12) {
            SectionTitle("Mit Freunden")
            MenuRow(title: "Online spielen",
                    subtitle: gameCenter.isAuthenticated
                        ? String(localized: "Über Game Center einladen")
                        : String(localized: "Braucht Game Center"),
                    avatar: Avatar(name: "", colorIndex: 1, systemImage: "person.3.fill"),
                    actionImage: "paperplane.fill",
                    isEnabled: gameCenter.isAuthenticated) {
                showMatchmaker = true
            }
            MenuRow(title: "Block-Modus",
                    subtitle: String(localized: "Echte Karten am Tisch, die App rechnet"),
                    avatar: Avatar(name: "", colorIndex: 5, systemImage: "square.and.pencil"),
                    actionImage: "chevron.right") {
                path.append(Destination.block)
            }
        }
    }

    private var rulesSection: some View {
        VStack(spacing: 12) {
            SectionTitle("Regeln")
            MenuRow(title: LocalizedStringKey(presetName),
                    subtitle: rulesSummary,
                    avatar: Avatar(name: "", colorIndex: 4, systemImage: "slider.horizontal.3"),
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
                    .font(.app(17, .semibold))
                    .foregroundStyle(Theme.yellow)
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

    var colorIndex: Int {
        switch self {
        case .easy: 5
        case .normal: 2
        case .pro: 0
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

/// Listenzeile: Avatar, Titel, Untertitel, runder Aktionsknopf.
struct MenuRow: View {
    let title: LocalizedStringKey
    var subtitle: String
    var detail: String?
    let avatar: Avatar
    let actionImage: String
    var isEnabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                avatar
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.app(22, .semibold))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.app(15, .medium))
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(2)
                    if let detail {
                        Text(detail)
                            .font(.app(13, .medium))
                            .foregroundStyle(Theme.secondaryText.opacity(0.8))
                    }
                }
                Spacer(minLength: 8)
                Image(systemName: actionImage)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(Theme.onYellow)
                    .frame(width: 58, height: 58)
                    .background(Theme.yellow, in: .circle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .panel(padding: 14)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.5)
    }
}

/// Große Zahl mit Beschriftung darunter.
struct StatTile: View {
    let value: String
    let title: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(value)
                .font(.app(40, .bold).monospacedDigit())
                .foregroundStyle(.white)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(title)
                .font(.app(16, .medium))
                .foregroundStyle(Theme.secondaryText)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
        .panel(padding: 18)
        .accessibilityElement(children: .combine)
    }
}
