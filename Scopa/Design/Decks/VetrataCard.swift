import ScopaCore
import SwiftUI

/// What is glazed where on one card: lead behind it all, the ground, the pips or the
/// figure, daylight through it, then the border and the panes the index is painted on.
struct VetrataCard {
    let card: Card
    let g: VetrataGlazier

    private var w: CGFloat { g.w }
    private var slender: Bool { card.suit == .swords || card.suit == .clubs }
    private var seed: UInt64 { UInt64(Suit.allCases.firstIndex(of: card.suit) ?? 0) * 16 + UInt64(card.rank.rawValue) }

    func glaze() {
        g.context.fill(Path(CGRect(x: 0, y: 0, width: w, height: w * 1.5)), with: .color(VetrataGlass.lead))
        let window = g.within(g.rounded(VetrataFrame.band))
        if card.rank.isFace {
            window.mosaicGround(seed: seed)
            court(window)
        } else if card == .settebello {
            window.mosaicGround(seed: seed)
            settebello(window)
        } else {
            window.quarries(seed: seed)
            if card.rank == .ace { ace(window) } else { pips(window) }
        }
        window.daylight()
        let frame = VetrataFrame(g: g, card: card)
        frame.border()
        frame.tablets()
    }

    private func court(_ window: VetrataGlazier) {
        let dress = VetrataDress(card.suit)
        switch card.rank {
        case .king: window.king(card.suit, dress)
        case .knight: window.knight(card.suit, dress)
        default: window.knave(card.suit, dress)
        }
    }

    // MARK: Numerals

    /// In the rows every deck in the app sets its pips in, kept clear of the index panes.
    private func pips(_ g: VetrataGlazier) {
        let area = CGRect(x: 0.18 * w, y: 0.335 * w, width: 0.64 * w, height: 0.83 * w)
        let (pip, centres) = IntarsioCard.layout(card.rank.rawValue, in: area)
        for c in centres { g.medallion(card.suit, at: c, size: pip * (slender ? 1.18 : 1.1)) }
    }

    /// The ace's medallion large, strung with pearls.
    private func ace(_ g: VetrataGlazier) {
        g.medallion(card.suit, at: g.p(0.5, 0.75), size: w * (slender ? 0.86 : 0.62), rich: true)
    }

    // MARK: Settebello

    /// The rarest card: its seven coins glazed as a rose window, one at the hub and six on
    /// a wheel of white tracery, inside a rim jewelled in ruby, its name on a scroll below.
    private func settebello(_ g: VetrataGlazier) {
        let hub = g.p(0.5, Self.hub), reach = w * 0.27
        let outer = (0..<6).map { g.along(hub, CGFloat($0) * .pi / 3 - .pi / 2, reach) }
        g.tracery(hub: hub, reach: reach, spokes: outer)
        for c in [hub] + outer { g.sign(.coins, at: c, size: w * 0.225, rich: true) }
        if w >= 70 { g.scroll(y: Self.scroll) }
    }

    static let hub: CGFloat = 0.71
    /// Where the settebello's scroll runs, for the face's lettering.
    static let scroll: CGFloat = 1.258
}

extension VetrataGlazier {
    /// A rose's stonework in white glass: a rim strung with ruby, a wheel through the outer
    /// coins and spokes in to the hub.
    func tracery(hub: CGPoint, reach: CGFloat, spokes: [CGPoint]) {
        var rim = ring(hub, w * 0.392)
        rim.addPath(ring(hub, w * 0.362))
        pane(rim, .white, eo: true)
        if fine { beads(stations(round: (0..<48).map { along(hub, CGFloat($0) * .pi / 24, w * 0.377) }, pitch: w * 0.055),
                        radius: w * 0.0095, .ruby) }
        var bars = Path()
        for end in spokes {
            let length = hypot(end.x - hub.x, end.y - hub.y)
            let n = CGPoint(x: -(end.y - hub.y) / length * w * 0.016, y: (end.x - hub.x) / length * w * 0.016)
            bars.addLines([CGPoint(x: hub.x + n.x, y: hub.y + n.y), CGPoint(x: end.x + n.x, y: end.y + n.y),
                           CGPoint(x: end.x - n.x, y: end.y - n.y), CGPoint(x: hub.x - n.x, y: hub.y - n.y)])
            bars.closeSubpath()
        }
        flat(bars, .white, weight: 0.8)
        var wheel = ring(hub, reach + w * 0.018)
        wheel.addPath(ring(hub, reach - w * 0.018))
        pane(wheel, .white, eo: true, weight: 0.8)
    }

    /// A scroll of white glass for the settebello's name, its ends cut in swallowtails.
    func scroll(y: CGFloat) {
        let band: [(CGFloat, CGFloat)] = [(0.265, y - 0.042), (0.735, y - 0.042), (0.705, y), (0.735, y + 0.042),
                                          (0.265, y + 0.042), (0.295, y)]
        pane(polygon(band), .white)
    }
}
