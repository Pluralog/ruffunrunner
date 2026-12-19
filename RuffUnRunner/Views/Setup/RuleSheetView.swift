import RuffEngine
import SwiftData
import SwiftUI

/// Alle Einstellungen aus dem Regelteil, mit „Standard“-Knopf und Preset-Speicherung.
struct RuleSheetView: View {
    @Binding var rules: RuleSet
    var playerCount: Int = 4

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \RulePreset.name) private var presets: [RulePreset]
    @State private var presetName = ""
    @State private var askName = false

    var body: some View {
        NavigationStack {
            Form {
                if !presets.isEmpty {
                    Section("Hausregeln") {
                        ForEach(presets) { preset in
                            Button {
                                rules = preset.rules
                            } label: {
                                HStack {
                                    Text(preset.name).foregroundStyle(GemTable.text)
                                    Spacer()
                                    if preset.rules == rules {
                                        Image(systemName: "checkmark").foregroundStyle(GemTable.accent)
                                    }
                                }
                            }
                        }
                        .onDelete { offsets in
                            offsets.map { presets[$0] }.forEach(context.delete)
                        }
                    }
                    .gemRow()
                }

                Section("Kartenverlauf") {
                    Picker("Verlauf", selection: $rules.progression) {
                        ForEach(RuleSet.Progression.allCases) { Text($0.label).tag($0) }
                    }
                    Text(rules.schedule(playerCount: playerCount).map(String.init).joined(separator: " "))
                        .font(.app(14, .medium).monospaced())
                        .foregroundStyle(GemTable.textSecondary)
                }
                .gemRow()

                Section("Karten & Trumpf") {
                    Picker("Kartenrang", selection: $rules.rankOrder) {
                        ForEach(RuleSet.RankOrder.allCases) { Text($0.label).tag($0) }
                    }
                    Picker("Trumpf", selection: $rules.trumpMode) {
                        ForEach(RuleSet.TrumpMode.allCases) { Text($0.label).tag($0) }
                    }
                    Picker("Bedienen", selection: $rules.followRule) {
                        ForEach(RuleSet.FollowRule.allCases) { Text($0.label).tag($0) }
                    }
                }
                .gemRow()

                Section {
                    Toggle("Sticheregel", isOn: $rules.forbidMatchingSum)
                        .tint(GemTable.accent)
                    Picker("Blinde Runde", selection: $rules.blindRounds) {
                        ForEach(RuleSet.BlindRounds.allCases) { Text($0.label).tag($0) }
                    }
                } header: {
                    Text("Ansagen")
                } footer: {
                    Text("Sticheregel: Die Summe aller Ansagen darf nicht der Zahl der Stiche entsprechen. Das trifft die letzte Person, die ansagt.")
                }
                .gemRow()

                Section("Wertung") {
                    Stepper("Treffer: \(rules.hitBase) Grundpunkte", value: $rules.hitBase, in: RuleSet.hitBaseRange)
                    Stepper("+ \(rules.pointsPerTrick) je Stich", value: $rules.pointsPerTrick, in: RuleSet.pointsPerTrickRange)
                    Picker("Daneben", selection: $rules.missScoring) {
                        ForEach(RuleSet.MissScoring.allCases) { Text($0.label).tag($0) }
                    }
                }
                .gemRow()

                Section {
                    Button("Als Hausregel speichern …") { askName = true }
                        .foregroundStyle(GemTable.accent)
                    Button("Auf Standard zurücksetzen", role: .destructive) { rules = .standard }
                        .disabled(rules == .standard)
                }
                .gemRow()
            }
            .themedList()
            .readableWidth()
            .font(.app(17, .medium))
            .tint(GemTable.textSecondary)
            .navigationTitle("Regeln")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }.fontWeight(.bold).tint(GemTable.accent)
                }
            }
            .alert("Hausregel speichern", isPresented: $askName) {
                TextField("z. B. Omas Regeln", text: $presetName)
                Button("Speichern") {
                    let name = presetName.trimmingCharacters(in: .whitespaces)
                    guard !name.isEmpty else { return }
                    context.insert(RulePreset(name: name, rules: rules))
                    presetName = ""
                }
                Button("Abbrechen", role: .cancel) {}
            }
        }
    }
}

/// Online-Partie: Warten auf Verbindung, dann Spieltisch.
struct OnlineGameView: View {
    let controller: OnlineMatchController
    let onExit: () -> Void

    var body: some View {
        if controller.latestView != nil {
            GameTableView(driver: controller, onExit: onExit)
        } else {
            ZStack {
                GemTableBackground()
                VStack(spacing: 20) {
                    ProgressView().tint(GemTable.accent).controlSize(.large)
                    Text(controller.statusMessage ?? String(localized: "Verbinde …"))
                        .font(.app(20, .bold))
                        .foregroundStyle(GemTable.text)
                        .multilineTextAlignment(.center)
                    Button("Abbrechen") {
                        controller.leave()
                        onExit()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .frame(maxWidth: 260)
                }
            }
        }
    }
}
