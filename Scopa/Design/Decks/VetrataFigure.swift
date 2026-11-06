import ScopaCore
import SwiftUI

/// The parts every court shares: a face painted on pale glass, hands, a crown, shoes, and
/// the suit held up in a hand.
extension VetrataGlazier {
    /// A face `rx` by `ry` card widths, its features in trace the way a glass painter
    /// draws them: arched brows, lidded eyes, a long nose, a short mouth.
    func face(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, mouth: Bool = true) {
        pane(oval(x, y, rx, ry), .flesh)
        var lines = Path(), pupils = Path()
        for side in [-1, 1] as [CGFloat] {
            let ex = x + side * rx * 0.40, ey = y - ry * 0.06
            lines.addPath(curve([(ex - side * rx * 0.26, ey - ry * 0.17), (ex, ey - ry * 0.29),
                                 (ex + side * rx * 0.28, ey - ry * 0.21)]))
            lines.addPath(curve([(ex - rx * 0.22, ey + ry * 0.03), (ex, ey - ry * 0.06), (ex + rx * 0.22, ey + ry * 0.03)]))
            pupils.addPath(oval(ex, ey + ry * 0.02, rx * 0.09, rx * 0.09))
        }
        lines.addPath(curve([(x + rx * 0.03, y - ry * 0.16), (x + rx * 0.08, y + ry * 0.22), (x - rx * 0.08, y + ry * 0.27)]))
        if mouth { lines.addPath(curve([(x - rx * 0.2, y + ry * 0.5), (x, y + ry * 0.55), (x + rx * 0.2, y + ry * 0.5)])) }
        paint(lines, weight: 1.05)
        context.fill(pupils, with: .color(VetrataGlass.trace))
    }

    func hand(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat = 0.034) {
        pane(oval(x, y, r, r * 0.9), .flesh, weight: 0.85)
    }

    /// A pointed shoe of murrey, its heel at (x, y), its toe out to one side.
    func shoe(_ x: CGFloat, _ y: CGFloat, toward side: CGFloat) {
        pane(outline([(x - side * 0.03, y - 0.016), (x + side * 0.03, y - 0.014), (x + side * 0.09, y + 0.014),
                      (x - side * 0.03, y + 0.02)]), .murrey, weight: 0.8)
    }

    /// A crown of yellow glass `width` across on a band centred at (x, y): three points over
    /// a band set with a ruby between two blues, a pearl on every point.
    func crown(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat) {
        pane(panel.cut(KingCrown(), x, y - width * 0.24, width, width * 0.46), .amber)
        pane(panel.cut(Rectangle(), x, y, width * 1.04, width * 0.24), .amber)
        let stones: [(CGFloat, VetrataGlass)] = [(-0.3, .cobalt), (0, .ruby), (0.3, .cobalt)]
        for (dx, stone) in stones { flat(oval(x + dx * width, y, width * 0.08, width * 0.075), stone, weight: 0.6) }
        guard fine else { return }
        let top = y - width * 0.47
        let tips: [(CGFloat, CGFloat)] = [(-0.18, top), (0.18, top), (-0.5, top + width * 0.19), (0.5, top + width * 0.19)]
        beads(tips.map { p(x + $0.0 * width, $0.1) }, radius: w * width * 0.06)
    }

    /// The suit held up in a hand at (x, y), the hand on the part a hand would hold: under
    /// a coin, round a cup's stem, on a sword's grip or a cudgel's shaft.
    func held(_ suit: Suit, hand x: CGFloat, _ y: CGFloat, size: CGFloat) {
        let size = size * (suit == .swords || suit == .clubs ? 1.5 : suit == .cups ? 1.08 : 1)
        let grip: CGFloat = switch suit {
        case .coins: 0.44
        case .cups: 0.28
        case .swords: 0.28
        case .clubs: 0.32
        }
        let centre = p(x, y - grip * size)
        if suit == .clubs {
            turned(-0.14, about: p(x, y)).sign(suit, at: centre, size: size * w)
        } else {
            sign(suit, at: centre, size: size * w)
        }
        hand(x, y)
    }
}
