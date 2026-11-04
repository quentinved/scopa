import Foundation
import ScopaCore
import SwiftUI

/// The cards of a puzzle sitting: where each one lies, and how a move is made on them.
extension PuzzlePlay {
    var view: PlayerView { state.view(forSeat: 0) }

    var yourHand: [Card] { (state.round?.hands[0] ?? []).filter { $0 != staged?.card } }
    var hugoHand: [Card] { (state.round?.hands[1] ?? []).filter { $0 != staged?.card } }
    /// The cloth, with a card on its way to a take set down on it.
    var tableCards: [Card] { (state.round?.table ?? []) + (staged.map { [$0.card] } ?? []) }

    /// Who is gathering the take now leaving the cloth, so it goes their way.
    var takerSeat: Int? { staged?.seat }

    func isStaged(_ card: Card) -> Bool {
        guard let staged else { return false }
        return staged.card == card || staged.captures.contains(card)
    }

    /// The move a miss was answered with, still picked out while it is said to be wrong.
    func isTried(_ card: Card) -> Bool {
        guard phase == .missed, let tried else { return false }
        return tried.card == card || tried.captures.contains(card)
    }

    func isComing(_ card: Card) -> Bool {
        guard let coming else { return false }
        return coming.card == card || coming.captures.contains(card)
    }

    /// Makes a move. A take is shown in two beats: the card set down on what it takes, then
    /// the lot gathered off the cloth.
    func apply(_ move: Move) async {
        if !move.captures.isEmpty {
            withAnimation(.spring(duration: 0.4, bounce: 0.15)) { staged = move }
            guard await pause(0.5) else { return }
        }
        guard let (next, events) = try? Rules.apply(move, to: state) else { return }
        withAnimation(.spring(duration: 0.5, bounce: 0.18)) {
            state = next
            ply += 1
            staged = nil
            score = Self.score(in: events) ?? score
        }
        Audio.shared.play(Self.sound(for: move, events: events))
    }

    func reset() {
        state = puzzle.start
        ply = 0
        staged = nil
        score = nil
    }

    /// Straight to the end, for a puzzle opened again once its day's answer is in.
    func settle(on result: PuzzleResult) {
        for move in puzzle.line {
            guard let (next, events) = try? Rules.apply(move, to: state) else { break }
            state = next
            ply += 1
            score = Self.score(in: events) ?? score
        }
        tried = result.tried.flatMap { code in puzzle.start.view(forSeat: 0).legalMoves.first { Self.code($0) == code } }
    }

    private static func score(in events: [GameEvent]) -> RoundScore? {
        for case .roundEnded(let score) in events { return score }
        return nil
    }

    /// The table's own vocabulary: a sweep, the settebello changing hands, a big take.
    private static func sound(for move: Move, events: [GameEvent]) -> Sound {
        if events.contains(where: { if case .scopa = $0 { true } else { false } }) { return .scopa }
        let taken = move.captures.isEmpty ? [] : move.captures + [move.card]
        if taken.contains(.settebello) { return .settebello }
        if move.seat == 1 { return .theirs }
        if taken.isEmpty { return .play }
        return taken.count >= 3 ? .sweep : .take
    }

    /// The file's way of writing a move, takes in a fixed order, so a miss can be stored and
    /// read back whichever order its cards were picked in.
    static func code(_ move: Move) -> String {
        move.captures.isEmpty ? move.card.description
            : move.card.description + ":" + move.captures.map(\.description).sorted().joined(separator: "+")
    }
}

extension PlayerView {
    /// Every move this seat may make, a lay or one of each card's takes.
    var legalMoves: [Move] {
        hand.flatMap { card -> [Move] in
            let options = captureOptions(for: card)
            guard !options.isEmpty else { return [Move(seat: seat, card: card)] }
            return options.map { Move(seat: seat, card: card, captures: $0) }
        }
    }
}

extension Move {
    /// The same card taking the same cards, in whatever order they were picked.
    func matches(_ other: Move) -> Bool { card == other.card && Set(captures) == Set(other.captures) }
}
