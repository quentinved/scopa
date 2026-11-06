import ScopaCore
import SwiftUI

/// The four signs in glass, each `s` points across and centred on `c`: a coin glazed as a
/// little rose, a yellow chalice, a white blade, a brown cudgel in leaf. A pip is the sign
/// leaded into a medallion of the suit's own colour.
extension VetrataGlazier {
    func sign(_ suit: Suit, at c: CGPoint, size s: CGFloat, rich: Bool = false) {
        switch suit {
        case .coins: coin(c, s, rich: rich)
        case .cups: cup(c, s)
        case .swords: sword(c, s)
        case .clubs: club(c, s)
        }
    }

    /// A coin is its own roundel; a cup sits in a blue one, a blade in a ruby vesica, a
    /// cudgel in a green one. `s` is a vesica's height. `rich` strings pearls inside it.
    func medallion(_ suit: Suit, at c: CGPoint, size s: CGFloat, rich: Bool = false) {
        switch suit {
        case .coins:
            coin(c, s, rich: rich)
        case .cups:
            roundel(circle(c, s * 0.48), .cobalt, centre: c, rich: rich)
            cup(CGPoint(x: c.x, y: c.y + s * 0.015), s * 0.72)
        case .swords:
            roundel(vesica(c, s), .ruby, centre: c, rich: rich)
            sword(c, s * (rich ? 0.86 : 0.92))
        case .clubs:
            roundel(vesica(c, s), .emerald, centre: c, rich: rich)
            club(c, s * (rich ? 0.84 : 0.9))
        }
    }

    private func roundel(_ outline: [CGPoint], _ glass: VetrataGlass, centre c: CGPoint, rich: Bool) {
        pane(shape(outline), glass)
        guard rich, fine else { return }
        let inner = outline.map { CGPoint(x: c.x + ($0.x - c.x) * 0.9, y: c.y + ($0.y - c.y) * 0.93) }
        beads(stations(round: inner, pitch: w * 0.048), radius: w * 0.012)
    }

    private func shape(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }

    private func circle(_ c: CGPoint, _ r: CGFloat) -> [CGPoint] {
        (0..<48).map { along(c, CGFloat($0) * .pi / 24, r) }
    }

    /// Two arcs meeting in points, `s` tall and a little over half as wide.
    private func vesica(_ c: CGPoint, _ s: CGFloat) -> [CGPoint] {
        let a = s * 0.3, b = s * 0.49
        let d = (b * b - a * a) / (2 * a), r = a + d
        let reach = asin(b / r)
        let right = (0...16).map { k -> CGPoint in
            let t = -reach + 2 * reach * CGFloat(k) / 16
            return CGPoint(x: c.x - d + r * cos(t), y: c.y + r * sin(t))
        }
        let left = right.map { CGPoint(x: 2 * c.x - $0.x, y: 2 * c.y - $0.y) }
        return right + left.dropFirst().dropLast()
    }

    /// A rect `pw` by `ph` of the sign's size, its centre (x, y) of it from `c`.
    private func box(_ c: CGPoint, _ s: CGFloat, _ x: CGFloat, _ y: CGFloat, _ pw: CGFloat, _ ph: CGFloat) -> CGRect {
        CGRect(x: c.x + (x - pw / 2) * s, y: c.y + (y - ph / 2) * s, width: pw * s, height: ph * s)
    }

    /// Leads on a small sign are drawn finer, so a pip's glass is not all came.
    private func weight(_ s: CGFloat) -> CGFloat { min(1, max(0.55, s / (w * 0.34))) }

    // MARK: Denari

    /// A ruby rim, a wheel of yellow cut by its spokes, a blue boss at the hub; `rich`
    /// strings white pearls round the rim.
    private func coin(_ c: CGPoint, _ s: CGFloat, rich: Bool) {
        let k = weight(s)
        pane(ring(c, s * 0.47), .ruby, weight: k)
        if rich && fine && s >= 20 {
            beads(stations(round: circle(c, s * 0.415), pitch: s * 0.1), radius: s * 0.026)
        }
        let count = s >= 26 ? 12 : s >= 9 ? 8 : 0
        var spokes = Path()
        for k in 0..<count {
            let angle = CGFloat(k) * 2 * .pi / CGFloat(count) - .pi / 2
            spokes.move(to: along(c, angle, s * 0.12))
            spokes.addLine(to: along(c, angle, s * 0.36))
        }
        pane(ring(c, s * 0.355), .amber, seams: spokes, folds: s >= 30 ? petals(c, s, count) : Path(), weight: k)
        pane(ring(c, s * 0.13), .cobalt, weight: k)
        if s >= 30 { flat(ring(c, s * 0.045), .white, weight: 0.5) }
    }

    /// A trefoil painted in each light of a large coin's wheel.
    private func petals(_ c: CGPoint, _ s: CGFloat, _ count: Int) -> Path {
        var path = Path()
        for k in 0..<count {
            let angle = (CGFloat(k) + 0.5) * 2 * .pi / CGFloat(count) - .pi / 2
            let tip = along(c, angle, s * 0.31), foot = along(c, angle, s * 0.17)
            path.move(to: foot)
            path.addQuadCurve(to: tip, control: along(c, angle - 0.16, s * 0.25))
            path.addQuadCurve(to: foot, control: along(c, angle + 0.16, s * 0.25))
        }
        return path
    }

    // MARK: Coppe

    /// A chalice of yellow glass: foot, stem, a ruby knop, the bowl leaded down its middle
    /// and a lip of white.
    private func cup(_ c: CGPoint, _ s: CGFloat) {
        let k = weight(s)
        pane(Trapezoid(topRatio: 0.3).path(in: box(c, s, 0, 0.40, 0.58, 0.14)), .amber, weight: k)
        pane(Path(box(c, s, 0, 0.27, 0.11, 0.16)), .amber, weight: k)
        pane(Path(ellipseIn: box(c, s, 0, 0.19, 0.28, 0.12)), .ruby, weight: k)
        var seam = Path()
        if s >= 14 {
            seam.move(to: CGPoint(x: c.x, y: c.y - s * 0.3))
            seam.addLine(to: CGPoint(x: c.x, y: c.y + s * 0.16))
        }
        pane(Bowl(roundness: 0.85).path(in: box(c, s, 0, -0.07, 0.76, 0.46)), .amber, seams: seam, weight: k)
        pane(Capsule().path(in: box(c, s, 0, -0.30, 0.84, 0.1)), .white, weight: k)
    }

    // MARK: Spade

    /// A broad blade of white glass upright, leaded down its ridge so one side holds the
    /// light and the other the blue of steel; a yellow guard and pommel, a ruby grip.
    private func sword(_ c: CGPoint, _ s: CGFloat) {
        let k = weight(s)
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: c.x + x * s, y: c.y + y * s) }
        let side: (CGFloat) -> Path = { sign in
            Path { path in
                path.addLines([at(0, -0.49), at(sign * 0.12, -0.33), at(sign * 0.11, 0.15), at(0, 0.15)])
                path.closeSubpath()
            }
        }
        if s >= 16 {
            pane(side(-1), .white, weight: k)
            pane(side(1), .steel, weight: k)
        } else {
            var blade = side(-1)
            blade.addPath(side(1))
            pane(blade, .white, weight: k)
        }
        pane(Capsule().path(in: box(c, s, 0, 0.175, 0.52, 0.075)), .amber, weight: k)
        pane(Path(box(c, s, 0, 0.285, 0.08, 0.15)), .ruby, weight: k)
        pane(ring(at(0, 0.395), s * 0.058), .amber, weight: k)
    }

    // MARK: Bastoni

    /// A cudgel of brown glass thickening to a blunt head, leaded across where it swells,
    /// a knot of yellow on it and two leaves of green.
    private func club(_ c: CGPoint, _ s: CGFloat) {
        let k = weight(s)
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: c.x + x * s, y: c.y + y * s) }
        let leaf = Leaf().path(in: CGRect(x: -s * 0.07, y: -s * 0.26, width: s * 0.14, height: s * 0.26))
        for (x, y, angle) in [(-0.06, 0.12, -0.95), (0.06, -0.06, 0.95)] as [(CGFloat, CGFloat, CGFloat)] {
            let base = at(x, y)
            let place = CGAffineTransform(rotationAngle: angle).concatenating(CGAffineTransform(translationX: base.x, y: base.y))
            pane(leaf.applying(place), .leaf, weight: k * 0.8)
        }
        let body = Path { path in
            path.move(to: at(-0.06, 0.47))
            path.addQuadCurve(to: at(-0.125, -0.36), control: at(-0.075, 0))
            path.addQuadCurve(to: at(0.125, -0.36), control: at(0, -0.57))
            path.addQuadCurve(to: at(0.06, 0.47), control: at(0.075, 0))
            path.addQuadCurve(to: at(-0.06, 0.47), control: at(0, 0.5))
        }
        var seams = Path()
        if s >= 14 {
            for (y, half) in [(-0.27, 0.11), (0.22, 0.08)] as [(CGFloat, CGFloat)] {
                seams.move(to: at(-half, y))
                seams.addLine(to: at(half, y + 0.02))
            }
        }
        pane(body, .wood, seams: seams, weight: k)
        if s >= 14 { flat(Path(ellipseIn: box(c, s, 0.03, -0.12, 0.07, 0.05)), .amber, weight: 0.5) }
    }
}
