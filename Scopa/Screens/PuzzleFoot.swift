import SwiftUI
import ScopaCore
import ScopaRewards

/// The foot of the puzzle: what to do, what is happening, and how it came out. One height
/// throughout, so the cloth above never moves while you think.
struct PuzzleFoot: View {
    let play: PuzzlePlay
    /// Days solved in a row, this one included once it is.
    let streak: Int
    /// What solving paid, shown once paid.
    let paid: Denari?

    var body: some View {
        Group {
            switch play.phase {
            case .asking: asking
            case .answering: note(play.solvedNow ? "Well found. The round plays itself out." : "Hugo answers…")
            case .missed: missed
            case .replaying: note("The answer: the gold edge shows each move before it is made.")
            case .solved: solved
            case .shown: shown
            }
        }
        .frame(maxWidth: .infinity, minHeight: 84)
        .padding(.horizontal, 20)
        .padding(.vertical, 6)
        .background { fade }
        .animation(.snappy, value: play.phase)
    }

    @Environment(\.tableFelt) private var felt

    /// The felt deepening under the foot, so a hand scrolled beneath it never reads through.
    private var fade: some View {
        LinearGradient(colors: [felt.deep.opacity(0), felt.deep.opacity(0.92)], startPoint: .top, endPoint: .init(x: 0.5, y: 0.35))
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
    }

    @ViewBuilder private var asking: some View {
        if play.selection.isEmpty {
            note("Your move: pick a card, then what it takes.")
        } else {
            Button { play.submit() } label: {
                Label("Play", systemImage: "arrow.up")
            }
            .buttonStyle(FilledButtonStyle(tint: Palette.gold, foreground: Palette.ink, minHeight: 50))
            .disabled(play.selection.move(in: play.view) == nil)
            .opacity(play.selection.move(in: play.view) == nil ? 0.5 : 1)
        }
    }

    private var missed: some View {
        VStack(spacing: 4) {
            Text("Not this one.")
                .font(.system(size: 19, weight: .bold))
                .foregroundStyle(Palette.onTable)
            Text("It happens to the best. Here is the line that does it.")
                .font(.system(size: 13))
                .foregroundStyle(Palette.onTableSoft)
        }
        .multilineTextAlignment(.center)
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    private var solved: some View {
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text("Solved")
                    .font(.display(28))
                    .foregroundStyle(Palette.goldSheen)
                if let paid {
                    HStack(spacing: 5) {
                        DenariMark(size: 16)
                        Text(verbatim: "+\(paid.coins)")
                            .font(.system(size: 16, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(Palette.goldLight)
                    }
                }
                Spacer(minLength: 0)
                if streak > 0 { PuzzleStreak(days: streak) }
            }
            outcome
        }
        .transition(.scale(scale: 0.92).combined(with: .opacity))
    }

    private var shown: some View {
        VStack(spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Missed today. The next one is tomorrow.")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.onTable)
                Spacer(minLength: 0)
            }
            outcome
        }
    }

    /// How the round finished on the answer's line, and the way to see it again.
    private var outcome: some View {
        HStack(spacing: 10) {
            if let score = play.score {
                Text("Round over: you \(score.points[0]), Hugo \(score.points[1])")
                    .font(.system(size: 13))
                    .foregroundStyle(Palette.onTableSoft)
                    .monospacedDigit()
            }
            Spacer(minLength: 0)
            Button("Watch again", systemImage: "arrow.counterclockwise") { play.watchAgain() }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.goldLight)
        }
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Palette.onTableSoft)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Days solved in a row, as the lobby card draws a run: a small flame and the count.
struct PuzzleStreak: View {
    @Environment(\.lift) private var lift
    let days: Int

    var body: some View {
        HStack(spacing: 5 * lift) {
            Image(systemName: "flame.fill")
                .font(.system(size: 12 * lift, weight: .semibold))
                .foregroundStyle(Palette.goldLight)
            Text("^[\(days) day](inflect: true)")
                .font(.system(size: 13 * lift, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(Palette.onTable)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(days) day streak"))
    }
}
