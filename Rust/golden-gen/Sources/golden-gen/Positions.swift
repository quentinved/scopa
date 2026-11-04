import Foundation
@testable import ScopaCore

/// A seat's view at some point of a game, with the move that came before it and the view of
/// whoever sits next, for a coach reading from a chair that is not on turn.
struct Position {
    let view: PlayerView
    let other: PlayerView
    let last: (card: Card, captures: [Card], sweeps: Bool)?
    let deep: Bool
}

func positions(_ table: GameConfiguration, seed: UInt64, every: Int, limit: Int, deep: Bool = true) -> [Position] {
    var rng = SeededGenerator(seed: seed)
    var (state, _) = Rules.startRound(GameState(configuration: table), using: &rng)
    var out: [Position] = []
    var last: (card: Card, captures: [Card], sweeps: Bool)?
    var index = 0
    while state.phase == .playing, out.count < limit {
        let seat = state.round!.turnSeat
        let view = state.view(forSeat: seat)
        if index % every == 0 {
            out.append(Position(view: view, other: state.view(forSeat: table.nextSeat(after: seat)), last: last, deep: deep))
        }
        let move = Bot().move(for: view, using: &rng)!
        let (next, events) = try! Rules.apply(move, to: state)
        last = (move.card, move.captures, events.contains(.scopa(seat: seat)))
        state = next
        index += 1
    }
    return out
}

private func c(_ rank: Rank, _ suit: Suit = .clubs) -> Card { Card(rank, of: suit) }

/// The hand-built positions the Swift tests use, piles and all, or none.
func builtPositions() -> [Position] {
    let two = [Player(id: PlayerID(rawValue: "a"), name: "A"), Player(id: PlayerID(rawValue: "b"), name: "B")]
    let table = try! GameConfiguration(players: two)
    func view(hand: [Card], table cards: [Card], stock: Int = 20, turnSeat: Int = 0, taken: [[Card]]? = [[], []],
              opponentCards: Int = 3) -> PlayerView {
        PlayerView(seat: 0, hand: hand, table: cards,
                   opponents: [.init(seat: 1, player: two[1], cardsInHand: opponentCards)],
                   stockCount: stock, captureCounts: (taken ?? [[], []]).map(\.count), captures: taken?[0] ?? [],
                   capturedBySide: taken ?? [], scope: [0, 0], scores: [0, 0],
                   turnSeat: turnSeat, phase: .playing, roundNumber: 1, configuration: table)
    }
    let kings = Suit.allCases.map { Card(.king, of: $0) }
    let views = [
        view(hand: [c(.seven, .cups), c(.four, .cups)], table: [c(.four), c(.three)]),
        view(hand: [c(.seven, .cups), c(.king)], table: [.settebello, c(.king, .cups), c(.two)]),
        view(hand: [c(.ace), c(.king)], table: [c(.ace, .cups)]),
        view(hand: [.settebello, c(.king), c(.six, .cups)], table: [c(.two)]),
        view(hand: [c(.ace, .swords), c(.knight, .swords)], table: [c(.four), c(.five)]),
        view(hand: [c(.ace, .swords), c(.knight, .swords)], table: [c(.four), c(.five)], taken: [kings, []]),
        view(hand: [c(.three, .cups)], table: [c(.three), c(.king), c(.six)], stock: 0, opponentCards: 0),
        view(hand: [c(.seven, .cups)], table: [c(.four), c(.three), c(.two)]),
        view(hand: [.settebello, c(.king, .swords)], table: [c(.two), c(.three)]),
        view(hand: [c(.three, .coins), c(.three, .clubs)], table: [], taken: nil),
        view(hand: [c(.knight, .cups)], table: [c(.four, .coins), c(.five, .coins), c(.four, .swords), c(.five, .swords)],
             taken: nil),
        view(hand: [c(.seven, .cups)], table: [c(.four)], turnSeat: 1),
        view(hand: [c(.three, .cups), c(.three, .coins)], table: [c(.three, .swords)],
             taken: [[c(.seven, .cups)], [c(.seven, .coins), c(.seven, .swords)]]),
    ]
    return views.map { Position(view: $0, other: $0, last: nil, deep: true) }
}

let botStrengths: [BotStrength] = [
    BotLevel.easy.strength, BotLevel.normal.strength, BotLevel.hard.strength,
    BotStrength.house(atStep: 2), BotStrength.house(atStep: 16, losing: 1),
    BotStrength(searches: true, follows: 0.75),
]

func positionJ(_ position: Position, index: Int) -> J {
    let view = position.view
    var fields: [(String, J)] = [("view", enc(view)), ("other", enc(position.other))]
    fields.append(("evaluate", .arr(Bot().evaluate(view).map {
        .obj([("move", enc($0.move)), ("score", .int($0.score))])
    })))
    fields.append(("automatic", opt(Rules.automaticMove(for: view)) { enc($0) }))

    var bots: [J] = []
    for (number, strength) in botStrengths.enumerated() where position.deep || !strength.searches {
        let seed = UInt64(index * 31 + number)
        var rng = SeededGenerator(seed: seed)
        let move = Bot(strength: strength).move(for: view, using: &rng)
        bots.append(.obj([("strength", strengthJ(strength)), ("seed", .u64(seed)), ("move", opt(move) { enc($0) }),
                          ("after", .u64(rng.next()))]))
    }
    fields.append(("bots", .arr(bots)))

    if position.deep {
        var rng = SeededGenerator(seed: UInt64(1_000 + index))
        let opinions = Search.opinions(for: view, using: &rng)
        fields.append(("opinions", opt(opinions) { list in
            .arr(list.map { .obj([("move", enc($0.move)), ("value", dbl($0.value))]) })
        }))
        fields.append(("opinionsAfter", .u64(rng.next())))
        fields.append(("worldCount", .int(Search.worldCount(for: view))))
    }

    fields.append(("coach", .arr(Coach.hand(view).map(counselJ))))
    if let last = position.last {
        fields.append(("reading", readingJ(Coach.reading(of: last.card, taking: last.captures, sweeps: last.sweeps, in: view))))
        fields.append(("otherReading", readingJ(Coach.reading(of: last.card, taking: last.captures, sweeps: last.sweeps,
                                                              in: position.other))))
    }
    fields.append(("selections", selectionsJ(view)))
    return .obj(fields)
}

/// Every gesture on every card of the hand, at every level of help.
func selectionsJ(_ view: PlayerView) -> J {
    var levels: [J] = []
    for assist in AssistLevel.allCases {
        let fresh = HandSelection(assist: assist, house: view.configuration.house)
        var cards: [J] = []
        for card in view.hand {
            var selected = fresh
            selected.select(card, on: view.table)
            var tapped = selected
            let tapInHand = tapped.tapInHand(card, in: view)
            var oneTap = fresh
            let tapToPlay = oneTap.tapToPlay(card, in: view)
            var flicked = fresh
            let flick = flicked.flick(card, in: view)
            var toggled = selected
            var toggles: [J] = []
            for tableCard in view.table {
                toggled.toggle(tableCard, on: view.table)
                toggles.append(selectionJ(toggled, view))
            }
            let completing = view.table.map { tableCard in
                opt(selected.completing(with: tableCard, in: view)) { selectionJ($0, view) }
            }
            var reselected = selected
            reselected.select(card, on: view.table)
            cards.append(.obj([
                ("card", enc(card)),
                ("selected", selectionJ(selected, view)),
                ("capturable", enc(ordered(selected.capturable(on: view.table)))),
                ("tapInHand", .arr([tapJ(tapInHand), selectionJ(tapped, view)])),
                ("tapToPlay", .arr([tapJ(tapToPlay), selectionJ(oneTap, view)])),
                ("flick", .arr([tapJ(flick), selectionJ(flicked, view)])),
                ("toggles", .arr(toggles)),
                ("completing", .arr(completing)),
                ("reselected", selectionJ(reselected, view)),
            ]))
        }
        let playsOnTap = view.hand.filter(fresh.playsOnTap(in: view, oneTap: true).contains)
        let playsOnSecondTap = view.hand.filter(fresh.playsOnTap(in: view, oneTap: false).contains)
        levels.append(.obj([("assist", .str(assist.rawValue)), ("cards", .arr(cards)),
                            ("playsOnTap", enc(playsOnTap)), ("playsOnSecondTap", enc(playsOnSecondTap))]))
    }
    return .arr(levels)
}

func positionsFixture() -> J {
    var all: [Position] = builtPositions()
    all += positions(config(2), seed: 31, every: 2, limit: 18)
    all += positions(config(3), seed: 32, every: 2, limit: 12)
    all += positions(config(4, teams: true), seed: 33, every: 3, limit: 10)
    all += positions(config(4), seed: 38, every: 3, limit: 6)
    all += positions(config(4, teams: true, house: [.scopone]), seed: 34, every: 5, limit: 6)
    all += positions(config(2, openHands: true), seed: 35, every: 2, limit: 10)
    all += positions(config(4, teams: true, openHands: true), seed: 39, every: 3, limit: 6)
    all += positions(config(2, house: [.reBello, .napola]), seed: 36, every: 2, limit: 10)
    all += positions(config(2, house: [.assoPigliaTutto]), seed: 37, every: 2, limit: 10)
    all += positions(config(3, primiera: .classic, house: [.napola]), seed: 40, every: 2, limit: 8)
    all += positions(config(2, house: [.cirulla]), seed: 41, every: 2, limit: 14)
    all += positions(config(4, teams: true, house: [.cirulla, .reBello]), seed: 42, every: 3, limit: 8)
    let started = Date()
    let out = J.arr(all.enumerated().map { positionJ($0.element, index: $0.offset) })
    print("  \(all.count) positions, \(String(format: "%.1f", Date().timeIntervalSince(started)))s")
    return out
}
