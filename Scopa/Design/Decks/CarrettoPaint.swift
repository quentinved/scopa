import ScopaCore
import SwiftUI

/// The cart painter's pots, as the carts of Palermo and Catania are painted: chrome yellow,
/// vermilion, cobalt and leaf green, each laid flat and ringed in black.
enum CarrettoPaint {
    /// The cart's own yellow, the ground of every numeral.
    static let giallo = CarrettoPot.giallo.body
    /// Yellow gone to ochre, for a turn of acanthus or a horse's mane.
    static let ocra = Color(red: 0.800, green: 0.530, blue: 0.130)
    static let rosso = CarrettoPot.rosso.body
    static let blu = CarrettoPot.blu.body
    /// The backdrop the paladins stand against.
    static let cielo = Color(red: 0.585, green: 0.780, blue: 0.890)
    static let verde = CarrettoPot.verde.body
    static let bianco = CarrettoPot.bianco.body
    static let nero = Color(red: 0.100, green: 0.070, blue: 0.060)
    static let carne = CarrettoPot.carne.body
    static let guancia = Color(red: 0.905, green: 0.360, blue: 0.310).opacity(0.55)
    static let castano = Color(red: 0.330, green: 0.200, blue: 0.120)
}

/// A pot as the painter mixed it, and the darker tone its folds are drawn in.
struct CarrettoPot {
    let body: Color
    let shade: Color

    init(_ r: Double, _ g: Double, _ b: Double, shade: Double = 0.68) {
        body = Color(red: r, green: g, blue: b)
        self.shade = Color(red: r * shade, green: g * shade, blue: b * shade)
    }

    /// Ornament painted on this colour: yellow, or red on the yellow itself.
    var on: Color { body == CarrettoPot.giallo.body ? CarrettoPaint.rosso : CarrettoPaint.giallo }

    static let giallo = CarrettoPot(0.965, 0.765, 0.180, shade: 0.80)
    static let rosso = CarrettoPot(0.800, 0.180, 0.130)
    static let blu = CarrettoPot(0.150, 0.290, 0.610, shade: 0.62)
    static let verde = CarrettoPot(0.165, 0.505, 0.275, shade: 0.62)
    static let bianco = CarrettoPot(0.985, 0.955, 0.870, shade: 0.78)
    static let carne = CarrettoPot(0.975, 0.795, 0.665, shade: 0.80)
    /// Armour: polished steel, its far side and its lames in a cooler grey.
    static let acciaio = CarrettoPot(0.815, 0.845, 0.870, shade: 0.72)
    static let grigio = CarrettoPot(0.700, 0.700, 0.700, shade: 0.70)
}

/// What a paladin of each suit wears: a cloak, a caparison and a shield in the suit's own
/// colour, as the skin tints it, a tunic and its skirt in another, and a plume of both with
/// white and yellow.
struct CarrettoDress {
    let mantle: CarrettoPot
    let tunic: CarrettoPot

    init(_ suit: Suit) {
        switch suit {
        case .coins: (mantle, tunic) = (.giallo, .blu)
        case .cups: (mantle, tunic) = (.rosso, .verde)
        case .swords: (mantle, tunic) = (.blu, .rosso)
        case .clubs: (mantle, tunic) = (.verde, .rosso)
        }
    }

    /// What is painted on the mantle: yellow, or red on a yellow one.
    var ornament: Color { mantle.on }

    /// The feathers of a plume, back to front.
    var plume: [Color] {
        [tunic.body, CarrettoPaint.bianco, mantle.body, CarrettoPaint.giallo, CarrettoPaint.bianco]
    }
}
