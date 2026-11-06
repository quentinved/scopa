import ScopaCore
import SwiftUI

/// The cavallo: a white horse walking right on a green mound, with a yellow mane and tail
/// and a caparison in the mantle's colour scalloped at its hem; the rider in a steel helm
/// with his cloak flying, the suit held high.
extension VetrataGlazier {
    func knight(_ suit: Suit, _ dress: VetrataDress) {
        meadow(at: 1.27)
        horse(dress, in: CGRect(x: 0.07 * w, y: 0.64 * w, width: 0.86 * w, height: 0.72 * w))
        rider(suit, dress)
    }

    // MARK: The rider

    private func rider(_ suit: Suit, _ dress: VetrataDress) {
        let cloak: [(CGFloat, CGFloat)] = [(0.42, 0.5), (0.32, 0.53), (0.23, 0.63), (0.17, 0.8), (0.24, 0.83),
                                           (0.3, 0.74), (0.36, 0.66), (0.4, 0.6)]
        pane(outline(cloak), dress.mantle, seams: lines([[(0.36, 0.55), (0.25, 0.7), (0.21, 0.8)]]),
             folds: lines([[(0.38, 0.56), (0.31, 0.68)], [(0.3, 0.58), (0.22, 0.74)]]))
        pane(limb([(0.47, 0.84), (0.565, 0.89), (0.58, 0.99), (0.575, 1.07)], [0.085, 0.075, 0.06, 0.05]), dress.lining,
             folds: lines([[(0.55, 0.9), (0.565, 0.98)]]))
        shoe(0.575, 1.08, toward: 1)
        strip(curve([(0.545, 1.07), (0.61, 1.07)]), .amber, width: 0.016)
        let torso: [(CGFloat, CGFloat)] = [(0.405, 0.49), (0.385, 0.62), (0.395, 0.84), (0.55, 0.84), (0.56, 0.62),
                                           (0.535, 0.49)]
        pane(outline(torso), dress.tunic, seams: lines([[(0.47, 0.5), (0.47, 0.72)]]),
             folds: lines([[(0.43, 0.75), (0.42, 0.83)], [(0.51, 0.75), (0.52, 0.83)]]))
        pane(band([(0.392, 0.73), (0.47, 0.742), (0.553, 0.73)], 0.028), .amber, weight: 0.8)
        pane(limb([(0.43, 0.53), (0.45, 0.65), (0.545, 0.72)], [0.085, 0.075, 0.065]), dress.tunic)
        strip(curve([(0.56, 0.725), (0.74, 0.79), (0.875, 0.815)]), .ruby, width: 0.012)
        hand(0.555, 0.72, 0.03)
        pane(limb([(0.53, 0.53), (0.625, 0.505), (0.685, 0.43)], [0.085, 0.075, 0.065]), dress.tunic)
        riderHead(dress)
        held(suit, hand: 0.69, 0.42, size: 0.25)
    }

    /// A face under a steel helm with a mail hood about the neck and a plume of the
    /// linings' colour.
    private func riderHead(_ dress: VetrataDress) {
        let mail: [(CGFloat, CGFloat)] = [(0.39, 0.4), (0.38, 0.5), (0.41, 0.53), (0.53, 0.53), (0.56, 0.5), (0.55, 0.4)]
        pane(outline(mail), .steel, folds: lines([[(0.4, 0.48), (0.47, 0.5), (0.54, 0.48)]]))
        face(0.47, 0.4, 0.072, 0.088)
        pane(limb([(0.47, 0.25), (0.42, 0.19), (0.37, 0.2), (0.34, 0.24)], [0.03, 0.05, 0.04, 0.01]), dress.lining)
        let helm: [(CGFloat, CGFloat)] = [(0.385, 0.37), (0.39, 0.3), (0.42, 0.25), (0.47, 0.225), (0.52, 0.25),
                                          (0.55, 0.3), (0.555, 0.37), (0.47, 0.345)]
        pane(outline(helm), .steel, seams: lines([[(0.47, 0.235), (0.47, 0.345)]]))
        pane(band([(0.39, 0.352), (0.47, 0.338), (0.55, 0.352)], 0.022), .amber, weight: 0.7)
    }

    // MARK: The horse

    // Leg spines in the horse's own frame facing left, shoulder to hoof. The near fore lifted.
    private static let farLegs: [[CGPoint]] = [
        [CGPoint(x: 0.42, y: 0.56), CGPoint(x: 0.41, y: 0.75), CGPoint(x: 0.405, y: 0.94)],
        [CGPoint(x: 0.8, y: 0.56), CGPoint(x: 0.79, y: 0.76), CGPoint(x: 0.8, y: 0.94)],
    ]
    private static let nearLegs: [[CGPoint]] = [
        [CGPoint(x: 0.86, y: 0.56), CGPoint(x: 0.86, y: 0.76), CGPoint(x: 0.86, y: 0.94)],
        [CGPoint(x: 0.36, y: 0.55), CGPoint(x: 0.32, y: 0.72), CGPoint(x: 0.27, y: 0.8), CGPoint(x: 0.285, y: 0.87)],
    ]

    /// Drawn facing left in its own frame, on a bench turned over so it walks right.
    private func horse(_ dress: VetrataDress, in frame: CGRect) {
        var flipped = context
        flipped.translateBy(x: frame.maxX, y: frame.minY)
        flipped.scaleBy(x: -1, y: 1)
        let stall = VetrataGlazier(context: flipped, w: w)
        let r = CGRect(origin: .zero, size: frame.size)
        for spine in Self.farLegs { stall.leg(spine, r, .steel) }
        stall.pane(HorseEar(offset: 0.044).path(in: r), .steel)
        stall.pane(HorseBody().path(in: r), .white,
                   seams: Self.local(r, [[(0.2, 0.09), (0.25, 0.31)]]),
                   folds: Self.local(r, [[(0.28, 0.2), (0.3, 0.4)]]))
        stall.pane(HorseEar(offset: 0).path(in: r), .white)
        let mane = [CGPoint(x: 0.236, y: 0.06), CGPoint(x: 0.318, y: 0.088), CGPoint(x: 0.39, y: 0.152), CGPoint(x: 0.452, y: 0.25)]
        stall.pane(Ribbon(spine: mane, widths: [0.04, 0.085, 0.095, 0.06]).path(in: r), .amber,
                   seams: Self.local(r, [[(0.3, 0.06), (0.33, 0.13)]]))
        for spine in Self.nearLegs { stall.leg(spine, r, .white) }
        stall.caparison(dress, r)
        let tail = [CGPoint(x: 0.925, y: 0.3), CGPoint(x: 0.985, y: 0.4), CGPoint(x: 0.995, y: 0.56), CGPoint(x: 0.965, y: 0.72)]
        stall.pane(Ribbon(spine: tail, widths: [0.045, 0.075, 0.065, 0.015]).path(in: r), .amber)
        stall.bridle(r)
    }

    /// Lines through points given in a rect's own unit coordinates.
    private static func local(_ r: CGRect, _ spines: [[(CGFloat, CGFloat)]]) -> Path {
        var path = Path()
        for spine in spines { path.addPath(Stroke(spine: spine.map { CGPoint(x: $0.0, y: $0.1) }).path(in: r)) }
        return path
    }

    /// A leg, and its hoof in murrey.
    private func leg(_ spine: [CGPoint], _ r: CGRect, _ coat: VetrataGlass) {
        let widths: [CGFloat] = spine.count == 4 ? [0.085, 0.066, 0.058, 0.055] : [0.08, 0.06, 0.055]
        pane(Ribbon(spine: spine, widths: widths).path(in: r), coat)
        let end = spine[spine.count - 1]
        let hoof = CGRect(x: r.width * end.x - r.height * 0.036, y: r.height * (end.y - 0.035),
                          width: r.height * 0.072, height: r.height * 0.05)
        pane(Trapezoid(topRatio: 0.75).path(in: hoof), .murrey, weight: 0.8)
    }

    /// The cloth over the barrel from breast to quarters, leaded down its folds, its hem
    /// cut in scallops and bound in yellow.
    private func caparison(_ dress: VetrataDress, _ r: CGRect) {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.width * x, y: r.height * y) }
        var cloth = Path()
        cloth.move(to: at(0.335, 0.37))
        cloth.addQuadCurve(to: at(0.47, 0.25), control: at(0.38, 0.265))
        cloth.addQuadCurve(to: at(0.74, 0.255), control: at(0.6, 0.29))
        cloth.addQuadCurve(to: at(0.93, 0.33), control: at(0.86, 0.22))
        cloth.addQuadCurve(to: at(0.97, 0.74), control: at(0.99, 0.55))
        for k in 1...8 {
            let t = CGFloat(k) / 8, mid = (CGFloat(k) - 0.5) / 8
            cloth.addQuadCurve(to: at(0.97 - 0.68 * t, 0.74 - 0.05 * t), control: at(0.97 - 0.68 * mid, 0.8 - 0.05 * mid))
        }
        cloth.addQuadCurve(to: at(0.335, 0.37), control: at(0.25, 0.5))
        cloth.closeSubpath()
        let seams = Self.local(r, [[(0.5, 0.27), (0.47, 0.7)], [(0.72, 0.27), (0.73, 0.71)],
                                   [(0.34, 0.5), (0.48, 0.52)], [(0.73, 0.48), (0.96, 0.5)]])
        let folds = Self.local(r, [[(0.4, 0.4), (0.36, 0.66)], [(0.62, 0.32), (0.6, 0.7)],
                                   [(0.84, 0.34), (0.87, 0.72)]])
        pane(cloth, dress.caparison, seams: seams, folds: folds)
        let hem = Path { $0.move(to: at(0.31, 0.69)); $0.addQuadCurve(to: at(0.965, 0.71), control: at(0.64, 0.73)) }
        strip(hem, dress.binding, width: 0.032)
    }

    /// A ruby bridle, the eye and the nostril painted.
    private func bridle(_ r: CGRect) {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.width * x, y: r.height * y) }
        var straps = Path()
        straps.move(to: at(0.092, 0.212))
        straps.addQuadCurve(to: at(0.13, 0.312), control: at(0.118, 0.268))
        straps.move(to: at(0.164, 0.126))
        straps.addQuadCurve(to: at(0.226, 0.322), control: at(0.196, 0.226))
        strip(straps, .ruby, width: 0.014)
        context.fill(Path(ellipseIn: CGRect(x: at(0.152, 0.186).x - w * 0.011, y: at(0.152, 0.186).y - w * 0.009,
                                             width: w * 0.022, height: w * 0.018)), with: .color(VetrataGlass.trace))
        context.fill(Path(ellipseIn: CGRect(x: at(0.07, 0.272).x - w * 0.006, y: at(0.07, 0.272).y - w * 0.006,
                                             width: w * 0.012, height: w * 0.012)), with: .color(VetrataGlass.trace))
    }
}
