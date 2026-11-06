import ScopaCore
import SwiftUI

/// What is painted where on one card: the frame, then the pips or the court, then the
/// plaques a court's index is lettered on.
struct CarrettoCard {
    let card: Card
    let panel: CarrettoPanel

    private var w: CGFloat { panel.w }
    private var slender: Bool { card.suit == .swords || card.suit == .clubs }

    func paint() {
        let frame = CarrettoFrame(panel: panel, card: card)
        frame.paint()
        if card.rank.isFace {
            court(frame)
            frame.plaques()
        } else if card == .settebello {
            settebello()
        } else if card.rank == .ace {
            frame.curls()
            ace()
        } else {
            frame.curls()
            pips()
        }
    }

    /// Painted inside the frame, so the sky, the valance and a plume stop at the fillet.
    private func court(_ frame: CarrettoFrame) {
        let stage = panel.within(panel.rounded(CarrettoFrame.field))
        frame.stage(stage)
        let dress = CarrettoDress(card.suit)
        switch card.rank {
        case .king: stage.king(card.suit, dress)
        case .knight: stage.knight(card.suit, dress)
        default: stage.knave(card.suit, dress)
        }
    }

    // MARK: Numerals

    /// In the rows every deck in the app sets its pips in.
    private func pips() {
        let area = CGRect(x: 0.20 * w, y: 0.29 * w, width: 0.60 * w, height: 0.92 * w)
        let (pip, centres) = IntarsioCard.layout(card.rank.rawValue, in: area)
        // A blade or a baton is a sliver of its square, so it is painted a little longer.
        let size = pip * (slender ? 1.16 : 1)
        for centre in centres { panel.sign(card.suit, at: centre, size: size) }
    }

    // MARK: Ace

    /// The ace's sign painted large on a cobalt medallion framed like the card, the way a
    /// cart carries one painted boss in the middle of its tailboard.
    private func ace() {
        let (rx, ry): (CGFloat, CGFloat) = slender ? (0.27, 0.45) : (0.31, 0.37)
        let centre: CGFloat = 0.75
        panel.paint(panel.oval(0.5, centre, rx + 0.035, ry + 0.035), CarrettoPaint.rosso)
        if panel.fine {
            panel.dotRow(panel.oval(0.5, centre, rx + 0.0175, ry + 0.0175), radius: w * 0.0075, pitch: w * 0.032,
                         CarrettoPaint.giallo)
        }
        panel.paint(panel.oval(0.5, centre, rx, ry), CarrettoPaint.blu)
        if panel.fine { panel.stroke(panel.oval(0.5, centre, rx - 0.02, ry - 0.02), CarrettoPaint.bianco.opacity(0.7), 0.004) }
        panel.sign(card.suit, at: panel.p(0.5, centre), size: w * (slender ? 0.80 : 0.50))
    }

    // MARK: Settebello

    /// The rarest card: its seven coins at their richest on the vermilion, set closer than
    /// the other numerals so each can be larger, its name on a ribbon at its foot.
    private func settebello() {
        let frame = CarrettoFrame(panel: panel, card: card)
        frame.curls(on: .giallo)
        let rows: [(CGFloat, [CGFloat])] = [(0.40, [-0.1175, 0.1175]), (0.66, [-0.235, 0, 0.235]), (0.92, [-0.1175, 0.1175])]
        for (y, across) in rows {
            for x in across { panel.sign(.coins, at: panel.p(0.5 + x, y), size: w * 0.215, rich: true) }
        }
        // Only where it can be lettered.
        if w >= 70 { panel.ribbon(y: Self.ribbon, from: 0.27, to: 0.73) }
    }

    /// Where the settebello's ribbon runs, for the face's lettering.
    static let ribbon: CGFloat = 1.12
}
