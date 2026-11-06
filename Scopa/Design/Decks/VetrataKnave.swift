import ScopaCore
import SwiftUI

/// The fante: a page standing full length on a green mound, in a pleated tunic belted in
/// yellow over hose of two colours, a hat with a broad brim and a white plume, one hand on
/// his hip and the suit held up in the other.
extension VetrataGlazier {
    func knave(_ suit: Suit, _ dress: VetrataDress) {
        meadow(at: 1.25)
        knaveBody(dress)
        knaveArms(suit, dress)
        knaveHead(dress)
    }

    /// Hose in two colours, shoes, and the tunic leaded down its pleats.
    private func knaveBody(_ dress: VetrataDress) {
        let leg: [(CGFloat, CGFloat)] = [(0.455, 0.9), (0.447, 1.1), (0.442, 1.29)]
        pane(limb(leg, [0.1, 0.075, 0.058]), dress.lining, folds: lines([[(0.44, 1.0), (0.452, 1.08)]]))
        pane(limb(mirrored(leg), [0.1, 0.075, 0.058]), dress.mantle, folds: lines([[(0.56, 1.0), (0.548, 1.08)]]))
        shoe(0.442, 1.3, toward: -1)
        shoe(0.558, 1.3, toward: 1)
        let tunic: [(CGFloat, CGFloat)] = [(0.4, 0.46), (0.365, 0.6), (0.385, 0.72), (0.3, 0.99), (0.7, 0.99),
                                           (0.615, 0.72), (0.635, 0.6), (0.6, 0.46)]
        let pleats = lines([[(0.44, 0.74), (0.405, 0.96)], [(0.5, 0.745), (0.5, 0.97)], [(0.56, 0.74), (0.595, 0.96)],
                            [(0.42, 0.56), (0.58, 0.56)]])
        pane(outline(tunic), dress.tunic, seams: pleats,
             folds: lines([[(0.47, 0.76), (0.455, 0.95)], [(0.53, 0.76), (0.545, 0.95)], [(0.41, 0.6), (0.4, 0.69)],
                           [(0.59, 0.6), (0.6, 0.69)], [(0.36, 0.86), (0.34, 0.95)], [(0.64, 0.86), (0.66, 0.95)]]))
        pane(band([(0.325, 0.955), (0.5, 0.97), (0.675, 0.955)], 0.03), .amber, weight: 0.8)
        pane(band([(0.39, 0.715), (0.5, 0.728), (0.61, 0.715)], 0.032), .amber, weight: 0.8)
        flat(oval(0.5, 0.726, 0.022, 0.02), .ruby, weight: 0.6)
    }

    /// Puffed shoulders in the hose's colour; one hand on his hip, the other raised with
    /// the suit.
    private func knaveArms(_ suit: Suit, _ dress: VetrataDress) {
        pane(limb([(0.395, 0.51), (0.295, 0.6), (0.385, 0.695)], [0.1, 0.085, 0.07]), dress.tunic,
             folds: lines([[(0.33, 0.58), (0.315, 0.62)]]))
        hand(0.39, 0.7, 0.032)
        pane(limb([(0.605, 0.51), (0.715, 0.55), (0.755, 0.47)], [0.1, 0.085, 0.07]), dress.tunic,
             folds: lines([[(0.67, 0.53), (0.7, 0.55)]]))
        pane(oval(0.395, 0.49, 0.068, 0.05), dress.mantle, seams: lines([[(0.36, 0.47), (0.43, 0.51)]]))
        pane(oval(0.605, 0.49, 0.068, 0.05), dress.mantle, seams: lines([[(0.64, 0.47), (0.57, 0.51)]]))
        held(suit, hand: 0.755, 0.46, size: 0.28)
    }

    /// A bobbed head of hair, the face, a white collar, and a hat with a broad brim.
    private func knaveHead(_ dress: VetrataDress) {
        pane(polygon([(0.47, 0.37), (0.53, 0.37), (0.535, 0.45), (0.465, 0.45)]), .flesh)
        pane(band([(0.43, 0.455), (0.5, 0.468), (0.57, 0.455)], 0.032), .white, weight: 0.8)
        let hair: [(CGFloat, CGFloat)] = [(0.41, 0.4), (0.4, 0.29), (0.43, 0.21), (0.5, 0.195), (0.57, 0.21),
                                          (0.6, 0.29), (0.59, 0.4), (0.5, 0.37)]
        pane(outline(hair), dress.hair, folds: lines([[(0.42, 0.33), (0.425, 0.38)], [(0.58, 0.33), (0.575, 0.38)]]))
        face(0.5, 0.305, 0.076, 0.094)
        pane(limb([(0.565, 0.17), (0.6, 0.115), (0.65, 0.105), (0.67, 0.13)], [0.03, 0.05, 0.035, 0.01]), .white,
             folds: lines([[(0.58, 0.155), (0.62, 0.12), (0.655, 0.118)]]))
        let dome: [(CGFloat, CGFloat)] = [(0.405, 0.23), (0.42, 0.155), (0.5, 0.125), (0.58, 0.155), (0.595, 0.23)]
        pane(outline(dome), dress.lining, seams: lines([[(0.5, 0.135), (0.5, 0.22)]]))
        pane(oval(0.5, 0.228, 0.165, 0.036), dress.lining)
        pane(band([(0.415, 0.212), (0.5, 0.218), (0.585, 0.212)], 0.022), .amber, weight: 0.7)
    }
}
