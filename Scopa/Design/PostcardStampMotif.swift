import ScopaCore
import SwiftUI

/// What a moment's stamp is printed with: the broom for a run of sweeps, the league's medal
/// for a promotion, and otherwise a card from the player's own deck, cropped to its middle
/// the way a stamp frames a portrait.
struct PostcardStampMotif: View {
    let moment: PostcardMoment

    var body: some View {
        switch moment {
        case .raffica:
            BroomMark(size: 34, tint: Palette.cream)
        case .promozione(let league):
            LeagueMedal(league: league.rawValue, size: 26)
        default:
            portrait(Self.sitter(for: moment))
        }
    }

    /// The card in a window of its own, so the word and the value stay on the ground. A
    /// court card is let down a little, so the window frames the head rather than the waist.
    private func portrait(_ card: Card) -> some View {
        CardView(card: card, width: 62)
            .offset(y: card.rank.rawValue >= Rank.knave.rawValue ? 8 : 0)
            .frame(width: 40, height: 40)
            .clipped()
            .overlay { Rectangle().strokeBorder(Palette.cream.opacity(0.9), lineWidth: 0.8) }
    }

    /// Who sits for each stamp: the king of coins for a game nobody else was in, a knight
    /// for the charge back, the knave of the suit a napola runs in, the settebello for a
    /// region.
    static func sitter(for moment: PostcardMoment) -> Card {
        switch moment {
        case .senzaStoria: Card(.king, of: .coins)
        case .rimonta: Card(.knight, of: .swords)
        case .granNapola: Card(.knave, of: .coins)
        default: .settebello
        }
    }
}

extension PostcardMoment {
    /// The colour the stamp is printed in.
    var stampGround: Color {
        switch self {
        case .raffica: Palette.terracotta
        case .senzaStoria: Palette.goldDeep
        case .rimonta: Palette.seaGlaze
        case .granNapola: Palette.green
        case .saluti(let region): region.ground.light
        case .promozione: Color(red: 0.290, green: 0.196, blue: 0.290)
        }
    }
}
