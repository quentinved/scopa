// Needs no clip: the face clips itself to the card's rounded corner (radius width * 0.12).
import ScopaCore
import SwiftUI

/// The carretto siciliano, for the album's eleventh volume: the forty cards painted as the
/// side panels of a Palermo cart are painted. A vermilion frame dotted in yellow round
/// every card; the numerals on the cart's chrome yellow among curls of acanthus; the courts
/// the Paladins of France off the Opera dei Pupi, in plumed steel against a painted sky
/// under a scalloped valance; the settebello's coins on vermilion.
///
/// Every shape is a flat colour ringed in black, in one `Canvas`, the way the cart painters
/// work: no shading but a darker tone of the same pot, highlights in white.
struct CarrettoFace: View {
    let card: Card
    let width: CGFloat

    private var isSettebello: Bool { card == .settebello }

    var body: some View {
        Canvas { context, size in
            context.clip(to: RoundedRectangle(cornerRadius: size.width * 0.12).path(in: CGRect(origin: .zero, size: size)))
            CarrettoCard(card: self.card, panel: CarrettoPanel(context: context, w: size.width)).paint()
        }
        .frame(width: width, height: width * 1.5)
        .overlay { index }
        .overlay { index.rotationEffect(.degrees(180)) }
        .overlay { caption }
    }

    /// The rank in black, on a court's plaque or straight on the yellow; in white on the
    /// settebello's vermilion.
    private var index: some View {
        let plaque = CarrettoFrame.plaque(card.rank), inset = CarrettoFrame.plaqueInset
        let centre = card.rank.isFace
            ? CGPoint(x: inset + plaque.width / 2, y: inset + plaque.height / 2)
            : CGPoint(x: 0.19, y: 0.205)
        let ink = isSettebello ? CarrettoPaint.bianco : CarrettoPaint.nero
        // A six and a nine read as each other upside down, so they get a rule under them.
        let ruled = card.rank == .six || card.rank == .knight
        return ZStack {
            Text(verbatim: card.rank.label)
                .font(.display(width * 0.26))
                .foregroundStyle(ink)
                .position(x: width * centre.x, y: width * (centre.y - (ruled ? 0.022 : 0.004)))
            if ruled {
                Rectangle()
                    .fill(ink)
                    .frame(width: width * 0.13, height: max(1, width * 0.018))
                    .position(x: width * centre.x, y: width * (centre.y + 0.1))
            }
        }
        .frame(width: width, height: width * 1.5)
    }

    @ViewBuilder private var caption: some View {
        if isSettebello && width >= 70 {
            Text(verbatim: "SETTEBELLO")
                .font(.system(size: width * 0.05, weight: .heavy, design: .serif))
                .tracking(width * 0.005)
                .foregroundStyle(CarrettoPaint.rosso)
                .position(x: width * 0.5, y: width * (CarrettoCard.ribbon + 0.004))
                .frame(width: width, height: width * 1.5)
        }
    }
}

/// A suit in Carretto's own colours, painted the way the cards paint it.
struct CarrettoSuit: View {
    let suit: Suit
    let size: CGFloat

    var body: some View {
        Canvas { context, canvas in
            let panel = CarrettoPanel(context: context, w: canvas.width * 1.6)
            panel.sign(suit, at: CGPoint(x: canvas.width / 2, y: canvas.height / 2), size: canvas.width * 0.94)
        }
        .frame(width: size, height: size)
    }
}
