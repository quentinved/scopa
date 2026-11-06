import SwiftUI
import ScopaCore
import ScopaRewards

/// Behind the lobby's Today tile: the deal everyone plays, the puzzle on its back, the card
/// it won, the week's bonus and the day's board, which used to stand on the lobby one under
/// another. The long deal card heads it on the two days it has more to say.
///
/// Whatever is tapped here is done by the lobby once the sheet is down, since a deal, the
/// puzzle and the card's reveal each take the whole screen.
struct TodaySheet: View {
    let store: TableStore
    let purse: PurseStore
    let reminders: Reminders
    /// Today, or the day a debug launch rehearses the puzzle on.
    let puzzleDay: String
    let act: (Action) -> Void

    enum Action { case play, solve, openCard, week, board }

    @Environment(\.dismiss) private var dismiss

    private var best: Ladder.Best? {
        store.bestYesterday?.day == store.yesterday ? store.bestYesterday : nil
    }

    /// The long card, on a first visit and on the walk back from a deal just played.
    private var isFull: Bool {
        TodaysDealCard.isFull(book: store.dailyBook, day: store.today, fresh: store.freshDailyDay == store.today)
    }

    var body: some View {
        SheetScaffold(title: "Today", subtitle: "A deal everyone plays, a puzzle on its back, and the week's bonus.",
                      close: { dismiss() }) {
            VStack(spacing: 12) {
                if isFull {
                    TodaysDealCard(book: store.dailyBook, day: store.today, best: best,
                                   fresh: store.freshDailyDay == store.today) { act(.play) }
                }
                panel
                if reminders.offerIsDue(store.dailyBook) {
                    ReminderOffer(reminders: reminders)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .glassPanel(radius: GlassRadius.control)
                }
                LadderPeek(store: store) { act(.board) }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .presentationDetents([.large])
    }

    private var panel: some View {
        TodayPanel(showsDeal: !isFull, deals: store.dailyBook, day: store.today, best: best,
                   puzzle: DailyPuzzle.on(puzzleDay), puzzles: store.puzzleBook,
                   card: store.dailyCardWaiting(in: purse.purse),
                   challenges: store.challenges, name: store.playerName, mark: store.seatMark,
                   cornice: store.cornice, play: { act(.play) }, solve: { act(.solve) },
                   openCard: { act(.openCard) }, openWeek: { act(.week) })
    }
}
