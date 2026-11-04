import SwiftUI

/// The third road's plates, engraved like the others: Bologna's towers over its porticoes,
/// Assisi on its hill above Trasimeno, the Gran Sasso and a trabocco, a Molise that may not
/// be there, the Sassi of Matera over their ravine, Tropea on its rock, Miramare in the Bora,
/// the Tre Cime and a hut among the firs, and at the third road's end the Cervino over Fénis.
/// Line art only, each a pure function of the rect it is laid in.
extension Engraving {
    // MARK: Emilia

    /// The roofline of the portico street, which Bologna's towers stand behind.
    private static func porticoRoof(_ rect: CGRect) -> CGFloat { rect.minY + rect.height * 0.7 - 104 }

    /// Bologna's two towers over the roofs: the Asinelli tall and slim under its battlement, the
    /// Garisenda short, cut off and leaning away.
    static func towers(_ rect: CGRect) -> Path {
        let roof = porticoRoof(rect)
        let x = rect.minX + rect.width * 0.3
        let top = roof - 228
        var path = Path()
        path.addLines([CGPoint(x: x - 12, y: roof), CGPoint(x: x - 9, y: top), CGPoint(x: x + 9, y: top),
                       CGPoint(x: x + 12, y: roof)])
        path.addRect(CGRect(x: x - 13, y: top - 8, width: 26, height: 8))
        path.addPath(battlement(x - 13, x + 13, at: top - 8, tooth: 5))
        for window: CGFloat in [0.22, 0.48, 0.74] {
            path.addRect(CGRect(x: x - 1.5, y: top + (roof - top) * window, width: 3, height: 9))
        }
        let g = rect.minX + rect.width * 0.44
        let lean: CGFloat = 12, stump = roof - 112
        path.addLines([CGPoint(x: g - 14, y: roof), CGPoint(x: g - 14 + lean, y: stump),
                       CGPoint(x: g + 14 + lean, y: stump), CGPoint(x: g + 14, y: roof)])
        for window: CGFloat in [0.3, 0.62] {
            path.addRect(CGRect(x: g + lean * (1 - window) - 1.5, y: stump + (roof - stump) * window, width: 3, height: 9))
        }
        return path
    }

    /// A street of porticoes across the plate: round arches on their columns, a storey of
    /// windows over them, and the roofline the towers rise behind.
    static func portico(_ rect: CGRect) -> Path {
        let base = rect.minY + rect.height * 0.7
        var path = arcade(rect, at: 0.54, pointed: false)
        for y in [base - 66, porticoRoof(rect)] {
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        var x = rect.minX + 6
        while x + 30 < rect.maxX {
            path.addRect(CGRect(x: x + 11, y: base - 94, width: 8, height: 16))
            x += 40
        }
        return path
    }

    // MARK: Umbria

    /// Assisi on its hill: the slopes rising to a crown of walls, and over the battlement the long
    /// basilica, its campanile and a roof or two.
    static func hillTown(_ rect: CGRect) -> Path {
        let foot = rect.minY + rect.height * 0.48
        let crest = foot - 96
        let left = rect.minX + rect.width * 0.12, right = rect.minX + rect.width * 0.5
        var path = Path()
        path.move(to: CGPoint(x: rect.minX - 10, y: foot))
        path.addCurve(to: CGPoint(x: left, y: crest), control1: CGPoint(x: rect.minX + rect.width * 0.02, y: foot),
                      control2: CGPoint(x: left - 30, y: crest))
        path.addLine(to: CGPoint(x: right, y: crest))
        path.addCurve(to: CGPoint(x: rect.maxX + 10, y: foot + 24), control1: CGPoint(x: right + 30, y: crest),
                      control2: CGPoint(x: rect.minX + rect.width * 0.66, y: foot + 10))
        path.addRect(CGRect(x: left + 6, y: crest - 14, width: right - left - 12, height: 14))
        path.addPath(battlement(left + 6, right - 6, at: crest - 14, tooth: 5))
        path.addPath(assisi(left + 14, on: crest - 19))
        return path
    }

    /// The basilica's long nave from `x` on `ground`, arched windows down its side, the campanile
    /// and a house beyond.
    private static func assisi(_ x: CGFloat, on ground: CGFloat) -> Path {
        var path = Path()
        path.addPath(block(x, on: ground, width: 78, height: 22))
        path.addLines([CGPoint(x: x - 3, y: ground - 22), CGPoint(x: x + 6, y: ground - 31),
                       CGPoint(x: x + 72, y: ground - 31), CGPoint(x: x + 81, y: ground - 22)])
        for k in 0..<4 {
            path.addPath(archway(x + 15 + CGFloat(k) * 16, ground - 6, half: 3, rise: 7))
        }
        let bell = x + 92
        path.addPath(block(bell - 7, on: ground, width: 14, height: 66))
        path.addPath(archway(bell, ground - 46, half: 3, rise: 7))
        path.addLines([CGPoint(x: bell - 9, y: ground - 66), CGPoint(x: bell, y: ground - 80), CGPoint(x: bell + 9, y: ground - 66)])
        path.addPath(block(x + 106, on: ground, width: 18, height: 14))
        path.addLines([CGPoint(x: x + 104, y: ground - 14), CGPoint(x: x + 115, y: ground - 23), CGPoint(x: x + 126, y: ground - 14)])
        return path
    }

    /// Lake Trasimeno down the right: its shore, its three islands on their waterlines, a few ripples.
    static func trasimeno(_ rect: CGRect) -> Path {
        let c = CGPoint(x: rect.minX + rect.width * 0.7, y: rect.minY + rect.height * 0.64)
        var path = Path()
        path.addEllipse(in: CGRect(x: c.x - 84, y: c.y - 27, width: 168, height: 54))
        let islands: [(dx: CGFloat, dy: CGFloat, width: CGFloat, rise: CGFloat, wooded: Bool)] = [
            (-44, -2, 34, 16, true), (-2, -4, 14, 6, false), (28, 10, 30, 12, true),
        ]
        for (dx, dy, width, rise, wooded) in islands {
            let x = c.x + dx, y = c.y + dy
            path.move(to: CGPoint(x: x - 5, y: y))
            path.addLine(to: CGPoint(x: x + width + 5, y: y))
            path.move(to: CGPoint(x: x, y: y))
            path.addQuadCurve(to: CGPoint(x: x + width, y: y), control: CGPoint(x: x + width / 2, y: y - rise))
            if wooded {
                path.addPath(oliveTree(CGPoint(x: x + width / 2, y: y - rise / 2), scale: 0.7))
            }
        }
        let ripples: [(dx: CGFloat, dy: CGFloat)] = [(-62, 12), (-30, 16), (6, 14), (50, -12), (22, -16)]
        for (dx, dy) in ripples {
            path.move(to: CGPoint(x: c.x + dx - 7, y: c.y + dy))
            path.addLine(to: CGPoint(x: c.x + dx + 7, y: c.y + dy))
        }
        return path
    }

    /// Two long green swells across the foot of the plate, a row of olives along the nearer crest.
    static func swells(_ rect: CGRect) -> Path {
        var path = Path()
        for fraction: CGFloat in [0.82, 0.9] {
            let y = rect.minY + rect.height * fraction
            let ends = [CGPoint(x: rect.minX - 10, y: y), CGPoint(x: rect.minX + rect.width * 0.3, y: y - 34),
                        CGPoint(x: rect.minX + rect.width * 0.64, y: y + 26), CGPoint(x: rect.maxX + 10, y: y + 8)]
            path.move(to: ends[0])
            path.addCurve(to: ends[3], control1: ends[1], control2: ends[2])
            guard fraction < 0.85 else { continue }
            for t: CGFloat in [0.1, 0.17, 0.24, 0.31, 0.38] {
                path.addPath(oliveTree(bezier(t, ends[0], ends[1], ends[2], ends[3]), scale: 1))
            }
        }
        return path
    }

    /// A little round olive on `foot`, its crown `scale` times the usual.
    private static func oliveTree(_ foot: CGPoint, scale: CGFloat) -> Path {
        var path = Path()
        path.move(to: foot)
        path.addLine(to: CGPoint(x: foot.x, y: foot.y - 7 * scale))
        path.addEllipse(in: CGRect(x: foot.x - 7 * scale, y: foot.y - 17 * scale, width: 14 * scale, height: 11 * scale))
        return path
    }

    // MARK: Abruzzo

    /// The Gran Sasso across the top: Corno Piccolo, then Corno Grande, snow in their gullies.
    static func granSasso(_ rect: CGRect) -> Path {
        let s = CGPoint(x: rect.minX + rect.width * 0.36, y: rect.minY + rect.height * 0.15)
        let massif: [(x: CGFloat, y: CGFloat)] = [(-100, 120), (-74, 60), (-60, 72), (-34, 30), (0, 0), (22, 26), (50, 54),
                                                  (90, 80), (150, 130)]
        var path = Path()
        path.addLines([CGPoint(x: rect.minX - 10, y: rect.minY + rect.height * 0.42)]
                      + massif.map { CGPoint(x: s.x + $0.x, y: s.y + $0.y) } + [CGPoint(x: rect.maxX + 10, y: s.y + 150)])
        let summits: [(peak: CGPoint, reach: CGFloat)] = [(s, 12), (CGPoint(x: s.x - 74, y: s.y + 60), 7)]
        for (peak, reach) in summits {
            path.addLines([CGPoint(x: peak.x - reach, y: peak.y + 22), CGPoint(x: peak.x - reach / 3, y: peak.y + 16),
                           CGPoint(x: peak.x + reach / 4, y: peak.y + 24), CGPoint(x: peak.x + reach, y: peak.y + 18)])
        }
        let gullies: [(top: CGPoint, bottom: CGPoint)] = [(CGPoint(x: -2, y: 34), CGPoint(x: -14, y: 92)),
                                                          (CGPoint(x: 14, y: 40), CGPoint(x: 30, y: 96))]
        for (top, bottom) in gullies {
            path.move(to: CGPoint(x: s.x + top.x, y: s.y + top.y))
            path.addLine(to: CGPoint(x: s.x + bottom.x, y: s.y + bottom.y))
        }
        return path
    }

    /// A few sheep grazing Campo Imperatore under the peaks, each a little cloud of fleece.
    static func flock(_ rect: CGRect) -> Path {
        let meadow = rect.minY + rect.height * 0.52
        var path = Path()
        let grazing: [(at: CGFloat, side: CGFloat)] = [(0.1, 1), (0.24, -1), (0.38, 1)]
        for (at, side) in grazing {
            path.addPath(sheep(CGPoint(x: rect.minX + rect.width * at, y: meadow), facing: side))
        }
        path.move(to: CGPoint(x: rect.minX, y: meadow))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.48, y: meadow))
        return path
    }

    /// A sheep on `foot` facing `side` (1 right, -1 left): a cloud of fleece, a head, four legs.
    private static func sheep(_ foot: CGPoint, facing side: CGFloat) -> Path {
        let x = foot.x, y = foot.y
        var path = Path()
        path.move(to: CGPoint(x: x - 12, y: y - 8))
        path.addQuadCurve(to: CGPoint(x: x - 4, y: y - 18), control: CGPoint(x: x - 15, y: y - 17))
        path.addQuadCurve(to: CGPoint(x: x + 5, y: y - 18), control: CGPoint(x: x + 1, y: y - 24))
        path.addQuadCurve(to: CGPoint(x: x + 12, y: y - 8), control: CGPoint(x: x + 16, y: y - 18))
        path.addQuadCurve(to: CGPoint(x: x - 12, y: y - 8), control: CGPoint(x: x, y: y - 4))
        path.addEllipse(in: CGRect(x: x + side * 14 - 4.5, y: y - 17, width: 9, height: 7))
        for leg: CGFloat in [-8, -4, 4, 8] {
            path.move(to: CGPoint(x: x + leg, y: y - 7))
            path.addLine(to: CGPoint(x: x + leg, y: y))
        }
        return path
    }

    /// A trabocco off the Adriatic shore: a hut on a deck of stilts, its gangway back to the land
    /// off the right, two long arms out over the sea and the net slung from their tips.
    static func trabocco(_ rect: CGRect) -> Path {
        let x = rect.minX + rect.width * 0.74
        let deck = rect.minY + rect.height * 0.66
        var path = Path()
        path.move(to: CGPoint(x: x - 36, y: deck))
        path.addLine(to: CGPoint(x: rect.maxX + 4, y: deck))
        path.move(to: CGPoint(x: x + 22, y: deck - 9))
        path.addLine(to: CGPoint(x: rect.maxX + 4, y: deck - 9))
        for dx: CGFloat in [-32, -16, 16, 32] {
            path.move(to: CGPoint(x: x + dx, y: deck))
            path.addLine(to: CGPoint(x: x + dx * 1.15, y: deck + 62))
        }
        var post = x + 50
        while post < rect.maxX {
            path.move(to: CGPoint(x: post, y: deck - 9))
            path.addLine(to: CGPoint(x: post, y: deck + 58))
            post += 26
        }
        path.addRect(CGRect(x: x - 16, y: deck - 24, width: 32, height: 24))
        path.addLines([CGPoint(x: x - 21, y: deck - 24), CGPoint(x: x, y: deck - 38), CGPoint(x: x + 21, y: deck - 24)])
        path.addPath(trabuccoNet(x, deck))
        return path
    }

    /// The arms out from the deck, each stayed from the roof's peak, and the net hung between
    /// their tips.
    private static func trabuccoNet(_ x: CGFloat, _ deck: CGFloat) -> Path {
        let near = CGPoint(x: x - 96, y: deck - 44), far = CGPoint(x: x - 168, y: deck - 62)
        let left = far.x + 8, right = near.x + 4, top = deck + 18, sag: CGFloat = 22
        var path = Path()
        for tip in [near, far] {
            path.move(to: CGPoint(x: x - 34, y: deck))
            path.addLine(to: tip)
            path.addLine(to: CGPoint(x: x, y: deck - 38))
        }
        path.addLines([far, CGPoint(x: left, y: top), CGPoint(x: right, y: top), near])
        path.move(to: CGPoint(x: left, y: top))
        path.addQuadCurve(to: CGPoint(x: right, y: top), control: CGPoint(x: (left + right) / 2, y: top + sag * 2))
        for t: CGFloat in [0.25, 0.5, 0.75] {
            path.move(to: CGPoint(x: left + (right - left) * t, y: top))
            path.addLine(to: CGPoint(x: left + (right - left) * t, y: top + 4 * t * (1 - t) * sag))
        }
        return path
    }

    // MARK: Molise

    /// Two hills of the region that may not exist, drawn only every other stroke.
    static func maybeHills(_ rect: CGRect) -> Path {
        let far: [(x: CGFloat, y: CGFloat)] = [(-0.03, 0.54), (0.18, 0.44), (0.4, 0.44), (0.62, 0.53)]
        let near: [(x: CGFloat, y: CGFloat)] = [(0.29, 0.7), (0.5, 0.5), (0.82, 0.5), (1.03, 0.58)]
        var path = Path()
        for hill in [far, near] {
            let p = hill.map { CGPoint(x: rect.minX + rect.width * $0.x, y: rect.minY + rect.height * $0.y) }
            path.addPath(dashed((0..<25).map { bezier(CGFloat($0) / 24, p[0], p[1], p[2], p[3]) }))
        }
        return path
    }

    /// A footpath from the signpost, dashed like the hills, wandering off to wherever Molise is.
    static func footpath(_ rect: CGRect) -> Path {
        let trail: [(x: CGFloat, y: CGFloat)] = [(0.22, 0.72), (0.62, 0.77), (0.08, 0.88), (0.7, 0.95)]
        let p = trail.map { CGPoint(x: rect.minX + rect.width * $0.x, y: rect.minY + rect.height * $0.y) }
        return dashed((0..<33).map { bezier(CGFloat($0) / 32, p[0], p[1], p[2], p[3]) })
    }

    /// A signpost on the one patch of solid ground, an arm pointing each way, its lettering a blank.
    static func signpost(_ rect: CGRect) -> Path {
        let x = rect.minX + rect.width * 0.2
        let foot = rect.minY + rect.height * 0.7
        let top = foot - 110
        var path = Path()
        for (from, to) in [(top, top + 10), (top + 28, top + 38), (top + 56, foot)] {
            for side: CGFloat in [-3, 3] {
                path.move(to: CGPoint(x: x + side, y: from))
                path.addLine(to: CGPoint(x: x + side, y: to))
            }
        }
        path.addLines([CGPoint(x: x - 3, y: top), CGPoint(x: x, y: top - 4), CGPoint(x: x + 3, y: top)])
        for (y, side) in [(top + 10, CGFloat(1)), (top + 38, -1)] {
            path.addLines([CGPoint(x: x - side * 26, y: y), CGPoint(x: x + side * 40, y: y), CGPoint(x: x + side * 52, y: y + 9),
                           CGPoint(x: x + side * 40, y: y + 18), CGPoint(x: x - side * 26, y: y + 18)])
            path.closeSubpath()
            for k: CGFloat in [-1, 0, 1] {
                path.move(to: CGPoint(x: x + side * 8 + k * 14 - 4, y: y + 9))
                path.addLine(to: CGPoint(x: x + side * 8 + k * 14 + 4, y: y + 9))
            }
        }
        path.move(to: CGPoint(x: x - 34, y: foot))
        path.addLine(to: CGPoint(x: x + 34, y: foot))
        return path
    }

    /// And where another region would have its sun, a question mark.
    static func wonder(_ rect: CGRect) -> Path {
        let x = rect.minX + rect.width * 0.72
        let top = rect.minY + rect.height * 0.15
        var path = Path()
        path.move(to: CGPoint(x: x - 38, y: top + 38))
        path.addCurve(to: CGPoint(x: x + 38, y: top + 36), control1: CGPoint(x: x - 38, y: top - 6),
                      control2: CGPoint(x: x + 38, y: top - 8))
        path.addCurve(to: CGPoint(x: x, y: top + 98), control1: CGPoint(x: x + 38, y: top + 68), control2: CGPoint(x: x, y: top + 64))
        path.addLine(to: CGPoint(x: x, y: top + 120))
        path.addEllipse(in: CGRect(x: x - 7, y: top + 138, width: 14, height: 14))
        return path
    }

    // MARK: Basilicata

    /// The Sassi of Matera: cave houses in tiers up the side of the ravine, each a box with an
    /// arched door or a window, on the terraces their roofs make, the cathedral over the top.
    static func sassi(_ rect: CGRect) -> Path {
        let base = rect.minY + rect.height * 0.6
        let tiers: [(start: CGFloat, widths: [CGFloat])] = [(0.22, [30, 26, 32, 28]), (0.16, [28, 32, 26]),
                                                            (0.1, [26, 30, 24]), (0.06, [28, 22])]
        var path = Path()
        for (tier, (start, widths)) in tiers.enumerated() {
            let ground = base - CGFloat(tier) * 26
            var x = rect.minX + rect.width * start
            path.move(to: CGPoint(x: x - 8, y: ground))
            path.addLine(to: CGPoint(x: x + widths.reduce(0, +) + CGFloat(widths.count - 1) * 4 + 8, y: ground))
            for (index, width) in widths.enumerated() {
                let door = (tier + index) % 2 == 0
                path.addPath(block(x, on: ground, width: width, height: door ? 22 : 19))
                if door {
                    path.addPath(archway(x + width / 2, ground, half: 4, rise: 8))
                } else {
                    path.addRect(CGRect(x: x + width / 2 - 3, y: ground - 13, width: 6, height: 6))
                }
                x += width + 4
            }
        }
        path.addPath(duomo(rect.minX + rect.width * 0.08, on: base - 104))
        return path
    }

    /// Matera's cathedral on the top terrace: a gabled front with its rose, the campanile beside it.
    private static func duomo(_ x: CGFloat, on ground: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: x - 10, y: ground))
        path.addLine(to: CGPoint(x: x + 80, y: ground))
        path.addPath(block(x, on: ground, width: 46, height: 24))
        path.addLines([CGPoint(x: x - 2, y: ground - 24), CGPoint(x: x + 23, y: ground - 38), CGPoint(x: x + 48, y: ground - 24)])
        path.addEllipse(in: CGRect(x: x + 19, y: ground - 19, width: 8, height: 8))
        let bell = x + 62
        path.addPath(block(bell - 7, on: ground, width: 14, height: 80))
        path.addPath(archway(bell, ground - 58, half: 3, rise: 7))
        path.addLines([CGPoint(x: bell - 9, y: ground - 80), CGPoint(x: bell, y: ground - 94), CGPoint(x: bell + 9, y: ground - 80)])
        return path
    }

    /// The Gravina below the town: down from the lowest terrace to its floor, up the far wall
    /// with its caves, and off along the Murgia.
    static func gravina(_ rect: CGRect) -> Path {
        let lip = CGPoint(x: rect.minX + rect.width * 0.56, y: rect.minY + rect.height * 0.6)
        let floor = CGPoint(x: rect.minX + rect.width * 0.68, y: rect.minY + rect.height * 0.76)
        let rim = CGPoint(x: rect.minX + rect.width * 0.86, y: rect.minY + rect.height * 0.54)
        let wall = [floor, CGPoint(x: floor.x + 26, y: floor.y), CGPoint(x: rim.x - 20, y: rim.y + 20), rim]
        var path = Path()
        path.move(to: lip)
        path.addCurve(to: floor, control1: CGPoint(x: lip.x + 30, y: lip.y + 10), control2: CGPoint(x: floor.x - 20, y: floor.y))
        path.addCurve(to: rim, control1: wall[1], control2: wall[2])
        path.addLine(to: CGPoint(x: rect.maxX + 4, y: rim.y))
        for t: CGFloat in [0.35, 0.55, 0.75] {
            let p = bezier(t, wall[0], wall[1], wall[2], wall[3])
            path.addPath(archway(p.x + 14, p.y + 12, half: 4, rise: 4))
        }
        return path
    }

    // MARK: Calabria

    /// Tropea's Santa Maria dell'Isola on its rock out of the sea: the cliffs and their cracks,
    /// the church's gabled front, its domed campanile and the convent wing on the top.
    static func tropea(_ rect: CGRect) -> Path {
        let sea = rect.minY + rect.height * 0.66
        let top = rect.minY + rect.height * 0.46
        let left = rect.minX + rect.width * 0.56, right = rect.minX + rect.width * 0.9
        var path = Path()
        path.move(to: CGPoint(x: left - 10, y: sea))
        path.addCurve(to: CGPoint(x: left + 10, y: top + 4), control1: CGPoint(x: left - 2, y: sea - 70),
                      control2: CGPoint(x: left - 4, y: top + 34))
        path.addLine(to: CGPoint(x: right - 16, y: top))
        path.addCurve(to: CGPoint(x: right + 10, y: sea), control1: CGPoint(x: right + 2, y: top + 30),
                      control2: CGPoint(x: right + 18, y: sea - 66))
        let cracks: [(dx: CGFloat, length: CGFloat)] = [(30, 70), (62, 96), (100, 60)]
        for (dx, length) in cracks {
            path.move(to: CGPoint(x: left + dx, y: top + 34))
            path.addQuadCurve(to: CGPoint(x: left + dx + 4, y: top + 34 + length), control: CGPoint(x: left + dx - 6, y: top + 34 + length / 2))
        }
        path.addPath(chiesa((left + right) / 2, on: top))
        return path
    }

    /// The church on `ground`: its gabled front with door and rose, the domed campanile, the convent wing.
    private static func chiesa(_ x: CGFloat, on ground: CGFloat) -> Path {
        var path = Path()
        path.addPath(block(x - 34, on: ground, width: 40, height: 26))
        path.addLines([CGPoint(x: x - 36, y: ground - 26), CGPoint(x: x - 14, y: ground - 42), CGPoint(x: x + 8, y: ground - 26)])
        path.addPath(archway(x - 14, ground, half: 6, rise: 8))
        path.addEllipse(in: CGRect(x: x - 18, y: ground - 36, width: 8, height: 8))
        let bell = x + 18
        path.addPath(block(bell - 6, on: ground, width: 12, height: 54))
        path.move(to: CGPoint(x: bell - 6, y: ground - 54))
        path.addArc(center: CGPoint(x: bell, y: ground - 54), radius: 6, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addPath(archway(bell, ground - 36, half: 2.5, rise: 6))
        path.move(to: CGPoint(x: bell, y: ground - 60))
        path.addLine(to: CGPoint(x: bell, y: ground - 68))
        path.move(to: CGPoint(x: bell - 3, y: ground - 65))
        path.addLine(to: CGPoint(x: bell + 3, y: ground - 65))
        path.addPath(block(bell + 6, on: ground, width: 28, height: 16))
        return path
    }

    /// A string of Calabrian chillies across the top left: the cord sagging between two nails
    /// and the pods hanging off it, each one's tip hooked over.
    static func peppers(_ rect: CGRect) -> Path {
        let a = CGPoint(x: rect.minX + rect.width * 0.05, y: rect.minY + rect.height * 0.16)
        let b = CGPoint(x: rect.minX + rect.width * 0.52, y: rect.minY + rect.height * 0.19)
        let sag = CGPoint(x: rect.minX + rect.width * 0.28, y: rect.minY + rect.height * 0.33)
        var path = Path()
        path.move(to: a)
        path.addQuadCurve(to: b, control: sag)
        for nail in [a, b] {
            path.addEllipse(in: CGRect(x: nail.x - 3, y: nail.y - 3, width: 6, height: 6))
        }
        for index in 0..<9 {
            let t = 0.1 + CGFloat(index) * 0.1, u = 1 - t
            let stem = CGPoint(x: u * u * a.x + 2 * u * t * sag.x + t * t * b.x, y: u * u * a.y + 2 * u * t * sag.y + t * t * b.y)
            path.addPath(pepper(stem, hook: 9 + CGFloat(index % 2) * 3, length: 32 + CGFloat(index % 3) * 6))
        }
        return path
    }

    /// One pod from `stem`, `length` long: its stalk, its cap, and the body tapering to a tip hooked
    /// `hook` over.
    private static func pepper(_ stem: CGPoint, hook: CGFloat, length: CGFloat) -> Path {
        let x = stem.x, y = stem.y
        var path = Path()
        path.move(to: stem)
        path.addLine(to: CGPoint(x: x, y: y + 4))
        path.move(to: CGPoint(x: x - 5, y: y + 8))
        path.addQuadCurve(to: CGPoint(x: x + 5, y: y + 8), control: CGPoint(x: x, y: y + 3))
        path.move(to: CGPoint(x: x - 4, y: y + 8))
        path.addCurve(to: CGPoint(x: x + hook, y: y + length), control1: CGPoint(x: x - 7, y: y + length * 0.5),
                      control2: CGPoint(x: x - 2, y: y + length * 0.95))
        path.addCurve(to: CGPoint(x: x + 4, y: y + 8), control1: CGPoint(x: x + 5, y: y + length * 0.85),
                      control2: CGPoint(x: x + 6, y: y + length * 0.4))
        return path
    }

    // MARK: Friuli

    /// The Bora coming down off the Karst: long streamlines swept in from the right, each curling
    /// over at its end like the wind on an old chart.
    static func bora(_ rect: CGRect) -> Path {
        let gusts: [(from: CGFloat, to: CGFloat, reach: CGFloat)] = [(0.15, 0.2, 0.62), (0.21, 0.27, 0.86), (0.29, 0.33, 0.5),
                                                                     (0.35, 0.39, 0.74)]
        var path = Path()
        for (from, to, reach) in gusts {
            let start = CGPoint(x: rect.maxX + 10, y: rect.minY + rect.height * from)
            let end = CGPoint(x: rect.maxX - rect.width * reach, y: rect.minY + rect.height * to)
            path.move(to: start)
            path.addCurve(to: end, control1: CGPoint(x: start.x - rect.width * 0.3, y: start.y - 12),
                          control2: CGPoint(x: end.x + rect.width * 0.24, y: end.y + 14))
            path.addCurve(to: CGPoint(x: end.x - 6, y: end.y + 16), control1: CGPoint(x: end.x - 18, y: end.y),
                          control2: CGPoint(x: end.x - 18, y: end.y + 16))
            path.addCurve(to: CGPoint(x: end.x - 4, y: end.y + 6), control1: CGPoint(x: end.x + 2, y: end.y + 16),
                          control2: CGPoint(x: end.x + 2, y: end.y + 6))
        }
        return path
    }

    /// Miramare on its point: the castle's crenellated block, the square tower at its end with its
    /// flag out in the Bora, rows of arched windows, and the rocks running down into the sea.
    static func miramare(_ rect: CGRect) -> Path {
        let left = rect.minX + rect.width * 0.14
        let foot = rect.minY + rect.height * 0.6
        let width: CGFloat = 104
        var path = Path()
        path.addRect(CGRect(x: left, y: foot - 46, width: width, height: 46))
        path.addPath(battlement(left, left + width, at: foot - 46, tooth: 5))
        path.addRect(CGRect(x: left - 26, y: foot - 78, width: 26, height: 78))
        path.addPath(battlement(left - 26, left, at: foot - 78, tooth: 5))
        for row in 0..<2 {
            for k in 0..<5 {
                path.addPath(archway(left + 14 + CGFloat(k) * 19, foot - 8 - CGFloat(row) * 20, half: 3, rise: 6))
            }
        }
        for k in 0..<3 {
            path.addPath(archway(left - 13, foot - 22 - CGFloat(k) * 18, half: 3, rise: 6))
        }
        path.addLines([CGPoint(x: left - 13, y: foot - 83), CGPoint(x: left - 13, y: foot - 106), CGPoint(x: left - 35, y: foot - 100),
                       CGPoint(x: left - 13, y: foot - 94)])
        let sea = rect.minY + rect.height * 0.66
        path.move(to: CGPoint(x: rect.minX - 10, y: foot))
        path.addLine(to: CGPoint(x: left + width + 10, y: foot))
        path.addCurve(to: CGPoint(x: left + width + 56, y: sea), control1: CGPoint(x: left + width + 30, y: foot),
                      control2: CGPoint(x: left + width + 40, y: sea - 20))
        return path
    }

    // MARK: Dolomiti

    /// The Tre Cime di Lavaredo: three blunt towers of pale rock side by side, the Grande in the
    /// middle, split by their clefts, banded with ledges and standing in their scree.
    static func treCime(_ rect: CGRect) -> Path {
        let at = { (x: CGFloat, y: CGFloat) in CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y) }
        let foot = rect.minY + rect.height * 0.46
        // Piccola, Grande and Ovest in one outline, foot to foot.
        let towers: [(x: CGFloat, y: CGFloat)] = [(0.1, 0.46), (0.12, 0.36), (0.14, 0.3), (0.17, 0.275), (0.19, 0.285), (0.22, 0.33),
                                                  (0.235, 0.22), (0.255, 0.175), (0.28, 0.16), (0.35, 0.155), (0.38, 0.17), (0.4, 0.21),
                                                  (0.42, 0.27), (0.44, 0.215), (0.47, 0.195), (0.54, 0.19), (0.57, 0.215), (0.6, 0.32),
                                                  (0.62, 0.46)]
        // The clefts between the towers, the long cracks down them and the ledges across.
        let seams: [(top: CGPoint, bottom: CGPoint)] = [
            (at(0.22, 0.33), at(0.215, 0.46)), (at(0.42, 0.27), at(0.43, 0.46)), (at(0.16, 0.29), at(0.15, 0.42)),
            (at(0.3, 0.165), at(0.295, 0.4)), (at(0.345, 0.16), at(0.35, 0.36)), (at(0.5, 0.195), at(0.505, 0.4)),
            (at(0.13, 0.37), at(0.17, 0.372)), (at(0.24, 0.25), at(0.28, 0.252)), (at(0.31, 0.3), at(0.38, 0.304)),
            (at(0.45, 0.27), at(0.49, 0.272)), (at(0.52, 0.33), at(0.58, 0.334)),
        ]
        var path = Path()
        path.addLines(towers.map { at($0.x, $0.y) })
        for (top, bottom) in seams {
            path.move(to: top)
            path.addLine(to: bottom)
        }
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.1, y: foot))
        path.addQuadCurve(to: CGPoint(x: rect.minX - 10, y: foot + 46), control: CGPoint(x: rect.minX + rect.width * 0.05, y: foot + 8))
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.62, y: foot))
        path.addQuadCurve(to: CGPoint(x: rect.minX + rect.width * 0.9, y: foot + 60),
                          control: CGPoint(x: rect.minX + rect.width * 0.72, y: foot + 10))
        return path
    }

    /// A mountain hut in its meadow on the right: steep roof, door, a window, smoke from the
    /// chimney, firs either side.
    static func baita(_ rect: CGRect) -> Path {
        let x = rect.minX + rect.width * 0.74
        let meadow = rect.minY + rect.height * 0.68
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.42, y: meadow))
        path.addLine(to: CGPoint(x: rect.maxX + 4, y: meadow))
        path.addRect(CGRect(x: x - 24, y: meadow - 30, width: 48, height: 30))
        path.addLines([CGPoint(x: x - 32, y: meadow - 22), CGPoint(x: x, y: meadow - 54), CGPoint(x: x + 32, y: meadow - 22)])
        path.addRect(CGRect(x: x - 16, y: meadow - 18, width: 10, height: 18))
        path.addRect(CGRect(x: x + 4, y: meadow - 20, width: 12, height: 10))
        path.move(to: CGPoint(x: x + 10, y: meadow - 20))
        path.addLine(to: CGPoint(x: x + 10, y: meadow - 10))
        path.addLines([CGPoint(x: x + 14, y: meadow - 40), CGPoint(x: x + 14, y: meadow - 50), CGPoint(x: x + 20, y: meadow - 50),
                       CGPoint(x: x + 20, y: meadow - 34)])
        path.move(to: CGPoint(x: x + 17, y: meadow - 52))
        path.addCurve(to: CGPoint(x: x + 30, y: meadow - 86), control1: CGPoint(x: x + 6, y: meadow - 64),
                      control2: CGPoint(x: x + 36, y: meadow - 70))
        let firs: [(dx: CGFloat, height: CGFloat)] = [(-80, 46), (-50, 62), (52, 58), (80, 42)]
        for (dx, height) in firs {
            path.addPath(fir(CGPoint(x: x + dx, y: meadow), height: height))
        }
        return path
    }

    /// A wood of firs along the foot of the plate, down the left.
    static func firs(_ rect: CGRect) -> Path {
        let wood: [(x: CGFloat, y: CGFloat, height: CGFloat)] = [(0.08, 0.89, 50), (0.17, 0.9, 68), (0.26, 0.89, 46), (0.35, 0.9, 58)]
        var path = Path()
        for (x, y, height) in wood {
            path.addPath(fir(CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y), height: height))
        }
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.9))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.44, y: rect.minY + rect.height * 0.9))
        return path
    }

    /// A fir `height` tall from `foot`: three tiers, each lower one coming out from under the one
    /// above, on a stub of trunk.
    private static func fir(_ foot: CGPoint, height: CGFloat) -> Path {
        var path = Path()
        var above: CGFloat = 0
        for tier in 0..<3 {
            let apex = foot.y - height + CGFloat(tier) * height * 0.22
            let base = foot.y - height * 0.6 + CGFloat(tier) * height * 0.23
            let half = height * (0.13 + CGFloat(tier) * 0.07)
            if tier == 0 {
                path.addLines([CGPoint(x: foot.x - half, y: base), CGPoint(x: foot.x, y: apex), CGPoint(x: foot.x + half, y: base)])
                path.closeSubpath()
            } else {
                let under = half * (above - apex) / (base - apex)
                path.addLines([CGPoint(x: foot.x - under, y: above), CGPoint(x: foot.x - half, y: base),
                               CGPoint(x: foot.x + half, y: base), CGPoint(x: foot.x + under, y: above)])
            }
            above = base
        }
        path.move(to: CGPoint(x: foot.x, y: above))
        path.addLine(to: foot)
        return path
    }

    // MARK: Aosta

    /// The Cervino up the left: the pyramid with its summit hooked over to the left, the ridge
    /// down its face and streaks of snow.
    static func cervino(_ rect: CGRect) -> Path {
        let at = { (x: CGFloat, y: CGFloat) in CGPoint(x: rect.minX + rect.width * x, y: rect.minY + rect.height * y) }
        let outline: [(x: CGFloat, y: CGFloat)] = [(-0.02, 0.46), (0.12, 0.39), (0.2, 0.33), (0.25, 0.25), (0.265, 0.195),
                                                   (0.25, 0.17), (0.3, 0.14), (0.34, 0.15), (0.42, 0.22), (0.5, 0.3),
                                                   (0.6, 0.39), (0.7, 0.46)]
        let face: [(x: CGFloat, y: CGFloat)] = [(0.31, 0.15), (0.33, 0.26), (0.31, 0.35), (0.33, 0.46)]
        let snow: [(top: CGPoint, bottom: CGPoint)] = [
            (at(0.36, 0.21), at(0.42, 0.27)), (at(0.35, 0.29), at(0.45, 0.36)),
            (at(0.26, 0.28), at(0.22, 0.34)), (at(0.29, 0.36), at(0.2, 0.42)),
        ]
        var path = Path()
        path.addLines(outline.map { at($0.x, $0.y) })
        path.addLines(face.map { at($0.x, $0.y) })
        for (top, bottom) in snow {
            path.move(to: top)
            path.addLine(to: bottom)
        }
        return path
    }

    /// A cable car going up off the right edge toward Mont Blanc: the valley station, the two
    /// cables with their sag, a cabin hanging halfway up.
    static func cableCar(_ rect: CGRect) -> Path {
        let station = CGPoint(x: rect.minX + rect.width * 0.58, y: rect.minY + rect.height * 0.58)
        let end = CGPoint(x: rect.maxX + 10, y: rect.minY + rect.height * 0.32)
        var path = Path()
        path.addRect(CGRect(x: station.x - 18, y: station.y, width: 36, height: 24))
        path.addLines([CGPoint(x: station.x - 22, y: station.y + 2), CGPoint(x: station.x - 22, y: station.y - 4),
                       CGPoint(x: station.x + 22, y: station.y - 10), CGPoint(x: station.x + 22, y: station.y)])
        path.move(to: CGPoint(x: station.x - 30, y: station.y + 24))
        path.addLine(to: CGPoint(x: station.x + 40, y: station.y + 24))
        let sag = CGPoint(x: (station.x + end.x) / 2, y: (station.y + end.y) / 2 + 14)
        for rope: CGFloat in [0, 6] {
            path.move(to: CGPoint(x: station.x + 22, y: station.y - 8 + rope))
            path.addQuadCurve(to: CGPoint(x: end.x, y: end.y + rope), control: CGPoint(x: sag.x, y: sag.y + rope))
        }
        let t: CGFloat = 0.5
        let hang = CGPoint(x: (1 - t) * (1 - t) * (station.x + 22) + 2 * (1 - t) * t * sag.x + t * t * end.x,
                           y: (1 - t) * (1 - t) * (station.y - 8) + 2 * (1 - t) * t * sag.y + t * t * end.y)
        path.addRect(CGRect(x: hang.x - 6, y: hang.y - 3, width: 12, height: 5))
        path.move(to: CGPoint(x: hang.x, y: hang.y + 2))
        path.addLine(to: CGPoint(x: hang.x, y: hang.y + 16))
        path.addRect(CGRect(x: hang.x - 14, y: hang.y + 16, width: 28, height: 22))
        for dx: CGFloat in [-10, 2] {
            path.addRect(CGRect(x: hang.x + dx, y: hang.y + 20, width: 8, height: 8))
        }
        return path
    }

    /// Fénis at the foot: the curtain wall with its battlement and gate, a tower at either end,
    /// and inside it the hall and the keep under their roofs. The last thing on the third road.
    static func fenis(_ rect: CGRect) -> Path {
        let c = rect.minX + rect.width * 0.38
        let foot = rect.minY + rect.height * 0.8
        var path = Path()
        path.addRect(CGRect(x: c - 76, y: foot - 24, width: 152, height: 24))
        path.addPath(battlement(c - 76, c + 76, at: foot - 24, tooth: 5))
        path.addPath(archway(c - 37, foot, half: 7, rise: 9))
        path.addRect(CGRect(x: c - 96, y: foot - 64, width: 20, height: 64))
        path.addPath(battlement(c - 96, c - 76, at: foot - 64, tooth: 5))
        path.addRect(CGRect(x: c + 76, y: foot - 58, width: 18, height: 58))
        path.addLines([CGPoint(x: c + 73, y: foot - 58), CGPoint(x: c + 85, y: foot - 80), CGPoint(x: c + 97, y: foot - 58)])
        path.addPath(keep(c, yard: foot - 29))
        path.move(to: CGPoint(x: rect.minX - 10, y: foot + 36))
        path.addQuadCurve(to: CGPoint(x: c - 110, y: foot), control: CGPoint(x: c - 140, y: foot + 6))
        path.addLine(to: CGPoint(x: c + 112, y: foot))
        path.addQuadCurve(to: CGPoint(x: rect.maxX + 10, y: foot + 44), control: CGPoint(x: c + 150, y: foot + 4))
        return path
    }

    /// Inside the walls, from `yard`: the hall, the keep and a tower.
    private static func keep(_ c: CGFloat, yard: CGFloat) -> Path {
        var path = Path()
        path.addPath(block(c - 60, on: yard, width: 46, height: 28))
        path.addLines([CGPoint(x: c - 63, y: yard - 28), CGPoint(x: c - 37, y: yard - 42), CGPoint(x: c - 11, y: yard - 28)])
        for dx: CGFloat in [-48, -26] {
            path.addPath(archway(c + dx, yard - 8, half: 3, rise: 6))
        }
        path.addPath(block(c - 10, on: yard, width: 30, height: 76))
        path.addLines([CGPoint(x: c - 13, y: yard - 76), CGPoint(x: c + 5, y: yard - 96), CGPoint(x: c + 23, y: yard - 76)])
        for sill in [yard - 26, yard - 52] {
            path.addPath(archway(c + 5, sill, half: 3, rise: 6))
        }
        path.addPath(block(c + 36, on: yard, width: 16, height: 46))
        path.addPath(battlement(c + 36, c + 52, at: yard - 46, tooth: 4))
        return path
    }

    // MARK: Plumbing

    /// A crenellated top along `y` from `left` to `right`: merlons `tooth` high, merlons and gaps
    /// as wide as each other, a merlon at either end.
    private static func battlement(_ left: CGFloat, _ right: CGFloat, at y: CGFloat, tooth: CGFloat) -> Path {
        let gaps = max(1, Int((right - left) / tooth - 1) / 2)
        let step = (right - left) / CGFloat(gaps * 2 + 1)
        var points = [CGPoint(x: left, y: y)]
        for index in 0...(gaps * 2) {
            let level = index % 2 == 0 ? y - tooth : y
            points.append(CGPoint(x: left + CGFloat(index) * step, y: level))
            points.append(CGPoint(x: left + CGFloat(index + 1) * step, y: level))
        }
        points.append(CGPoint(x: right, y: y))
        var path = Path()
        path.addLines(points)
        return path
    }

    /// A wall `width` across and `height` up from `ground`, open at the foot: something stands in
    /// front of it.
    private static func block(_ x: CGFloat, on ground: CGFloat, width: CGFloat, height: CGFloat) -> Path {
        var path = Path()
        path.addLines([CGPoint(x: x, y: ground), CGPoint(x: x, y: ground - height), CGPoint(x: x + width, y: ground - height),
                       CGPoint(x: x + width, y: ground)])
        return path
    }

    /// An arched opening on `sill`: jambs `rise` high under a half-round head `half` across.
    private static func archway(_ x: CGFloat, _ sill: CGFloat, half: CGFloat, rise: CGFloat) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: x - half, y: sill))
        path.addLine(to: CGPoint(x: x - half, y: sill - rise))
        path.addArc(center: CGPoint(x: x, y: sill - rise), radius: half, startAngle: .degrees(180), endAngle: .degrees(0),
                    clockwise: false)
        path.addLine(to: CGPoint(x: x + half, y: sill))
        return path
    }

    /// Every other step of a line through `points`: there, and then not.
    private static func dashed(_ points: [CGPoint]) -> Path {
        var path = Path()
        for index in stride(from: 0, to: points.count - 1, by: 2) {
            path.move(to: points[index])
            path.addLine(to: points[index + 1])
        }
        return path
    }

    private static func bezier(_ t: CGFloat, _ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> CGPoint {
        let u = 1 - t
        let x = u * u * u * a.x + 3 * u * u * t * b.x + 3 * u * t * t * c.x + t * t * t * d.x
        let y = u * u * u * a.y + 3 * u * u * t * b.y + 3 * u * t * t * c.y + t * t * t * d.y
        return CGPoint(x: x, y: y)
    }
}
