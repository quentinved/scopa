import SwiftUI

/// The fourth road's plates, engraved like the others: the liner out of Genova with gulls
/// over it, the storm in mid-ocean, then the Statue of Liberty and Manhattan across the
/// harbour. Line art only, each a pure function of the rect it is laid in.
extension Engraving {
    // MARK: La Traversata

    /// The liner on a calm sea: a long hull raked at the bow with its row of portholes, two
    /// decks stepped back over it, two funnels leaning aft with their smoke, and a mast at
    /// either end with the stay between them.
    static func steamer(_ rect: CGRect) -> Path {
        let mid = rect.minX + rect.width * 0.5
        let water = rect.minY + rect.height * 0.5
        let half: CGFloat = 118
        let deck = water - 34
        var path = Path()
        path.move(to: pt(mid - half, deck))
        path.addLine(to: pt(mid + half + 14, deck - 6))
        path.addLine(to: pt(mid + half - 6, water))
        path.addLine(to: pt(mid - half + 10, water))
        path.addQuadCurve(to: pt(mid - half, deck), control: pt(mid - half - 6, water - 6))
        var port = mid - half + 20
        while port < mid + half - 14 {
            path.addEllipse(in: CGRect(x: port - 2.5, y: deck + 10, width: 5, height: 5))
            port += 14
        }
        path.addRect(CGRect(x: mid - 80, y: deck - 16, width: 150, height: 16))
        path.addRect(CGRect(x: mid - 56, y: deck - 30, width: 100, height: 14))
        for window in stride(from: mid - 74, through: mid + 64, by: 10) {
            path.move(to: pt(window, deck - 12))
            path.addLine(to: pt(window, deck - 5))
        }
        path.addRect(CGRect(x: mid + 30, y: deck - 40, width: 18, height: 10))
        for funnel in [mid - 30, mid + 8] {
            let base = deck - 30, top = base - 44
            path.addLines([pt(funnel - 8, base), pt(funnel - 14, top), pt(funnel + 4, top), pt(funnel + 10, base)])
            path.move(to: pt(funnel - 13, top + 8))
            path.addLine(to: pt(funnel + 5, top + 8))
            // The smoke trails aft, each puff bigger and higher than the last.
            for (puff, radius) in [CGFloat(7), 9, 11].enumerated() {
                let along = CGFloat(puff)
                path.addEllipse(in: CGRect(x: funnel - 14 - along * 22 - radius, y: top - 10 - along * 7 - radius,
                                           width: radius * 2, height: radius * 1.4))
            }
        }
        let fore = pt(mid + half - 30, deck - 5), aft = pt(mid - half + 24, deck)
        path.move(to: fore)
        path.addLine(to: pt(fore.x, fore.y - 86))
        path.move(to: aft)
        path.addLine(to: pt(aft.x, aft.y - 76))
        path.move(to: pt(aft.x, aft.y - 76))
        path.addLine(to: pt(fore.x, fore.y - 86))
        // The bow wave, folding back from the stem.
        path.move(to: pt(mid + half - 4, water - 2))
        path.addQuadCurve(to: pt(mid + half - 40, water + 8), control: pt(mid + half - 14, water + 9))
        return path
    }

    /// Gulls following the ship out: a few wings drawn as two strokes each.
    static func gulls(_ rect: CGRect) -> Path {
        let birds: [(x: CGFloat, y: CGFloat, span: CGFloat)] = [(0.16, 0.13, 9), (0.25, 0.18, 7), (0.7, 0.11, 8),
                                                                (0.8, 0.17, 6), (0.88, 0.12, 5)]
        var path = Path()
        for bird in birds {
            let body = pt(rect.minX + rect.width * bird.x, rect.minY + rect.height * bird.y)
            path.move(to: pt(body.x - bird.span, body.y))
            path.addQuadCurve(to: body, control: pt(body.x - bird.span / 2, body.y - bird.span * 0.7))
            path.addQuadCurve(to: pt(body.x + bird.span, body.y), control: pt(body.x + bird.span / 2, body.y - bird.span * 0.7))
        }
        return path
    }

    // MARK: La Tempesta

    /// Two banks of cloud across the top of the plate, scalloped, the lower one offset.
    static func thunderheads(_ rect: CGRect) -> Path {
        var path = Path()
        for (row, height) in [CGFloat(0.12), 0.19].enumerated() {
            let base = rect.minY + rect.height * height
            let span: CGFloat = row == 0 ? 52 : 40
            var x = rect.minX - CGFloat(row) * span / 2
            path.move(to: pt(x, base))
            while x < rect.maxX {
                path.addQuadCurve(to: pt(x + span, base), control: pt(x + span / 2, base - span * 0.55))
                x += span
            }
        }
        return path
    }

    /// Two bolts out of the cloud, each a zigzag with a fork.
    static func lightning(_ rect: CGRect) -> Path {
        var path = Path()
        for (across, down) in [(CGFloat(0.3), CGFloat(0.2)), (0.72, 0.22)] {
            let top = pt(rect.minX + rect.width * across, rect.minY + rect.height * down)
            let bolt = [top, pt(top.x - 14, top.y + 34), pt(top.x + 2, top.y + 40), pt(top.x - 16, top.y + 82),
                        pt(top.x + 4, top.y + 90), pt(top.x - 10, top.y + 128)]
            path.addLines(bolt)
            path.move(to: bolt[3])
            path.addLine(to: pt(bolt[3].x - 20, bolt[3].y + 22))
        }
        return path
    }

    /// Rain driving in slantwise between the cloud and the sea, in short dashes.
    static func rain(_ rect: CGRect) -> Path {
        var path = Path()
        var y = rect.minY + rect.height * 0.26
        var row = 0
        while y < rect.minY + rect.height * 0.54 {
            var x = rect.minX + CGFloat(row % 2) * 11
            while x < rect.maxX {
                path.move(to: pt(x, y))
                path.addLine(to: pt(x - 5, y + 12))
                x += 22
            }
            y += 26
            row += 1
        }
        return path
    }

    /// The sea standing up: rows of steep crests, each curling over at the top.
    static func crests(_ rect: CGRect, from start: CGFloat) -> Path {
        var path = Path()
        var y = rect.minY + rect.height * start
        var row = 0
        while y < rect.maxY - 8 {
            let span: CGFloat = 64
            var x = rect.minX - CGFloat(row % 2) * span / 2
            path.move(to: pt(x, y))
            while x < rect.maxX {
                let peak = pt(x + span * 0.62, y - 20)
                path.addQuadCurve(to: peak, control: pt(x + span * 0.45, y))
                path.addQuadCurve(to: pt(peak.x + 8, peak.y + 9), control: pt(peak.x + 10, peak.y - 2))
                path.move(to: peak)
                path.addQuadCurve(to: pt(x + span, y), control: pt(peak.x + 6, y - 4))
                x += span
            }
            y += 34
            row += 1
        }
        return path
    }

    // MARK: La Merica

    /// Liberty on her island, at the left: the fort's low walls, the pedestal with its door,
    /// the robe in folds, the tablet, the crown's rays and the torch held up.
    static func liberty(_ rect: CGRect) -> Path {
        let x = rect.minX + rect.width * 0.22
        let foot = rect.minY + rect.height * 0.62
        var path = Path()
        path.addLines([pt(x - 54, foot), pt(x - 40, foot - 12), pt(x + 40, foot - 12), pt(x + 54, foot)])
        let plinth = foot - 12
        path.addLines([pt(x - 22, plinth), pt(x - 22, plinth - 46), pt(x + 22, plinth - 46), pt(x + 22, plinth)])
        path.addRect(CGRect(x: x - 26, y: plinth - 52, width: 52, height: 6))
        path.addRect(CGRect(x: x - 4, y: plinth - 30, width: 8, height: 14))
        let stand = plinth - 52, shoulders = stand - 92
        path.move(to: pt(x - 16, stand))
        path.addQuadCurve(to: pt(x - 10, shoulders), control: pt(x - 18, stand - 50))
        path.move(to: pt(x + 16, stand))
        path.addQuadCurve(to: pt(x + 9, shoulders), control: pt(x + 17, stand - 50))
        path.move(to: pt(x - 4, stand))
        path.addQuadCurve(to: pt(x - 2, shoulders + 20), control: pt(x - 7, stand - 40))
        path.move(to: pt(x + 6, stand))
        path.addQuadCurve(to: pt(x + 3, shoulders + 26), control: pt(x + 8, stand - 36))
        path.move(to: pt(x - 10, shoulders))
        path.addLine(to: pt(x + 9, shoulders))
        path.addRect(CGRect(x: x + 9, y: shoulders + 14, width: 10, height: 20))
        path.addEllipse(in: CGRect(x: x - 5, y: shoulders - 13, width: 10, height: 12))
        let crown = pt(x, shoulders - 9)
        for ray in 0..<7 {
            let angle = (210 + CGFloat(ray) * 20) * .pi / 180
            path.move(to: pt(crown.x + cos(angle) * 7, crown.y + sin(angle) * 7))
            path.addLine(to: pt(crown.x + cos(angle) * 15, crown.y + sin(angle) * 15))
        }
        // The arm held up on her right, the viewer's left, and the torch in it.
        path.move(to: pt(x - 10, shoulders + 2))
        path.addLine(to: pt(x - 16, shoulders - 40))
        path.move(to: pt(x - 5, shoulders + 2))
        path.addLine(to: pt(x - 10, shoulders - 40))
        path.addRect(CGRect(x: x - 18, y: shoulders - 48, width: 10, height: 8))
        path.move(to: pt(x - 18, shoulders - 48))
        path.addQuadCurve(to: pt(x - 13, shoulders - 64), control: pt(x - 20, shoulders - 58))
        path.addQuadCurve(to: pt(x - 8, shoulders - 48), control: pt(x - 6, shoulders - 58))
        return path
    }

    /// Manhattan across the water, at the right: blocks of every height with their floors
    /// ruled across, a tall one stepped back to a mast, and one crowned in arches and a needle.
    static func skyline(_ rect: CGRect) -> Path {
        let foot = rect.minY + rect.height * 0.62
        let blocks: [(width: CGFloat, height: CGFloat)] = [(26, 90), (20, 130), (30, 104), (24, 210), (28, 120),
                                                            (18, 160), (30, 96), (22, 140)]
        var path = Path()
        var x = rect.minX + rect.width * 0.44
        for (index, block) in blocks.enumerated() where x < rect.maxX + 10 {
            let top = foot - block.height
            path.addLines([pt(x, foot), pt(x, top), pt(x + block.width, top), pt(x + block.width, foot)])
            if index == 3 {
                path.addLines([pt(x + 4, top), pt(x + 4, top - 14), pt(x + block.width - 4, top - 14),
                               pt(x + block.width - 4, top)])
                path.addLines([pt(x + 8, top - 14), pt(x + 8, top - 26), pt(x + block.width - 8, top - 26),
                               pt(x + block.width - 8, top - 14)])
                path.move(to: pt(x + block.width / 2, top - 26))
                path.addLine(to: pt(x + block.width / 2, top - 60))
            }
            if index == 5 {
                path.move(to: pt(x, top))
                path.addQuadCurve(to: pt(x + block.width, top), control: pt(x + block.width / 2, top - 22))
                path.move(to: pt(x + 4, top))
                path.addQuadCurve(to: pt(x + block.width - 4, top), control: pt(x + block.width / 2, top - 14))
                path.move(to: pt(x + block.width / 2, top - 11))
                path.addLine(to: pt(x + block.width / 2, top - 42))
            }
            var floor = foot - 14
            while floor > top + 10 {
                path.move(to: pt(x + 6, floor))
                path.addLine(to: pt(x + block.width - 6, floor))
                floor -= 16
            }
            x += block.width + 3
        }
        path.move(to: pt(rect.minX + rect.width * 0.4, foot))
        path.addLine(to: pt(rect.maxX, foot))
        return path
    }

    private static func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
}
