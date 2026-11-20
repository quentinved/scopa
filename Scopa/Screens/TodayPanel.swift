import SwiftUI
import ScopaCore
import ScopaRewards

/// Today's deal and the week's bonus on the lobby: one panel, a line each, every line saying
/// in words what it is and what it pays.
///
/// They were two half-row tiles. The week's showed a task and a count and nothing to say it
/// was a bonus at all, so players left it alone. Named and paid, the two read as standing
/// offers under the doors rather than two more buttons beside them.
struct TodayPanel: View {
    @Environment(\.lift) private var lift
    /// Off while the long deal card has the row above to itself.
    var showsDeal = true
    let deals: DailyDealBook
    let day: String
    /// Yesterday's winner, for a number to beat. Nil until the ladder has said.
    var best: Ladder.Best? = nil
    /// The day's puzzle and its book, which the deal's line becomes once the deal is played.
    var puzzle: DailyPuzzle? = nil
    var puzzles: PuzzleBook? = nil
    /// Today's card, face down until it is tapped. It stands in for the deal's line, and
    /// shows even beside the long card: the walk back from the deal is when it waits.
    var card: DailyGift? = nil
    let challenges: ChallengeBook
    var name = ""
    var mark: SeatMark = .initial
    var cornice: Cornice = .none
    let play: () -> Void
    let solve: () -> Void
    var openCard: () -> Void = {}
    let openWeek: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            if let card {
                CardLine(gift: card, open: openCard)
                Rule()
            } else if showsDeal {
                DealLine(book: deals, day: day, best: best, puzzle: puzzle, puzzles: puzzles,
                         play: play, solve: solve)
                Rule()
            }
            WeekLine(book: challenges, name: name, mark: mark, cornice: cornice, open: openWeek)
        }
        .padding(.horizontal, 14 * lift)
        .glassPanel(radius: GlassRadius.panel, tint: Palette.gold.opacity(0.10))
    }
}

/// One of the panel's lines: a mark in a disc, a name, a line on it, and whatever it ends in.
struct TodayRow<Mark: View, Trailing: View>: View {
    @Environment(\.lift) private var lift
    let title: Text
    let detail: Text
    @ViewBuilder var mark: Mark
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 12 * lift) {
            mark.frame(width: 38 * lift, height: 38 * lift)
            VStack(alignment: .leading, spacing: 2 * lift) {
                title
                    .font(.system(size: 15 * lift, weight: .semibold))
                    .foregroundStyle(Palette.onTable)
                detail
                    .font(.system(size: 12 * lift))
                    .foregroundStyle(Palette.onTableSoft)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6 * lift)
            trailing
        }
        .padding(.vertical, 12 * lift)
        .contentShape(.rect)
    }
}

/// The disc a line's symbol sits in, gold on the cloth.
struct TodayDisc: View {
    @Environment(\.lift) private var lift
    let symbol: String
    var filled = false

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 15 * lift, weight: .bold))
            .foregroundStyle(filled ? Palette.ink : Palette.goldLight)
            .frame(width: 38 * lift, height: 38 * lift)
            .background { Circle().fill(filled ? AnyShapeStyle(Palette.goldSheen) : AnyShapeStyle(Palette.gold.opacity(0.16))) }
    }
}

// MARK: - The deal

/// Today's deal: Play until it is played, then the puzzle on its back, then the result.
private struct DealLine: View {
    @Environment(\.lift) private var lift
    let book: DailyDealBook
    let day: String
    let best: Ladder.Best?
    let puzzle: DailyPuzzle?
    let puzzles: PuzzleBook?
    let play: () -> Void
    let solve: () -> Void

    private var result: DailyDealResult? { book.result(for: day) }
    private var streak: Int { book.streak(endingOn: day) }

    var body: some View {
        if let puzzle, let puzzles, result != nil || DebugLaunch.showsPuzzleSide {
            puzzleLine(puzzle, puzzles)
        } else if let result {
            playedLine(result)
        } else {
            Button(action: play) {
                TodayRow(title: Text("Today's deal"), detail: invitation) {
                    TodayDisc(symbol: "play.fill", filled: true)
                } trailing: {
                    HStack(spacing: 10 * lift) {
                        if streak > 0 { PuzzleStreak(days: streak) }
                        PlayPill()
                    }
                }
            }
            .buttonStyle(.plain)
        }
    }

    /// The number to beat on a line of its own: run on after the deck, it broke in two.
    private var invitation: Text {
        guard let best else { return Text("Same deck for everyone, one go") }
        return Text("Same deck for everyone") + Text(verbatim: "\n") + Text("\(signed(best.margin)) to beat")
    }

    private func playedLine(_ result: DailyDealResult) -> some View {
        TodayRow(title: Text("Today's deal"), detail: verdict(result) + Text(verbatim: " · ") + Text("Back tomorrow")) {
            Text(verbatim: signed(result.margin))
                .font(.display(22 * lift))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(result.won ? AnyShapeStyle(Palette.goldSheen) : AnyShapeStyle(Palette.onTable))
        } trailing: {
            if streak > 0 { PuzzleStreak(days: streak) }
        }
    }

    private func verdict(_ result: DailyDealResult) -> Text {
        if let rank = result.rank, let played = result.played { return Text("#\(rank) of \(played)") }
        return result.won ? Text("Over Hugo") : Text("Against Hugo")
    }

    /// The deal played, its puzzle up: what it asks, and the deal's margin kept in the line.
    private func puzzleLine(_ puzzle: DailyPuzzle, _ puzzles: PuzzleBook) -> some View {
        let solved = puzzles.result(for: puzzle.day)
        return Button(action: solve) {
            TodayRow(title: Text("Today's puzzle"), detail: puzzleDetail(puzzle, solved)) {
                PuzzleMark(result: solved)
                    .frame(width: 38 * lift, height: 38 * lift)
                    .background { Circle().fill(Palette.gold.opacity(0.16)) }
            } trailing: {
                if solved == nil {
                    PlayPill(title: "Solve", symbol: "questionmark")
                } else {
                    let run = puzzles.streak(endingOn: puzzle.day)
                    if run > 0 { PuzzleStreak(days: run) }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func puzzleDetail(_ puzzle: DailyPuzzle, _ solved: PuzzleResult?) -> Text {
        let deal = result.map { Text(verbatim: " · ") + Text("Deal \(signed($0.margin))") } ?? Text(verbatim: "")
        if let solved {
            return (solved.solved ? Text("Solved · +\(puzzle.denari.coins)") : Text("Missed · back tomorrow")) + deal
        }
        let ask = puzzle.moves == 1 ? Text("One move to find, one try") : Text("\(puzzle.moves) moves to find, one try")
        return ask + deal
    }
}

// MARK: - Today's card

/// The card today's deal drew, face down, with the pill that turns it over.
private struct CardLine: View {
    @Environment(\.lift) private var lift
    let gift: DailyGift
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            TodayRow(title: Text("Today's card"), detail: detail) {
                CardBack(width: 24 * lift)
                    .rotationEffect(.degrees(-8))
                    .shadow(color: Palette.gold.opacity(0.55), radius: 6)
                    .frame(width: 38 * lift, height: 38 * lift)
                    .background { Circle().fill(Palette.gold.opacity(0.16)) }
            } trailing: {
                PlayPill(title: "Open", symbol: "sparkles")
            }
        }
        .buttonStyle(.plain)
    }

    private var detail: Text {
        if gift.isUndrawn { return Text("Face down until you pick its odds, or watch a video for a winner's") }
        return gift.won ? Text("Won with today's deal, at the winner's odds") : Text("Every deal you finish puts a card in your album")
    }
}

// MARK: - The week

/// The week's bonus: the task in hand, how far along, how long is left, and what it pays.
private struct WeekLine: View {
    @Environment(\.lift) private var lift
    let book: ChallengeBook
    let name: String
    let mark: SeatMark
    let cornice: Cornice
    let open: () -> Void

    /// Tasks finished since the panel was last seen, given their flourish once.
    @State private var fresh: Set<Int> = []

    private var goals: [WeeklyChallenge.Goal] { book.goals }
    /// The task the line names: the first still open, or the last once all are done.
    private var slot: Int { goals.indices.first { !book.isFinished($0) } ?? goals.count - 1 }

    var body: some View {
        Button(action: open) {
            TodayRow(title: Text("Weekly bonus"), detail: detail) {
                if book.isFinished {
                    SeatBadge(name: name, tint: Palette.seat(0),
                              size: SeatBadge.fitted(30 * lift, mark: mark, honoured: true, cornice: cornice),
                              mark: mark, honoured: true, cornice: cornice)
                } else {
                    TodayDisc(symbol: goals[slot].symbol)
                }
            } trailing: {
                pay
            }
        }
        .buttonStyle(.plain)
        .task(id: book.tasksDone) { fresh = book.spendNewlyDone() }
        .animation(.snappy, value: book.counts)
    }

    private var detail: Text {
        if book.isFinished { return Text("All \(goals.count) tasks done. The week is yours") }
        return Text(goals[slot].title) + Text(verbatim: " · \(book.counts[slot])/\(goals[slot].target)")
    }

    /// What the task in hand pays, a bar for each of the week's tasks, and how long is left.
    @ViewBuilder private var pay: some View {
        if book.isFinished {
            Image(systemName: "chevron.right")
                .font(.system(size: 13 * lift, weight: .bold))
                .foregroundStyle(Palette.onTableSoft)
        } else {
            VStack(alignment: .trailing, spacing: 6 * lift) {
                DenariLabel(amount: payout, size: 14 * lift, weight: .bold, tint: Palette.goldLight, signed: true)
                TaskBars(book: book, fresh: fresh)
                    .frame(width: 64 * lift)
                daysLeft?
                    .font(.system(size: 10.5 * lift, weight: .medium))
                    .foregroundStyle(Palette.onTableSoft)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
    }

    /// The task's own pay, and the week's bonus with it when it is the last one open.
    private var payout: Denari {
        let own = goals[slot].denari
        return book.tasksDone == goals.count - 1 ? own + WeeklyChallenge.allDoneBonus : own
    }

    /// The question is how many evenings are left, so whole days; the last one says so.
    private var daysLeft: Text? {
        guard let end = book.endsAt else { return nil }
        let calendar = Calendar.current
        guard let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: .now),
                                                 to: calendar.startOfDay(for: end)).day else { return nil }
        guard days > 1 else { return days > 0 ? Text("Last day") : nil }
        return Text("\(days) days left")
    }
}

/// The puzzle's mark: a small card with a question on it, ticked in gold once solved.
struct PuzzleMark: View {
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
