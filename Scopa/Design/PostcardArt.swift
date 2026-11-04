import ScopaCore
import SwiftUI

/// The postcard a rare game sends, the way a card from the riviera looks: a picture printed
/// on the stock with the moment lettered over it, and under it the back's half — a line
/// of caption, a note in pen, the score written on the address lines, a stamp and the
/// postmark across it.
///
/// The picture is the player's own: their cloth, and the cards that made the moment in
/// their deck. Drawn at one size for `ImageRenderer`; nothing on screen shows it whole.
struct PostcardArt: View {
    let postcard: Postcard

    static let size = CGSize(width: 360, height: 540)

    var body: some View {
        VStack(spacing: 0) {
            PostcardPicture(postcard: postcard)
                .frame(height: 316)
            PostcardBack(postcard: postcard)
                .padding(.top, 12)
            Spacer(minLength: 0)
            footer
        }
        .padding(14)
        .frame(width: Self.size.width, height: Self.size.height)
        .background { PostcardStock() }
    }

    /// Where the game is, in the corner a publisher prints its name in.
    private var footer: some View {
        VStack(spacing: 7) {
            Rectangle().fill(PostcardInk.press.opacity(0.35)).frame(height: 0.6)
            HStack(spacing: 6) {
                BroomMark(size: 17)
                Text(verbatim: Brand.title)
                    .font(.display(20))
                    .tracking(0.6)
                    .foregroundStyle(PostcardInk.press)
                Spacer(minLength: 8)
                Text("Play Scopa on the App Store")
                    .textCase(.uppercase)
                    .font(.system(size: 9, weight: .semibold, design: .serif))
                    .tracking(1.1)
                    .foregroundStyle(PostcardInk.press.opacity(0.8))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
        }
    }
}

/// The front half: the cloth, the moment lettered over it, the cards fanned below.
struct PostcardPicture: View {
    let postcard: Postcard

    @Environment(\.tableFelt) private var felt
    @Environment(\.tapis) private var tapis

    var body: some View {
        ZStack {
            cloth
            VStack(spacing: 0) {
                lettering.padding(.top, 18)
                Spacer(minLength: 0)
                PostcardFan(cards: postcard.cards)
                Spacer(minLength: 0)
            }
            // The press's specks: the card showing through the ink where it missed.
            PostcardGrain(dark: 0, pale: 0.22)
        }
        .clipped()
        .overlay { EngravedFrame(gap: 2.5).padding(-4) }
    }

    /// The cloth printed on card: its weave, the corners gone dark the way an old photo
    /// goes, and a line screen over all of it.
    private var cloth: some View {
        ZStack {
            LinearGradient(colors: [felt.light, felt.base, felt.deep],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            // Lit as the table is: from the top left, and warm where the cards lie.
            RadialGradient(colors: [.white.opacity(0.12), .clear], center: UnitPoint(x: 0.12, y: 0.06),
                           startRadius: 0, endRadius: 300)
            RadialGradient(colors: [Palette.gold.opacity(0.16), .clear], center: UnitPoint(x: 0.5, y: 0.66),
                           startRadius: 0, endRadius: 190)
            TapisWeave(tapis: tapis, scale: 0.62, finest: 0.3)
            RadialGradient(colors: [.clear, felt.deep.opacity(0.6)], center: UnitPoint(x: 0.5, y: 0.45),
                           startRadius: 80, endRadius: 250)
            EngravedHatch(tint: felt.deep.opacity(0.22), step: 2.2, angle: .degrees(-32))
        }
    }

    /// "Saluti dal tavolo", and the moment's name in big letters, inked over in cream
    /// with the terracotta plate printed a hair off.
    private var lettering: some View {
        VStack(spacing: -2) {
            Text(verbatim: postcard.moment.greeting)
                .font(.system(size: 20, design: .serif).italic())
                .foregroundStyle(Palette.cream)
            Text(verbatim: postcard.moment.title.uppercased())
                .font(.display(70))
                .tracking(1)
                .foregroundStyle(Palette.cream)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .shadow(color: Palette.terracotta, radius: 0, x: 2.5, y: 3)
        }
        .padding(.horizontal, 18)
    }
}

/// The cards that made the moment, fanned from one corner as a hand is held. A long run
/// is held tighter and drawn smaller, so the napola's seven still fit the picture.
struct PostcardFan: View {
    let cards: [Card]

    @Environment(\.tableFelt) private var felt

    private var isLong: Bool { cards.count > 4 }
    private var width: CGFloat { isLong ? 72 : 86 }
    /// Never more than twenty degrees either side, however many cards.
    private var spread: Double { min(12, 40 / Double(max(cards.count - 1, 1))) }

    var body: some View {
        ZStack {
            ForEach(cards.indices, id: \.self) { index in
                let position = Double(index) - Double(cards.count - 1) / 2
                CardView(card: cards[index], width: width)
                    .rotationEffect(.degrees(position * spread), anchor: .bottom)
                    .offset(x: position * width * (isLong ? 0.34 : 0.46), y: abs(position) * 2.5)
            }
        }
        .compositingGroup()
        .shadow(color: felt.shade(0.55), radius: 7, y: 5)
    }
}
