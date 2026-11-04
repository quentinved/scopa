import Foundation
import ScopaCore

/// The day's puzzle without playing the deal first, and its states without solving it.
///
/// `-puzzle` opens today's puzzle, or the first there is while today has none, and
/// `-puzzle 2026-11-12` that day's, which the lobby card turns to as well. `-puzzleCard`,
/// taking a day the same way, shows the card's turned-over side with the deal unplayed.
/// `-puzzleSolved` and `-puzzleMissed` plant the day's answer, so the card and the sheet
/// open on it. `-puzzlePlays answer,wrong` makes the moves asked, a beat apart: the answer,
/// or a wrong one, and `-puzzleHold` keeps a miss on its first beat instead of replaying.
/// Nothing a rehearsal does is written to the book or paid.
extension DebugLaunch {
    static var holdsPuzzleMiss: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-puzzleHold")
        #else
        false
        #endif
    }

    static var rehearsesPuzzle: Bool {
        #if DEBUG
        let flags = ["-puzzle", "-puzzleCard", "-puzzleSolved", "-puzzleMissed", "-puzzlePlays"]
        return flags.contains { ProcessInfo.processInfo.arguments.contains($0) }
        #else
        false
        #endif
    }

    static var opensPuzzle: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-puzzle")
        #else
        false
        #endif
    }

    /// The tile shows the puzzle whether or not today's deal has been played.
    static var showsPuzzleSide: Bool { rehearsesPuzzle }

    /// The day a rehearsal is about: the one named, today's, or the first puzzle there is.
    static var puzzleDay: String? {
        guard rehearsesPuzzle else { return nil }
        let arguments = ProcessInfo.processInfo.arguments
        let named = ["-puzzle", "-puzzleCard"].lazy
            .compactMap { arguments.firstIndex(of: $0).flatMap { arguments[safe: $0 + 1] } }
            .first { DailyPuzzle.on($0) != nil }
        let today = DailyDeal.day()
        return named ?? (DailyPuzzle.on(today) != nil ? today : DailyPuzzle.all.keys.min())
    }

    /// The moves `-puzzlePlays` asks for, one word each.
    static var puzzlePlays: [String] {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.firstIndex(of: "-puzzlePlays")
            .flatMap { arguments[safe: $0 + 1] }?.split(separator: ",").map(String.init) ?? []
        #else
        []
        #endif
    }

    /// Plants the rehearsal's answer, and keeps the book in memory from here on.
    @MainActor
    static func plantPuzzle(in book: PuzzleBook) {
        guard rehearsesPuzzle, let day = puzzleDay, let puzzle = DailyPuzzle.on(day) else { return }
        let arguments = ProcessInfo.processInfo.arguments
        var planted: PuzzleResult?
        if arguments.contains("-puzzleSolved") { planted = PuzzleResult(day: day, triedAt: .now, solved: true) }
        if arguments.contains("-puzzleMissed"), let wrong = puzzle.wrongMove {
            planted = PuzzleResult(day: day, triedAt: .now, solved: false, tried: PuzzlePlay.code(wrong))
        }
        book.pretend(planted, for: day)
    }
}

extension DailyPuzzle {
    /// A first move that misses, for a rehearsal.
    var wrongMove: Move? { start.view(forSeat: 0).legalMoves.first { !$0.matches(line[0]) } }
}

extension PuzzlePlay {
    /// Makes the asked move a rehearsal names: picks the card and its take, holds a beat so
    /// the pick can be seen, then plays it.
    func rehearse(_ word: String) async {
        guard phase == .asking else { return }
        let answer = puzzle.line[ply]
        let wrong = view.legalMoves.first { !$0.matches(answer) }
        guard let move = word == "wrong" ? wrong : answer else { return }
        selection.clear()
        selection.select(move.card, on: view.table)
        if selection.chosen != Set(move.captures) {
            for card in selection.chosen { selection.toggle(card, on: view.table) }
            for card in move.captures { selection.toggle(card, on: view.table) }
        }
        guard await pause(1.2) else { return }
        submit()
    }
}
