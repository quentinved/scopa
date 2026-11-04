import ScopaCore
import SwiftUI
import UIKit

/// A postcard's other half, under the picture: the caption and a note in pen on the left
/// of the dividing rule, the stamp and the score written on the address lines on the right.
struct PostcardBack: View {
    let postcard: Postcard

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            note
                .frame(maxWidth: .infinity, alignment: .leading)
            Rectangle()
                .fill(PostcardInk.press.opacity(0.45))
                .frame(width: 0.6)
            address
                .frame(width: 150)
        }
        .frame(height: 146)
    }

    // MARK: The note

    private var note: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(verbatim: postcard.moment.gloss(locale: locale))
                .font(.system(size: 13, design: .serif).italic())
                .foregroundStyle(PostcardInk.press)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Text(verbatim: postcard.date.formatted(.dateTime.day().month(.wide).year().locale(locale)))
                .font(PostcardHand.font(13))
                .foregroundStyle(PostcardInk.pen.opacity(0.85))
            Text("Wish you were here!")
                .font(PostcardHand.font(19))
                .foregroundStyle(PostcardInk.pen)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: "— \(postcard.signature)")
                .font(PostcardHand.font(17))
                .foregroundStyle(PostcardInk.pen)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    // MARK: The address side

    private var address: some View {
        VStack(alignment: .trailing, spacing: 0) {
            ZStack(alignment: .topTrailing) {
                stamp
                Postmark(town: postcard.place ?? "Al tavolo", date: postcard.date, size: 60)
                    .offset(x: -48, y: 26)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            Spacer(minLength: 0)
            VStack(spacing: postcard.lines.count > 2 ? 2 : 6) {
                ForEach(postcard.lines.indices, id: \.self) { index in
                    scoreLine(postcard.lines[index])
                }
            }
        }
    }

    /// A side's name and score, written on a printed address line.
    private func scoreLine(_ line: Postcard.Line) -> some View {
        let size: CGFloat = postcard.lines.count > 2 ? 15 : 18
        return HStack(alignment: .lastTextBaseline, spacing: 6) {
            Text(verbatim: line.name)
                .font(PostcardHand.font(size))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 4)
            Text(verbatim: "\(line.score)")
                .font(PostcardHand.font(size + 3))
                .monospacedDigit()
        }
        .foregroundStyle(line.isYours ? PostcardInk.pen : PostcardInk.pen.opacity(0.8))
        .padding(.bottom, 1)
        .overlay(alignment: .bottom) {
            Rectangle().fill(PostcardInk.press.opacity(0.45)).frame(height: 0.5)
        }
    }

    /// Its face value is the score the game was won on.
    private var stamp: some View {
        let value = postcard.lines.first(where: \.isYours)?.score ?? 0
        return PostcardStamp(ground: postcard.moment.stampGround, value: "\(value)", width: 70) {
            PostcardStampMotif(moment: postcard.moment)
        }
        .rotationEffect(.degrees(1.5))
    }
}

/// A hand to write the note in. Bradley Hand ships with every iPhone; serif italic stands in
/// if it ever does not.
enum PostcardHand {
    static func font(_ size: CGFloat) -> Font {
        UIFont(name: "BradleyHandITCTT-Bold", size: size) == nil
            ? .system(size: size, design: .serif).italic()
            : .custom("BradleyHandITCTT-Bold", size: size)
    }
}
