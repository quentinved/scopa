import ScopaCore

/// A second opinion on every puzzle written, sharing nothing with `Tree` but the rules:
/// plain recursion over `Rules.apply`, which validates each move as a table would.
enum Verify {
    /// Nil when the puzzle holds; otherwise what is wrong with it.
    static func problem(with candidate: Candidate) -> String? {
        let goal = candidate.solution.goal, line = candidate.solution.line
        var state = candidate.position.state
        let startScope = state.round!.scope[0]
        let asked = Set(candidate.solution.asked)
        for (ply, move) in line.enumerated() {
            if asked.contains(ply) {
                let winners = legal(state).filter { canMeet(goal, after: $0, in: state, scope: startScope) }
                guard winners == [move] else { return "move \(ply): \(winners.map(\.code)) win, line says \(move.code)" }
            }
            guard let next = try? Rules.apply(move, to: state).0 else { return "move \(ply) \(move.code) is illegal" }
            state = next
            let lastAsked = ply == candidate.solution.asked.last!
            if lastAsked, !always(goal, in: state, scope: startScope) { return "not settled after the last asked move" }
        }
        return met(goal, state, scope: startScope) ? nil : "the line misses its goal"
    }

    private static func legal(_ state: GameState) -> [Move] {
        let round = state.round!, seat = round.turnSeat
        return round.hands[seat].flatMap { card -> [Move] in
            let options = Rules.captureOptions(for: card, on: round.table)
            return options.isEmpty ? [Move(seat: seat, card: card)] : options.map { Move(seat: seat, card: card, captures: $0) }
        }
    }

    private static func canMeet(_ goal: Goal, after move: Move, in state: GameState, scope: Int) -> Bool {
        let next = try! Rules.apply(move, to: state).0
        guard next.phase == .playing else { return met(goal, next, scope: scope) }
        let mine = next.round!.turnSeat == 0
        let outcomes = legal(next).lazy.map { canMeet(goal, after: $0, in: next, scope: scope) }
        return mine ? outcomes.contains(true) : outcomes.allSatisfy { $0 }
    }

    private static func always(_ goal: Goal, in state: GameState, scope: Int) -> Bool {
        guard state.phase == .playing else { return met(goal, state, scope: scope) }
        return legal(state).allSatisfy { always(goal, in: try! Rules.apply($0, to: state).0, scope: scope) }
    }

    private static func met(_ goal: Goal, _ state: GameState, scope: Int) -> Bool {
        guard case .roundOver(let score) = state.phase else { return false }
        let round = state.round!
        return goal.holds(Ending(mine: score.points[0], theirs: score.points[1], sweeps: round.scope[0] - scope,
                                 settebello: round.captures[0].contains(.settebello)))
    }
}
