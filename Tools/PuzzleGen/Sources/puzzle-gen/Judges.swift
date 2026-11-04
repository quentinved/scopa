@testable import ScopaCore

/// The players a puzzle has to beat: what each would play from a position. A puzzle is
/// only kept when the obvious players all miss it.
enum Judge: String, CaseIterable {
    /// The biggest take in sight: a sweep, then the settebello, then the most cards and coins.
    case greedy
    /// The app's easy bot: the medium bot's weighing, followed 62 times in a hundred.
    case easy
    /// The app's medium bot: the table weighed one move ahead.
    case normal
    /// The app's hard bot: the round played out exactly, for the best margin.
    case hard

    /// The moves this player would choose between, all equally. Easy is judged on its
    /// likeliest move, which is the medium bot's; `easyHits` says how often it strays right.
    func picks(_ state: GameState) -> Set<Move> {
        let view = state.view(forSeat: state.round!.turnSeat)
        switch self {
        case .greedy: return Self.greedy(view)
        case .easy, .normal:
            let scored = Bot(level: .normal).evaluate(view)
            let best = scored.map(\.score).max()!
            return Set(scored.filter { $0.score == best }.map(\.move))
        case .hard:
            var rng = SeededGenerator(seed: 7)
            let opinions = Search.opinions(for: view, using: &rng)!
            let best = opinions.map(\.value).max()!
            return Set(opinions.filter { $0.value > best - 1e-9 }.map(\.move))
        }
    }

    private static func greedy(_ view: PlayerView) -> Set<Move> {
        let moves = Search.moves(seat: view.seat, hand: view.hand, table: view.table)
        let takes = moves.filter { !$0.captures.isEmpty }
        guard !takes.isEmpty else {
            let low = moves.map(\.card.rank).min()!
            return Set(moves.filter { $0.card.rank == low })
        }
        func size(_ move: Move) -> [Int] {
            let taken = move.captures + [move.card]
            return [view.isScopa(playing: move.card, taking: move.captures) ? 1 : 0,
                    taken.contains(.settebello) ? 1 : 0,
                    taken.count, taken.count { $0.suit == .coins }]
        }
        let best = takes.map(size).max { $0.lexicographicallyPrecedes($1) }!
        return Set(takes.filter { size($0) == best })
    }

    /// How often, in a thousand tries, the easy bot plays one of `winners`.
    static func easyHits(_ state: GameState, winners: Set<Move>) -> Double {
        let view = state.view(forSeat: state.round!.turnSeat)
        var rng = SeededGenerator(seed: 11)
        let bot = Bot(level: .easy)
        let hits = (0..<1000).count { _ in winners.contains(bot.move(for: view, using: &rng)!) }
        return Double(hits) / 1000
    }
}
