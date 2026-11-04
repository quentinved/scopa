import SwiftUI
import ScopaCore

/// Cirulla's page of the house rules: the fifteen, the ace, and what a hand declares.
extension HouseRulePage {
    var cirulla: some View {
        VStack(alignment: .leading, spacing: 22) {
            Heading("Cirulla", detail: "Genoa's own game: fifteens, an ace that sweeps, and hands that score as they are dealt.")
            Take(played: Card(.five, of: .clubs), taking: [Card(.king, of: .swords)],
                 note: "Fifteen: 5 and 10. A card takes whatever makes fifteen with it, as well as the usual takes.")
            Take(played: Card(.ace, of: .cups),
                 taking: [Card(.six, of: .coins), Card(.knave, of: .clubs), Card(.three, of: .swords)],
                 note: "No ace on the table, so your ace takes the lot. That is a scopa.")
            VStack(spacing: 10) {
                DeclarationRow(cards: [Card(.ace, of: .clubs), Card(.three, of: .swords), Card(.four, of: .coins)],
                               title: "Nine or less in hand", points: "3 scope")
                DeclarationRow(cards: [Card(.king, of: .clubs), Card(.king, of: .swords), .matta],
                               title: "Three of a kind", points: "10 scope")
            }
            Paragraph("Hands are declared for you as they are dealt, and shown to the table. The 7 of cups is the matta: in a declaration it counts as any card you need.")
            Paragraph("If the four cards laid face up make 15 or 30, the dealer takes them: a scopa, or two.")
            Paragraph("A card of the same rank on the table must still be taken first. The piccola is counted, Naples' napola by another name, and the game is played to 51.")
        }
    }
}

/// A hand worth declaring, and the scope it is worth.
private struct DeclarationRow: View {
    let cards: [Card]
    let title: LocalizedStringKey
    let points: LocalizedStringKey

    var body: some View {
        HStack(spacing: 6) {
            ForEach(cards, id: \.self) { CardView(card: $0, width: 34) }
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Palette.onTable)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 6)
            Spacer(minLength: 8)
            Pill(text: points)
        }
        .padding(12)
        .glassPanel(radius: GlassRadius.control)
    }
}
