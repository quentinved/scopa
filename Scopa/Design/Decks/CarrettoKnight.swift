import ScopaCore
import SwiftUI

/// The cavallo: a paladin riding left on a white horse caparisoned to its hocks, the cloth in
/// his mantle's colour, scalloped and bound in yellow with his star on it; the horse's
/// near fore lifted, a plume between its ears; the rider in plumed steel behind his shield,
/// the suit brandished high behind him.
extension CarrettoPanel {
    func knight(_ suit: Suit, _ dress: CarrettoDress) {
        horse(dress)
        rider(suit, dress)
    }

    // MARK: The horse

    private static let farLegs: [[(CGFloat, CGFloat)]] = [
        [(0.29, 1.14), (0.283, 1.27), (0.285, 1.35)],
        [(0.595, 1.14), (0.60, 1.27), (0.595, 1.35)],
    ]
    private static let nearHind: [(CGFloat, CGFloat)] = [(0.675, 1.14), (0.682, 1.27), (0.677, 1.355)]
    /// Lifted, its knee out from under the cloth and its hoof tucked back.
    private static let nearFore: [(CGFloat, CGFloat)] = [(0.215, 1.15), (0.148, 1.205), (0.152, 1.28), (0.122, 1.31)]

    private func horse(_ dress: CarrettoDress) {
        let coat = CarrettoPot.bianco
        paint(limb([(0.79, 0.90), (0.85, 0.97), (0.868, 1.08), (0.85, 1.19)], [0.04, 0.07, 0.06, 0.015]), CarrettoPaint.ocra)
        for spine in Self.farLegs { hoofed(spine, coat.shade) }
        hoofed(Self.nearHind, coat.body)
        leaf(p(0.292, 0.575), length: 0.055, breadth: 0.028, angle: 0.3, coat.shade)
        let head: [(CGFloat, CGFloat)] = [(0.30, 0.565), (0.24, 0.575), (0.175, 0.63), (0.125, 0.70), (0.097, 0.752),
                                          (0.112, 0.786), (0.152, 0.788), (0.20, 0.758), (0.245, 0.748), (0.262, 0.80),
                                          (0.235, 0.89), (0.19, 0.98), (0.26, 1.04), (0.43, 0.95), (0.41, 0.80), (0.365, 0.66)]
        paint(outline(head), coat.body)
        leaf(p(0.268, 0.578), length: 0.058, breadth: 0.03, angle: -0.1, coat.body)
        paint(limb([(0.30, 0.565), (0.345, 0.62), (0.385, 0.70), (0.41, 0.80), (0.425, 0.89)],
                   [0.03, 0.05, 0.056, 0.05, 0.03]), CarrettoPaint.ocra)
        if fine {
            for (x, y) in [(0.34, 0.62), (0.375, 0.69), (0.40, 0.77), (0.415, 0.85)] as [(CGFloat, CGFloat)] {
                draw([(x - 0.012, y - 0.01), (x + 0.012, y + 0.02)], CarrettoPot.giallo.shade, 0.004)
            }
        }
        caparison(dress)
        hoofed(Self.nearFore, coat.body)
        bridle()
        plume((0.285, 0.57), length: 0.11, from: -0.25, to: 0.45, curl: 0.5,
              [CarrettoPaint.rosso, CarrettoPaint.giallo, CarrettoPaint.bianco])
    }

    /// A lower leg with its hoof in black.
    private func hoofed(_ spine: [(CGFloat, CGFloat)], _ coat: Color) {
        let widths: [CGFloat] = spine.count == 4 ? [0.07, 0.056, 0.05, 0.046] : [0.062, 0.052, 0.048]
        paint(limb(spine, widths), coat, line: 0.9)
        let (x, y) = spine[spine.count - 1]
        if spine.count == 4 {
            paint(oval(x - 0.008, y + 0.008, 0.026, 0.02), CarrettoPaint.castano, line: 0.7)
        } else {
            paint(polygon([(x - 0.025, y - 0.02), (x + 0.025, y - 0.02), (x + 0.032, y + 0.012), (x - 0.032, y + 0.012)]),
                  CarrettoPaint.castano, line: 0.7)
        }
    }

    /// The cloth over the barrel from the breast to the quarters, its hem cut in scallops and
    /// bound in yellow, a breast collar hung with bells, the rider's star on the flank.
    private func caparison(_ dress: CarrettoDress) {
        let count = 8, hem: CGFloat = 1.20, sag: CGFloat = 0.036
        var cloth = Path(), edge = Path()
        cloth.move(to: p(0.165, 0.99))
        cloth.addQuadCurve(to: p(0.40, 0.90), control: p(0.25, 0.895))
        cloth.addQuadCurve(to: p(0.62, 0.91), control: p(0.51, 0.94))
        cloth.addQuadCurve(to: p(0.79, 0.87), control: p(0.72, 0.86))
        cloth.addQuadCurve(to: p(0.815, hem), control: p(0.865, 1.0))
        edge.move(to: p(0.815, hem))
        for k in stride(from: count, to: 0, by: -1) {
            let right = 0.155 + 0.66 * CGFloat(k) / CGFloat(count), left = 0.155 + 0.66 * CGFloat(k - 1) / CGFloat(count)
            cloth.addQuadCurve(to: p(left, hem), control: p((left + right) / 2, hem + sag))
            edge.addQuadCurve(to: p(left, hem), control: p((left + right) / 2, hem + sag))
        }
        cloth.addQuadCurve(to: p(0.165, 0.99), control: p(0.115, 1.10))
        cloth.closeSubpath()
        robe(cloth, dress.mantle, folds: [[(0.30, 1.0), (0.29, 1.18)], [(0.55, 0.98), (0.56, 1.19)], [(0.76, 0.95), (0.77, 1.18)]])
        strew(cloth, dress.ornament)
        if fine { stroke(edge.applying(CGAffineTransform(translationX: 0, y: -w * 0.013)), CarrettoPaint.giallo, 0.013) }
        shield(0.665, 1.05, 0.078, 0.078, dress.tunic)
        trim([(0.175, 0.99), (0.26, 0.925), (0.40, 0.905)], 0.032)
        if fine {
            for (x, y) in [(0.21, 0.985), (0.28, 0.945), (0.35, 0.93)] as [(CGFloat, CGFloat)] {
                paint(oval(x, y, 0.016, 0.016), CarrettoPaint.giallo, line: 0.7)
            }
        }
    }

    /// Eye, nostril, a red bridle studded in yellow, and the reins back to the rider's hand.
    private func bridle() {
        context.fill(oval(0.205, 0.635, 0.015, 0.0095), with: .color(CarrettoPaint.nero))
        context.fill(oval(0.117, 0.755, 0.008, 0.006), with: .color(CarrettoPaint.nero))
        draw([(0.27, 0.585), (0.235, 0.66), (0.20, 0.71), (0.155, 0.725)], CarrettoPaint.rosso, 0.014)
        draw([(0.128, 0.703), (0.155, 0.725), (0.163, 0.77)], CarrettoPaint.rosso, 0.014)
        draw([(0.165, 0.765), (0.25, 0.80), (0.34, 0.77)], CarrettoPaint.castano, 0.006)
        if fine { dots([p(0.235, 0.66), p(0.155, 0.725)], radius: w * 0.009, CarrettoPaint.giallo) }
    }

    // MARK: The rider

    private func rider(_ suit: Suit, _ dress: CarrettoDress) {
        steel(limb([(0.60, 0.53), (0.695, 0.475), (0.765, 0.385)], [0.085, 0.075, 0.065]),
              shine: [(0.63, 0.50), (0.69, 0.46)])
        steel(oval(0.695, 0.475, 0.034, 0.03))
        trim([(0.727, 0.379), (0.783, 0.421)], 0.026)
        skirt(0.535, top: 0.78, bottom: 0.935, waist: 0.085, hem: 0.15, dress.tunic)
        cuirass(0.535, top: 0.48, waist: 0.81, half: 0.105, star: false)
        armouredLeg((0.51, 0.90), (0.425, 0.965), (0.45, 1.11), toward: -1)
        paint(polygon([(0.405, 1.14), (0.49, 1.14), (0.48, 1.158), (0.415, 1.158)]), CarrettoPaint.giallo, line: 0.7)
        shield(0.432, 0.705, 0.105, 0.135, dress.mantle)
        pauldron(0.455, 0.505, 0.065)
        pauldron(0.615, 0.505, 0.065)
        riderHead(dress)
        held(suit, hand: 0.77, 0.375, size: 0.235)
    }

    /// A face with a black moustache inside a helmet: a domed skull and cheek pieces, the
    /// opening bound in yellow, the visor raised above the brow, and a plume.
    private func riderHead(_ dress: CarrettoDress) {
        let (x, y): (CGFloat, CGFloat) = (0.535, 0.385)
        paint(polygon([(x - 0.03, y + 0.05), (x + 0.03, y + 0.05), (x + 0.032, y + 0.11), (x - 0.032, y + 0.11)]),
              CarrettoPaint.carne)
        plume((x + 0.008, y - 0.14), length: 0.17, from: -0.15, to: 0.75, curl: 0.85, dress.plume)
        steel(outline([(x - 0.085, y + 0.03), (x - 0.09, y - 0.07), (x - 0.06, y - 0.135), (x, y - 0.155),
                       (x + 0.06, y - 0.135), (x + 0.09, y - 0.07), (x + 0.085, y + 0.03), (x + 0.06, y + 0.075),
                       (x - 0.06, y + 0.075)]), shine: [(x - 0.07, y - 0.04), (x - 0.05, y - 0.11)])
        face(x, y + 0.005, 0.064, 0.078)
        moustache(x, y + 0.037, 0.062, CarrettoPaint.nero)
        trim([(x - 0.062, y + 0.07), (x - 0.073, y), (x - 0.05, y - 0.062), (x, y - 0.082), (x + 0.05, y - 0.062),
              (x + 0.073, y), (x + 0.062, y + 0.07)], 0.016)
        steel(limb([(x - 0.08, y - 0.095), (x, y - 0.125), (x + 0.08, y - 0.095)], [0.032, 0.04, 0.032]))
        paint(cut(RoundedRectangle(cornerRadius: w * 0.006), x + 0.008, y - 0.155, 0.03, 0.035), CarrettoPaint.giallo, line: 0.7)
    }
}
