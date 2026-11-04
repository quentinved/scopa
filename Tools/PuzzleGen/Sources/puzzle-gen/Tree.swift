@testable import ScopaCore

/// How a round finished, as the goals read it.
struct Ending: Hashable {
    /// Round points, scope included: yours and Hugo's.
    let mine: Int
    let theirs: Int
    /// Scope you made from the position on.
    let sweeps: Int
    /// The settebello ended in your pile.
    let settebello: Bool
}

/// Every way the rest of the round can go, played out. Nodes are in pre-order, so a child
/// always comes after its parent and one backwards pass settles the whole tree.
struct Tree {
    struct Node {
        /// Your move, or Hugo's. Nil on a leaf.
        var yours: Bool?
        var moves: [Move] = []
        var children: [Int] = []
        var ending: Ending?
        var isLeaf: Bool { ending != nil }
    }

    private(set) var nodes: [Node] = []
    let position: Position

    init(_ position: Position) {
        self.position = position
        grow(position.state, events: [])
    }

    @discardableResult
    private mutating func grow(_ state: GameState, events: [GameEvent]) -> Int {
        let index = nodes.count
        guard state.phase == .playing, let round = state.round else {
            nodes.append(Node(ending: ending(state, events)))
            return index
        }
        nodes.append(Node(yours: round.turnSeat == 0))
        let moves = Search.moves(seat: round.turnSeat, hand: round.hands[round.turnSeat], table: round.table)
        for move in moves {
            let (next, events) = Rules.applyLegal(move, to: state)
            let child = grow(next, events: events)
            nodes[index].moves.append(move)
            nodes[index].children.append(child)
        }
        return index
    }

    private func ending(_ state: GameState, _ events: [GameEvent]) -> Ending {
        let score = events.lazy.compactMap { event -> RoundScore? in
            if case .roundEnded(let score) = event { return score } else { return nil }
        }.first!
        let round = state.round!
        return Ending(mine: score.points[0], theirs: score.points[1],
                      sweeps: round.scope[0] - position.scope[0],
                      settebello: round.captures[0].contains(.settebello))
    }

    // MARK: Reading it

    /// Whether you can make `holds` true whatever Hugo does, from each node.
    func wins(_ holds: (Ending) -> Bool) -> [Bool] {
        settle { node, children in
            if let ending = node.ending { return holds(ending) }
            return node.yours! ? children.contains(true) : children.allSatisfy { $0 }
        }
    }

    /// Whether `holds` is true at every ending under each node: nothing left to get wrong.
    func settled(_ holds: (Ending) -> Bool) -> [Bool] {
        settle { node, children in
            if let ending = node.ending { return holds(ending) }
            return children.allSatisfy { $0 }
        }
    }

    /// The value of each node with you playing for the most of `value` and Hugo the least.
    func minimax(_ value: (Ending) -> Int) -> [Int] {
        settle { node, children in
            if let ending = node.ending { return value(ending) }
            return node.yours! ? children.max()! : children.min()!
        }
    }

    private func settle<T>(_ rule: (Node, [T]) -> T) -> [T] {
        var out = [T?](repeating: nil, count: nodes.count)
        for index in nodes.indices.reversed() {
            let node = nodes[index]
            out[index] = rule(node, node.children.map { out[$0]! })
        }
        return out.map { $0! }
    }
}
