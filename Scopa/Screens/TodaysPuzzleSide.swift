import SwiftUI
import ScopaCore
import ScopaRewards

/// The other side of today's deal, once it has been played: the day's puzzle, waiting,
/// solved or missed, with the run of days solved. The same tile turned over, so the lobby
/// gains nothing to read.
struct TodaysPuzzleSide: View {
    @Environment(\.lift) private var lift
    let puzzle: DailyPuzzle
    let book: PuzzleBook
    let open: () -> Void

    private var result: PuzzleResult? { book.result(for: puzzle.day) }

    var body: some View {
        Button(action: open) {
            GoalTile(title: Text("Today's puzzle"), tint: result == nil ? Palette.gold.opacity(0.16) : nil) {
                PuzzleMark(result: result)
            } stat: {
                let streak = book.streak(endingOn: puzzle.day)
                if streak > 0 { PuzzleStreak(days: streak) }
            } foot: {
                foot
                    .font(.system(size: 11 * lift, weight: .medium))
                    .foregroundStyle(Palette.onTableSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private var foot: some View {
        if let result {
            if result.solved { Text("Solved · +\(puzzle.denari.coins)") } else { Text("Missed · back tomorrow") }
        } else if puzzle.moves == 1 {
            Text("One move to find")
        } else {
            Text("\(puzzle.moves) moves to find")
        }
    }
}

/// The puzzle's mark: a small card with a question on it, ticked in gold once solved.
private struct PuzzleMark: View {
    @Environment(\.lift) private var lift
    let result: PuzzleResult?

    var body: some View {
        RoundedRectangle(cornerRadius: 4 * lift)
            .fill(Palette.cream)
            .overlay { RoundedRectangle(cornerRadius: 4 * lift).strokeBorder(Palette.gold, lineWidth: 1.5 * lift) }
            .frame(width: 19 * lift, height: 27 * lift)
            .overlay { symbol }
            .rotationEffect(.degrees(-8))
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
    }

    @ViewBuilder private var symbol: some View {
        if let result {
            Image(systemName: result.solved ? "checkmark" : "minus")
                .font(.system(size: 12 * lift, weight: .heavy))
                .foregroundStyle(result.solved ? Palette.goldDeep : Palette.inkSoft)
        } else {
            Text(verbatim: "?")
                .font(.display(17 * lift))
                .foregroundStyle(Palette.ink)
        }
    }
}

/// Two sides of one card, turned about its upright axis: the front up to a quarter turn,
/// the back after it, so the two are never seen at once.
struct TurnOver<Front: View, Back: View>: View, Animatable {
    /// 0 shows the front, 180 the back.
    var angle: Double
    @ViewBuilder var front: Front
    @ViewBuilder var back: Back

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        Group {
            if angle < 90 {
                front
            } else {
                back.rotation3DEffect(.degrees(180), axis: (0, 1, 0))
            }
        }
        .rotation3DEffect(.degrees(angle), axis: (0, 1, 0), perspective: 0.45)
    }
}
