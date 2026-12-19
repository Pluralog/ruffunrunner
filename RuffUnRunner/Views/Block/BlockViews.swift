import RuffEngine
import SwiftData
import SwiftUI

struct BlockSetupView: View {
    let onStart: (ActiveGame) -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var context

    @State private var names: [String] = ["", "", "", ""]
    @State private var firstDealer = 0
    @State private var rules: RuleSet = .standard
    @State private var showRules = false

    var body: some View {
        Form {
            Section("Personen") {
                Picker("Anzahl", selection: Binding(
                    get: { names.count },
                    set: { count in
                        names = Array(names.prefix(count)) + Array(repeating: "", count: max(0, count - names.count))
                        firstDealer = min(firstDealer, count - 1)
                    }
                )) {
                    ForEach(RuleSet.playerRange, id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.segmented)

                ForEach(names.indices, id: \.self) { index in
                    TextField("Person \(index + 1)", text: $names[index])
                        .textContentType(.name)
                }
            }
            Section {
                Picker("Erster Geber", selection: $firstDealer) {
                    ForEach(names.indices, id: \.self) { Text(displayName($0)).tag($0) }
                }
            } footer: {
                Text("Reihenfolge im Uhrzeigersinn. Der Geber wechselt nach jeder Runde.")
            }
            Section("Regeln") {
                Button("Regeln anpassen …") { showRules = true }
            }
            Section {
                Button("Block starten") {
                    let model = BlockGameModel.newGame(
                        names: names.indices.map(displayName), rules: rules, firstDealer: firstDealer, context: context
                    )
                    onStart(.block(model))
                }
                .buttonStyle(PrimaryButtonStyle())
                .listRowBackground(Color.clear)
            }
        }
        .themedList()
        .font(.app(17, .medium))
        .navigationTitle("Block-Modus")
        .onAppear {
            rules = settings.lastRules
            if names[0].isEmpty { names[0] = settings.playerName }
        }
        .sheet(isPresented: $showRules) {
            RuleSheetView(rules: $rules, playerCount: names.count)
        }
    }

    private func displayName(_ index: Int) -> String {
        let trimmed = names[index].trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? String(localized: "Person \(index + 1)") : trimmed
    }
}

/// Ansagen und Stiche antippen, Punkte rechnen sich selbst.
struct BlockModeView: View {
    @Bindable var model: BlockGameModel
    let onExit: () -> Void

    @State private var showScorePad = false
    @State private var drawnTrump: (round: Int, suit: Suit)?
    @Environment(\.cardStyle) private var style

    private var sheet: ScoreSheet { model.sheet }

    var body: some View {
        NavigationStack {
            Group {
                if sheet.isFinished {
                    FinalStandingsView(names: model.names, results: sheet.results, onDone: onExit)
                } else {
                    entryForm
                }
            }
            .navigationTitle("Block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Schließen", action: onExit)
                }
                ToolbarItemGroup(placement: .primaryAction) {
                    Button {
                        model.sheet.undoLastRound()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                    }
                    .disabled(sheet.results.isEmpty)
                    .accessibilityLabel("Letzte Runde korrigieren")

                    Button {
                        showScorePad = true
                    } label: {
                        Image(systemName: "list.number")
                    }
                    .accessibilityLabel("Punkteblock")
                }
            }
            .sheet(isPresented: $showScorePad) {
                ScorePadView(names: model.names, results: sheet.results, schedule: sheet.schedule,
                             currentBids: sheet.bids, currentRound: sheet.roundIndex)
                    .presentationDetents([.medium, .large])
            }
        }
    }

    /// Keine Karte übrig zum Aufdecken: Die App lost die Trumpffarbe aus.
    @ViewBuilder private var trumpDraw: some View {
        if let drawnTrump, drawnTrump.round == sheet.roundIndex {
            Label("Trumpf ausgelost: \(style.naming.suitName(drawnTrump.suit))", systemImage: "dice.fill")
                .font(.subheadline.bold())
                .foregroundStyle(Theme.yellow)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Label("Keine Karte übrig – Trumpf wird ausgelost", systemImage: "dice")
                    .font(.subheadline)
                Button("Trumpf auslosen") {
                    drawnTrump = (sheet.roundIndex, Suit.allCases.randomElement()!)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.yellow)
                .foregroundStyle(Theme.onYellow)
            }
        }
    }

    private var entryForm: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Runde \(sheet.roundIndex + 1) von \(sheet.schedule.count) · \(sheet.cardsThisRound) \(sheet.cardsThisRound == 1 ? "Karte" : "Karten")")
                        .font(.headline)
                    Label("\(model.names[sheet.dealer]) gibt", systemImage: "hand.raised.fill")
                        .font(.subheadline)
                    if sheet.isBlindRound {
                        Label("Blinde Runde: Karte an die Stirn – nur die anderen sehen sie!", systemImage: "eye.slash")
                            .font(.subheadline)
                            .foregroundStyle(.purple)
                    }
                    if !sheet.hasTrump {
                        Label("Diese Runde ohne Trumpf", systemImage: "nosign")
                            .font(.subheadline)
                            .foregroundStyle(.indigo)
                    } else if sheet.needsTrumpDraw {
                        trumpDraw
                    }
                }
                totalsRow
            }

            Section {
                ForEach(sheet.biddingOrder, id: \.self) { seat in
                    let forbidden = seat == sheet.dealer ? sheet.forbiddenBidForDealer : nil
                    NumberRow(name: model.names[seat], range: 0...sheet.cardsThisRound,
                              disabled: forbidden, selection: $model.sheet.bids[seat])
                }
            } header: {
                Text("Ansagen")
            } footer: {
                VStack(alignment: .leading) {
                    Text("\(sheet.bidSum) von \(sheet.cardsThisRound) angesagt")
                    if let forbidden = sheet.forbiddenBidForDealer {
                        Text("Sticheregel: \(model.names[sheet.dealer]) darf nicht \(forbidden) sagen.")
                            .foregroundStyle(.orange)
                    }
                }
            }

            Section {
                ForEach(sheet.biddingOrder, id: \.self) { seat in
                    NumberRow(name: model.names[seat], range: 0...sheet.cardsThisRound,
                              disabled: nil, selection: $model.sheet.tricks[seat])
                }
            } header: {
                Text("Stiche")
            } footer: {
                Text("\(sheet.trickSum) von \(sheet.cardsThisRound) Stichen eingetragen")
            }

            Section {
                Button("Runde abschließen") {
                    _ = model.commitRound()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(sheet.validate() != nil)
                .listRowBackground(Color.clear)
            } footer: {
                if let error = sheet.validate() {
                    Text(errorText(error))
                }
            }
        }
        .themedList()
        .font(.app(17, .medium))
        .sensoryFeedback(.success, trigger: sheet.results.count)
    }

    private var totalsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(model.names.indices, id: \.self) { seat in
                    VStack(spacing: 2) {
                        Text(model.names[seat]).font(.caption).lineLimit(1)
                        Text("\(sheet.totals[seat])").font(.headline.monospacedDigit())
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Theme.raised, in: .rect(cornerRadius: 12))
                }
            }
        }
    }

    private func errorText(_ error: ScoreSheet.EntryError) -> String {
        switch error {
        case .finished: String(localized: "Partie beendet.")
        case let .missingBid(seat): String(localized: "Ansage von \(model.names[seat]) fehlt.")
        case let .forbiddenBid(seat, value): String(localized: "\(model.names[seat]) darf wegen der Sticheregel nicht \(value) sagen.")
        case let .missingTricks(seat): String(localized: "Stiche von \(model.names[seat]) fehlen.")
        case let .trickSumMismatch(expected, actual): String(localized: "\(actual) Stiche eingetragen, es müssen \(expected) sein.")
        }
    }
}

/// Zahlen antippen statt tippen.
private struct NumberRow: View {
    let name: String
    let range: ClosedRange<Int>
    let disabled: Int?
    @Binding var selection: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(name).font(.subheadline.weight(.medium))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(range, id: \.self) { value in
                        let isDisabled = value == disabled
                        Button {
                            selection = selection == value ? nil : value
                        } label: {
                            Text("\(value)")
                                .font(.body.monospacedDigit().weight(.semibold))
                                .strikethrough(isDisabled)
                                .frame(width: 44, height: 44)
                                .background(selection == value ? Theme.yellow : Theme.raised, in: .circle)
                                .foregroundStyle(selection == value ? Theme.onYellow : .white)
                        }
                        .buttonStyle(.plain)
                        .disabled(isDisabled)
                        .opacity(isDisabled ? 0.3 : 1)
                        .accessibilityLabel("\(name): \(value)")
                        .accessibilityAddTraits(selection == value ? .isSelected : [])
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }
}
