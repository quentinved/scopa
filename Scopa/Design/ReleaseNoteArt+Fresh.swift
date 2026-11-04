import ScopaCore
import SwiftUI

/// The drawings for the puzzle, the postcard and the widget, each made from the piece it
/// announces.
extension ReleaseNoteArt {
    /// A last deal with both hands open, and the one card that wins it picked out in gold.
    var puzzle: some View {
        VStack(spacing: 10) {
            hand([Card(.king, of: .swords), Card(.three, of: .cups)], width: 32)
                .opacity(0.8)
            hand([Card(.four, of: .coins), Card(.two, of: .clubs), Card(.five, of: .cups)], width: 36)
            HStack(spacing: 8) {
                CardView(card: Card(.six, of: .swords), width: 40)
                CardView(card: .settebello, width: 40, highlighted: true)
                    .offset(y: -8)
            }
        }
    }

    /// A postcard as a rare game sends it, tilted as if just out of the letterbox.
    var postcard: some View {
        PostcardArt(postcard: Self.sentCard)
            .scaleEffect(0.31)
            .frame(width: PostcardArt.size.width * 0.31, height: PostcardArt.size.height * 0.31)
            .rotationEffect(.degrees(-6))
            .shadow(color: .black.opacity(0.35), radius: 8, y: 4)
    }

    /// The small widget as the home screen has it: the cloth, the league, the season's days.
    var widget: some View {
        WidgetSmallFace(reading: WidgetReading(.sample, at: .now))
            .padding(16)
            .frame(width: 158, height: 158)
            .background { WidgetCloth() }
            .clipShape(.rect(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
            .scaleEffect(0.95)
    }

    private func hand(_ cards: [Card], width: CGFloat) -> some View {
        HStack(spacing: 6) {
            ForEach(cards, id: \.self) { CardView(card: $0, width: width) }
        }
    }

    /// Four sweeps in a round against Hugo, the commonest card of the lot.
    private static let sentCard = Postcard(
        moment: .raffica(sweeps: 4),
        lines: [.init(name: "Lucia", score: 11, isYours: true), .init(name: "Hugo", score: 6, isYours: false)],
        cards: [Card(.seven, of: .cups), Card(.five, of: .swords), Card(.king, of: .clubs), Card(.three, of: .coins)],
        signature: "Lucia", date: .now)
}
