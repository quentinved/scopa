import ScopaCore
import SwiftUI

/// The re: a king enthroned under a gothic canopy, crowned and bearded, a mantle over both
/// shoulders and across his knees, an ermine collar, a sceptre in one hand and the suit
/// held up in the other.
extension VetrataGlazier {
    func king(_ suit: Suit, _ dress: VetrataDress) {
        canopy()
        throne()
        kingRobes(dress)
        kingArms(suit, dress)
        kingHead(dress)
    }

    // MARK: Canopy

    /// The left half of a pointed arch, from its springing up to the apex on the centre line.
    private func archHalf(springing y0: CGFloat, halfSpan a: CGFloat, rise h: CGFloat) -> [(CGFloat, CGFloat)] {
        let r = (a * a + h * h) / (2 * a)
        let cx = 0.5 - a + r
        let apex = 2 * .pi + atan2(-h, 0.5 - cx)
        return (0...10).map { k in
            let t = CGFloat.pi + (apex - .pi) * CGFloat(k) / 10
            return (cx + r * cos(t), y0 + r * sin(t))
        }
    }

    /// Two shafts of white glass with yellow capitals carry a pointed arch, ruby in the
    /// spandrels with a white oculus in each.
    private func canopy() {
        let left = archHalf(springing: 0.43, halfSpan: 0.36, rise: 0.30)
        let right = mirrored(left)
        let spandrels: [(CGFloat, CGFloat)] = [(0, 0), (1, 0), (1, 0.43)] + right + left.reversed() + [(0, 0.43)]
        pane(polygon(spandrels), .ruby, seams: lines([[(0.5, 0), (0.5, 0.13)]]))
        for x in [0.2, 0.8] as [CGFloat] {
            pane(oval(x, 0.175, 0.045, 0.045), .white, folds: quatrefoil(x, 0.175, 0.03))
        }
        pane(band(left, 0.045), .white)
        pane(band(right, 0.045), .white)
        for x in [0.14, 0.86] as [CGFloat] {
            let joints = lines([[(x - 0.03, 0.78), (x + 0.03, 0.78)], [(x - 0.03, 1.1), (x + 0.03, 1.1)]])
            pane(band([(x, 0.43), (x, 1.45)], 0.05), .white, seams: joints)
            pane(panel.cut(Trapezoid(topRatio: 1.7), x, 0.45, 0.06, 0.045), .amber)
        }
    }

    /// Four lobes painted on an oculus.
    private func quatrefoil(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
        var path = Path()
        for (dx, dy) in [(0, -1), (1, 0), (0, 1), (-1, 0)] as [(CGFloat, CGFloat)] {
            path.addPath(oval(x + dx * r * 0.5, y + dy * r * 0.5, r * 0.5, r * 0.5))
        }
        return path
    }

    // MARK: Throne

    /// A throne of yellow glass with an arcade painted on it and knobs on its posts, a white
    /// footstool before it on a floor of two colours.
    private func throne() {
        var squares = [Path(), Path()]
        for k in 0..<11 {
            squares[k % 2].addRect(CGRect(x: (0.13 + CGFloat(k) * 0.068) * w, y: 1.335 * w, width: 0.068 * w, height: 0.1 * w))
        }
        pane(squares[0], .emerald, weight: 0.8)
        pane(squares[1], .white, weight: 0.8)
        let arcade = lines([[(0.2, 1.02), (0.2, 0.95), (0.225, 0.92), (0.25, 0.95), (0.25, 1.02)],
                            [(0.75, 1.02), (0.75, 0.95), (0.775, 0.92), (0.8, 0.95), (0.8, 1.02)]])
        pane(polygon([(0.18, 0.84), (0.82, 0.84), (0.82, 1.3), (0.18, 1.3)]), .amber, folds: arcade)
        for x in [0.2, 0.8] as [CGFloat] {
            pane(band([(x, 0.66), (x, 1.3)], 0.036), .amber)
            pane(oval(x, 0.64, 0.032, 0.032), .amber)
        }
        pane(polygon([(0.30, 1.272), (0.70, 1.272), (0.73, 1.338), (0.27, 1.338)]), .white)
    }

    // MARK: The king

    private static let mantle: [(CGFloat, CGFloat)] = [
        (0.5, 0.455), (0.35, 0.48), (0.26, 0.55), (0.225, 0.72), (0.215, 0.95), (0.235, 1.14), (0.36, 1.19),
        (0.5, 1.12), (0.64, 1.19), (0.765, 1.14), (0.785, 0.95), (0.775, 0.72), (0.74, 0.55), (0.65, 0.48),
    ]
    private static let mantleSeams: [[(CGFloat, CGFloat)]] = [
        [(0.30, 0.6), (0.285, 0.9), (0.33, 1.17)], [(0.70, 0.6), (0.715, 0.9), (0.67, 1.17)],
        [(0.24, 0.98), (0.38, 1.05), (0.5, 1.03)], [(0.5, 1.03), (0.62, 1.05), (0.76, 0.98)],
        [(0.36, 0.49), (0.3, 0.6)], [(0.64, 0.49), (0.7, 0.6)], [(0.225, 0.8), (0.29, 0.79)], [(0.775, 0.8), (0.71, 0.79)],
    ]
    private static let mantleFolds: [[(CGFloat, CGFloat)]] = [
        [(0.26, 0.7), (0.25, 0.92)], [(0.74, 0.7), (0.75, 0.92)], [(0.3, 1.09), (0.42, 1.13)], [(0.7, 1.09), (0.58, 1.13)],
        [(0.35, 0.85), (0.34, 0.99)], [(0.65, 0.85), (0.66, 0.99)], [(0.27, 1.02), (0.31, 1.12)], [(0.73, 1.02), (0.69, 1.12)],
    ]

    /// The tunic falling to his feet, the mantle over it, the tunic again at his chest in
    /// the mantle's opening, edged in yellow, and an ermine collar.
    private func kingRobes(_ dress: VetrataDress) {
        pane(polygon([(0.37, 1.0), (0.35, 1.29), (0.65, 1.29), (0.63, 1.0)]), dress.tunic,
             seams: lines([[(0.5, 1.12), (0.5, 1.29)]]), folds: lines([[(0.42, 1.16), (0.41, 1.28)], [(0.58, 1.16), (0.59, 1.28)]]))
        shoe(0.45, 1.29, toward: -1)
        shoe(0.55, 1.29, toward: 1)
        pane(outline(Self.mantle), dress.mantle, seams: lines(Self.mantleSeams), folds: lines(Self.mantleFolds))
        let chest: [(CGFloat, CGFloat)] = [(0.44, 0.46), (0.56, 0.46), (0.59, 0.66), (0.575, 0.92), (0.5, 0.99),
                                           (0.425, 0.92), (0.41, 0.66)]
        pane(outline(chest), dress.tunic, seams: lines([[(0.41, 0.8), (0.59, 0.8)]]),
             folds: lines([[(0.47, 0.6), (0.465, 0.78)], [(0.53, 0.6), (0.535, 0.78)]]))
        let hem: [(CGFloat, CGFloat)] = [(0.445, 0.5), (0.425, 0.66), (0.435, 0.88), (0.5, 0.965)]
        pane(band(hem, 0.026), .amber, weight: 0.8)
        pane(band(mirrored(hem), 0.026), .amber, weight: 0.8)
        ermine()
    }

    /// A collar of white fur over both shoulders, its black tails painted on.
    private func ermine() {
        let collar: [(CGFloat, CGFloat)] = [(0.33, 0.5), (0.42, 0.455), (0.5, 0.445), (0.58, 0.455), (0.67, 0.5),
                                            (0.63, 0.555), (0.5, 0.535), (0.37, 0.555)]
        var tails = Path()
        for (x, y) in [(0.37, 0.51), (0.43, 0.49), (0.57, 0.49), (0.63, 0.51)] as [(CGFloat, CGFloat)] {
            tails.addPath(oval(x, y, 0.008, 0.016))
        }
        pane(outline(collar), .white)
        context.fill(tails, with: .color(VetrataGlass.trace))
    }

    /// Sleeves of the tunic; his right hand on a yellow sceptre, his left holding the suit up.
    private func kingArms(_ suit: Suit, _ dress: VetrataDress) {
        pane(limb([(0.34, 0.53), (0.26, 0.66), (0.29, 0.8)], [0.11, 0.1, 0.085]), dress.tunic,
             folds: lines([[(0.3, 0.6), (0.27, 0.7)]]))
        strip(curve([(0.3, 0.5), (0.3, 1.06)]), .amber, width: 0.022)
        let petal = Leaf().path(in: CGRect(x: -0.02 * w, y: -0.07 * w, width: 0.04 * w, height: 0.07 * w))
        let top = p(0.3, 0.52)
        for angle in [-0.7, 0, 0.7] as [CGFloat] {
            let place = CGAffineTransform(rotationAngle: angle).concatenating(CGAffineTransform(translationX: top.x, y: top.y))
            pane(petal.applying(place), .amber, weight: 0.8)
        }
        hand(0.3, 0.82)
        pane(limb([(0.66, 0.53), (0.745, 0.65), (0.695, 0.77)], [0.11, 0.1, 0.085]), dress.tunic,
             folds: lines([[(0.7, 0.6), (0.73, 0.68)]]))
        held(suit, hand: 0.685, 0.79, size: 0.27)
    }

    /// Hair to the shoulders, a forked beard, the face between, and the crown.
    private func kingHead(_ dress: VetrataDress) {
        let hair: [(CGFloat, CGFloat)] = [(0.4, 0.47), (0.383, 0.33), (0.41, 0.25), (0.5, 0.235), (0.59, 0.25),
                                          (0.617, 0.33), (0.6, 0.47), (0.55, 0.43), (0.45, 0.43)]
        pane(outline(hair), dress.hair)
        face(0.5, 0.35, 0.08, 0.097, mouth: false)
        let beard: [(CGFloat, CGFloat)] = [(0.418, 0.36), (0.425, 0.44), (0.465, 0.5), (0.5, 0.485), (0.535, 0.5),
                                           (0.575, 0.44), (0.582, 0.36), (0.548, 0.398), (0.5, 0.39), (0.452, 0.398)]
        pane(outline(beard), dress.hair, folds: lines([[(0.47, 0.43), (0.48, 0.475)], [(0.53, 0.43), (0.52, 0.475)]]))
        paint(curve([(0.475, 0.415), (0.5, 0.42), (0.525, 0.415)]), weight: 1.1)
        crown(0.5, 0.262, 0.21)
    }
}
