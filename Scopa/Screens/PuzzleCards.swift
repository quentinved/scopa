import SwiftUI
import ScopaCore

/// The puzzle's cloth: Hugo's hand face up across it, the cards between, yours at the foot.
/// Every card is one size, so a card played slides to where it lands rather than jumping,
/// and a take is gathered off the cloth towards whoever made it.
struct PuzzleCards: View {
    let play: PuzzlePlay
    var width: CGFloat = 54

    /// Six to a row: two thirds of the year's lines never need a second.
    private static let perRow = 6

    @Namespace private var cloth

    var body: some View {
        if play.isOver, play.score != nil {
            PuzzleAnswer(puzzle: play.puzzle, tried: play.tried)
        } else {
            cards
        }
    }

    private var cards: some View {
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                // His hand, face up: without his name over it, it reads as more of the cloth.
                Caption(verbatim: BotNames.dealer)
                    .opacity(play.hugoHand.isEmpty ? 0 : 1)
                hand(play.hugoHand, seat: 1)
            }
            table
            hand(play.yourHand, seat: 0)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
    }

    private var table: some View {
        CenteredRows(perRow: Self.perRow, spacing: 6) {
            ForEach(play.tableCards, id: \.self) { card in
                face(card)
                    .onTapGesture { play.tapTable(card) }
                    .accessibilityAddTraits(.isButton)
            }
        }
        .frame(minHeight: tableHeight, alignment: .top)
        .frame(maxWidth: .infinity)
    }

    /// Room for as many rows as the line ever fills.
    private var tableHeight: CGFloat {
        let rows = CGFloat(max(1, (play.puzzle.peakTable + Self.perRow - 1) / Self.perRow))
        return rows * width * 1.5 + (rows - 1) * 6
    }

    private func hand(_ cards: [Card], seat: Int) -> some View {
        HStack(spacing: 10) {
            ForEach(cards, id: \.self) { card in
                face(card)
                    .offset(y: play.selection.card == card || (seat == 0 && play.isTried(card)) ? -12 : 0)
                    .onTapGesture { if seat == 0 { play.tapHand(card) } }
                    .accessibilityAddTraits(seat == 0 ? .isButton : [])
            }
        }
        .frame(height: width * 1.5)
        .animation(.snappy(duration: 0.22), value: play.selection.card)
    }

    /// One card: picked out while chosen, faintly while it could be taken, and in gold while
    /// the answer is about to play it.
    private func face(_ card: Card) -> some View {
        let chosen = play.selection.card == card || play.selection.chosen.contains(card)
        let hinted = play.selection.capturable(on: play.view.table).contains(card)
        return CardView(card: card, width: width, highlighted: chosen || play.isStaged(card) || play.isTried(card),
                        outlined: hinted && !chosen)
            .overlay { if play.isComing(card) { AnswerRing(width: width) } }
            .matchedGeometryEffect(id: card, in: cloth)
            .transition(.asymmetric(insertion: .opacity,
                                    removal: .offset(y: (play.takerSeat ?? 0) == 0 ? 220 : -220)
                                        .combined(with: .opacity)))
    }
}

/// The gold edge on a card the answer is about to play.
private struct AnswerRing: View {
    let width: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: width * 0.12)
            .strokeBorder(Palette.goldLight, lineWidth: 3)
            .shadow(color: Palette.gold.opacity(0.8), radius: 8)
            .transition(.opacity)
    }
}

/// Cards in centred rows of at most `perRow`, the way they lie on a cloth.
struct CenteredRows: Layout {
    var perRow: Int
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let card = subviews.first?.sizeThatFits(.unspecified) else { return .zero }
        let rows = (subviews.count + perRow - 1) / perRow
        let columns = min(subviews.count, perRow)
        return CGSize(width: CGFloat(columns) * card.width + CGFloat(max(columns - 1, 0)) * spacing,
                      height: CGFloat(rows) * card.height + CGFloat(max(rows - 1, 0)) * spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let card = subviews.first?.sizeThatFits(.unspecified) else { return }
        for (index, subview) in subviews.enumerated() {
            let row = index / perRow, column = index % perRow
            let inRow = min(perRow, subviews.count - row * perRow)
            let rowWidth = CGFloat(inRow) * card.width + CGFloat(inRow - 1) * spacing
            let x = bounds.midX - rowWidth / 2 + CGFloat(column) * (card.width + spacing)
            let y = bounds.minY + CGFloat(row) * (card.height + spacing)
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: .unspecified)
        }
    }
}
