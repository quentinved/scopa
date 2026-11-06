// Needs no clip: the face clips itself to the card's rounded corner (radius width * 0.12).
import ScopaCore
import SwiftUI

/// Vetrata: the forty cards as leaded windows from an Italian church, Assisi's upper
/// basilica or Orvieto's, for the album's twelfth volume. Numerals are medallions of
/// jewel-coloured glass in a window of white quarries; courts are figures cut from glass on
/// a mosaic of blue, the king enthroned under a gothic canopy; the settebello's coins are a
/// rose window. A ruby border strung with pearls runs round them all.
///
/// Every piece is a pane in one `Canvas`: the sheet's colour, brighter where the light
/// comes through, matting painted dark along its lead, and the lead round it. Features,
/// folds and the index are painted in trace, the glass painter's brown-black.
struct VetrataFace: View {
    let card: Card
    let width: CGFloat

    var body: some View {
        Canvas { context, size in
            context.clip(to: RoundedRectangle(cornerRadius: size.width * 0.12).path(in: CGRect(origin: .zero, size: size)))
            VetrataCard(card: card, g: VetrataGlazier(context: context, w: size.width)).glaze()
        }
        .frame(width: width, height: width * 1.5)
        .overlay { index }
        .overlay { index.rotationEffect(.degrees(180)) }
        .overlay { caption }
    }

    /// The rank in trace on its pane of white glass, as an inscription is painted.
    private var index: some View {
        let pane = VetrataFrame.tablet(card.rank), edge = VetrataFrame.edge
        let centre = CGPoint(x: (edge + pane.width) / 2 + 0.006, y: (edge + pane.height) / 2 + 0.004)
        // A six and a nine read as each other upside down, so they get a rule under them.
        let ruled = card.rank == .six || card.rank == .knight
        return ZStack {
            Text(verbatim: card.rank.label)
                .font(.display(width * 0.25))
                .foregroundStyle(VetrataGlass.trace)
                .position(x: width * centre.x, y: width * (centre.y - (ruled ? 0.024 : 0)))
            if ruled {
                Rectangle()
                    .fill(VetrataGlass.trace)
                    .frame(width: width * 0.12, height: max(1, width * 0.017))
                    .position(x: width * centre.x, y: width * (centre.y + 0.085))
            }
        }
        .frame(width: width, height: width * 1.5)
    }

    @ViewBuilder private var caption: some View {
        if card == .settebello && width >= 70 {
            Text(verbatim: "SETTEBELLO")
                .font(.system(size: width * 0.05, weight: .bold, design: .serif))
                .tracking(width * 0.005)
                .foregroundStyle(VetrataGlass.trace)
                .position(x: width * 0.5, y: width * VetrataCard.scroll)
                .frame(width: width, height: width * 1.5)
        }
    }
}

/// A suit in Vetrata's own glass: the pip's medallion, leaded, so it reads on a pale page
/// as on the table.
struct VetrataSuit: View {
    let suit: Suit
    let size: CGFloat

    var body: some View {
        Canvas { context, canvas in
            let glazier = VetrataGlazier(context: context, w: canvas.width * 1.8)
            glazier.medallion(suit, at: CGPoint(x: canvas.width / 2, y: canvas.height / 2), size: canvas.width * 0.96)
        }
        .frame(width: size, height: size)
    }
}
