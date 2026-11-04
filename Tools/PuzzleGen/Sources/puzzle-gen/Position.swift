@testable import ScopaCore

/// A last-deal position, told from the chair to move: you in seat 0, Hugo in seat 1, the
/// stock spent and both hands face up.
struct Position: Hashable {
    var hand: [Card]
    var theirs: [Card]
    var table: [Card]
    /// Yours, then Hugo's.
    var piles: [[Card]]
    var scope: [Int]
    /// The side that took last, and sweeps up whatever is left at the end.
    var lastTaker: Int?

    /// The table every puzzle is played on: the daily deal's rules, hands face up.
    static let configuration = try! GameConfiguration(
        players: [Player(id: PlayerID(rawValue: "you"), name: "You"),
                  Player(id: PlayerID(rawValue: "hugo"), name: "Hugo", isBot: true)],
        targetScore: 11, turnClock: .off, primiera: .mostSevens, openHands: true)

    var state: GameState {
        var state = GameState(configuration: Self.configuration)
        state.phase = .playing
        state.roundNumber = 1
        state.round = Round(stock: [], table: table, hands: [hand, theirs], captures: piles,
                            scope: scope, turnSeat: 0, lastCaptureSide: lastTaker)
        return state
    }

    /// The seat to move in `state`, sat in seat 0.
    init(_ state: GameState) {
        let round = state.round!
        let you = round.turnSeat, them = 1 - you
        hand = round.hands[you]
        theirs = round.hands[them]
        table = round.table
        piles = [round.captures[you], round.captures[them]]
        scope = [round.scope[you], round.scope[them]]
        lastTaker = round.lastCaptureSide.map { $0 == you ? 0 : 1 }
    }

    /// The same position told twice is one puzzle, whatever order the cards were dealt in.
    var key: String {
        func list(_ cards: [Card]) -> String { cards.map(\.description).sorted().joined(separator: ".") }
        return [list(hand), list(theirs), list(table), list(piles[0]), "\(scope)", "\(lastTaker ?? -1)"]
            .joined(separator: "|")
    }
}

extension Move {
    /// "7d" laid, "7d:3c+4b" taking.
    var code: String {
        captures.isEmpty ? card.description : card.description + ":" + captures.map(\.description).joined(separator: "+")
    }
}
