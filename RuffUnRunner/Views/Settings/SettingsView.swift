import RuffEngine
import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section("Name") {
                TextField("Dein Name", text: $settings.playerName)
            }
            .listRowBackground(Theme.panel)

            Section {
                ForEach(CardSetID.allCases) { set in
                    Button {
                        settings.cardSet = set
                    } label: {
                        HStack(spacing: 12) {
                            HStack(spacing: -22) {
                                ForEach([Card(.ace, of: .clubs), Card(.queen, of: .hearts), Card(.ten, of: .spades), Card(.nine, of: .diamonds)]) {
                                    CardView(card: $0, width: 40)
                                }
                            }
                            .environment(\.cardStyle, set.style(for: .piquet32))
                            VStack(alignment: .leading) {
                                Text(set.label).foregroundStyle(.primary)
                                Text(set.subtitle).font(.app(13, .medium)).foregroundStyle(Theme.secondaryText)
                            }
                            Spacer()
                            if settings.cardSet == set {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.yellow)
                            }
                        }
                    }
                    .accessibilityAddTraits(settings.cardSet == set ? .isSelected : [])
                }
            } header: {
                Text("Kartenset")
            } footer: {
                Text("Am Spiel ändert ein Set nichts, nur am Aussehen. Online sieht jede Person ihr eigenes Set.")
            }

            Section("Kartenrücken & Tisch") {
                Picker("Kartenrücken", selection: $settings.cardBack) {
                    ForEach(CardBackStyle.allCases) { Text($0.label).tag($0) }
                }
                Picker("Tisch", selection: $settings.table) {
                    ForEach(TableStyle.allCases) { Text($0.label).tag($0) }
                }
                HStack {
                    Spacer()
                    CardView(card: nil, width: 54)
                        .environment(\.cardBack, settings.cardBack)
                    Spacer()
                }
                .padding(.vertical, 8)
                .background(settings.table.background, in: .rect(cornerRadius: 10))
            }

            Section("Spiel") {
                Toggle("Haptisches Feedback", isOn: $settings.hapticsEnabled)
                Picker("Tempo der Computergegner", selection: $settings.botSpeed) {
                    ForEach(BotSpeed.allCases) { Text($0.label).tag($0) }
                }
            }

            Section {
                LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–")
            }
        }
        .themedList()
        .font(.app(17, .medium))
        .navigationTitle("Einstellungen")
    }
}
