import SwiftUI
import ScopaCore
import ScopaRewards

/// The day's puzzle, opened from the other side of today's deal: the goal over the cloth,
/// your deck and Hugo's hand face up on it, and one try.
struct PuzzleSheet: View {
    let puzzle: DailyPuzzle
    let book: PuzzleBook

    @State private var play: PuzzlePlay
    /// What solving paid, once the purse has said.
    @State private var paid: Denari?
    @State private var glows = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    /// `pays` is off for a rehearsal from a debug launch, which leaves the purse alone.
    init(puzzle: DailyPuzzle, book: PuzzleBook, purse: PurseStore, pays: Bool = true) {
        self.puzzle = puzzle
        self.book = book
        let solvedBefore = book.result(for: puzzle.day)?.solved == true
        _paid = State(initialValue: solvedBefore ? puzzle.denari : nil)
        _play = State(initialValue: PuzzlePlay(puzzle: puzzle, result: book.result(for: puzzle.day)) { result in
            book.record(result)
            guard result.solved, pays else { return }
            Task { _ = await purse.awardPuzzle(puzzle.denari, day: puzzle.day) }
        })
    }

    var body: some View {
        SheetScaffold(title: "Today's puzzle", subtitle: subtitle, close: { dismiss() }) {
            VStack(spacing: 14) {
                PuzzleGoalPanel(play: play, glows: glows)
                PuzzleCards(play: play)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
        } bottom: {
            PuzzleFoot(play: play, streak: book.streak(endingOn: puzzle.day), paid: paid)
        }
        .presentationDetents([.large])
        .task { await rehearse() }
        .onDisappear { play.stop() }
        .onChange(of: play.phase) { _, phase in
            if phase == .solved, play.solvedNow { Task { await celebrate() } }
        }
        .sensoryFeedback(trigger: glows) { _, on in on ? Haptic.reveal : nil }
    }

    /// The day and how many moves it asks for, under the title.
    private var subtitle: LocalizedStringKey {
        let weekday = PuzzleDay.date(puzzle.day).map { $0.formatted(.dateTime.weekday(.wide).locale(locale)) } ?? ""
        return puzzle.moves == 1 ? "\(weekday) · one move to find" : "\(weekday) · \(puzzle.moves) moves to find"
    }

    /// `-puzzlePlays`: the asked moves made for a debug launch, each once it is asked.
    private func rehearse() async {
        for word in DebugLaunch.puzzlePlays {
            while play.phase != .asking {
                guard !play.isOver, await play.pause(0.2) else { return }
            }
            guard await play.pause(1.0) else { return }
            await play.rehearse(word)
        }
    }

    /// Gold on the way in, the coins counted, then back to the house tint.
    private func celebrate() async {
        paid = puzzle.denari
        withAnimation(.spring(duration: 0.5, bounce: 0.32)) { glows = true }
        Audio.shared.play(.reveal)
        Audio.shared.play(.denaro, after: .milliseconds(450))
        try? await Task.sleep(for: .seconds(2.4))
        withAnimation(.easeOut(duration: 0.9)) { glows = false }
    }
}

/// A puzzle's day name read back as a date, in the phone's own calendar.
enum PuzzleDay {
    static func date(_ day: String, calendar: Calendar = .current) -> Date? {
        let parts = day.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}
