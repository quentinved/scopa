import ScopaCore
import SwiftUI

/// What is leaded round every card: a came at the edge, a ruby border strung with white
/// pearls, a fillet of yellow inside it; at two corners the pane the index is painted on,
/// at the other two a small roundel. The settebello's border is yellow, its fillet ruby.
struct VetrataFrame {
    let g: VetrataGlazier
    let card: Card

    /// Where each course starts, in card widths in from the edge.
    static let edge: CGFloat = 0.02
    static let band: CGFloat = 0.068
    static let field: CGFloat = 0.094

    private var settebello: Bool { card == .settebello }

    /// Laid over the field's edge, so a ground or a hem runs under it.
    func border() {
        var border = g.rounded(Self.edge)
        border.addPath(g.rounded(Self.band))
        g.pane(border, settebello ? .amber : .ruby, eo: true)
        if g.fine { g.beads(pearls, radius: g.w * 0.0125) }
        var fillet = g.rounded(Self.band)
        fillet.addPath(g.rounded(Self.field))
        g.pane(fillet, settebello ? .ruby : .amber, eo: true, weight: 0.7)
    }

    private var pearls: [CGPoint] {
        let card = CGRect(x: 0, y: 0, width: g.w, height: g.w * 1.5)
        let line = MosaicoWork.rounded(card, (Self.edge + Self.band) / 2 * g.w, 0.12 * g.w)
        return g.stations(round: line, pitch: g.w * 0.056)
    }

    // MARK: Index panes

    /// The pane the index is painted on, cut to the card's corner, and the same turned
    /// round at the foot.
    func tablets() {
        let pane = tablet(Self.tablet(card.rank))
        let glass: VetrataGlass = settebello ? .tabletGold : .tablet
        g.pane(pane, glass, weight: 1.2)
        g.pane(pane.applying(CGAffineTransform(translationX: g.w, y: g.w * 1.5).rotated(by: .pi)), glass, weight: 1.2)
        if g.fine { roundels() }
    }

    /// A tablet's reach from the card's corner, in card widths: wider for the king's two
    /// figures, taller for the rule under a six or a nine.
    static func tablet(_ rank: Rank) -> CGSize {
        CGSize(width: rank == .king ? 0.30 : 0.255, height: rank == .six || rank == .knight ? 0.35 : 0.32)
    }

    private func tablet(_ size: CGSize) -> Path {
        let b = Self.edge, r = 0.12 - b, c: CGFloat = 0.045
        var path = Path()
        path.move(to: g.p(b, size.height))
        path.addLine(to: g.p(b, b + r))
        path.addRelativeArc(center: g.p(b + r, b + r), radius: r * g.w, startAngle: .degrees(180), delta: .degrees(90))
        path.addLine(to: g.p(size.width, b))
        path.addLine(to: g.p(size.width, size.height - c))
        path.addRelativeArc(center: g.p(size.width - c, size.height - c), radius: c * g.w,
                            startAngle: .degrees(0), delta: .degrees(90))
        path.closeSubpath()
        return path
    }

    /// A yellow roundel with a blue boss where the border turns the other two corners.
    private func roundels() {
        let mid = (Self.edge + Self.band) / 2, r = 0.12 - mid
        let turn = r * 0.7071
        for (x, y) in [(0.88 + turn, 0.12 - turn), (0.12 - turn, 1.38 + turn)] as [(CGFloat, CGFloat)] {
            g.pane(g.oval(x, y, 0.036, 0.036), .amber, weight: 0.9)
            g.flat(g.oval(x, y, 0.015, 0.015), .cobalt, weight: 0.6)
        }
    }
}
