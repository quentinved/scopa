@testable import ScopaCore

/// A position that makes a puzzle, its answer, and how hard it is.
struct Candidate {
    let position: Position
    let solution: Solution
    /// Who misses the first asked move.
    let misses: [Judge]
    /// How often the easy bot finds the first move anyway, 0 to 1.
    let easyHits: Double
    /// Asked moves after the first that the medium bot gets wrong too.
    let laterMisses: Int

    var moves: Int { solution.asked.count }

    /// How hard it is among puzzles of its length: the hard bot missing it counts most,
    /// then the medium bot missing the later moves, then the choices on offer.
    var difficulty: Double {
        var score = Double(moves) * 10
        if misses.contains(.hard) { score += 3 }
        score += Double(laterMisses) * 2
        score += Double(solution.options.reduce(0, +) - 2 * moves) * 0.25
        score += (0.3 - easyHits) * 4
        return score
    }

    /// The most demanding goal this position answers, or nil when none of them makes a
    /// puzzle: a goal met by one move only, which the greedy take, the easy bot and the
    /// medium bot all miss.
    static func find(in position: Position) -> Candidate? {
        let tree = Tree(position)
        guard tree.nodes[0].moves.count > 1 else { return nil }
        let found = Goal.candidates(in: tree).compactMap { goal in
            tree.solve(goal).flatMap { judge($0, position) }
        }
        return found.max { $0.rank.lexicographicallyPrecedes($1.rank) }
    }

    private static func judge(_ solution: Solution, _ position: Position) -> Candidate? {
        guard solution.options[0] >= minFirstOptions else { return nil }
        let states = solution.askedStates(from: position)
        let answers = solution.asked.map { solution.line[$0] }
        let obvious: [Judge] = [.greedy, .normal]
        guard obvious.allSatisfy({ !$0.picks(states[0]).contains(answers[0]) }) else { return nil }
        let easy = Judge.easyHits(states[0], winners: [answers[0]])
        guard easy <= maxEasyHits else { return nil }
        let hard = !Judge.hard.picks(states[0]).contains(answers[0])
        let later = zip(states, answers).dropFirst().count { !Judge.normal.picks($0).contains($1) }
        return Candidate(position: position, solution: solution,
                         misses: [.greedy, .easy, .normal] + (hard ? [.hard] : []),
                         easyHits: easy, laterMisses: later)
    }

    /// One try, so a guess must rarely land: three ways to open at least. Every later move
    /// asked has two at least, so a blind line lands one time in three, six or twelve.
    static let minFirstOptions = 3

    /// The easy bot strays from its weighing often enough to stumble on an answer. Past
    /// this it finds it too often for the puzzle to count as missed.
    static let maxEasyHits = 0.25

    /// Longer first, then the goal a card player would set themselves, then harder.
    private var rank: [Double] { [Double(moves), Self.preference(solution.goal), difficulty] }

    private static func preference(_ goal: Goal) -> Double {
        switch goal {
        case .sweepSettebello: 5
        case .win: 4
        case .points: 3
        case .hold: 2
        case .sweep: 1
        }
    }
}
