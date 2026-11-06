import ScopaCore
import SwiftUI

/// Pot-metal glass as the Vetrata glazier cuts it: the sheet's colour, the brighter colour
/// it takes where daylight comes straight through, and the dark its matting is painted in.
struct VetrataGlass {
    let body: Color
    let light: Color
    let deep: Color

    init(_ r: Double, _ g: Double, _ b: Double) {
        body = Color(red: r, green: g, blue: b)
        light = Color(red: min(1, r * 1.3 + 0.1), green: min(1, g * 1.3 + 0.1), blue: min(1, b * 1.3 + 0.08))
        deep = Color(red: r * 0.42, green: g * 0.42, blue: b * 0.48)
    }

    static let ruby = VetrataGlass(0.66, 0.11, 0.14)
    static let cobalt = VetrataGlass(0.14, 0.24, 0.58)
    static let cobaltDeep = VetrataGlass(0.10, 0.17, 0.46)
    static let cobaltPale = VetrataGlass(0.22, 0.34, 0.68)
    static let emerald = VetrataGlass(0.12, 0.45, 0.31)
    /// Yellow: pot metal, or silver stain fired on white.
    static let amber = VetrataGlass(0.91, 0.65, 0.20)
    static let violet = VetrataGlass(0.45, 0.24, 0.49)
    static let white = VetrataGlass(0.90, 0.91, 0.84)
    /// White glass with a blue cast, for steel and for the far side of a white horse.
    static let steel = VetrataGlass(0.70, 0.78, 0.86)
    static let flesh = VetrataGlass(0.96, 0.85, 0.75)
    /// Murrey, the brown-purple of shoes, hooves and dark hair.
    static let murrey = VetrataGlass(0.50, 0.27, 0.20)
    static let wood = VetrataGlass(0.74, 0.47, 0.20)
    static let leaf = VetrataGlass(0.56, 0.74, 0.30)
    /// The white glass of quarries, from four sheets: greenish, straw, grey, clear.
    static let quarries = [VetrataGlass(0.86, 0.90, 0.81), VetrataGlass(0.92, 0.89, 0.76), VetrataGlass(0.82, 0.88, 0.85),
                           VetrataGlass(0.90, 0.91, 0.84)]
    /// The pane an index is painted on, and the settebello's, stained yellow.
    static let tablet = VetrataGlass(0.97, 0.95, 0.88)
    static let tabletGold = VetrataGlass(0.99, 0.88, 0.58)

    /// The came every pane is set in.
    static let lead = Color(red: 0.13, green: 0.12, blue: 0.13)
    /// Trace: the brown-black a glass painter draws features and letters in.
    static let trace = Color(red: 0.18, green: 0.11, blue: 0.08)
}

/// What a court of each suit wears, in glass: a mantle and a tunic, a third colour for
/// linings, hose and hats, their hair, and the cloth over the knight's horse, never white
/// on a white horse nor green on the grass.
struct VetrataDress {
    let mantle: VetrataGlass
    let tunic: VetrataGlass
    let lining: VetrataGlass
    let hair: VetrataGlass
    let caparison: VetrataGlass
    /// The binding at the caparison's hem.
    let binding: VetrataGlass

    init(_ suit: Suit) {
        binding = suit == .cups ? .white : .amber
        switch suit {
        case .coins: (mantle, tunic, lining, hair, caparison) = (.emerald, .ruby, .white, .amber, .violet)
        case .cups: (mantle, tunic, lining, hair, caparison) = (.violet, .emerald, .ruby, .murrey, .amber)
        case .swords: (mantle, tunic, lining, hair, caparison) = (.ruby, .white, .violet, .murrey, .violet)
        case .clubs: (mantle, tunic, lining, hair, caparison) = (.white, .violet, .emerald, .amber, .ruby)
        }
    }
}
