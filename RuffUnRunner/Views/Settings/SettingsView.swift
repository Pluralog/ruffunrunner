import RuffEngine
import SwiftUI

struct SettingsView: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        @Bindable var settings = settings
        Form {
            Section("Name") {
                TextField("Dein Name", text: $settings.playerName)
                    .foregroundStyle(GemTable.text)
            }
            .gemRow()

            Section {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                    ForEach(CardSetID.allCases) { set in
                        CardSetTile(set: set, isSelected: settings.cardSet == set) {
                            settings.cardSet = set
                        }
                    }
                }
                .padding(.vertical, 6)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            } header: {
                Text("Kartenset")
            } footer: {
                Text("Am Spiel ändert ein Set nichts, nur am Aussehen. Online sieht jede Person ihr eigenes Set.")
            }

            Section("Spiel") {
                Toggle("Haptisches Feedback", isOn: $settings.hapticsEnabled)
                    .tint(GemTable.accent)
                Picker("Tempo der Computergegner", selection: $settings.botSpeed) {
                    ForEach(BotSpeed.allCases) { Text($0.label).tag($0) }
                }
            }
            .gemRow()

            Section {
                LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–")
            }
            .gemRow()
        }
        .themedList()
        .readableWidth()
        .font(.app(17, .medium))
        .tint(GemTable.textSecondary)
        .navigationTitle("Einstellungen")
    }
}

/// Auswahlkachel mit Vorschau (Herz-Ass und Pik-König), Auswahl mit gelbem Ring.
private struct CardSetTile: View {
    let set: CardSetID
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18)
        Button(action: action) {
            VStack(spacing: 10) {
                HStack(spacing: -14) {
                    CardView(card: Card(.ace, of: .hearts), width: 50)
                        .rotationEffect(.degrees(-5))
                        .cardShadow(nil, scale: 0.4)
                    CardView(card: Card(.king, of: .spades), width: 50, isTrump: false)
                        .rotationEffect(.degrees(5))
                        .offset(y: 3)
                        .cardShadow(nil, scale: 0.4)
                }
                .environment(\.cardStyle, set.style)
                .padding(.top, 6)
                Text(set.label)
                    .font(.app(14, .bold))
                    .foregroundStyle(isSelected ? GemTable.accent : GemTable.text)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: 140)
            .padding(10)
            .background(isSelected ? GemTable.accent.opacity(0.06) : GemTable.controlFill, in: shape)
            .overlay(shape.strokeBorder(isSelected ? GemTable.accent : GemTable.hairline, lineWidth: isSelected ? 2 : 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(set.label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
