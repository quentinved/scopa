import SwiftUI
import ScopaCore
import ScopaRewards

/// Half of the row under the lobby's two doors: a mark and a name, what it is in words, and
/// one gold line on what is waiting there. The doors are for playing; these two are the day
/// and the collection, so they are smaller and side by side.
struct LobbyTile<Mark: View, Foot: View>: View {
    @Environment(\.lift) private var lift
    let title: LocalizedStringKey
    /// What the tile is, said plainly: "Cards to collect", not a count.
    let line: Text
    var tint: Color? = nil
    /// A terracotta dot on the mark, while something there waits to be done.
    var waits = false
    @ViewBuilder var mark: Mark
    @ViewBuilder var foot: Foot
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6 * lift) {
                HStack(spacing: 9 * lift) {
                    mark
                        .frame(width: 38 * lift, height: 38 * lift)
                        .overlay(alignment: .topTrailing) { if waits { dot } }
                    Text(title)
                        .font(.system(size: 16 * lift, weight: .bold))
                        .foregroundStyle(Palette.onTable)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Spacer(minLength: 0)
                }
                line
                    .font(.system(size: 12 * lift, weight: .medium))
                    .foregroundStyle(Palette.onTableSoft)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                foot
                    .font(.system(size: 12 * lift, weight: .semibold))
                    .foregroundStyle(Palette.goldLight)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(12 * lift)
            .glassPanel(radius: GlassRadius.panel, tint: tint)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var dot: some View {
        Circle()
            .fill(Palette.terracotta)
            .overlay { Circle().strokeBorder(Palette.cream.opacity(0.9), lineWidth: 1.2) }
            .frame(width: 11 * lift, height: 11 * lift)
            .offset(x: 2 * lift, y: -2 * lift)
            .accessibilityHidden(true)
    }
}

/// Today, as a tile: the one thing the day still has for you, the deal, its puzzle or the
/// card it won, and what the week's bonus pays next. All of it opens in `TodaySheet`.
struct TodayTile: View {
    let deals: DailyDealBook
    let day: String
    let puzzle: DailyPuzzle?
    let puzzles: PuzzleBook
    /// Today's card, face down, waiting to be turned over.
    let card: DailyGift?
    let challenges: ChallengeBook
    let open: () -> Void

    @Environment(\.lift) private var lift

    var body: some View {
        LobbyTile(title: "Today", line: todo ?? Text("Back tomorrow"), tint: Palette.gold.opacity(0.10),
                  waits: todo != nil) {
            TodayDisc(symbol: todo == nil ? "checkmark" : "play.fill", filled: todo != nil)
        } foot: {
            week
        } action: {
            open()
        }
    }

    /// What is left of the day, first come first: the card a deal won, the deal, its puzzle.
    private var todo: Text? {
        if card != nil { return Text("Your card to open") }
        if !deals.hasPlayed(day) { return Text("Today's deal to play") }
        if let puzzle, puzzles.result(for: puzzle.day) == nil { return Text("Today's puzzle to solve") }
        return nil
    }

    @ViewBuilder private var week: some View {
        if challenges.isFinished {
            Text("Weekly bonus won")
        } else {
            HStack(spacing: 5 * lift) {
                Text("Weekly bonus")
                DenariLabel(amount: challenges.nextPay, size: 12 * lift, weight: .bold,
                            tint: Palette.goldLight, signed: true)
            }
        }
    }
}

extension ChallengeBook {
    /// The task the week names: the first still open, or the last once all are done.
    var taskInHand: Int { goals.indices.first { !isFinished($0) } ?? goals.count - 1 }

    /// What the task in hand pays, and the week's bonus with it when it is the last one open.
    var nextPay: Denari {
        let own = goals[taskInHand].denari
        return tasksDone == goals.count - 1 ? own + WeeklyChallenge.allDoneBonus : own
    }
}
