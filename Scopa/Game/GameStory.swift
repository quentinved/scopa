import Foundation
import ScopaCore

/// One side's game, read back off its record: what a postcard needs to know about it.
struct GameStory: Equatable {
    /// Each round's sweeps by the side: the card that made each one.
    var sweeps: [[Card]] = []
    /// The furthest behind the side stood at the end of a round. Nil at a table that dealt
    /// somebody a head start, where being behind was the table's doing.
    var behind: Int?
    /// Finished with every other side held to a sixth of the target, a point in a game to
    /// eleven, over more than one round.
    var isLopsided = false
    /// The longest napola the side made in a round.
    var napola = 0
    /// The side's primiera in the last round: its best card in each suit.
    var primiera: [Card] = []
    /// The side's last take of the game: the card played and what it took.
    var lastTake: [Card] = []
}

extension GameStory {
    /// The game replayed through the rules, which the record always replays exactly.
    init(record: GameRecord, side: Int) {
        let configuration = record.configuration
        var state = GameState(configuration: configuration, dealerSeat: record.dealerSeat)
        var deficit = configuration.headStart.isEmpty ? 0 : nil as Int?
        for round in record.rounds {
            state = Rules.deal(round.deck, into: state).0
            var swept: [Card] = []
            for move in round.moves {
                guard case let (next, events)? = try? Rules.apply(move, to: state) else { break }
                state = next
                let mine = configuration.side(ofSeat: move.seat) == side
                if mine, !move.captures.isEmpty { lastTake = [move.card] + move.captures }
                for event in events { read(event, side: side, mine: mine, playing: move.card, into: &swept) }
            }
            sweeps.append(swept)
            // Behind at a round's end that did not end the game.
            if deficit != nil, !state.isFinished { deficit = max(deficit ?? 0, Self.gap(state.scores, side: side)) }
        }
        behind = deficit
        isLopsided = state.isFinished && record.rounds.count > 1 && configuration.targetScore >= 5
            && Self.others(state.scores, side: side).allSatisfy { $0 <= configuration.targetScore / 6 }
    }

    /// One event of a move: a sweep the side made with `card`, or a round's score.
    private mutating func read(_ event: GameEvent, side: Int, mine: Bool, playing card: Card,
                               into swept: inout [Card]) {
        switch event {
        case .scopa where mine:
            swept.append(card)
        case .roundEnded(let score):
            napola = max(napola, score.tallies[.napola]?[safe: side] ?? 0)
            primiera = score.primieraCards[safe: side] ?? []
        default: break
        }
    }

    private static func others(_ scores: [Int], side: Int) -> [Int] {
        scores.enumerated().filter { $0.offset != side }.map(\.element)
    }

    /// How far the best of the others is ahead of the side. Nought or less when it leads.
    private static func gap(_ scores: [Int], side: Int) -> Int {
        (others(scores, side: side).max() ?? 0) - (scores[safe: side] ?? 0)
    }
}
