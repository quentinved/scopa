import ScopaRewards
import SwiftUI

/// The way into the album, as half of the row under the lobby's doors.
///
/// Its name alone did not say what an album was for, so the tile says it: cards to collect.
/// It changes shape rather than a number: with packs waiting it is gilded and says so, with
/// none it is quiet glass with how far the deck has been collected.
///
/// The red count is on `albumNews` rather than on `waiting`: it is there to say *this is
/// new*, and once the album has been opened the packs are still there but the news is not.
/// Only card packs count: the shop's own wait in the shop, and its chip says so.
struct AlbumTile: View {
    let book: AlbumBook
    let action: () -> Void

    @Environment(\.lift) private var lift

    private var waiting: Int { book.waiting(on: .album) }

    var body: some View {
        LobbyTile(title: "The album", line: Text("Cards to collect"),
                  tint: waiting > 0 ? Palette.goldDeep.opacity(0.45) : nil) {
            pack
        } foot: {
            foot
        } action: {
            action()
        }
        .animation(.spring(duration: 0.4, bounce: 0.2), value: waiting)
        .accessibilityLabel(Text("The album"))
        .accessibilityValue(waiting > 0
                            ? Text("^[\(waiting) pack](inflect: true) to open")
                            : Text("\(book.openAlbum.found) of \(Album.size) cards found"))
    }

    private var pack: some View {
        PackArt(tier: book.nextTier, width: 22 * lift, alive: waiting > 0)
            .environment(\.cardTheme, book.openVolume.theme)
            .opacity(waiting > 0 ? 1 : 0.75)
            .grayscale(waiting > 0 ? 0 : 0.6)
            .overlay(alignment: .topTrailing) { badge }
    }

    /// The packs waiting; or the volume open and how much of it is found. The volume's
    /// number once there is more than one, so 12/40 is not read as twelve cards short of
    /// where the player was yesterday.
    @ViewBuilder private var foot: some View {
        if waiting > 0 {
            Text("^[\(waiting) pack](inflect: true) to open")
        } else {
            let volume = book.openVolume
            Text(verbatim: (volume == .riviera ? "" : "\(volume.numeral) · ")
                 + "\(volume.title) · \(book.openAlbum.found)/\(Album.size)")
                .monospacedDigit()
                .foregroundStyle(Palette.onTableSoft)
        }
    }

    /// The unread count. Red rather than gold: gold is the tile, and a badge the same
    /// colour as what it sits beside is not a badge.
    @ViewBuilder private var badge: some View {
        if book.albumNews > 0 {
            Text(verbatim: "\(book.albumNews)")
                .font(.system(size: 10 * lift, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Palette.cream)
                .padding(.horizontal, 5 * lift)
                .padding(.vertical, 1.5 * lift)
                .frame(minWidth: 17 * lift)
                .background {
                    Capsule()
                        .fill(Palette.terracotta)
                        .overlay { Capsule().strokeBorder(Palette.cream.opacity(0.9), lineWidth: 1.2) }
                }
                .offset(x: 6 * lift, y: -4 * lift)
                .transition(.scale(scale: 0.4).combined(with: .opacity))
        }
    }
}
