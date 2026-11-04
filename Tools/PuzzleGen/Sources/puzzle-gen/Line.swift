@testable import ScopaCore

/// A goal's answer: the whole round from the position to its last card, and which of your
/// moves in it are asked of you. Those come first and each is the only one that works;
/// after the last of them nothing either side plays can spoil the goal.
struct Solution {
    let goal: Goal
    let line: [Move]
    /// Where in `line` each asked move is: 0, 2, 4 for three in a row.
    let asked: [Int]
    /// How many legal moves you had at each asked move.
    let options: [Int]
    let ending: Ending

    /// The position as it stands before each asked move.
    func askedStates(from position: Position) -> [GameState] {
        var state = position.state
        var out: [GameState] = []
        for (ply, move) in line.enumerated() {
            if asked.contains(ply) { out.append(state) }
            state = Rules.applyLegal(move, to: state).0
        }
        return out
    }
}

extension Tree {
    /// The line for `goal`, or nil when it is no puzzle: met whatever you play, missed
    /// whatever you play, or met by more than one move at some point you are asked.
    func solve(_ goal: Goal) -> Solution? {
        let win = wins(goal.holds)
        let settled = settled(goal.holds)
        let margin = minimax { $0.mine - $0.theirs }
        guard win[0], !settled[0] else { return nil }
        var node = 0, line: [Move] = [], asked: [Int] = [], options: [Int] = [], asking = true
        while !nodes[node].isLeaf {
            let here = nodes[node]
            let pick: Int
            if here.yours!, asking {
                guard let only = onlyWinner(node, win) else { return nil }
                asked.append(line.count)
                options.append(here.moves.count)
                pick = only
                asking = !settled[here.children[pick]]
            } else if here.yours! {
                pick = here.children.indices.max { margin[here.children[$0]] < margin[here.children[$1]] }!
            } else {
                pick = reply(node, asking: asking, win: win, settled: settled, margin: margin)
            }
            line.append(here.moves[pick])
            node = here.children[pick]
        }
        return Solution(goal: goal, line: line, asked: asked, options: options, ending: nodes[node].ending!)
    }

    /// The one move that meets the goal here, when there is exactly one and a choice to make.
    private func onlyWinner(_ node: Int, _ win: [Bool]) -> Int? {
        let here = nodes[node]
        let winners = here.children.indices.filter { win[here.children[$0]] }
        return winners.count == 1 && here.moves.count > 1 ? winners[0] : nil
    }

    /// Hugo's answer. While you are still being asked, the most stubborn one: the reply that
    /// leaves you exactly one way on, then one that settles it, never one that leaves two.
    /// Among those, and once nothing is asked, the one best for his margin.
    private func reply(_ node: Int, asking: Bool, win: [Bool], settled: [Bool], margin: [Int]) -> Int {
        let here = nodes[node]
        func stubbornness(_ child: Int) -> Int {
            guard asking else { return 0 }
            if settled[child] { return 1 }
            return nodes[child].isLeaf || onlyWinner(child, win) == nil ? 0 : 2
        }
        return here.children.indices.min { a, b in
            let (ca, cb) = (here.children[a], here.children[b])
            let (sa, sb) = (stubbornness(ca), stubbornness(cb))
            return sa != sb ? sa > sb : margin[ca] < margin[cb]
        }!
    }
}
