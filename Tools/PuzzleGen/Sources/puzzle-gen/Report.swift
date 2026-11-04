import Foundation
@testable import ScopaCore

/// What the generator found, counted, so a run can be judged before its file is.
enum Report {
    static func print(_ candidates: [Candidate]) {
        let byMoves = Dictionary(grouping: candidates, by: \.moves)
        for moves in byMoves.keys.sorted() {
            let group = byMoves[moves]!
            let goals = Dictionary(grouping: group, by: \.solution.goal.kind).mapValues(\.count)
            let hard = group.count { $0.misses.contains(.hard) }
            Swift.print("  \(moves) move(s): \(group.count), the hard bot misses \(hard); \(goals.sorted { $0.key < $1.key })")
        }
    }

    static func print(year: [Year.Day]) {
        let byLevel = Dictionary(grouping: year, by: \.level)
        for level in byLevel.keys.sorted() {
            let days = byLevel[level]!
            let moves = Set(days.map(\.candidate.moves)).sorted()
            let hard = days.count { $0.candidate.misses.contains(.hard) }
            let goals = Dictionary(grouping: days, by: \.candidate.solution.goal.kind).mapValues(\.count)
            Swift.print("  level \(level): \(days.count) days, \(moves) moves, hard bot misses \(hard); \(goals.sorted { $0.key < $1.key })")
        }
    }
}

extension Report {
    /// One puzzle written out for a person to check by hand.
    static func describe(_ candidate: Candidate) -> String {
        let position = candidate.position, solution = candidate.solution
        func list(_ cards: [Card]) -> String { cards.map(\.description).joined(separator: " ") }
        func tally(_ pile: [Card]) -> String {
            "\(pile.count) cards, \(pile.count { $0.suit == .coins }) coins, \(pile.count { $0.rank == .seven }) sevens"
                + (pile.contains(.settebello) ? ", settebello" : "")
        }
        let tree = Tree(position)
        let win = tree.wins(solution.goal.holds)
        let root = tree.nodes[0]
        let verdicts = zip(root.moves, root.children).map { "\($0.code)\(win[$1] ? "✓" : "✗")" }
        let asked = Set(solution.asked)
        let line = solution.line.enumerated().map { asked.contains($0.offset) ? "[\($0.element.code)]" : $0.element.code }
        return """
        goal \(solution.goal) · moves \(candidate.moves) · difficulty \(String(format: "%.1f", candidate.difficulty)) · misses \(candidate.misses.map(\.rawValue)) · easy finds it \(Int(candidate.easyHits * 100))%
          you  \(list(position.hand))   hugo \(list(position.theirs))   table \(list(position.table))
          yours: \(tally(position.piles[0])), scope \(position.scope[0])\(position.lastTaker == 0 ? ", took last" : "")
          hugo:  \(tally(position.piles[1])), scope \(position.scope[1])\(position.lastTaker == 1 ? ", took last" : "")
          first moves: \(verdicts.joined(separator: "  "))
          greedy plays \(Judge.greedy.picks(position.state).map(\.code)), medium plays \(Judge.normal.picks(position.state).map(\.code))
          line: \(line.joined(separator: " → "))  ends \(solution.ending.mine)–\(solution.ending.theirs)
        """
    }
}
