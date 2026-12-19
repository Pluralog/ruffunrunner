import RuffEngine
import SwiftUI

// MARK: - Hilfen

extension PlayerView {
    var isLivePhase: Bool { [.choosingTrump, .bidding, .playing].contains(phase) }

    func isActive(_ seat: Int) -> Bool { currentPlayer == seat && isLivePhase }

    /// Reihenfolge beim Ansagen: links vom Geber beginnend, Geber zuletzt.
    var biddingOrder: [Int] { (1...playerCount).map { seat(after: dealer, by: $0) } }

    /// Wer im laufenden Stich gerade vorn liegt.
    var leadingSeat: Int? { rules.winningPlay(of: currentTrick, trump: trump)?.seat }
}

// MARK: - Stich-Meter

/// Ein Punkt pro angesagtem Stich, gemachte Stiche füllen ihn. Daneben „gemacht / angesagt“.
struct TrickMeter: View {
    let gem: Gem
    let bid: Int
    let tricks: Int
    var pipSize: CGFloat = 11
    var showsNumbers = true
    var numberSize: CGFloat = 12

    var body: some View {
        HStack(spacing: 5) {
            if bid == 0 {
                Plaque(text: "NULL", style: .null)
            }
            HStack(spacing: pipSize * 0.3) {
                ForEach(0..<max(bid, tricks), id: \.self) { index in
                    GemPip(gem: gem, filled: index < tricks && index < bid, over: index >= bid, size: pipSize)
                        .transition(.scale(scale: 0.1).combined(with: .opacity))
                }
            }
            if showsNumbers {
                Text("\(tricks) / \(bid)")
                    .font(.app(numberSize, .bold).monospacedDigit())
                    .foregroundStyle(color)
                    .contentTransition(.numericText())
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.55), value: tricks)
    }

    private var color: Color {
        if tricks > bid { return GemTable.danger }
        if tricks == bid { return GemTable.success }
        return GemTable.textSecondary
    }
}

// MARK: - Platz eines Mitspielers

struct SeatView: View {
    let view: PlayerView
    let seat: Int
    let name: String
    let layout: TableLayout

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cardStyle) private var style
    @State private var pulse = false
    @State private var showPlusOne = false

    private var gem: Gem { Gem(colorIndex: seat) }
    private var active: Bool { view.isActive(seat) }
    /// Blinde Runde: sichtbare Karte zur Tischmitte hin, damit sie nicht aus dem Bild ragt.
    private var cardOnRight: Bool {
        (layout.seatPoints[seat]?.x ?? layout.center.x) < layout.center.x - 1
    }
    private var waitingToBid: Bool { view.phase == .bidding && view.bids[seat] == nil && !active }

    var body: some View {
        VStack(spacing: 3) {
            ZStack {
                if active {
                    Circle()
                        .fill(GemTable.accent.opacity(0.25))
                        .frame(width: layout.stoneSize * 1.2, height: layout.stoneSize * 1.2)
                        .blur(radius: 12)
                        .scaleEffect(pulse ? 1.15 : 0.9)
                        .opacity(pulse ? 1 : 0.7)
                }
                StoneView(gem: gem, size: layout.stoneSize)
            }
            .frame(width: layout.stoneSize, height: layout.stoneSize)
            .overlay(alignment: .topTrailing) {
                if seat == view.dealer {
                    Plaque(text: String(localized: "gibt")).offset(x: 14, y: -6)
                }
            }
            .overlay(alignment: .topLeading) {
                if showPlusOne {
                    Plaque(text: "+1").offset(x: -18, y: -4).transition(.scale.combined(with: .opacity))
                }
            }
            .overlay(alignment: cardOnRight ? .trailing : .leading) {
                if let visible = view.visibleHands[seat]?.first {
                    CardView(card: visible, width: layout.stoneSize * 0.62)
                        .cardShadow(gem, scale: 0.4)
                        .offset(x: (cardOnRight ? 1 : -1) * layout.stoneSize * 0.75)
                }
            }

            Text(name)
                .font(.app(layout.nameSize, .bold))
                .foregroundStyle(active ? GemTable.accent : GemTable.text)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .truncationMode(.tail)
                .dynamicTypeSize(...DynamicTypeSize.xLarge)

            status
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .frame(height: 18)
        }
        .frame(width: layout.seatWidth)
        .opacity(waitingToBid ? 0.6 : 1)
        .animation(.snappy, value: active)
        .onAppear(perform: startPulse)
        .onChange(of: active) { startPulse() }
        .onChange(of: view.tricksWon[seat]) { old, new in
            guard new > old else { return }
            withAnimation(.spring(duration: 0.3)) { showPlusOne = true }
            Task {
                try? await Task.sleep(for: .milliseconds(900))
                withAnimation(.easeOut(duration: 0.3)) { showPlusOne = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var status: some View {
        if view.phase == .bidding || (view.phase == .choosingTrump) {
            if let bid = view.bids[seat] {
                Plaque(text: String(localized: "sagt \(bid)"), style: .light)
            } else {
                Text(waitingText)
                    .font(.app(11, .semibold))
                    .foregroundStyle(GemTable.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .overlay(Capsule().strokeBorder(GemTable.controlBorder, style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
                    .fixedSize()
            }
        } else if let bid = view.bids[seat] {
            TrickMeter(gem: gem, bid: bid, tricks: view.tricksWon[seat])
        }
    }

    private var waitingText: String {
        if active { return String(localized: "sagt an …") }
        if seat == view.dealer { return String(localized: "sagt zuletzt") }
        let order = view.biddingOrder
        if let mine = order.firstIndex(of: view.seat), let theirs = order.firstIndex(of: seat), theirs > mine {
            return String(localized: "nach dir")
        }
        return String(localized: "wartet")
    }

    private func startPulse() {
        guard active, !reduceMotion else {
            pulse = false
            return
        }
        pulse = false
        withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { pulse = true }
    }

    private var accessibilityText: String {
        var parts = [name, gem.name]
        if seat == view.dealer { parts.append(String(localized: "gibt")) }
        if let bid = view.bids[seat] {
            parts.append(String(localized: "sagt \(bid)"))
            if view.phase == .playing || view.phase == .roundOver {
                let won = view.tricksWon[seat]
                parts.append(won == 1 ? String(localized: "1 Stich gemacht") : String(localized: "\(won) Stiche gemacht"))
            }
        }
        if let visible = view.visibleHands[seat]?.first {
            parts.append(String(localized: "Karte: \(style.naming.cardName(visible))"))
        }
        if active { parts.append(String(localized: "am Zug")) }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Kartenplatz

/// Leerer Platz: gestrichelt in der Steinfarbe der Person.
struct CardSlot: View {
    let gem: Gem
    let width: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .strokeBorder(gem.glow.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            .frame(width: width, height: width * CardView.aspectRatio)
            .accessibilityHidden(true)
    }
}

// MARK: - Info-Leiste

/// Rundenfortschritt als Berg: ein Balken pro Runde, Höhe nach Kartenzahl.
struct RoundMountain: View {
    let schedule: [Int]
    let current: Int
    var maxWidth: CGFloat = 120

    var body: some View {
        let count = max(schedule.count, 1)
        let gap: CGFloat = count > 24 ? 1 : 2
        let barWidth = min(6, (maxWidth - gap * CGFloat(count - 1)) / CGFloat(count))
        let maxCards = CGFloat(schedule.max() ?? 1)
        let factor = min(3, 28 / maxCards)
        HStack(alignment: .bottom, spacing: gap) {
            ForEach(Array(schedule.enumerated()), id: \.offset) { index, cards in
                UnevenRoundedRectangle(topLeadingRadius: barWidth / 2, topTrailingRadius: barWidth / 2)
                    .fill(color(index))
                    .frame(width: barWidth, height: CGFloat(cards) * factor + 2)
            }
        }
        .frame(height: maxCards * factor + 2, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func color(_ index: Int) -> Color {
        if index == current { return GemTable.accent }
        return GemTable.text.opacity(index < current ? 0.55 : 0.16)
    }
}

struct TrumpCell: View {
    let view: PlayerView
    var symbolSize: CGFloat = 30

    @Environment(\.cardStyle) private var style

    var body: some View {
        HStack(spacing: 8) {
            if let trump = view.trump {
                TrumpSymbol(suit: trump, size: symbolSize)
                VStack(alignment: .leading, spacing: 0) {
                    Text(view.isTrumpDrawn ? "Trumpf · gelost" : "Trumpf")
                        .font(.app(11, .semibold))
                        .foregroundStyle(GemTable.textSecondary)
                    Text(style.naming.suitName(trump))
                        .font(.app(16, .heavy))
                        .foregroundStyle(GemTable.text)
                }
            } else if view.phase == .choosingTrump {
                Text("Trumpf wird gewählt")
                    .font(.app(12, .semibold))
                    .foregroundStyle(GemTable.textSecondary)
            } else {
                Text("Kein Trumpf")
                    .font(.app(15, .heavy))
                    .foregroundStyle(GemTable.text)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(view.trump.map {
            view.isTrumpDrawn ? String(localized: "Trumpf ausgelost: \(style.naming.suitName($0))")
                : String(localized: "Trumpf: \(style.naming.suitName($0))")
        } ?? String(localized: "Kein Trumpf"))
    }
}

/// „Summe / Karten angesagt“ und darunter, was das bedeutet.
struct BalanceCell: View {
    let view: PlayerView
    var alignment: HorizontalAlignment = .trailing

    var body: some View {
        VStack(alignment: alignment, spacing: 1) {
            Text("\(view.bidSum) / \(view.cardsThisRound) angesagt")
                .font(.app(15, .heavy).monospacedDigit())
                .foregroundStyle(GemTable.text)
                .contentTransition(.numericText())
            if let (text, color) = detail {
                Text(text)
                    .font(.app(12, .bold))
                    .foregroundStyle(color)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .combine)
    }

    private var detail: (String, Color)? {
        guard view.phase != .choosingTrump else { return nil }
        let missing = view.bids.filter { $0 == nil }.count
        if view.phase == .bidding, missing > 0 {
            return (missing == 1 ? String(localized: "1 sagt noch an") : String(localized: "\(missing) sagen noch an"),
                    GemTable.textSecondary)
        }
        let diff = view.cardsThisRound - view.bidSum
        if diff > 0 {
            return (diff == 1 ? String(localized: "1 Stich übrig") : String(localized: "\(diff) Stiche übrig"), GemTable.accent)
        }
        if diff < 0 {
            return (-diff == 1 ? String(localized: "1 Stich fehlt") : String(localized: "\(-diff) Stiche fehlen"), GemTable.danger)
        }
        return (String(localized: "geht genau auf"), GemTable.textSecondary)
    }
}

/// Hochformat: Berg · Trumpf · Bilanz, mit Haarlinien oben und unten.
struct InfoBar: View {
    let view: PlayerView

    var body: some View {
        VStack(spacing: 0) {
            Hairline()
            HStack(spacing: 0) {
                VStack(spacing: 3) {
                    RoundMountain(schedule: view.schedule, current: view.roundIndex, maxWidth: 112)
                    Text(view.cardsThisRound == 1 ? "1 Karte" : "\(view.cardsThisRound) Karten")
                        .font(.app(11, .bold))
                        .foregroundStyle(GemTable.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Runde \(view.roundIndex + 1) von \(view.roundCount), \(view.cardsThisRound) Karten")

                TrumpCell(view: view)
                    .frame(maxWidth: .infinity)
                BalanceCell(view: view)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(height: 56)
            Hairline()
        }
    }
}

// MARK: - Du-Leiste

/// Dein Stand: Stein, „Du“, Stich-Meter, rechts „gemacht / angesagt“.
struct MySeatBar: View {
    let view: PlayerView
    /// Querformat: senkrechte Box mit Statuszeile.
    var compact = false
    var statusTitle: String?
    var statusDetail: String?

    private var gem: Gem { Gem(colorIndex: view.seat) }
    private var active: Bool { view.isActive(view.seat) }
    private var tricks: Int { view.tricksWon[view.seat] }

    var body: some View {
        Group {
            if compact { box } else { bar }
        }
        .accessibilityElement(children: .combine)
    }

    private var radius: CGFloat { compact ? 18 : 20 }

    private var bar: some View {
        HStack(spacing: 12) {
            stone(size: 40)
            VStack(alignment: .leading, spacing: 4) {
                Text("Du").font(.app(17, .heavy)).foregroundStyle(active ? GemTable.accent : GemTable.text)
                if let bid = view.myBid {
                    TrickMeter(gem: gem, bid: bid, tricks: tricks, pipSize: 14, showsNumbers: false)
                }
            }
            Spacer(minLength: 8)
            score
        }
        .padding(.horizontal, 16)
        .frame(height: 62)
        .background(surface)
    }

    private var box: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                stone(size: 36)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Du").font(.app(16, .heavy)).foregroundStyle(active ? GemTable.accent : GemTable.text)
                    if let bid = view.myBid {
                        TrickMeter(gem: gem, bid: bid, tricks: tricks, pipSize: 12, showsNumbers: false)
                    }
                }
                Spacer(minLength: 4)
                score
            }
            VStack(alignment: .leading, spacing: 2) {
                if let statusTitle {
                    Text(statusTitle)
                        .font(.app(15, .heavy))
                        .foregroundStyle(view.isMyTurn ? GemTable.accent : GemTable.text)
                }
                if let statusDetail {
                    Text(statusDetail)
                        .font(.app(12, .semibold))
                        .foregroundStyle(GemTable.textSecondary)
                }
            }
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            // Immer gleich hoch, auch ohne Status – die Box springt nicht.
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44, alignment: .topLeading)
        }
        .padding(12)
        .background(surface)
    }

    private func stone(size: CGFloat) -> some View {
        StoneView(gem: gem, size: size)
            .overlay(alignment: .top) {
                if view.seat == view.dealer {
                    Plaque(text: String(localized: "gibt")).offset(y: -10)
                }
            }
    }

    @ViewBuilder
    private var score: some View {
        VStack(alignment: .trailing, spacing: 0) {
            if let bid = view.myBid {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text("\(tricks)").font(.app(compact ? 24 : 28, .heavy).monospacedDigit())
                        .foregroundStyle(GemTable.text)
                        .contentTransition(.numericText())
                    Text("/ \(bid)").font(.app(compact ? 14 : 16, .bold).monospacedDigit()).foregroundStyle(GemTable.textSecondary)
                }
                .fixedSize()
                if !compact {
                    Text(remainingText(bid: bid))
                        .font(.app(12, .semibold))
                        .foregroundStyle(remainingColor(bid: bid))
                }
            } else if !compact {
                Text(view.phase == .bidding ? "Ansage offen" : "Noch keine Ansage")
                    .font(.app(13, .semibold))
                    .foregroundStyle(GemTable.textSecondary)
            }
        }
        .animation(.snappy, value: tricks)
    }

    private func remainingText(bid: Int) -> String {
        if tricks == bid { return String(localized: "erfüllt") }
        if tricks > bid {
            let over = tricks - bid
            return over == 1 ? String(localized: "1 Stich zu viel") : String(localized: "\(over) Stiche zu viel")
        }
        let left = bid - tricks
        return left == 1 ? String(localized: "noch 1 Stich") : String(localized: "noch \(left) Stiche")
    }

    private func remainingColor(bid: Int) -> Color {
        if tricks == bid { return GemTable.success }
        if tricks > bid { return GemTable.danger }
        return GemTable.textSecondary
    }

    private var surface: some View {
        RoundedRectangle(cornerRadius: radius)
            .fill(active ? GemTable.accent.opacity(0.05) : GemTable.controlFill)
            .overlay(RoundedRectangle(cornerRadius: radius)
                .strokeBorder(active ? GemTable.accent.opacity(0.6) : GemTable.hairline, lineWidth: 1.5))
            .shadow(color: GemTable.amberShadow.opacity(active ? 0.2 : 0), radius: 13, x: 10, y: 14)
    }
}

// MARK: - Statuszeile

/// Was gerade passiert: Titel und Hinweis. Wird im Hochformat als Zeile, im Querformat in der Du-Box gezeigt.
struct TableStatus {
    let title: String
    var detail: String?
    /// Name in Steinfarbe („Jakob nimmt den Stich“).
    var highlightGem: Gem?
    var isMine = false

    @MainActor
    static func make(view: PlayerView, names: [String], decidedTrick: Trick?, message: String?, style: CardStyle) -> TableStatus? {
        let naming = style.naming
        if let trick = decidedTrick {
            let winner = trick.winner
            let card = trick.plays.first { $0.seat == winner }?.card
            let detail = card.map { String(localized: "\(naming.suitName($0.suit))-\(naming.rankName($0.rank)) ist die höchste Karte") }
            if winner == view.seat {
                return TableStatus(title: String(localized: "Du nimmst den Stich"), detail: detail, isMine: true)
            }
            return TableStatus(title: String(localized: "\(names[winner]) nimmt den Stich"), detail: detail,
                               highlightGem: Gem(colorIndex: winner))
        }
        guard view.isLivePhase else { return nil }

        var extra: String?
        if let message {
            extra = message
        } else if view.phase == .bidding, view.isTrumpDrawn, let trump = view.trump {
            extra = String(localized: "Keine Karte übrig – \(naming.suitName(trump)) ist Trumpf (gelost)")
        } else if view.isBlindRound {
            extra = String(localized: "Blinde Runde · deine Karte ist verdeckt")
        }

        if view.isMyTurn {
            switch view.phase {
            case .choosingTrump:
                return TableStatus(title: String(localized: "Du wählst Trumpf"), detail: extra, isMine: true)
            case .bidding:
                return TableStatus(title: String(localized: "Deine Ansage"), detail: extra, isMine: true)
            default:
                return TableStatus(title: view.leadSuit == nil ? String(localized: "Du spielst aus") : String(localized: "Du bist dran"),
                                   detail: extra ?? playHint(view, naming: naming), isMine: true)
            }
        }
        let name = names[view.currentPlayer]
        let title = switch view.phase {
        case .choosingTrump: String(localized: "\(name) wählt Trumpf …")
        case .bidding: String(localized: "\(name) sagt an …")
        default: String(localized: "\(name) ist dran …")
        }
        return TableStatus(title: title, detail: extra)
    }

    private static func playHint(_ view: PlayerView, naming: DeckNaming) -> String? {
        if view.isBlindRound { return String(localized: "Antippen zum Ausspielen") }
        let legal = view.legalCards
        guard let lead = view.leadSuit else { return String(localized: "Alle Karten spielbar") }
        let count = legal.count == 1 ? String(localized: "1 Karte spielbar") : String(localized: "\(legal.count) Karten spielbar")
        if legal.count == view.hand.count {
            return legal.allSatisfy({ $0.suit == lead })
                ? String(localized: "\(naming.suitName(lead)) bedienen · \(count)")
                : String(localized: "Alle Karten spielbar")
        }
        if legal.allSatisfy({ $0.suit == lead }) {
            return String(localized: "\(naming.suitName(lead)) bedienen · \(count)")
        }
        if let trump = view.trump, legal.allSatisfy({ $0.suit == trump }) {
            return String(localized: "Mit \(naming.suitName(trump)) stechen · \(count)")
        }
        return count
    }
}

struct StatusLine: View {
    let status: TableStatus?

    var body: some View {
        VStack(spacing: 3) {
            if let status {
                Group {
                    if let gem = status.highlightGem, let range = status.title.range(of: " ") {
                        Text(String(status.title[..<range.lowerBound])).foregroundStyle(gem.textColor)
                            + Text(String(status.title[range.lowerBound...])).foregroundStyle(GemTable.text)
                    } else {
                        Text(status.title).foregroundStyle(status.isMine ? GemTable.accent : GemTable.text)
                    }
                }
                .font(.app(22, .heavy))
                if let detail = status.detail {
                    Text(detail)
                        .font(.app(14, .semibold))
                        .foregroundStyle(GemTable.textSecondary)
                }
            }
        }
        .multilineTextAlignment(.center)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .frame(maxWidth: .infinity)
        .frame(height: 56)
        .animation(.default, value: status?.title)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Hand

/// Eigene Karten als leichter Fächer. Tippen oder nach oben wischen spielt die Karte aus.
/// Nicht spielbare Karten sind abgedunkelt und sitzen 20 pt tiefer.
struct HandView: View {
    let cards: [Card]
    let legal: Set<Card>
    let isActive: Bool
    let trump: Suit?
    let gem: Gem
    let cardWidth: CGFloat
    let maxStep: CGFloat
    let namespace: Namespace.ID
    let onPlay: (Card) -> Void

    @State private var dragging: Card?
    @State private var dragOffset: CGFloat = 0

    static let lockDrop: CGFloat = 20

    static func height(cardWidth: CGFloat) -> CGFloat {
        cardWidth * CardView.aspectRatio + lockDrop + 8
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let count = cards.count
            let cardW = min(cardWidth, width)
            let step = count > 1 ? max(0, min(maxStep, (width - cardW) / CGFloat(count - 1))) : 0
            let total = cardW + step * CGFloat(max(count - 1, 0))
            let start = (width - total) / 2 + cardW / 2
            let middle = CGFloat(count - 1) / 2
            let topY = cardW * CardView.aspectRatio / 2 + 4

            ZStack {
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    let distance = CGFloat(index) - middle
                    let playable = isActive && legal.contains(card)
                    let locked = isActive && !playable
                    let drag = dragging == card ? dragOffset : 0

                    CardView(card: card, width: cardW, isTrump: card.suit == trump)
                        .colorMultiply(locked ? Color(white: 0.42) : .white)
                        .saturation(locked ? 0.6 : 1)
                        .cardShadow(locked ? nil : gem, scale: 0.9)
                        .rotationEffect(.degrees(Double(distance) * 1.5), anchor: .bottom)
                        .matchedGeometryEffect(id: card.id, in: namespace)
                        // Zeiger (Trackpad, Maus): spielbare Karten heben sich unter dem Zeiger.
                        .contentShape(.hoverEffect, .rect(cornerRadius: cardW * 0.08))
                        .hoverEffect(.lift)
                        .hoverEffectDisabled(!playable)
                        .position(x: start + step * CGFloat(index),
                                  y: topY + abs(distance) * 1.5 + (locked ? Self.lockDrop : 0) + drag)
                        .zIndex(Double(index))
                        .onTapGesture { if playable { onPlay(card) } }
                        .gesture(
                            DragGesture(minimumDistance: 6)
                                .onChanged { value in
                                    guard playable else { return }
                                    dragging = card
                                    dragOffset = min(0, value.translation.height)
                                }
                                .onEnded { value in
                                    defer { dragging = nil; dragOffset = 0 }
                                    if playable, value.translation.height < -40 { onPlay(card) }
                                }
                        )
                        .accessibilityLabel(cardLabel(card, playable: playable, locked: locked))
                        .accessibilityAddTraits(playable ? .isButton : [])
                        .accessibilityAction { if playable { onPlay(card) } }
                }
            }
            .animation(.spring(duration: 0.3), value: isActive)
        }
    }

    private func cardLabel(_ card: Card, playable: Bool, locked: Bool) -> String {
        var text = DeckNaming.french.cardName(card)
        if card.suit == trump { text += String(localized: ", Trumpf") }
        if locked { text += String(localized: ", nicht spielbar") }
        return text
    }
}

/// Blinde Runde: Die eigene Karte liegt verdeckt.
struct BlindHandView: View {
    let view: PlayerView
    let cardWidth: CGFloat
    let onPlay: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            if view.handCounts[view.seat] > 0 {
                CardView(card: nil, width: cardWidth)
                    .cardShadow(Gem(colorIndex: view.seat), scale: 0.9)
                    .offset(y: canPlay ? -8 : 0)
                    .onTapGesture { if canPlay { onPlay() } }
                    .animation(.spring, value: canPlay)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Deine Karte ist verdeckt").font(.app(17, .heavy)).foregroundStyle(GemTable.text)
                    Text(canPlay ? "Antippen zum Ausspielen" : "Du siehst nur die Karten der anderen")
                        .font(.app(13, .semibold))
                        .foregroundStyle(canPlay ? GemTable.accent : GemTable.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(canPlay ? .isButton : [])
        .accessibilityAction { if canPlay { onPlay() } }
    }

    private var canPlay: Bool { view.isMyTurn && view.phase == .playing }
}

// MARK: - Leiste „Stiche vergeben“

/// Ein Segment pro Karte; angesagte Stiche in der Steinfarbe der Person, die eigene Auswahl gelb umrandet.
struct TrickAllocationBar: View {
    let view: PlayerView
    var preview: Int?
    var maxWidth: CGFloat = 180

    var body: some View {
        let cards = view.cardsThisRound
        let segments = segmentGems
        let previewCount = preview ?? 0
        let gap: CGFloat = cards > 12 ? 3 : 5
        let segW = max(6, min(14, (maxWidth - gap * CGFloat(cards - 1)) / CGFloat(max(cards, 1))))
        VStack(spacing: 6) {
            Text("Stiche vergeben")
                .font(.app(11, .semibold))
                .foregroundStyle(GemTable.textSecondary)
            HStack(spacing: gap) {
                ForEach(0..<cards, id: \.self) { index in
                    let shape = RoundedRectangle(cornerRadius: 3)
                    if index < segments.count {
                        shape.fill(segments[index].glow).frame(width: segW, height: 12)
                    } else if index < segments.count + previewCount {
                        shape.fill(GemTable.accent.opacity(0.18))
                            .overlay(shape.strokeBorder(GemTable.accent, lineWidth: 1.5))
                            .frame(width: segW, height: 12)
                    } else {
                        shape.strokeBorder(GemTable.controlBorder, lineWidth: 1.2).frame(width: segW, height: 12)
                    }
                }
            }
            summary
                .font(.app(13, .heavy).monospacedDigit())
        }
        .animation(.snappy, value: preview)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Stiche vergeben: \(view.bidSum + previewCount) von \(cards)"))
    }

    @ViewBuilder
    private var summary: some View {
        let cards = view.cardsThisRound
        if let preview {
            let total = view.bidSum + preview
            (Text("mit deiner \(preview): ").foregroundStyle(GemTable.text)
                + Text("\(total) von \(cards)").foregroundStyle(total > cards ? GemTable.danger : GemTable.accent))
        } else {
            Text("\(view.bidSum) von \(cards)").foregroundStyle(GemTable.text)
        }
    }

    /// Angesagte Stiche in Ansage-Reihenfolge, je ein Segment in der Steinfarbe.
    private var segmentGems: [Gem] {
        view.biddingOrder.flatMap { seat -> [Gem] in
            guard seat != view.seat || !view.isMyTurn, let bid = view.bids[seat] else { return [] }
            return Array(repeating: Gem(colorIndex: seat), count: bid)
        }
        .prefix(view.cardsThisRound)
        .map(\.self)
    }
}
