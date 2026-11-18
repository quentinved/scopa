import SwiftUI
import ScopaCore
import ScopaRewards

/// The run against the bots as one line on the summary: what the game just did to it.
struct BotRunLine: Equatable {
    /// The run now: its length after a win, zero after a loss.
    let wins: Int
    /// The run a loss just ended. Nil after a win.
    let ended: Int?
    /// What the next win would add, so the summary says what is riding on "Play again".
    let next: Denari

    /// Nil for a loss that ended nothing worth naming: no line at all beats a line that says
    /// a run of one is over.
    init?(_ change: BotRun.Change, level: BotLevel) {
        guard change.wins > 0 || change.ended != nil else { return nil }
        wins = change.wins
        ended = change.ended
        next = BotRun.bonus(forWin: change.wins + 1, level: level)
    }

    init(wins: Int, ended: Int? = nil, next: Denari) {
        self.wins = wins
        self.ended = ended
        self.next = next
    }
}

/// The run's line, in the summary's ink: flames for the wins standing and what the next one
/// adds, or the run a loss ended, quieter, in an unlit flame.
struct BotRunNote: View {
    let line: BotRunLine

    var body: some View {
        HStack(spacing: 8) {
            if let ended = line.ended {
                Image(systemName: "flame")
                    .font(.system(size: 13, weight: .semibold))
                Text("Your run of \(ended) wins ended")
                    .font(.system(size: 13, weight: .semibold))
                    .monospacedDigit()
            } else {
                RunFlames(count: line.wins, catches: true, tint: Palette.terracotta)
                Text(line.wins == 1 ? "A run begins" : "\(line.wins) wins in a row")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .monospacedDigit()
                if line.next.isCredit {
                    Text("Next win +\(line.next.coins)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.inkSoft)
                        .monospacedDigit()
                }
            }
        }
        .foregroundStyle(Palette.inkSoft)
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .accessibilityElement(children: .combine)
    }
}

#Preview("The run on the summary") {
    VStack(spacing: 14) {
        BotRunNote(line: BotRunLine(wins: 1, next: 5))
        BotRunNote(line: BotRunLine(wins: 3, next: 15))
        BotRunNote(line: BotRunLine(wins: 7, next: 25))
        BotRunNote(line: BotRunLine(wins: 0, ended: 4, next: 0))
    }
    .padding(24)
    .background(Palette.cream)
}
