import SwiftUI
import ScopaCore

/// What the puzzle asks, in words, over where the round stands: each side's pile counted the
/// way the four points are, and who sweeps up at the end. Live, so every take shows.
struct PuzzleGoalPanel: View {
    let play: PuzzlePlay
    /// Gold for the moment a puzzle is solved.
    var glows = false

    private var puzzle: DailyPuzzle { play.puzzle }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                goal
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundStyle(Palette.onTable)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                MovesFound(found: play.found, of: puzzle.moves)
            }
            Text("Hugo plays his best, and both hands are face up.")
                .font(.system(size: 12))
                .foregroundStyle(Palette.onTableSoft)
            PuzzleTally(round: play.state.round)
            lastTake
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .glassPanel(radius: GlassRadius.control, tint: Palette.gold.opacity(glows ? 0.32 : 0.12))
        .shadow(color: Palette.gold.opacity(glows ? 0.45 : 0), radius: 24, y: 8)
    }

    /// The goal, counted from what each side has already banked in scope.
    private var goal: Text {
        switch puzzle.goal {
        case .points(let points):
            let more = points - puzzle.scope[0]
            return more == 1 ? Text("You need one more point this round: find it.")
                : Text("You need \(more) more points this round: find them.")
        case .win:
            return Text("Win the round: finish it with more points than Hugo.")
        case .hold(let points):
            let more = points - puzzle.scope[1]
            if more == 0 { return Text("Don't let Hugo score another point this round.") }
            return more == 1 ? Text("Hold Hugo to one more point this round.")
                : Text("Hold Hugo to \(more) more points this round.")
        case .sweep:
            return Text("Sweep the table before the round is out.")
        case .sweepSettebello:
            return Text("Sweep the table, and take the settebello.")
        }
    }

    /// The rule half the puzzles turn on: what is left at the end goes to whoever took last.
    @ViewBuilder private var lastTake: some View {
        if let side = play.state.round?.lastCaptureSide, play.score == nil {
            Label {
                side == 0 ? Text("You took last: the cards left at the end are yours, unless Hugo takes after you.")
                    : Text("Hugo took last: the cards left at the end are his, unless you take after him.")
            } icon: {
                Image(systemName: "arrow.uturn.down")
            }
            .font(.system(size: 11.5))
            .foregroundStyle(Palette.onTableSoft)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// One dot per move asked, filled as each is found.
private struct MovesFound: View {
    let found: Int
    let of: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<of, id: \.self) { index in
                Circle()
                    .fill(index < found ? AnyShapeStyle(Palette.goldSheen) : AnyShapeStyle(Palette.onTableSoft.opacity(0.3)))
                    .frame(width: 8, height: 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(found) of \(of) moves found"))
    }
}

/// Each side's pile, counted the way the round is scored: cards, coins, sevens, the
/// settebello, and the scope already made.
struct PuzzleTally: View {
    let round: Round?

    var body: some View {
        Grid(alignment: .center, horizontalSpacing: 8, verticalSpacing: 5) {
            GridRow {
                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                heading("Cards")
                heading("Coins")
                heading("Sevens")
                heading("Settebello")
                heading("Scope")
            }
            row(Text("You"), side: 0)
            row(Text(verbatim: BotNames.dealer), side: 1)
        }
    }

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .textCase(.uppercase)
            .font(.system(size: 9.5, weight: .semibold))
            .tracking(0.6)
            .foregroundStyle(Palette.onTableSoft)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private func row(_ name: Text, side: Int) -> some View {
        let pile = round?.captures[safe: side] ?? []
        return GridRow {
            name
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.onTable)
                .gridColumnAlignment(.leading)
            count(pile.count)
            count(pile.count { $0.suit == .coins })
            count(pile.count { $0.rank == .seven })
            Image(systemName: pile.contains(.settebello) ? "checkmark.circle.fill" : "minus")
                .font(.system(size: pile.contains(.settebello) ? 13 : 10, weight: .bold))
                .foregroundStyle(pile.contains(.settebello) ? Palette.goldLight : Palette.onTableSoft.opacity(0.6))
            count(round?.scope[safe: side] ?? 0)
        }
    }

    private func count(_ value: Int) -> some View {
        Text(verbatim: "\(value)")
            .font(.system(size: 14, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(Palette.onTable)
            .contentTransition(.numericText(value: Double(value)))
    }
}
