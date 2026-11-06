import ScopaCore
import SwiftUI

/// The parts every paladin shares, as the pupi are dressed: a round painted face with black
/// eyes and brows, cloth in the suit's colours bound in yellow, and steel.
extension CarrettoPanel {
    /// A face `rx` by `ry` card widths: flesh in its black, round dark eyes, heavy brows, a nose
    /// in the flesh's shade, a red mouth and a round of red on each cheek.
    func face(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, brows: Color = CarrettoPaint.nero,
              mouth: Bool = true) {
        paint(oval(x, y, rx, ry), CarrettoPaint.carne)
        var eyes = Path(), glints: [CGPoint] = []
        for side in [-1, 1] as [CGFloat] {
            let ex = x + side * rx * 0.40, ey = y - ry * 0.04
            if fine {
                context.fill(oval(x + side * rx * 0.52, y + ry * 0.30, rx * 0.2, ry * 0.13), with: .color(CarrettoPaint.guancia))
            }
            draw([(ex - rx * 0.26, ey - ry * 0.17), (ex, ey - ry * 0.30), (ex + rx * 0.26, ey - ry * 0.19)], brows, rx * 0.11)
            eyes.addPath(oval(ex, ey, rx * 0.16, rx * 0.12))
            glints.append(p(ex + rx * 0.05, ey - rx * 0.04))
        }
        context.fill(eyes, with: .color(CarrettoPaint.nero))
        if w * rx >= 7 { dots(glints, radius: w * rx * 0.045, .white) }
        if fine {
            draw([(x + rx * 0.03, y - ry * 0.10), (x + rx * 0.10, y + ry * 0.22), (x - rx * 0.07, y + ry * 0.28)],
                 CarrettoPot.carne.shade, rx * 0.06)
        }
        if mouth { context.fill(oval(x, y + ry * 0.55, rx * 0.2, ry * 0.07), with: .color(CarrettoPaint.rosso)) }
    }

    /// A moustache waxed and curled up at both ends, the paladin's mark.
    func moustache(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ colour: Color) {
        for side in [-1, 1] as [CGFloat] {
            let spine = [(x + side * rx * 0.04, y), (x + side * rx * 0.42, y + rx * 0.14), (x + side * rx * 0.82, y + rx * 0.04),
                         (x + side * rx * 0.96, y - rx * 0.18)]
            paint(limb(spine, [rx * 0.2, rx * 0.22, rx * 0.12, rx * 0.04]), colour, line: 0.6)
        }
    }

    func hand(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat = 0.034) {
        paint(oval(x, y, r, r * 0.9), CarrettoPaint.carne, line: 0.8)
    }

    /// Cloth in `pot`, folds falling down it in its shade.
    func robe(_ piece: Path, _ pot: CarrettoPot, folds: [[(CGFloat, CGFloat)]] = []) {
        context.fill(piece, with: .color(pot.body))
        if fine { for fold in folds { draw(fold, pot.shade, 0.006) } }
        context.stroke(piece, with: .color(CarrettoPaint.nero), lineWidth: line)
    }

    /// A band of yellow along a spine, dotted in red: a hem, a belt, a gorget, a cuff.
    func trim(_ spine: [(CGFloat, CGFloat)], _ width: CGFloat, dots colour: Color = CarrettoPaint.rosso) {
        paint(limb(spine, Array(repeating: width, count: spine.count)), CarrettoPaint.giallo, line: 0.8)
        if fine && width >= 0.022 { dotRow(curve(spine), radius: w * 0.0055, pitch: w * 0.021, colour) }
    }

    /// Steel: a cool pale grey ringed in black, its lames ruled in a darker grey, a stroke
    /// of white where it catches the light.
    func steel(_ piece: Path, lames: [[(CGFloat, CGFloat)]] = [], shine: [(CGFloat, CGFloat)] = []) {
        context.fill(piece, with: .color(CarrettoPot.acciaio.body))
        if fine {
            for lame in lames { draw(lame, CarrettoPot.acciaio.shade, 0.005) }
            if !shine.isEmpty { draw(shine, .white, 0.008) }
        }
        context.stroke(piece, with: .color(CarrettoPaint.nero), lineWidth: line)
    }

    /// A shoulder plate: a shell of steel, a lame across it, its lower edge bound in yellow.
    func pauldron(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        steel(oval(x, y, r, r * 0.78), lames: [[(x - r * 0.8, y + r * 0.05), (x, y + r * 0.32), (x + r * 0.8, y + r * 0.05)]],
              shine: [(x - r * 0.5, y - r * 0.3), (x - r * 0.05, y - r * 0.55)])
        let rim = ([0.08, 0.25, 0.5, 0.75, 0.92] as [CGFloat]).map { a -> (CGFloat, CGFloat) in
            (x + cos(a * .pi) * r * 0.97, y + sin(a * .pi) * r * 0.74)
        }
        trim(rim, 0.016)
    }

    /// A leg in armour from hip to ankle: cuisse, a knee cop, greave and a pointed sabaton.
    func armouredLeg(_ hip: (CGFloat, CGFloat), _ knee: (CGFloat, CGFloat), _ ankle: (CGFloat, CGFloat),
                     toward side: CGFloat) {
        steel(limb([hip, knee, ankle], [0.085, 0.068, 0.056]),
              shine: [(knee.0 - 0.018, knee.1 + 0.05), (ankle.0 - 0.016, ankle.1 - 0.04)])
        steel(oval(knee.0, knee.1, 0.04, 0.033))
        if fine { dots([p(knee.0, knee.1)], radius: w * 0.011, CarrettoPaint.giallo) }
        let (x, y) = ankle
        steel(outline([(x - side * 0.035, y - 0.012), (x + side * 0.03, y - 0.014), (x + side * 0.095, y + 0.02),
                       (x - side * 0.035, y + 0.026)]))
    }

    /// A breastplate `half` card widths either side of `x`: a ridge down it, the far half in
    /// shade, a gorget at the neck, a belt at the waist and, unless a shield hides it, a star
    /// embossed between.
    func cuirass(_ x: CGFloat, top: CGFloat, waist: CGFloat, half: CGFloat, star: Bool = true) {
        let shell: [(CGFloat, CGFloat)] = [(x - half * 0.95, top), (x - half * 1.08, top + 0.13), (x - half * 0.86, waist - 0.07),
                                           (x - half * 0.74, waist), (x + half * 0.74, waist), (x + half * 0.86, waist - 0.07),
                                           (x + half * 1.08, top + 0.13), (x + half * 0.95, top)]
        let piece = outline(shell)
        context.fill(piece, with: .color(CarrettoPot.acciaio.body))
        within(piece).context.fill(Path(CGRect(x: x * w, y: top * w, width: half * 1.2 * w, height: (waist - top) * w)),
                                   with: .color(CarrettoPot.acciaio.shade.opacity(0.45)))
        if fine {
            draw([(x - half * 0.55, top + 0.06), (x - half * 0.66, top + 0.17), (x - half * 0.55, waist - 0.07)], .white, 0.009)
            draw([(x, top + 0.04), (x, waist - 0.02)], CarrettoPot.acciaio.shade, 0.005)
        }
        context.stroke(piece, with: .color(CarrettoPaint.nero), lineWidth: line)
        if fine && star {
            paint(cut(Star(points: 8), x, top + (waist - top) * 0.56, half * 0.75, half * 0.75), CarrettoPaint.giallo, line: 0.6)
        }
        trim([(x - half * 0.8, top + 0.012), (x, top + 0.04), (x + half * 0.8, top + 0.012)], 0.032)
        trim([(x - half * 0.78, waist - 0.01), (x, waist), (x + half * 0.78, waist - 0.01)], 0.034)
    }

    /// The gonnellino: a short skirt below the breastplate, flaring and cut in scallops, its
    /// hem bound in yellow.
    func skirt(_ x: CGFloat, top: CGFloat, bottom: CGFloat, waist: CGFloat, hem: CGFloat, _ pot: CarrettoPot) {
        let count = 5, sag: CGFloat = 0.035
        var cloth = Path(), edge = Path()
        cloth.move(to: p(x - waist, top))
        cloth.addLine(to: p(x + waist, top))
        cloth.addLine(to: p(x + hem, bottom))
        edge.move(to: p(x + hem, bottom))
        for k in stride(from: count, to: 0, by: -1) {
            let right = x - hem + 2 * hem * CGFloat(k) / CGFloat(count)
            let left = x - hem + 2 * hem * CGFloat(k - 1) / CGFloat(count)
            cloth.addQuadCurve(to: p(left, bottom), control: p((left + right) / 2, bottom + sag))
            edge.addQuadCurve(to: p(left, bottom), control: p((left + right) / 2, bottom + sag))
        }
        cloth.closeSubpath()
        let folds = ([-0.45, 0, 0.45] as [CGFloat]).map { f -> [(CGFloat, CGFloat)] in
            [(x + f * waist, top + 0.03), (x + f * hem, bottom - 0.01)]
        }
        robe(cloth, pot, folds: folds)
        if fine { stroke(edge.applying(CGAffineTransform(translationX: 0, y: -w * 0.012)), CarrettoPaint.giallo, 0.012) }
    }

    /// A round shield in the mantle's colour, a yellow rim studded red, a star on it in yellow
    /// (red on a yellow shield) and a red boss.
    func shield(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ pot: CarrettoPot) {
        paint(oval(x, y, rx, ry), CarrettoPaint.giallo)
        if fine { dotRow(oval(x, y, rx - 0.012, ry - 0.012), radius: w * 0.0055, pitch: w * 0.024, CarrettoPaint.rosso) }
        paint(oval(x, y, rx - 0.025, ry - 0.025), pot.body, line: 0.8)
        let star = min(rx, ry) * 1.45
        paint(cut(Star(points: 8), x, y, star, star), pot.on, line: 0.7)
        paint(oval(x, y, 0.024, 0.024), pot.on == CarrettoPaint.rosso ? CarrettoPaint.blu : CarrettoPaint.rosso, line: 0.7)
    }

    /// Ostrich feathers sprung from `base`, fanned from `from` to `to` radians (0 is straight
    /// up, more leans right), each bending a further `curl` towards its tip; back to front.
    func plume(_ base: (CGFloat, CGFloat), length: CGFloat, from a0: CGFloat, to a1: CGFloat, curl: CGFloat,
               _ colours: [Color]) {
        for (k, colour) in colours.enumerated() {
            let t = colours.count > 1 ? CGFloat(k) / CGFloat(colours.count - 1) : 0.5
            let lean = a0 + (a1 - a0) * t
            var spine = [base]
            for i in 1...4 {
                let angle = lean + curl * pow(CGFloat(i) / 4, 1.6)
                let last = spine[spine.count - 1]
                spine.append((last.0 + sin(angle) * length / 4, last.1 - cos(angle) * length / 4))
            }
            paint(limb(spine, [0.10, 0.30, 0.34, 0.27, 0.06].map { $0 * length }), colour, line: 0.8)
            if fine { draw(Array(spine.dropLast()), CarrettoPaint.nero.opacity(0.35), 0.0035) }
        }
    }

    /// The suit held up in a hand at (x, y), the hand on the part a hand would hold: under
    /// a coin, round a cup's stem, on a sword's grip or a baton's foot.
    func held(_ suit: Suit, hand x: CGFloat, _ y: CGFloat, size: CGFloat) {
        let size = size * (suit == .swords || suit == .clubs ? 1.38 : suit == .cups ? 1.05 : 1)
        let grip: CGFloat = switch suit {
        case .coins: 0.44
        case .cups: 0.29
        case .swords: 0.29
        case .clubs: 0.31
        }
        // A baton leans, so its foot sits off its centre.
        let lean: CGFloat = suit == .clubs ? 0.04 : 0
        sign(suit, at: p(x + lean * size, y - grip * size), size: size * w)
        hand(x, y)
    }
}
