import SwiftUI

// The shapes the league medal is cut from. Kept apart from the rest of the art so the
// widget extension can borrow the medal without the card faces and seat marks around it.

/// A round plate with flat teeth cut round its edge.
struct Cog: InsettableShape {
    var teeth: Int
    /// How deep the teeth are cut, as a fraction of the radius.
    var depth: CGFloat = 0.12
    var inset: CGFloat = 0

    func inset(by amount: CGFloat) -> Cog {
        var copy = self
        copy.inset += amount
        return copy
    }

    func path(in rect: CGRect) -> Path {
        let centre = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2 - inset
        let inner = outer * (1 - depth)
        let step = .pi * 2 / Double(teeth)
        func point(_ angle: Double, _ radius: CGFloat) -> CGPoint {
            CGPoint(x: centre.x + cos(angle) * radius, y: centre.y + sin(angle) * radius)
        }
        var path = Path()
        for index in 0..<teeth {
            let angle = Double(index) * step - .pi / 2
            let corners = [
                point(angle - step * 0.20, outer),
                point(angle + step * 0.20, outer),
                point(angle + step * 0.30, inner),
                point(angle + step * 0.70, inner),
            ]
            if index == 0 { path.move(to: corners[0]) } else { path.addLine(to: corners[0]) }
            for corner in corners.dropFirst() { path.addLine(to: corner) }
        }
        path.closeSubpath()
        return path
    }
}

/// A leaf, pointed at the top and swelling below the middle.
///
/// Each side is one curve cut in half at its widest point, which is the same outline a
/// single quadratic from tip to tip draws. The halves are there so the two widest points
/// are on the path rather than implied by a control point: a path whose own points all sit
/// on one vertical line has a flat bounding box, and a gradient fill given a flat box
/// paints nothing — the laurel was invisible wherever it was struck in gold.
struct Leaf: Shape {
    func path(in r: CGRect) -> Path {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: r.minX + r.width * x, y: r.minY + r.height * y)
        }
        var p = Path()
        p.move(to: at(0.50, 1.00))
        p.addQuadCurve(to: at(0.25, 0.54), control: at(0.25, 0.79))
        p.addQuadCurve(to: at(0.50, 0.00), control: at(0.25, 0.29))
        p.addQuadCurve(to: at(0.75, 0.54), control: at(0.75, 0.29))
        p.addQuadCurve(to: at(0.50, 1.00), control: at(0.75, 0.79))
        p.closeSubpath()
        return p
    }
}
