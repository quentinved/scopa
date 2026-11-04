import SwiftUI

/// La Superba's plate, engraved like the others: back in Liguria's corner, so the sea runs
/// under it as it does under the first plate. Boccadasse's tall houses with their shutters down
/// the left, a gozzo drawn up below them, and the Lanterna over the harbour on the right, its
/// light out across the water. Line art only, each a pure function of the rect it is laid in.
extension Engraving {
    /// Boccadasse's houses shoulder to shoulder up the left: tall and narrow, a cornice under
    /// each roof, and a window or two a floor, every one between its shutters.
    static func boccadasse(_ rect: CGRect) -> Path {
        let foot = rect.minY + rect.height * 0.66
        let houses: [(width: CGFloat, height: CGFloat)] = [(34, 128), (30, 162), (40, 112), (32, 146), (28, 96)]
        var path = Path()
        var x = rect.minX - 8
        for house in houses {
            let top = foot - house.height
            path.addLines([CGPoint(x: x, y: foot), CGPoint(x: x, y: top), CGPoint(x: x + house.width, y: top),
                           CGPoint(x: x + house.width, y: foot)])
            path.move(to: CGPoint(x: x - 2, y: top + 5))
            path.addLine(to: CGPoint(x: x + house.width + 2, y: top + 5))
            let windows: [CGFloat] = house.width >= 34 ? [0.3, 0.7] : [0.5]
            var sill = foot - 34
            while sill - 12 > top + 12 {
                for across in windows {
                    path.addPath(shuttered(CGPoint(x: x + house.width * across, y: sill)))
                }
                sill -= 28
            }
            x += house.width
        }
        path.move(to: CGPoint(x: rect.minX - 10, y: foot))
        path.addLine(to: CGPoint(x: x + 30, y: foot))
        return path
    }

    /// A window `sill` up, 6 across and 10 high, with a shutter folded back on either side.
    private static func shuttered(_ sill: CGPoint) -> Path {
        var path = Path()
        path.addRect(CGRect(x: sill.x - 3, y: sill.y - 10, width: 6, height: 10))
        for side: CGFloat in [-1, 1] {
            let hinge = sill.x + side * 3
            path.addLines([CGPoint(x: hinge, y: sill.y), CGPoint(x: hinge + side * 4, y: sill.y - 1),
                           CGPoint(x: hinge + side * 4, y: sill.y - 11), CGPoint(x: hinge, y: sill.y - 10)])
        }
        return path
    }

    /// A gozzo pulled up on the slipway under the houses: the hull with its high stem and stern,
    /// the rail along it and an oar laid across.
    static func gozzo(_ rect: CGRect) -> Path {
        let keel = CGPoint(x: rect.minX + rect.width * 0.27, y: rect.minY + rect.height * 0.69)
        let half: CGFloat = 40
        var path = Path()
        path.move(to: CGPoint(x: keel.x - half - 6, y: keel.y - 22))
        path.addQuadCurve(to: CGPoint(x: keel.x, y: keel.y), control: CGPoint(x: keel.x - half + 2, y: keel.y))
        path.addQuadCurve(to: CGPoint(x: keel.x + half + 6, y: keel.y - 22), control: CGPoint(x: keel.x + half - 2, y: keel.y))
        path.move(to: CGPoint(x: keel.x - half - 2, y: keel.y - 14))
        path.addQuadCurve(to: CGPoint(x: keel.x + half + 2, y: keel.y - 14), control: CGPoint(x: keel.x, y: keel.y - 6))
        path.move(to: CGPoint(x: keel.x - half + 6, y: keel.y - 4))
        path.addLine(to: CGPoint(x: keel.x + half - 2, y: keel.y - 24))
        return path
    }

    /// The Lanterna on its rock: two square towers stacked, each under a crenellated gallery,
    /// the glazed lantern and its dome on top, and the beam going out over the sea.
    static func lanterna(_ rect: CGRect) -> Path {
        let x = rect.minX + rect.width * 0.84
        let foot = rect.minY + rect.height * 0.62
        let lower = foot - 116, upper = lower - 100
        var path = Path()
        path.move(to: CGPoint(x: x - 52, y: foot + 16))
        path.addQuadCurve(to: CGPoint(x: x - 22, y: foot), control: CGPoint(x: x - 42, y: foot + 2))
        path.addLine(to: CGPoint(x: x + 22, y: foot))
        path.addQuadCurve(to: CGPoint(x: x + 56, y: foot + 18), control: CGPoint(x: x + 46, y: foot + 2))
        path.addLines([CGPoint(x: x - 18, y: foot), CGPoint(x: x - 16, y: lower), CGPoint(x: x + 16, y: lower),
                       CGPoint(x: x + 18, y: foot)])
        path.addPath(gallery(x, at: lower, half: 21))
        path.addLines([CGPoint(x: x - 14, y: lower - 8), CGPoint(x: x - 13, y: upper), CGPoint(x: x + 13, y: upper),
                       CGPoint(x: x + 14, y: lower - 8)])
        path.addPath(gallery(x, at: upper, half: 18))
        for sill in [foot - 26, foot - 70, lower - 30, lower - 66] {
            path.addRect(CGRect(x: x - 2, y: sill - 10, width: 4, height: 10))
        }
        let room = upper - 8
        path.addRect(CGRect(x: x - 8, y: room - 18, width: 16, height: 18))
        path.move(to: CGPoint(x: x, y: room - 18))
        path.addLine(to: CGPoint(x: x, y: room))
        path.move(to: CGPoint(x: x - 10, y: room - 18))
        path.addQuadCurve(to: CGPoint(x: x + 10, y: room - 18), control: CGPoint(x: x, y: room - 34))
        path.move(to: CGPoint(x: x, y: room - 26))
        path.addLine(to: CGPoint(x: x, y: room - 38))
        path.addPath(beam(from: CGPoint(x: x - 12, y: room - 9), reach: rect.width * 0.42))
        return path
    }

    /// A gallery round a tower top at `y`: the slab, the corbels under it and the merlons on it.
    private static func gallery(_ x: CGFloat, at y: CGFloat, half: CGFloat) -> Path {
        var path = Path()
        path.addRect(CGRect(x: x - half, y: y - 6, width: half * 2, height: 6))
        for corbel in stride(from: -half + 4, through: half - 4, by: 7) {
            path.move(to: CGPoint(x: x + corbel, y: y))
            path.addLine(to: CGPoint(x: x + corbel * 0.85, y: y + 5))
        }
        var left = x - half
        while left + 4 <= x + half {
            path.addRect(CGRect(x: left, y: y - 12, width: 4, height: 6))
            left += 8
        }
        return path
    }

    /// The light going out left from the lantern: two rays opening apart, drawn in dashes.
    private static func beam(from lamp: CGPoint, reach: CGFloat) -> Path {
        var path = Path()
        for spread: CGFloat in [-26, 18] {
            let end = CGPoint(x: lamp.x - reach, y: lamp.y + spread)
            let dashes = 9
            for dash in 0..<dashes {
                let a = CGFloat(dash) / CGFloat(dashes), b = a + 0.55 / CGFloat(dashes)
                path.move(to: CGPoint(x: lamp.x + (end.x - lamp.x) * a, y: lamp.y + (end.y - lamp.y) * a))
                path.addLine(to: CGPoint(x: lamp.x + (end.x - lamp.x) * b, y: lamp.y + (end.y - lamp.y) * b))
            }
        }
        return path
    }
}
