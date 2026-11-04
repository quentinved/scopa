import Foundation
import ScopaCore

/// `Content/puzzles.json` as written: cards as "7d", rank then the suit's Italian initial,
/// and moves as "7d" laid or "7d:3c+4b" taking. A file that names a card that is no card
/// stops the app the first time it is read, which is where it should be caught.
struct PuzzleFile: Decodable {
    struct Entry: Decodable {
        struct Goal: Decodable {
            let kind: String
            let n: Int?
        }

        let day: String
        let level: Int
        let moves: Int
        let goal: Goal
        let hand: [String]
        let hugo: [String]
        let table: [String]
        let piles: [[String]]
        let scope: [Int]
        let last: Int?
        let line: [String]
    }

    let version: Int
    let puzzles: [Entry]

    static func decode(_ data: Data) throws -> [DailyPuzzle] {
        let file = try JSONDecoder().decode(Self.self, from: data)
        return try file.puzzles.map(DailyPuzzle.init)
    }
}

private struct Unreadable: Error, CustomStringConvertible {
    let description: String
}

private extension DailyPuzzle {
    init(_ entry: PuzzleFile.Entry) throws {
        day = entry.day
        level = entry.level
        moves = entry.moves
        goal = try PuzzleGoal(entry.goal, day: entry.day)
        hand = try entry.hand.map(Card.named)
        hugo = try entry.hugo.map(Card.named)
        table = try entry.table.map(Card.named)
        piles = try entry.piles.map { try $0.map(Card.named) }
        scope = entry.scope
        lastTaker = entry.last
        line = try entry.line.enumerated().map { ply, code in try Move(code: code, seat: ply % 2) }
    }
}

private extension PuzzleGoal {
    init(_ goal: PuzzleFile.Entry.Goal, day: String) throws {
        switch (goal.kind, goal.n) {
        case ("points", let n?): self = .points(n)
        case ("win", _): self = .win
        case ("hold", let n?): self = .hold(n)
        case ("sweep", _): self = .sweep
        case ("sweepSettebello", _): self = .sweepSettebello
        default: throw Unreadable(description: "\(day): no goal called \(goal.kind)")
        }
    }
}

private extension Card {
    static func named(_ code: String) throws -> Card {
        guard let card = Deck.standard.first(where: { $0.description == code }) else {
            throw Unreadable(description: "no card called \(code)")
        }
        return card
    }
}

private extension Move {
    init(code: String, seat: Int) throws {
        let parts = code.split(separator: ":", maxSplits: 1).map(String.init)
        let taken = parts.count > 1 ? parts[1].split(separator: "+").map(String.init) : []
        self.init(seat: seat, card: try Card.named(parts[0]), captures: try taken.map(Card.named))
    }
}
