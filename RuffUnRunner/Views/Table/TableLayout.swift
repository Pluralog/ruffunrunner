import SwiftUI

/// Anordnung des Tisches: Du sitzt unten, die anderen gleichmäßig auf dem oberen Bogen einer Ellipse,
/// im Uhrzeigersinn ab links. Die Kartenplätze liegen auf einer inneren Ellipse im gleichen Winkel,
/// also direkt vor dem Platz (Design „Edelstein“, Abschnitt 7).
struct TableLayout {
    var center: CGPoint
    /// Mitte für die Leiste „Stiche vergeben“ bzw. den gesammelten Stich.
    var focus: CGPoint
    var seatPoints: [Int: CGPoint]
    /// Kartenplätze aller Personen, auch deiner (unten).
    var cardPoints: [Int: CGPoint]
    var cardWidth: CGFloat
    var stoneSize: CGFloat
    var seatWidth: CGFloat
    var nameSize: CGFloat
    var ringRadii: CGSize

    /// Höhe für die Beschriftung „führt“ über einer Karte.
    static let leadLabelHeight: CGFloat = 16

    /// Winkel der Mitspieler (0° = rechts, 90° = oben).
    static func angles(_ count: Int) -> [Double] {
        switch count {
        case ...0: []
        case 1: [90]
        case 2: [150, 30]
        default: (0..<count).map { 180 - Double($0) * 180 / Double(count - 1) }
        }
    }

    private struct Base {
        let card: CGFloat
        let stone: CGFloat
        let seatWidth: CGFloat
        let name: CGFloat
    }

    private static func base(opponents: Int, landscape: Bool) -> Base {
        if landscape {
            switch opponents {
            case ...3: Base(card: 50, stone: 42, seatWidth: 90, name: 14)
            case 4: Base(card: 44, stone: 38, seatWidth: 90, name: 14)
            default: Base(card: 40, stone: 34, seatWidth: 90, name: 14)
            }
        } else {
            switch opponents {
            case ...3: Base(card: 60, stone: 44, seatWidth: 96, name: 15)
            case 4: Base(card: 54, stone: 40, seatWidth: 88, name: 14)
            default: Base(card: 48, stone: 36, seatWidth: 80, name: 13)
            }
        }
    }

    static func seatHeight(stone: CGFloat, name: CGFloat) -> CGFloat {
        stone + name * 1.25 + 22
    }

    /// - Parameters:
    ///   - showsCards: `false` während der Ansage: Statt der Kartenplätze steht in der Mitte die Leiste „Stiche vergeben“.
    ///   - growth: Vergrößerung auf großen Flächen (iPad), 1 auf dem iPhone.
    static func make(size: CGSize, me: Int, opponents: [Int], landscape: Bool, showsCards: Bool,
                     growth: CGFloat = 1) -> TableLayout {
        let width = max(size.width, 1)
        let height = max(size.height, 1)
        let angles = angles(opponents.count)
        let unscaled = base(opponents: opponents.count, landscape: landscape)
        let base = Base(card: unscaled.card * growth, stone: unscaled.stone * growth,
                        seatWidth: unscaled.seatWidth * min(growth, 1.3), name: unscaled.name)
        let cx = width / 2

        func point(_ angle: Double, _ rx: CGFloat, _ ry: CGFloat, cy: CGFloat) -> CGPoint {
            let a = angle * .pi / 180
            return CGPoint(x: cx + rx * cos(a), y: cy - ry * sin(a))
        }

        // Ansage: nur Plätze auf dem Bogen, Mitte frei für die Leiste.
        if !showsCards {
            let stone = base.stone
            let seatH = seatHeight(stone: stone, name: base.name)
            let rxS = width / 2 - base.seatWidth / 2
            let cy = height - seatH / 2 - 4
            let ryS = max(0, cy - seatH / 2 - 2)
            var seats: [Int: CGPoint] = [:]
            for (seat, angle) in zip(opponents, angles) { seats[seat] = point(angle, rxS, ryS, cy: cy) }
            return TableLayout(center: CGPoint(x: cx, y: cy), focus: CGPoint(x: cx, y: cy - min(ryS * 0.3, 30)),
                               seatPoints: seats, cardPoints: [:],
                               cardWidth: base.card, stoneSize: stone, seatWidth: base.seatWidth, nameSize: base.name,
                               ringRadii: CGSize(width: rxS * 0.98, height: ryS * 0.82))
        }

        let ryFactors: [CGFloat] = landscape ? [0.56, 0.7, 0.85, 0.95, 1.05, 1.2, 1.4, 1.6]
            : [0.91, 1.0, 1.05, 1.2, 1.4, 1.6, 1.8, 2.0]
        let rxFactors: [CGFloat] = [1.12, 1.4, 1.8, 2.4, 3.0, 3.4, 3.8, 4.4]
        var fallback: TableLayout?

        let steps = 10
        for step in 0...steps {
            let scale = 1.0 - CGFloat(step) * 0.045
            let isLast = step == steps
            let cardW = base.card * scale
            let cardH = cardW * CardView.aspectRatio
            let stone = base.stone * max(0.8, scale)
            let seatW = base.seatWidth
            let seatH = seatHeight(stone: stone, name: base.name)
            let rxS = width / 2 - seatW / 2
            // Für Kollisionen mit Karten zählt die sichtbare Breite eines Platzes (Stein und Name), nicht der ganze Rahmen.
            let seatCoreW = max(stone + 8, seatW * 0.72)
            let sideMaxRx = max(cardW * 0.6, rxS - seatCoreW / 2 - cardW / 2 - 4)

            /// Karte mit Abstand; `label` reserviert oben Platz für „führt“ (nur gegenüber Plätzen nötig).
            func cardRect(_ p: CGPoint, label: Bool) -> CGRect {
                let extra = label ? leadLabelHeight : 0
                return CGRect(x: p.x - cardW / 2 - 2, y: p.y - cardH / 2 - 2 - extra,
                              width: cardW + 4, height: cardH + 4 + extra)
            }
            func seatRect(_ p: CGPoint, core: Bool) -> CGRect {
                let w = core ? seatCoreW : seatW
                return CGRect(x: p.x - w / 2, y: p.y - seatH / 2, width: w, height: seatH)
            }

            // Kleinster Kartenring und niedrigster Platzbogen, bei denen sich nichts überschneidet und alles passt.
            for ryF in ryFactors {
                for rxF in rxFactors {
                    let rxC = min(cardW * rxF, sideMaxRx)
                    let ryC = cardH * ryF
                    let cardPts = (angles + [270]).map { point($0, rxC, ryC, cy: 0) }
                    let cardRects = cardPts.map { cardRect($0, label: true) }
                    let cardsClash = overlaps(cardPts.map { cardRect($0, label: false) })
                    if cardsClash && !isLast { if rxC >= sideMaxRx { break } else { continue } }

                    for extra in stride(from: CGFloat(0), through: 60, by: 10) {
                        let ryS = ryC + cardH / 2 + leadLabelHeight + 4 + seatH / 2 + extra
                        let seatPts = angles.map { point($0, rxS, ryS, cy: 0) }
                        let seatRects = seatPts.map { seatRect($0, core: false) }
                        let seatCores = seatPts.map { seatRect($0, core: true) }
                        let clash = cardsClash || overlaps(seatCores)
                            || seatCores.contains { s in cardRects.contains { $0.intersects(s) } }
                        let all = seatRects + cardRects
                        let minY = all.map(\.minY).min() ?? 0
                        let maxY = all.map(\.maxY).max() ?? 0
                        let fits = maxY - minY <= height
                        guard (!clash && fits) || (isLast && fallback == nil) else {
                            if !fits { break } else { continue }
                        }
                        let cy = (height - (maxY - minY)) / 2 - minY
                        var seats: [Int: CGPoint] = [:]
                        for (seat, angle) in zip(opponents, angles) { seats[seat] = point(angle, rxS, ryS, cy: cy) }
                        var cards: [Int: CGPoint] = [me: point(270, rxC, ryC, cy: cy)]
                        for (seat, angle) in zip(opponents, angles) { cards[seat] = point(angle, rxC, ryC, cy: cy) }
                        let layout = TableLayout(center: CGPoint(x: cx, y: cy), focus: CGPoint(x: cx, y: cy),
                                                 seatPoints: seats, cardPoints: cards,
                                                 cardWidth: cardW, stoneSize: stone, seatWidth: seatW, nameSize: base.name,
                                                 ringRadii: CGSize(width: rxS * 0.98, height: ryS * 0.82))
                        if !clash && fits { return layout }
                        fallback = layout
                    }
                    if rxC >= sideMaxRx { break }
                }
            }
        }
        return fallback ?? TableLayout(center: CGPoint(x: cx, y: height / 2), focus: CGPoint(x: cx, y: height / 2),
                                       seatPoints: [:], cardPoints: [:],
                                       cardWidth: base.card * 0.55, stoneSize: base.stone * 0.8,
                                       seatWidth: base.seatWidth, nameSize: base.name, ringRadii: .zero)
    }

    private static func overlaps(_ rects: [CGRect]) -> Bool {
        for i in rects.indices {
            for j in rects.indices where j > i && rects[i].intersects(rects[j]) {
                return true
            }
        }
        return false
    }
}
