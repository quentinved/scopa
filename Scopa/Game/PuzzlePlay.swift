import Foundation
import Observation
import ScopaCore
import SwiftUI

/// One sitting at a puzzle: your moves checked against the answer, Hugo's replies, the rest
/// of the round played out, and after a miss the answer played from the start. One try:
/// the first wrong move is the one kept.
@MainActor
@Observable
final class PuzzlePlay {
    enum Phase: Equatable {
        /// Your move.
        case asking
        /// Hugo answering, or the round playing itself out after the last move asked.
        case answering
        /// The goal met and the round played out.
        case solved
        /// A wrong move, said kindly, a beat before the answer is shown.
        case missed
        /// The answer being played from the start.
        case replaying
        /// Missed, and the answer played out to the end.
        case shown
    }

    let puzzle: DailyPuzzle
    var state: GameState
    var ply = 0
    private(set) var phase: Phase = .asking
    var selection = HandSelection(assist: .beginner)
    /// A take on its way: the card set down on what it takes, a beat before the lot is gathered.
    var staged: Move?
    /// During a replay, your move about to be made, outlined a moment before it goes.
    var coming: Move?
    /// The move a miss was answered with.
    var tried: Move?
    /// How the round came out, once it has.
    var score: RoundScore?
    /// Solved in this sitting, rather than opened again afterwards.
    private(set) var solvedNow = false

    /// Told once, with the day's answer.
    private let answered: (PuzzleResult) -> Void
    private var running: Task<Void, Never>?

    init(puzzle: DailyPuzzle, result: PuzzleResult?, answered: @escaping (PuzzleResult) -> Void) {
        self.puzzle = puzzle
        self.answered = answered
        state = puzzle.start
        if let result {
            settle(on: result)
            phase = result.solved ? .solved : .shown
        }
    }

    var isOver: Bool { phase == .solved || phase == .shown }

    /// How many of the asked moves you have found. None, once one was missed.
    var found: Int { tried == nil ? puzzle.asked.count { $0 < ply } : 0 }

    /// Stops whatever is playing, when the sheet goes.
    func stop() { running?.cancel() }

    // MARK: Your move

    func tapHand(_ card: Card) {
        guard phase == .asking else { return }
        if selection.tapInHand(card, in: view) == .play { return submit() }
        selection.select(card, on: view.table)
        Audio.shared.play(.pick)
    }

    func tapTable(_ card: Card) {
        guard phase == .asking, !selection.isEmpty else { return }
        selection.toggle(card, on: view.table)
    }

    /// Sends the move picked, and judges it against the answer.
    func submit() {
        guard phase == .asking, let move = selection.move(in: view) else { return }
        selection.clear()
        let answer = puzzle.line[ply]
        guard move.matches(answer) else { return miss(move) }
        let done = !puzzle.asked.contains { $0 > ply }
        if done {
            answered(PuzzleResult(day: puzzle.day, triedAt: .now, solved: true))
            solvedNow = true
        }
        phase = .answering
        run { [self] in
            await apply(answer)
            await playOn(asking: !done)
            if done { phase = .solved }
        }
    }

    private func miss(_ move: Move) {
        tried = move
        answered(PuzzleResult(day: puzzle.day, triedAt: .now, solved: false, tried: Self.code(move)))
        phase = .missed
        Audio.shared.play(.notice)
        run { [self] in
            guard await pause(DebugLaunch.holdsPuzzleMiss ? 600 : 2.0) else { return }
            await replay()
        }
    }

    // MARK: Playing on

    /// Hugo's reply and, unless another move is asked of you, the rest of the round.
    private func playOn(asking: Bool) async {
        while ply < puzzle.line.count {
            if asking, puzzle.asked.contains(ply) {
                phase = .asking
                return
            }
            guard await pause(0.8) else { return }
            await apply(puzzle.line[ply])
        }
    }

    /// The answer from the start: your asked moves outlined a moment before each is made.
    private func replay() async {
        phase = .replaying
        withAnimation(.spring(duration: 0.5, bounce: 0.15)) { reset() }
        while ply < puzzle.line.count {
            guard await pause(0.9) else { return }
            let move = puzzle.line[ply]
            if puzzle.asked.contains(ply) {
                withAnimation(.snappy) { coming = move }
                guard await pause(1.2) else { return }
                coming = nil
            }
            await apply(move)
        }
        phase = tried == nil ? .solved : .shown
    }

    /// Plays the answer again, for a puzzle already done.
    func watchAgain() {
        guard isOver else { return }
        run { [self] in await replay() }
    }

    // MARK: Time

    private func run(_ work: @escaping @MainActor () async -> Void) {
        running?.cancel()
        running = Task { await work() }
    }

    /// Waits, and says whether to carry on.
    func pause(_ seconds: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(seconds))
        return !Task.isCancelled
    }
}
