import RuffEngine
import SwiftUI

private func isActive(_ seat: Int, in view: PlayerView) -> Bool {
    view.currentPlayer == seat && [.choosingTrump, .bidding, .playing].contains(view.phase)
}

private func bidText(_ seat: Int, in view: PlayerView) -> String {
    guard let bid = view.bids[seat] else { return String(localized: "Ansage –") }
    return String(localized: "\(view.tricksWon[seat]) von \(bid)")
}

/// Gegner oben: Avatar, Name, Stiche von Ansage. Dran = gelber Rahmen.
struct OpponentChip: View {
    let view: PlayerView
    let seat: Int
    let name: String
    var avatarSymbol: String?

    var body: some View {
        let active = isActive(seat, in: view)
        HStack(spacing: 8) {
            Avatar(name: name, colorIndex: seat, systemImage: avatarSymbol, size: 40, isActive: active)
                .overlay(alignment: .topTrailing) { DealerBadge(isDealer: seat == view.dealer) }
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.app(15, .bold))
                    .foregroundStyle(active ? Theme.yellow : .white)
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Text(bidText(seat, in: view))
                        .font(.app(13, .semibold).monospacedDigit())
                        .foregroundStyle(Theme.secondaryText)
                        .contentTransition(.numericText())
                        .lineLimit(1)
                    if seat == view.dealer {
                        DealerTag()
                    }
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            if let visible = view.visibleHands[seat]?.first {
                CardView(card: visible, width: 30)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 8)
        .frame(maxWidth: 170)
        .background(Theme.panel, in: .capsule)
        .overlay(Capsule().strokeBorder(Theme.yellow, lineWidth: active ? 2 : 0))
        .animation(.snappy, value: active)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name), \(bidText(seat, in: view))\(seat == view.dealer ? String(localized: ", gibt diese Runde") : "")")
    }
}

/// Kartenstapel-Abzeichen am Avatar der gebenden Person.
struct DealerBadge: View {
    let isDealer: Bool

    var body: some View {
        if isDealer {
            Image(systemName: "rectangle.portrait.on.rectangle.portrait.angled.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Theme.onYellow)
                .frame(width: 22, height: 22)
                .background(Theme.yellow, in: .circle)
                .overlay(Circle().strokeBorder(Theme.panel, lineWidth: 2))
                .offset(x: 6, y: -6)
                .accessibilityHidden(true)
        }
    }
}

/// Gelber Hinweis „gibt“ bzw. „Du gibst“.
struct DealerTag: View {
    var isMe = false

    var body: some View {
        Text(isMe ? String(localized: "Du gibst") : String(localized: "gibt"))
            .font(.app(12, .heavy))
            .foregroundStyle(Theme.onYellow)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Theme.yellow, in: .capsule)
            .fixedSize()
    }
}

/// Links: Runde, Kartenzahl, Trumpf, Summe der Ansagen.
struct RoundInfoPanel: View {
    let view: PlayerView
    let dealerName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Runde \(view.roundIndex + 1)/\(view.roundCount)")
                    .font(.app(14, .semibold))
                    .foregroundStyle(Theme.secondaryText)
                Text("\(view.cardsThisRound) \(view.cardsThisRound == 1 ? "Karte" : "Karten")")
                    .font(.app(24, .heavy))
            }
            TrumpBadge(trumpCard: view.trumpCard, trump: view.trump, isDrawn: view.isTrumpDrawn)
            Label(view.dealer == view.seat ? String(localized: "Du gibst") : String(localized: "\(dealerName) gibt"),
                  systemImage: "rectangle.portrait.on.rectangle.portrait.angled.fill")
                .font(.app(13, .bold))
                .foregroundStyle(Theme.yellow)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if [.bidding, .playing].contains(view.phase) {
                Text("\(view.bidSum) von \(view.cardsThisRound) angesagt")
                    .font(.app(13, .semibold))
                    .foregroundStyle(Theme.secondaryText)
                    .contentTransition(.numericText())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(padding: 12, radius: 20)
    }
}

struct TrumpBadge: View {
    let trumpCard: Card?
    let trump: Suit?
    /// Ausgelost, weil keine Karte zum Aufdecken übrig war.
    var isDrawn = false
    var showsCard = true

    @Environment(\.cardStyle) private var style

    var body: some View {
        HStack(spacing: 8) {
            if showsCard, let trumpCard {
                CardView(card: trumpCard, width: 30)
            } else if let trump {
                SuitSymbol(suit: trump, naming: style.naming)
                    .frame(width: 18, height: 18)
                    .foregroundStyle(style.ink(trump))
                    .padding(6)
                    .background(style.face, in: .circle)
            }
            if let trump {
                VStack(alignment: .leading, spacing: 0) {
                    Text(isDrawn ? "Trumpf · gelost" : "Trumpf").font(.app(12, .semibold)).foregroundStyle(Theme.secondaryText)
                    Text(style.naming.suitName(trump)).font(.app(16, .bold))
                }
            } else {
                Text("Kein Trumpf")
                    .font(.app(14, .bold))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Theme.raised, in: .capsule)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(trump.map {
            isDrawn ? String(localized: "Trumpf ausgelost: \(style.naming.suitName($0))")
                : String(localized: "Trumpf: \(style.naming.suitName($0))")
        } ?? String(localized: "Kein Trumpf"))
    }
}

/// Rechts: eigener Platz mit Ansage und Stichen.
struct MySeatPanel: View {
    let view: PlayerView
    let name: String

    var body: some View {
        let active = isActive(view.seat, in: view)
        VStack(spacing: 6) {
            Avatar(name: name, colorIndex: view.seat, size: 48, isActive: active)
                .overlay(alignment: .topTrailing) { DealerBadge(isDealer: view.seat == view.dealer) }
            Text(name)
                .font(.app(16, .bold))
                .foregroundStyle(active ? Theme.yellow : .white)
                .lineLimit(1)
            if view.seat == view.dealer {
                DealerTag(isMe: true)
            }
            if let bid = view.myBid {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(view.tricksWon[view.seat])").font(.app(30, .heavy).monospacedDigit())
                    Text("/ \(bid)").font(.app(18, .bold).monospacedDigit()).foregroundStyle(Theme.secondaryText)
                }
                .contentTransition(.numericText())
                Text("Stiche / Ansage").font(.app(11, .medium)).foregroundStyle(Theme.secondaryText)
            } else {
                Text("Noch keine Ansage").font(.app(13, .medium)).foregroundStyle(Theme.secondaryText)
            }
        }
        .frame(maxWidth: .infinity)
        .panel(padding: 12, radius: 20)
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Theme.yellow, lineWidth: active ? 2 : 0))
        .accessibilityElement(children: .combine)
    }
}

/// Unter dem Stich: wer dran ist, Hinweise wie „Trumpf gelost“.
struct StatusLine: View {
    let view: PlayerView
    let names: [String]
    let message: String?

    @Environment(\.cardStyle) private var style

    var body: some View {
        HStack(spacing: 8) {
            if let message {
                pill(message)
            } else if view.phase == .bidding, view.isTrumpDrawn, let trump = view.trump {
                pill(String(localized: "Keine Karte übrig – \(style.naming.suitName(trump)) ist Trumpf (gelost)"))
            } else if view.isBlindRound, [.bidding, .playing].contains(view.phase) {
                pill(String(localized: "Blinde Runde"))
            }
            Text(turnText)
                .font(.app(17, .bold))
                .foregroundStyle(view.isMyTurn ? Theme.yellow : .white)
                .contentTransition(.opacity)
        }
        .frame(minHeight: 28)
        .animation(.default, value: turnText)
    }

    private var turnText: String {
        guard [.choosingTrump, .bidding, .playing].contains(view.phase) else { return "" }
        if view.isMyTurn {
            return switch view.phase {
            case .choosingTrump: String(localized: "Du wählst Trumpf")
            case .bidding: String(localized: "Deine Ansage")
            default: String(localized: "Du bist dran")
            }
        }
        return switch view.phase {
        case .bidding: String(localized: "\(names[view.currentPlayer]) sagt an …")
        default: String(localized: "\(names[view.currentPlayer]) ist dran …")
        }
    }

    private func pill(_ text: String) -> some View {
        Text(text)
            .font(.app(13, .bold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Theme.raised, in: .capsule)
    }
}

/// Eigene Karten als leichter Fächer. Tippen oder nach oben wischen spielt die Karte aus.
struct HandView: View {
    let cards: [Card]
    let legal: Set<Card>
    let isActive: Bool
    let namespace: Namespace.ID
    let onPlay: (Card) -> Void

    @State private var dragging: Card?
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let lift: CGFloat = 14
            let cardWidth = max(0, min((geometry.size.height - lift) / CardView.aspectRatio, width / 3.5))
            let count = cards.count
            let step = count > 1 ? max(0, min(cardWidth * 0.92, (width - cardWidth) / CGFloat(count - 1))) : 0
            let total = cardWidth + step * CGFloat(max(count - 1, 0))
            let start = (width - total) / 2 + cardWidth / 2
            let middle = CGFloat(count - 1) / 2
            let baseY = geometry.size.height - cardWidth * CardView.aspectRatio / 2

            ZStack {
                ForEach(Array(cards.enumerated()), id: \.element.id) { index, card in
                    let distance = CGFloat(index) - middle
                    let playable = isActive && legal.contains(card)
                    let drag = dragging == card ? dragOffset : 0

                    CardView(card: card, width: cardWidth)
                        .brightness(isActive && !playable ? -0.4 : 0)
                        .rotationEffect(.degrees(Double(distance) * 1.5), anchor: .bottom)
                        .matchedGeometryEffect(id: card.id, in: namespace)
                        .position(x: start + step * CGFloat(index),
                                  y: baseY + abs(distance) * 1.5 - (playable ? lift : 0) + drag)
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
                        .accessibilityAddTraits(playable ? .isButton : [])
                        .accessibilityHint(playable ? String(localized: "Doppeltippen zum Ausspielen") : "")
                }
            }
            .animation(.spring(duration: 0.3), value: isActive)
        }
    }
}

/// Blinde Runde: Die eigene Karte liegt verdeckt.
struct BlindHandView: View {
    let view: PlayerView
    let onPlay: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            if view.handCounts[view.seat] > 0 {
                CardView(card: nil, width: 82)
                    .offset(y: canPlay ? -8 : 0)
                    .onTapGesture { if canPlay { onPlay() } }
                    .animation(.spring, value: canPlay)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Deine Karte ist verdeckt").font(.app(18, .bold))
                    Text(canPlay ? "Antippen zum Ausspielen" : "Du siehst nur die Karten der anderen")
                        .font(.app(14, .medium))
                        .foregroundStyle(canPlay ? Theme.yellow : Theme.secondaryText)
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

/// Hochformat: Runde, Kartenzahl, Trumpf und Summe der Ansagen in einer Leiste.
struct RoundInfoBar: View {
    let view: PlayerView

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Runde \(view.roundIndex + 1)/\(view.roundCount)")
                    .font(.app(13, .semibold))
                    .foregroundStyle(Theme.secondaryText)
                Text("\(view.cardsThisRound) \(view.cardsThisRound == 1 ? "Karte" : "Karten")")
                    .font(.app(20, .heavy))
                if [.bidding, .playing].contains(view.phase) {
                    Text("\(view.bidSum) von \(view.cardsThisRound) angesagt")
                        .font(.app(12, .semibold))
                        .foregroundStyle(Theme.secondaryText)
                        .contentTransition(.numericText())
                }
            }
            Spacer(minLength: 4)
            TrumpBadge(trumpCard: view.trumpCard, trump: view.trump, isDrawn: view.isTrumpDrawn, showsCard: false)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Theme.panel, in: .rect(cornerRadius: 18))
    }
}

/// Hochformat: eigener Platz als Leiste über der Hand.
struct MySeatBar: View {
    let view: PlayerView
    let name: String

    var body: some View {
        let active = view.currentPlayer == view.seat && [.choosingTrump, .bidding, .playing].contains(view.phase)
        HStack(spacing: 12) {
            Avatar(name: name, colorIndex: view.seat, size: 40, isActive: active)
                .overlay(alignment: .topTrailing) { DealerBadge(isDealer: view.seat == view.dealer) }
            Text(name)
                .font(.app(18, .bold))
                .foregroundStyle(active ? Theme.yellow : .white)
                .lineLimit(1)
            if view.seat == view.dealer {
                DealerTag(isMe: true)
            }
            Spacer()
            if let bid = view.myBid {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(view.tricksWon[view.seat])").font(.app(26, .heavy).monospacedDigit())
                    Text("/ \(bid)").font(.app(16, .bold).monospacedDigit()).foregroundStyle(Theme.secondaryText)
                    Text("Stiche").font(.app(13, .medium)).foregroundStyle(Theme.secondaryText)
                }
                .contentTransition(.numericText())
            } else {
                Text("Noch keine Ansage").font(.app(14, .medium)).foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Theme.panel, in: .capsule)
        .overlay(Capsule().strokeBorder(Theme.yellow, lineWidth: active ? 2 : 0))
        .accessibilityElement(children: .combine)
    }
}
