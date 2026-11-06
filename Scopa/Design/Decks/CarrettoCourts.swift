import ScopaCore
import SwiftUI

/// Re and fante, standing full length on the stage as the pupi stand: the king a crowned
/// paladin in steel under a mantle, the knave his squire with the shield.
extension CarrettoPanel {
    // MARK: Re

    /// An old emperor in armour: a mantle off both shoulders strewn with flowers, a breastplate
    /// over a scalloped skirt, steel legs, a white forked beard, a closed crown, a sceptre
    /// with a lily in one hand and the suit held up in the other.
    func king(_ suit: Suit, _ dress: CarrettoDress) {
        let mantle: [(CGFloat, CGFloat)] = [(0.34, 0.46), (0.19, 0.60), (0.13, 0.95), (0.085, 1.39), (0.915, 1.39),
                                            (0.87, 0.95), (0.81, 0.60), (0.66, 0.46)]
        robe(outline(mantle), dress.mantle, folds: [[(0.22, 0.70), (0.17, 1.0), (0.145, 1.34)],
                                                    [(0.78, 0.70), (0.83, 1.0), (0.855, 1.34)]])
        strew(outline(mantle), dress.ornament)
        trim([(0.10, 1.355), (0.5, 1.37), (0.90, 1.355)], 0.03)
        armouredLeg((0.445, 1.06), (0.44, 1.19), (0.44, 1.355), toward: -1)
        armouredLeg((0.555, 1.06), (0.56, 1.19), (0.56, 1.355), toward: 1)
        skirt(0.5, top: 0.83, bottom: 1.10, waist: 0.12, hem: 0.185, dress.tunic)
        cuirass(0.5, top: 0.47, waist: 0.86, half: 0.14)
        kingArms()
        kingHead()
        held(suit, hand: 0.74, 0.775, size: 0.27)
    }

    /// Arms in steel, a sceptre in the one hand; the other is left for the suit.
    private func kingArms() {
        steel(limb([(0.375, 0.50), (0.305, 0.645), (0.30, 0.79)], [0.10, 0.085, 0.075]),
              shine: [(0.33, 0.56), (0.29, 0.66)])
        steel(limb([(0.625, 0.50), (0.705, 0.635), (0.735, 0.75)], [0.10, 0.085, 0.075]),
              shine: [(0.66, 0.54), (0.70, 0.62)])
        for (x, y) in [(0.305, 0.645), (0.705, 0.635)] as [(CGFloat, CGFloat)] { steel(oval(x, y, 0.038, 0.032)) }
        trim([(0.255, 0.785), (0.345, 0.79)], 0.03)
        trim([(0.695, 0.745), (0.785, 0.74)], 0.03)
        pauldron(0.35, 0.505, 0.078)
        pauldron(0.65, 0.505, 0.078)
        sceptre(0.30, 0.43, 1.13)
        hand(0.30, 0.82, 0.036)
    }

    /// A yellow rod under a lily whose outer petals curl down.
    private func sceptre(_ x: CGFloat, _ top: CGFloat, _ bottom: CGFloat) {
        paint(polygon([(x - 0.011, top + 0.03), (x + 0.011, top + 0.03), (x + 0.011, bottom), (x - 0.011, bottom)]),
              CarrettoPaint.giallo, line: 0.8)
        for side in [-1, 1] as [CGFloat] {
            paint(limb([(x, top + 0.035), (x + side * 0.032, top + 0.015), (x + side * 0.045, top - 0.015),
                        (x + side * 0.03, top - 0.028)], [0.022, 0.028, 0.02, 0.006]), CarrettoPaint.giallo, line: 0.8)
        }
        leaf(p(x, top + 0.035), length: 0.085, breadth: 0.04, angle: 0, CarrettoPaint.giallo)
        paint(cut(Capsule(), x, top + 0.04, 0.06, 0.022), CarrettoPaint.rosso, line: 0.8)
    }

    /// White hair to the shoulders, a white beard forked over the breastplate, a waxed
    /// moustache, and a closed crown.
    private func kingHead() {
        let white = CarrettoPot.bianco
        let hair: [(CGFloat, CGFloat)] = [(0.402, 0.44), (0.385, 0.30), (0.41, 0.215), (0.5, 0.195), (0.59, 0.215),
                                          (0.615, 0.30), (0.598, 0.44), (0.5, 0.40)]
        paint(outline(hair), white.body)
        face(0.5, 0.30, 0.087, 0.102, brows: CarrettoPot.grigio.shade, mouth: false)
        let beard: [(CGFloat, CGFloat)] = [(0.413, 0.32), (0.418, 0.43), (0.45, 0.53), (0.474, 0.585), (0.5, 0.545),
                                           (0.526, 0.585), (0.55, 0.53), (0.582, 0.43), (0.587, 0.32), (0.552, 0.37),
                                           (0.5, 0.362), (0.448, 0.37)]
        paint(outline(beard), white.body)
        if fine {
            for x in [0.45, 0.475, 0.525, 0.55] as [CGFloat] {
                draw([(x, 0.42), (x + (x < 0.5 ? 0.008 : -0.008), 0.50)], white.shade, 0.0045)
            }
        }
        context.fill(oval(0.5, 0.392, 0.018, 0.008), with: .color(CarrettoPaint.rosso))
        moustache(0.5, 0.372, 0.085, white.body)
        crown(0.5, 0.205, 0.215)
    }

    /// A closed crown: a red cap under a yellow arch, three fleurons over a band set with
    /// stones, an orb on top.
    private func crown(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat) {
        let half = width / 2
        paint(outline([(x - half * 0.9, y), (x - half * 0.85, y - 0.07), (x, y - 0.105), (x + half * 0.85, y - 0.07),
                       (x + half * 0.9, y)]), CarrettoPaint.rosso)
        paint(limb([(x - half * 0.82, y - 0.01), (x - half * 0.7, y - 0.07), (x, y - 0.10), (x + half * 0.7, y - 0.07),
                    (x + half * 0.82, y - 0.01)], [0.018, 0.018, 0.018, 0.018, 0.018]), CarrettoPaint.giallo, line: 0.7)
        paint(cut(KingCrown(), x, y - width * 0.2, width, width * 0.4), CarrettoPaint.giallo)
        paint(cut(Rectangle(), x, y, width * 1.04, width * 0.2), CarrettoPaint.giallo)
        let stones: [(CGFloat, Color)] = [(-0.32, CarrettoPaint.verde), (0, CarrettoPaint.rosso), (0.32, CarrettoPaint.blu)]
        for (dx, stone) in stones { paint(oval(x + dx * width, y, width * 0.075, width * 0.06), stone, line: 0.5) }
        paint(oval(x, y - 0.112, 0.02, 0.02), CarrettoPaint.giallo, line: 0.7)
    }

    // MARK: Fante

    /// A squire: a tunic belted and buttoned to the knee, puffed and slashed shoulders,
    /// parti-coloured hose and short boots, his knight's shield at his side, a broad beret
    /// with a feather, and the suit held up.
    func knave(_ suit: Suit, _ dress: CarrettoDress) {
        let leg: [(CGFloat, CGFloat)] = [(0.452, 0.93), (0.444, 1.13), (0.44, 1.32)]
        robe(limb(leg, [0.098, 0.074, 0.058]), dress.mantle)
        robe(limb(mirrored(leg), [0.098, 0.074, 0.058]), .bianco)
        boot(0.44, 1.30, toward: -1)
        boot(0.56, 1.30, toward: 1)
        let tunic: [(CGFloat, CGFloat)] = [(0.385, 0.45), (0.37, 0.62), (0.395, 0.77), (0.32, 0.99), (0.68, 0.99),
                                           (0.605, 0.77), (0.63, 0.62), (0.615, 0.45)]
        robe(outline(tunic), dress.tunic, folds: [[(0.43, 0.80), (0.39, 0.96)], [(0.57, 0.80), (0.61, 0.96)]])
        strew(outline(tunic), CarrettoPaint.giallo, pitch: 0.085)
        trim([(0.335, 0.965), (0.5, 0.975), (0.665, 0.965)], 0.03)
        trim([(0.5, 0.475), (0.5, 0.755)], 0.026)
        trim([(0.39, 0.765), (0.5, 0.775), (0.61, 0.765)], 0.032)
        knaveArms(suit, dress)
        knaveHead(dress)
    }

    /// A short boot, its toe out to one side, its cuff turned down in yellow.
    private func boot(_ x: CGFloat, _ y: CGFloat, toward side: CGFloat) {
        paint(outline([(x - side * 0.035, y - 0.03), (x + side * 0.032, y - 0.03), (x + side * 0.035, y + 0.02),
                       (x + side * 0.095, y + 0.045), (x - side * 0.04, y + 0.05)]), CarrettoPaint.castano)
        paint(cut(Capsule(), x, y - 0.03, 0.085, 0.028), CarrettoPaint.giallo, line: 0.7)
    }

    private func knaveArms(_ suit: Suit, _ dress: CarrettoDress) {
        robe(limb([(0.385, 0.50), (0.31, 0.62), (0.30, 0.75)], [0.10, 0.085, 0.07]), dress.tunic)
        shield(0.27, 0.86, 0.135, 0.135, dress.mantle)
        robe(limb([(0.615, 0.50), (0.715, 0.55), (0.755, 0.46)], [0.10, 0.085, 0.07]), dress.tunic)
        for x in [0.385, 0.615] as [CGFloat] {
            robe(oval(x, 0.495, 0.072, 0.058), dress.mantle)
            if fine {
                for dx in [-0.03, 0, 0.03] as [CGFloat] {
                    draw([(x + dx * 0.8, 0.455), (x + dx, 0.535)], dress.ornament, 0.012)
                }
            }
        }
        held(suit, hand: 0.755, 0.45, size: 0.30)
    }

    /// Dark hair bobbed to the jaw, a white collar, and a broad beret with a feather.
    private func knaveHead(_ dress: CarrettoDress) {
        paint(polygon([(0.47, 0.37), (0.53, 0.37), (0.535, 0.45), (0.465, 0.45)]), CarrettoPaint.carne)
        paint(limb([(0.435, 0.455), (0.5, 0.468), (0.565, 0.455)], [0.036, 0.036, 0.036]), CarrettoPaint.bianco)
        let hair: [(CGFloat, CGFloat)] = [(0.412, 0.40), (0.40, 0.28), (0.43, 0.20), (0.5, 0.185), (0.57, 0.20),
                                          (0.60, 0.28), (0.588, 0.40), (0.5, 0.37)]
        paint(outline(hair), CarrettoPaint.castano)
        face(0.5, 0.29, 0.079, 0.096)
        plume((0.585, 0.175), length: 0.17, from: 0.5, to: 0.9, curl: 1.1, [CarrettoPaint.bianco, dress.mantle.body])
        let crown: [(CGFloat, CGFloat)] = [(0.405, 0.205), (0.42, 0.14), (0.5, 0.118), (0.58, 0.14), (0.595, 0.205)]
        robe(outline(crown), dress.mantle)
        robe(oval(0.5, 0.205, 0.158, 0.036), dress.mantle)
        trim([(0.415, 0.19), (0.5, 0.195), (0.585, 0.19)], 0.022)
        paint(oval(0.585, 0.185, 0.019, 0.019), CarrettoPaint.rosso, line: 0.7)
    }
}
