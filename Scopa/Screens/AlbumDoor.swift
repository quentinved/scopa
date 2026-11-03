import ScopaRewards
import SwiftUI

/// The way into the album, from the lobby: a door across the width, like the ways to play.
///
/// It was a pill under the wordmark, sized to what it said, and it read as a caption rather
/// than something to press. It is a row with an Open pill now, under the day's goals that
/// fill it. It still changes shape rather than a number: with packs waiting it is gilded and
/// says so, with none it is quiet glass with how far the deck has been collected. Both are
/// the same height, so the lobby does not jump when a game finishes.
///
/// The red count is on `albumNews` rather than on `waiting`: it is there to say *this is
/// new*, and once the album has been opened the packs are still there but the news is not.
/// Only card packs count: the shop's own wait in the shop, and its chip says so.
struct AlbumDoor: View {
    let book: AlbumBook
    let action: () -> Void

    @Environment(\.lift) private var lift

    private var waiting: Int { book.waiting(on: .album) }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12 * lift) {
                pack
                VStack(alignment: .leading, spacing: 4 * lift) {
                    Text("The album")
                        .font(.system(size: 16 * lift, weight: .bold))
                        .foregroundStyle(Palette.onTable)
                        .lineLimit(1)
                    detail
                }
                Spacer(minLength: 6 * lift)
                progress
                PlayPill(title: "Open", symbol: "book.fill")
            }
            .padding(.horizontal, 14 * lift)
            .padding(.vertical, 12 * lift)
            .glassPanel(radius: GlassRadius.panel, tint: waiting > 0 ? Palette.goldDeep.opacity(0.45) : nil)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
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
            .frame(width: 30 * lift, height: 34 * lift)
    }

    /// The packs waiting, in gold; or the volume open and how much of it is found. The
    /// volume's number once there is more than one, so 12/40 is not read as twelve cards
    /// short of where the player was yesterday.
    @ViewBuilder private var detail: some View {
        if waiting > 0 {
            Text("^[\(waiting) pack](inflect: true) to open")
                .font(.system(size: 11.5 * lift, weight: .semibold))
                .foregroundStyle(Palette.goldLight)
                .lineLimit(1)
        } else {
            let volume = book.openVolume
            Text(verbatim: (volume == .riviera ? "" : "\(volume.numeral) · ")
                 + "\(volume.title) · \(book.openAlbum.found)/\(Album.size)")
                .font(.system(size: 11.5 * lift, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(Palette.onTableSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    /// The unread count. Red rather than gold: gold is the pill, and a badge the same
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

    /// How full the album is, as a ring. Small enough to be furniture and precise enough
    /// to be worth glancing at, which a bar this short would not be.
    private var progress: some View {
        ZStack {
            Circle()
                .strokeBorder(Palette.onTableSoft.opacity(0.25), lineWidth: 3 * lift)
            Circle()
                .trim(from: 0, to: max(book.openAlbum.fraction, 0.02))
                .stroke(Palette.goldLight, style: StrokeStyle(lineWidth: 3 * lift, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 20 * lift, height: 20 * lift)
        .accessibilityHidden(true)
    }
}
