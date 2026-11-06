import ScopaCore
import SwiftUI

/// The four signs as a cart painter would letter them, each `s` points across and centred
/// on `c`: a coin that is a rosette, a goblet banded in cobalt, a paladin's broadsword, and a
/// baton turned and painted like one of the cart's own spokes.
extension CarrettoPanel {
    /// `rich` is the settebello's coin: its petals in two colours, set in a ring of white.
    func sign(_ suit: Suit, at c: CGPoint, size s: CGFloat, rich: Bool = false) {
        switch suit {
        case .coins: coin(c, s, rich: rich)
        case .cups: cup(c, s)
        case .swords: sword(c, s)
        case .clubs: turned(0.13, about: c).club(c, s)
        }
    }

    /// A rect `pw` by `ph` of the sign's size, its centre (x, y) of it from `c`.
    private func box(_ c: CGPoint, _ s: CGFloat, _ x: CGFloat, _ y: CGFloat, _ pw: CGFloat, _ ph: CGFloat) -> CGRect {
        CGRect(x: c.x + (x - pw / 2) * s, y: c.y + (y - ph / 2) * s, width: pw * s, height: ph * s)
    }

    private func ring(_ c: CGPoint, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    }

    /// Dots and petals, in points: too fine to paint below this.
    private func detailed(_ s: CGFloat) -> Bool { s >= 12 }

    // MARK: Denari

    /// A rosette: a vermilion rim dotted in yellow, a yellow heart, eight petals round a
    /// green eye.
    private func coin(_ c: CGPoint, _ s: CGFloat, rich: Bool) {
        if rich && detailed(s) { paint(ring(c, s * 0.53), CarrettoPaint.bianco) }
        paint(ring(c, s * 0.47), CarrettoPaint.rosso)
        if detailed(s) {
            let studs = (0..<12).map { k -> CGPoint in
                let angle = CGFloat(k) * .pi / 6
                return CGPoint(x: c.x + cos(angle) * s * 0.41, y: c.y + sin(angle) * s * 0.41)
            }
            dots(studs, radius: s * 0.028, CarrettoPaint.giallo)
        }
        paint(ring(c, s * 0.345), CarrettoPaint.giallo)
        if s >= 9 { petals(c, s, rich: rich) }
        paint(ring(c, s * (s >= 9 ? 0.085 : 0.12)), rich ? CarrettoPaint.bianco : CarrettoPaint.verde, line: 0.7)
    }

    private func petals(_ c: CGPoint, _ s: CGFloat, rich: Bool) {
        let petal = Leaf().path(in: CGRect(x: -s * 0.055, y: -s * 0.30, width: s * 0.11, height: s * 0.30))
        for k in 0..<8 {
            let colour = rich && k.isMultiple(of: 2) ? CarrettoPaint.blu : CarrettoPaint.rosso
            let place = CGAffineTransform(rotationAngle: CGFloat(k) * .pi / 4)
                .concatenating(CGAffineTransform(translationX: c.x, y: c.y))
            paint(petal.applying(place), colour, line: 0.6)
        }
    }

    // MARK: Coppe

    /// A yellow goblet with a vermilion lip and foot, a green knop, and a cobalt band round
    /// the bowl dotted in white.
    private func cup(_ c: CGPoint, _ s: CGFloat) {
        paint(Trapezoid(topRatio: 0.32).path(in: box(c, s, 0, 0.415, 0.58, 0.12)), CarrettoPaint.rosso)
        paint(Path(box(c, s, 0, 0.29, 0.10, 0.16)), CarrettoPaint.giallo)
        paint(Path(ellipseIn: box(c, s, 0, 0.215, 0.27, 0.10)), CarrettoPaint.verde)
        let bowl = Bowl(roundness: 0.9).path(in: box(c, s, 0, -0.045, 0.78, 0.46))
        paint(bowl, CarrettoPaint.giallo)
        if s >= 9 { enamel(bowl, c, s) }
        paint(Capsule().path(in: box(c, s, 0, -0.275, 0.86, 0.085)), CarrettoPaint.rosso)
    }

    private func enamel(_ bowl: Path, _ c: CGPoint, _ s: CGFloat) {
        var inside = context
        inside.clip(to: bowl)
        let band = box(c, s, 0, -0.15, 0.80, 0.11)
        inside.fill(Path(band), with: .color(CarrettoPaint.blu))
        guard detailed(s) else { return }
        inside.stroke(Path(band), with: .color(CarrettoPaint.nero), lineWidth: line * 0.7)
        dots((0..<5).map { CGPoint(x: c.x + (CGFloat($0) - 2) * s * 0.14, y: band.midY) }, radius: s * 0.024,
             CarrettoPaint.bianco)
        if s >= 24 {
            let base = CGPoint(x: c.x, y: c.y + s * 0.09)
            for (tilt, colour) in [(-0.9, CarrettoPaint.verde), (0.9, CarrettoPaint.verde), (0, CarrettoPaint.rosso)]
                as [(CGFloat, Color)] {
                leaf(base, length: 0.075 * s / w, breadth: 0.045 * s / w, angle: tilt, colour, line: 0.6)
            }
        }
    }

    // MARK: Spade

    /// A paladin's broadsword: a steel blade with its far side in shade and a fuller down
    /// it, a yellow guard with its quillons curled up to red knobs, a red grip bound in
    /// yellow, a yellow pommel.
    private func sword(_ c: CGPoint, _ s: CGFloat) {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: c.x + x * s, y: c.y + y * s) }
        let blade = Path { path in
            path.addLines([at(0, -0.50), at(0.088, -0.39), at(0.08, 0.16), at(-0.08, 0.16), at(-0.088, -0.39)])
            path.closeSubpath()
        }
        context.fill(blade, with: .color(CarrettoPot.acciaio.body))
        if s >= 9 {
            let far = Path { path in
                path.addLines([at(0, -0.50), at(0.088, -0.39), at(0.08, 0.16), at(0, 0.16)])
                path.closeSubpath()
            }
            context.fill(far, with: .color(CarrettoPot.acciaio.shade))
        }
        if detailed(s) {
            context.stroke(Path { $0.move(to: at(0, -0.40)); $0.addLine(to: at(0, 0.13)) },
                           with: .color(CarrettoPaint.nero.opacity(0.55)), lineWidth: max(0.3, s * 0.012))
            context.stroke(Path { $0.move(to: at(-0.045, -0.36)); $0.addLine(to: at(-0.042, 0.10)) },
                           with: .color(.white), style: StrokeStyle(lineWidth: max(0.3, s * 0.018), lineCap: .round))
        }
        context.stroke(blade, with: .color(CarrettoPaint.nero), lineWidth: line)
        crossGuard(c, s)
        paint(Path(box(c, s, 0, 0.29, 0.085, 0.17)), CarrettoPaint.rosso)
        if detailed(s) {
            for y in [0.26, 0.335] as [CGFloat] { paint(Path(box(c, s, 0, y, 0.11, 0.026)), CarrettoPaint.giallo, line: 0.5) }
        }
        paint(ring(at(0, 0.42), s * 0.068), CarrettoPaint.giallo)
        if detailed(s) { dots([at(0, 0.42)], radius: s * 0.025, CarrettoPaint.rosso) }
    }

    /// The cross-guard, its quillons curling up towards the point.
    private func crossGuard(_ c: CGPoint, _ s: CGFloat) {
        let bar = Ribbon(spine: [CGPoint(x: 0.08, y: 0.40), CGPoint(x: 0.24, y: 0.47), CGPoint(x: 0.5, y: 0.48),
                                 CGPoint(x: 0.76, y: 0.47), CGPoint(x: 0.92, y: 0.40)],
                         widths: [0.10, 0.12, 0.13, 0.12, 0.10])
        let area = box(c, s, 0, 0.18, 0.66, 0.66)
        paint(bar.path(in: area), CarrettoPaint.giallo)
        for side in [-1, 1] as [CGFloat] {
            paint(ring(CGPoint(x: c.x + side * s * 0.29, y: c.y + s * 0.09), s * 0.048), CarrettoPaint.rosso, line: 0.8)
        }
    }

    // MARK: Bastoni

    /// A baton turned like a cart's spoke and painted the same: a yellow body swelling to its
    /// head, wound with a vermilion stripe, green collars under the head and at the grip,
    /// and a red knob on top. Drawn upright on a panel already turned.
    fileprivate func club(_ c: CGPoint, _ s: CGFloat) {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: c.x + x * s, y: c.y + y * s) }
        let body = Path { path in
            path.move(to: at(-0.065, 0.46))
            path.addQuadCurve(to: at(-0.165, -0.25), control: at(-0.085, 0.06))
            path.addQuadCurve(to: at(0.165, -0.25), control: at(0, -0.50))
            path.addQuadCurve(to: at(0.065, 0.46), control: at(0.085, 0.06))
            path.addQuadCurve(to: at(-0.065, 0.46), control: at(0, 0.49))
        }
        context.fill(body, with: .color(CarrettoPaint.giallo))
        if s >= 10 { within(body).stripes(c, s) }
        context.stroke(body, with: .color(CarrettoPaint.nero), lineWidth: line)
        paint(Path(ellipseIn: box(c, s, 0, -0.42, 0.13, 0.11)), CarrettoPaint.rosso, line: 0.8)
        paint(Capsule().path(in: box(c, s, 0, -0.19, 0.34, 0.07)), CarrettoPaint.verde, line: 0.8)
        paint(Capsule().path(in: box(c, s, 0, 0.35, 0.17, 0.06)), CarrettoPaint.verde, line: 0.8)
    }

    /// The vermilion wound round a baton, on a panel clipped to it.
    private func stripes(_ c: CGPoint, _ s: CGFloat) {
        var bands = Path()
        var y: CGFloat = -0.30
        while y < 0.40 {
            bands.addLines([CGPoint(x: c.x - s * 0.2, y: c.y + (y + 0.06) * s), CGPoint(x: c.x + s * 0.2, y: c.y + (y - 0.06) * s),
                            CGPoint(x: c.x + s * 0.2, y: c.y + (y + 0.02) * s), CGPoint(x: c.x - s * 0.2, y: c.y + (y + 0.14) * s)])
            bands.closeSubpath()
            y += 0.16
        }
        context.fill(bands, with: .color(CarrettoPaint.rosso))
    }
}
