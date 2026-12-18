import SwiftUI

/// Le Feste's plate, engraved like the others: the comet over the village on a snowy night,
/// and the Befana crossing the sky on her broom, which in Italian is a scopa. Line art only,
/// each a pure function of the rect it is laid in.
extension Engraving {
    /// The stella cometa, top left: eight points, and a tail of three strokes trailing behind.
    static func comet(_ rect: CGRect) -> Path {
        let star = pt(rect.minX + rect.width * 0.2, rect.minY + rect.height * 0.17)
        var path = Path()
        for point in 0..<8 {
            let angle = CGFloat(point) * .pi / 4
            let reach: CGFloat = point % 2 == 0 ? 17 : 8
            path.move(to: star)
            path.addLine(to: pt(star.x + cos(angle) * reach, star.y + sin(angle) * reach))
        }
        for (rise, length) in [(CGFloat(38), CGFloat(92)), (26, 104), (12, 90)] {
            path.move(to: pt(star.x + 14, star.y - 6))
            path.addQuadCurve(to: pt(star.x + length, star.y - rise),
                              control: pt(star.x + length * 0.5, star.y - rise * 0.2))
        }
        return path
    }

    /// The Befana, flying left to right: the broom with its bristles behind, her hunched in a
    /// shawl with a headscarf and a hooked nose, and the sack on her back. On the left, where
    /// the road never comes at that height: on an iPad it sways less and a table sat on her.
    static func befana(_ rect: CGRect) -> Path {
        let x = rect.minX + rect.width * 0.27
        let y = rect.minY + rect.height * 0.33
        var path = Path()
        // The broom: the stick, the binding, and the bristles fanning out behind.
        path.move(to: pt(x - 52, y + 10))
        path.addLine(to: pt(x + 56, y - 9))
        path.addLines([pt(x - 52, y + 6), pt(x - 86, y + 1), pt(x - 88, y + 24), pt(x - 52, y + 14)])
        path.closeSubpath()
        for bristle in [CGFloat(6), 12, 18] {
            path.move(to: pt(x - 58, y + 10))
            path.addLine(to: pt(x - 86, y + bristle))
        }
        // The shawl: a hump of a back, and the front falling to the stick.
        path.move(to: pt(x - 20, y + 4))
        path.addQuadCurve(to: pt(x + 4, y - 32), control: pt(x - 24, y - 24))
        path.addQuadCurve(to: pt(x + 17, y - 2), control: pt(x + 15, y - 22))
        // Her head, the scarf over it with its tail flying, and the nose.
        path.addEllipse(in: CGRect(x: x + 2, y: y - 46, width: 12, height: 12))
        path.move(to: pt(x + 1, y - 39))
        path.addQuadCurve(to: pt(x + 13, y - 45), control: pt(x + 5, y - 53))
        path.addLines([pt(x + 2, y - 43), pt(x - 11, y - 48), pt(x - 6, y - 38)])
        path.addLines([pt(x + 14, y - 41), pt(x + 21, y - 37), pt(x + 14, y - 36)])
        // An arm to the stick, and a leg with its broken shoe.
        path.move(to: pt(x + 9, y - 22))
        path.addLine(to: pt(x + 27, y - 5))
        path.addLines([pt(x + 9, y), pt(x + 15, y + 15), pt(x + 22, y + 13)])
        // The sack, tied at the neck.
        path.addEllipse(in: CGRect(x: x - 40, y: y - 30, width: 22, height: 26))
        path.addLines([pt(x - 33, y - 30), pt(x - 29, y - 37), pt(x - 25, y - 30)])
        return path
    }

    /// Snow coming down between the sky and the roofs: flakes of three crossed strokes.
    static func snow(_ rect: CGRect) -> Path {
        let flakes: [(x: CGFloat, y: CGFloat, size: CGFloat)] = [
            (0.08, 0.44, 5), (0.3, 0.4, 4), (0.5, 0.2, 4), (0.9, 0.14, 5), (0.7, 0.24, 3), (0.84, 0.42, 4),
            (0.14, 0.5, 4), (0.6, 0.48, 5), (0.36, 0.56, 3), (0.92, 0.55, 4), (0.74, 0.58, 3), (0.06, 0.62, 3),
        ]
        var path = Path()
        for flake in flakes {
            let centre = pt(rect.minX + rect.width * flake.x, rect.minY + rect.height * flake.y)
            for arm in 0..<3 {
                let angle = CGFloat(arm) * .pi / 3 + .pi / 6
                let reach = pt(cos(angle) * flake.size, sin(angle) * flake.size)
                path.move(to: pt(centre.x - reach.x, centre.y - reach.y))
                path.addLine(to: pt(centre.x + reach.x, centre.y + reach.y))
            }
        }
        return path
    }

    /// The village under the snow: gabled houses across the plate, a lit window in each, a
    /// chimney smoking on every other one, the campanile among them, and drifts below.
    static func rooftops(_ rect: CGRect) -> Path {
        let foot = rect.minY + rect.height * 0.74
        let houses: [(width: CGFloat, height: CGFloat)] = [(52, 40), (40, 56), (58, 34), (22, 96), (48, 46),
                                                            (60, 36), (42, 58), (54, 42), (46, 50)]
        var path = Path()
        var x = rect.minX - 8
        var index = 0
        while x < rect.maxX {
            let house = houses[index % houses.count]
            let eaves = foot - house.height
            let ridge = eaves - house.width * (house.width < 30 ? 1.1 : 0.36)
            path.addLines([pt(x, foot), pt(x, eaves), pt(x + house.width, eaves), pt(x + house.width, foot)])
            path.addLines([pt(x - 4, eaves), pt(x + house.width / 2, ridge), pt(x + house.width + 4, eaves)])
            if house.width < 30 {
                // The campanile: its bell arch, and a cross on the spire.
                path.addRect(CGRect(x: x + house.width / 2 - 4, y: eaves + 8, width: 8, height: 14))
                path.move(to: pt(x + house.width / 2, ridge))
                path.addLine(to: pt(x + house.width / 2, ridge - 12))
                path.move(to: pt(x + house.width / 2 - 4, ridge - 8))
                path.addLine(to: pt(x + house.width / 2 + 4, ridge - 8))
            } else {
                path.addRect(CGRect(x: x + house.width * 0.3, y: eaves + 10, width: 9, height: 11))
                if index % 2 == 0 {
                    let flue = x + house.width * 0.72
                    path.addRect(CGRect(x: flue, y: eaves - 18, width: 8, height: 14))
                    path.move(to: pt(flue + 4, eaves - 20))
                    path.addQuadCurve(to: pt(flue + 2, eaves - 38), control: pt(flue + 12, eaves - 30))
                    path.addQuadCurve(to: pt(flue + 8, eaves - 56), control: pt(flue - 6, eaves - 46))
                }
            }
            x += house.width + 6
            index += 1
        }
        for (down, span) in [(CGFloat(18), CGFloat(150)), (44, 190), (72, 130)] {
            var drift = rect.minX - span * 0.3
            path.move(to: pt(drift, foot + down))
            while drift < rect.maxX {
                path.addQuadCurve(to: pt(drift + span, foot + down), control: pt(drift + span / 2, foot + down - 10))
                drift += span
            }
        }
        return path
    }

    private static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
}
