/// What a puzzle asks of you, judged on how the round ends.
enum Goal: Hashable {
    /// Finish the round with at least this many points.
    case points(Int)
    /// More points than Hugo this round.
    case win
    /// Hold Hugo to at most this many points.
    case hold(Int)
    /// Sweep the table at least once more.
    case sweep
    /// Sweep the table, and end with the settebello in your pile.
    case sweepSettebello

    func holds(_ ending: Ending) -> Bool {
        switch self {
        case .points(let least): ending.mine >= least
        case .win: ending.mine > ending.theirs
        case .hold(let most): ending.theirs <= most
        case .sweep: ending.sweeps > 0
        case .sweepSettebello: ending.sweeps > 0 && ending.settebello
        }
    }

    var kind: String {
        switch self {
        case .points: "points"
        case .win: "win"
        case .hold: "hold"
        case .sweep: "sweep"
        case .sweepSettebello: "sweepSettebello"
        }
    }

    var target: Int? {
        switch self {
        case .points(let n), .hold(let n): n
        case .win, .sweep, .sweepSettebello: nil
        }
    }

    /// Every goal worth asking of this tree: the points and the hold at the best you can
    /// force, so only the best line meets them, and the plain ones. The settebello is only
    /// asked for while it is still to be taken.
    static func candidates(in tree: Tree) -> [Goal] {
        let most = tree.minimax { $0.mine }[0]
        let least = tree.minimax { -$0.theirs }[0]
        var goals: [Goal] = [.win, .sweep, .hold(-least)]
        if most > 0 { goals.append(.points(most)) }
        if !tree.position.piles.joined().contains(.settebello) { goals.append(.sweepSettebello) }
        return goals
    }
}
