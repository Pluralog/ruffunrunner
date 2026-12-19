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
                    HStack(spacing: 12) {
                        StoneView(gem: Gem(colorIndex: index), size: 26)
                        TextField("Person \(index + 1)", text: $names[index])
                            .textContentType(.name)
                    }
                }
            }
            .gemRow()
            Section {
                Picker("Erster Geber", selection: $firstDealer) {
                    ForEach(names.indices, id: \.self) { Text(displayName($0)).tag($0) }
                }
            } footer: {
                Text("Reihenfolge im Uhrzeigersinn. Der Geber wechselt nach jeder Runde.")
            }
            .gemRow()
            Section("Regeln") {
                Button("Regeln anpassen …") { showRules = true }
                    .foregroundStyle(GemTable.text)
            }
            .gemRow()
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
        .readableWidth()
        .font(.app(17, .medium))
        .tint(GemTable.textSecondary)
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
            HStack(spacing: 10) {
                TrumpSymbol(suit: drawnTrump.suit, size: 26)
                Text("Trumpf ausgelost: \(style.naming.suitName(drawnTrump.suit))")
                    .font(.app(15, .bold))
                    .foregroundStyle(GemTable.text)
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Label("Keine Karte übrig – Trumpf wird ausgelost", systemImage: "dice")
                    .font(.app(14, .semibold))
                    .foregroundStyle(GemTable.textSecondary)
                Button("Trumpf auslosen") {
                    drawnTrump = (sheet.roundIndex, Suit.allCases.randomElement()!)
                }
                .buttonStyle(SecondaryButtonStyle(height: 44))
            }
        }
    }

    private var entryForm: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Runde \(sheet.roundIndex + 1) von \(sheet.schedule.count) · \(sheet.cardsThisRound) \(sheet.cardsThisRound == 1 ? "Karte" : "Karten")")
                        .font(.app(18, .heavy))
                        .foregroundStyle(GemTable.text)
                    RoundMountain(schedule: sheet.schedule, current: sheet.roundIndex, maxWidth: 200)
                        .padding(.vertical, 2)
                    HStack(spacing: 8) {
                        StoneView(gem: Gem(colorIndex: sheet.dealer), size: 20, shadow: false)
                        Text("\(model.names[sheet.dealer]) gibt")
                            .font(.app(14, .semibold))
                            .foregroundStyle(GemTable.text)
                        Plaque(text: String(localized: "gibt"))
                    }
                    if sheet.isBlindRound {
                        Label("Blinde Runde: Karte an die Stirn – nur die anderen sehen sie!", systemImage: "eye.slash")
                            .font(.app(14, .semibold))
                            .foregroundStyle(GemTable.accent)
                    }
                    if !sheet.hasTrump {
                        Label("Diese Runde ohne Trumpf", systemImage: "nosign")
                            .font(.app(14, .semibold))
                            .foregroundStyle(GemTable.textSecondary)
                    } else if sheet.needsTrumpDraw {
                        trumpDraw
                    }
                }
                totalsRow
            }
            .gemRow()

            Section {
                ForEach(sheet.biddingOrder, id: \.self) { seat in
                    let forbidden = seat == sheet.dealer ? sheet.forbiddenBidForDealer : nil
                    NumberRow(name: model.names[seat], seat: seat, range: 0...sheet.cardsThisRound,
                              disabled: forbidden, selection: $model.sheet.bids[seat])
                }
            } header: {
                Text("Ansagen")
            } footer: {
                VStack(alignment: .leading) {
                    Text("\(sheet.bidSum) von \(sheet.cardsThisRound) angesagt")
                    if let forbidden = sheet.forbiddenBidForDealer {
                        Text("Sticheregel: \(model.names[sheet.dealer]) darf nicht \(forbidden) sagen.")
                            .foregroundStyle(GemTable.danger)
                    }
                }
            }
            .gemRow()

            Section {
                ForEach(sheet.biddingOrder, id: \.self) { seat in
                    NumberRow(name: model.names[seat], seat: seat, range: 0...sheet.cardsThisRound,
                              disabled: nil, selection: $model.sheet.tricks[seat])
                }
            } header: {
                Text("Stiche")
            } footer: {
                Text("\(sheet.trickSum) von \(sheet.cardsThisRound) Stichen eingetragen")
            }
            .gemRow()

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
        .readableWidth(760)
        .font(.app(17, .medium))
        .sensoryFeedback(.success, trigger: sheet.results.count)
    }

    private var totalsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(model.names.indices, id: \.self) { seat in
                    HStack(spacing: 6) {
                        StoneView(gem: Gem(colorIndex: seat), size: 18, shadow: false)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(model.names[seat]).font(.app(11, .semibold)).foregroundStyle(GemTable.textSecondary).lineLimit(1)
                            Text("\(sheet.totals[seat])").font(.app(16, .heavy).monospacedDigit()).foregroundStyle(GemTable.text)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(GemTable.hairline, lineWidth: 1))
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
    let seat: Int
    let range: ClosedRange<Int>
    let disabled: Int?
    @Binding var selection: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                StoneView(gem: Gem(colorIndex: seat), size: 18, shadow: false)
                Text(name).font(.app(14, .semibold)).foregroundStyle(GemTable.text)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(range, id: \.self) { value in
                        let isDisabled = value == disabled
                        Button {
                            selection = selection == value ? nil : value
                        } label: {
                            let selected = selection == value
                            Text("\(value)")
                                .font(.app(17, .heavy).monospacedDigit())
                                .strikethrough(isDisabled, color: GemTable.danger)
                                .frame(width: 44, height: 44)
                                .background(selected ? GemTable.accent : GemTable.controlFill, in: .rect(cornerRadius: 13))
                                .overlay(RoundedRectangle(cornerRadius: 13)
                                    .strokeBorder(selected ? .clear : GemTable.controlBorder, lineWidth: 1.5))
                                .foregroundStyle(selected ? GemTable.onAccent : GemTable.text)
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
