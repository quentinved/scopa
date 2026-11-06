import SwiftUI

/// The cart painter's ornament: fronds of acanthus running out of a rose and curling to a
/// red eye, each leaf in two tones of its pot, and a ribbon to letter a name on.
extension CarrettoPanel {
    /// A top-right corner's ornament, turned for the bottom-left: a rose tucked in the corner,
    /// a frond running along each edge from it and curling back on itself, a tongue of leaf
    /// between them.
    func corner(_ pot: CarrettoPot, rose: Color) {
        let heart: (CGFloat, CGFloat) = (0.842, 0.158)
        frond(from: heart, lead: (0.772, 0.104), eye: (0.695, 0.15), radius: 0.047, start: -.pi / 2, spin: -1, pot)
        frond(from: heart, lead: (0.896, 0.228), eye: (0.864, 0.31), radius: 0.047, start: 0, spin: 1, pot)
        leaf(p(heart.0, heart.1), length: 0.085, breadth: 0.05, angle: -.pi * 0.75, pot.body)
        if fine { draw([(heart.0 - 0.012, heart.1 + 0.012), (heart.0 - 0.05, heart.1 + 0.05)], pot.shade, 0.005) }
        blossom(p(heart.0, heart.1), radius: w * 0.03, rose, line: true)
    }

    /// A frond from `base` through `lead`, coiling into a volute `radius` card widths across
    /// round `eye`: from `start` radians, clockwise for a `spin` of 1, anticlockwise for -1.
    func frond(from base: (CGFloat, CGFloat), lead: (CGFloat, CGFloat), eye: (CGFloat, CGFloat), radius r: CGFloat,
               start: CGFloat, spin: CGFloat, _ pot: CarrettoPot) {
        let steps = 9
        let coil = (0...steps).map { k -> (CGFloat, CGFloat) in
            let t = CGFloat(k) / CGFloat(steps), angle = start + spin * t * 1.55 * .pi, reach = r * (1 - 0.72 * t)
            return (eye.0 + cos(angle) * reach, eye.1 + sin(angle) * reach)
        }
        let spine = [base, lead] + coil
        let widths = [r * 0.55, r * 0.95] + (0...steps).map { r * (0.85 - 0.68 * CGFloat($0) / CGFloat(steps)) }
        paint(limb(spine, widths), pot.body)
        if fine {
            draw(Array(spine.dropFirst().dropLast(3)), pot.shade, r * 0.14)
            draw(Array(spine.dropLast(5)), CarrettoPaint.bianco.opacity(0.75), r * 0.06)
        }
        let end = p(coil[steps].0, coil[steps].1)
        dots([end], radius: w * r * 0.26, CarrettoPaint.nero)
        dots([end], radius: w * r * 0.18, pot.body == CarrettoPaint.rosso ? CarrettoPaint.giallo : CarrettoPaint.rosso)
    }

    /// A pointed leaf or petal from `base`, laid outward at `angle` (0 is up).
    func leaf(_ base: CGPoint, length: CGFloat, breadth: CGFloat, angle: CGFloat, _ colour: Color, line: CGFloat = 0.8) {
        let shape = Leaf().path(in: CGRect(x: -breadth / 2 * w, y: -length * w, width: breadth * w, height: length * w))
        paint(shape.applying(CGAffineTransform(rotationAngle: angle)
            .concatenating(CGAffineTransform(translationX: base.x, y: base.y))), colour, line: line)
    }

    // MARK: Ribbon

    /// A white ribbon across the card at `y`, its swallow-cut ends folded behind it.
    func ribbon(y: CGFloat, from left: CGFloat, to right: CGFloat) {
        let half: CGFloat = 0.037, drop: CGFloat = 0.022
        let tail: [(CGFloat, CGFloat)] = [(left + 0.03, y - half + drop), (left - 0.085, y - half + drop),
                                          (left - 0.058, y + drop), (left - 0.085, y + half + drop),
                                          (left + 0.03, y + half + drop)]
        paint(polygon(tail), CarrettoPot.bianco.shade)
        paint(polygon(mirrored(tail)), CarrettoPot.bianco.shade)
        var band = Path()
        band.move(to: p(left, y - half))
        band.addQuadCurve(to: p(right, y - half), control: p(0.5, y - half - 0.02))
        band.addLine(to: p(right, y + half))
        band.addQuadCurve(to: p(left, y + half), control: p(0.5, y + half - 0.02))
        band.closeSubpath()
        paint(band, CarrettoPaint.bianco)
    }

    // MARK: Flowers

    /// Five round petals about a heart, dabbed; ringed in black if `line`.
    func blossom(_ c: CGPoint, radius r: CGFloat, _ colour: Color, line: Bool = false) {
        let petals = (0..<5).map { k -> CGPoint in
            let angle = CGFloat(k) * 2 * .pi / 5 - .pi / 2
            return CGPoint(x: c.x + cos(angle) * r, y: c.y + sin(angle) * r)
        }
        dots(petals, radius: r * (line ? 0.78 : 0.62), CarrettoPaint.nero)
        dots(petals, radius: r * (line ? 0.66 : 0.48), colour)
        if line { dots([c], radius: r * 0.55, CarrettoPaint.nero) }
        dots([c], radius: r * (line ? 0.43 : 0.42), colour == CarrettoPaint.giallo ? CarrettoPaint.rosso : CarrettoPaint.giallo)
    }

    /// Small four-dot flowers strewn over a cloth in a half-drop, clipped to it.
    func strew(_ piece: Path, _ colour: Color, pitch: CGFloat = 0.075) {
        guard fine else { return }
        let box = piece.boundingRect, step = pitch * w, r = w * 0.0075
        var marks: [CGPoint] = []
        var row = 0
        var y = box.minY + step * 0.4
        while y < box.maxY {
            var x = box.minX + (row.isMultiple(of: 2) ? step * 0.3 : step * 0.8)
            while x < box.maxX {
                marks += [CGPoint(x: x - r * 1.4, y: y), CGPoint(x: x + r * 1.4, y: y), CGPoint(x: x, y: y - r * 1.4),
                          CGPoint(x: x, y: y + r * 1.4)]
                x += step
            }
            y += step * 0.9
            row += 1
        }
        within(piece).dots(marks, radius: r, colour)
    }
}
