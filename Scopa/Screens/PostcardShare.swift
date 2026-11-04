import SwiftUI
import UIKit

/// The one quiet offer a rare game's summary makes: the moment's name and a link that
/// sends its postcard. It sits under the headline, as far from "Play again" as the panel
/// goes, and only once everything has been told.
struct PostcardShareRow: View {
    let postcard: Postcard

    @Environment(\.locale) private var locale
    @Environment(\.postcardLook) private var look
    @State private var image: Image?

    var body: some View {
        Group {
            if let image {
                ShareLink(item: image, subject: Text(verbatim: postcard.moment.title),
                          message: Text(verbatim: PostcardPrint.message(locale: locale)),
                          preview: SharePreview(postcard.moment.title, image: image)) { label }
                    .buttonStyle(.plain)
            } else {
                label.opacity(0.4)
            }
        }
        // Drawn once the panel has stopped springing: a postcard is a few hundred
        // milliseconds of drawing, which would catch the payout mid-flight.
        .task(id: postcard) {
            guard (try? await Task.sleep(for: .milliseconds(900))) != nil else { return }
            image = PostcardPrint.image(of: postcard, look: look, locale: locale).map { Image(uiImage: $0) }
        }
    }

    /// The stamp in the corner of the card, small enough to sit in a line of type.
    private var miniStamp: some View {
        ZStack {
            Perforated(hole: 0.9)
                .fill(Palette.cream, style: FillStyle(eoFill: true))
                .clipped()
            postcard.moment.stampGround.padding(2.2)
        }
        .frame(width: 14, height: 17)
        .shadow(color: Palette.ink.opacity(0.3), radius: 0.5, y: 0.5)
    }

    private var label: some View {
        HStack(spacing: 8) {
            miniStamp
            Text(verbatim: postcard.moment.title.uppercased())
                .font(.system(size: 12, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(Palette.inkSoft)
            Text("Send a postcard")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.terracotta)
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Palette.terracotta)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.vertical, 6)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// What the player has on, which the postcard is drawn in. Read off the screen's own
/// environment and handed to the renderer, whose content starts from nothing.
struct PostcardLook {
    var theme: CardTheme
    var back: CardBackPattern
    var edge: CardEdge
    var felt: TableFelt
    var tapis: Tapis
}

extension EnvironmentValues {
    /// Assembled from the pieces the root sets, so nothing has to set it.
    var postcardLook: PostcardLook {
        PostcardLook(theme: cardTheme, back: cardBack, edge: cardEdge, felt: tableFelt, tapis: tapis)
    }
}

/// The postcard as a picture to send.
enum PostcardPrint {
    /// Three pixels a point: 1080 by 1620, a phone's screen held upright.
    static let scale: CGFloat = 3

    static func image(of postcard: Postcard, look: PostcardLook, locale: Locale) -> UIImage? {
        let renderer = ImageRenderer(content: PostcardArt(postcard: postcard)
            .environment(\.cardTheme, look.theme)
            .environment(\.cardBack, look.back)
            .environment(\.cardEdge, look.edge)
            .environment(\.tableFelt, look.felt)
            .environment(\.tapis, look.tapis)
            .environment(\.locale, locale))
        renderer.scale = scale
        renderer.isOpaque = true
        return renderer.uiImage
    }

    /// What goes with the picture: a line and the way to the game.
    static func message(locale: Locale) -> String {
        String(localized: "A game worth a postcard. Come and play Scopa: \(Postcard.storeURL.absoluteString)",
               locale: locale)
    }
}
