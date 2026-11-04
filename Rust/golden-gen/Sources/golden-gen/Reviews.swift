import Foundation
@testable import ScopaCore

/// Every seat lays whenever it can and takes the smallest pile otherwise, as the Swift tests'
/// careless player does.
func careless(_ state: GameState) -> Move {
    let round = state.round!
    let hand = round.hands[round.turnSeat]
    let house = state.configuration.house
    if let lay = hand.first(where: { Rules.captureOptions(for: $0, on: round.table, house: house).isEmpty }) {
        return Move(seat: round.turnSeat, card: lay)
    }
    let card = hand[0]
    let take = Rules.captureOptions(for: card, on: round.table, house: house).min { $0.count < $1.count }!
    return Move(seat: round.turnSeat, card: card, captures: take)
}

/// A whole game on a session, dealt the way the review tests deal theirs.
func session(_ table: GameConfiguration, seed: UInt64, choose: (GameState) -> Move) async -> GameRecord {
    let session = GameSession(configuration: table, rng: SeededGenerator(seed: seed))
    while await !session.state.isFinished {
        await session.startRound()
        while await session.state.phase == .playing {
            _ = try! await session.play(choose(await session.state))
        }
    }
    return await session.record
}

func reviewJ(_ name: String, _ record: GameRecord) -> J {
    let started = Date()
    let review = Reviewer.review(record)
    let mine = Reviewer.review(record, seats: [0])
    var summaries: [J] = []
    for seat in record.configuration.players.indices {
        let rounds = Set(review.moves(forSeat: seat).map(\.round)).sorted()
        summaries.append(.obj([
            ("seat", .int(seat)), ("whole", summaryJ(review.summary(forSeat: seat))),
            ("rounds", .arr(rounds.map { .arr([.int($0), summaryJ(review.summary(forSeat: seat, round: $0))]) })),
        ]))
    }
    print("  review \(name): \(review.moves.count) moves, \(String(format: "%.1f", Date().timeIntervalSince(started)))s")
    return .obj([
        ("name", .str(name)), ("record", enc(record)), ("signature", .u64(record.signature)),
        ("moves", .arr(review.moves.map(moveReviewJ))), ("seatZero", .arr(mine.moves.map(moveReviewJ))),
        ("summaries", .arr(summaries)),
    ])
}

func reviewsFixture() async -> J {
    var out: [J] = []
    out.append(reviewJ("careless-two", await session(config(2), seed: 8, choose: careless)))
    out.append(reviewJ("auto-two", await session(config(2), seed: 11, choose: { Rules.automaticMove(in: $0)! })))
    var botRng = SeededGenerator(seed: 21)
    out.append(reviewJ("bot-two", await session(config(2), seed: 8) { state in
        Bot().move(for: state.view(forSeat: state.round!.turnSeat), using: &botRng)!
    }))
    var hardRng = SeededGenerator(seed: 4)
    out.append(reviewJ("hard-two", await session(config(2), seed: 6) { state in
        Bot(level: .hard).move(for: state.view(forSeat: state.round!.turnSeat), using: &hardRng)!
    }))
    out.append(reviewJ("careless-three", await session(config(3), seed: 9, choose: careless)))
    out.append(reviewJ("auto-four", await session(config(4, teams: true), seed: 10, choose: { Rules.automaticMove(in: $0)! })))
    var easyRng = SeededGenerator(seed: 33)
    out.append(reviewJ("easy-house", await session(config(2, house: [.reBello, .napola, .assoPigliaTutto]), seed: 14) { state in
        Bot(level: .easy).move(for: state.view(forSeat: state.round!.turnSeat), using: &easyRng)!
    }))
    out.append(reviewJ("careless-scopone", await session(config(4, teams: true, target: 5, house: [.scopone]), seed: 12,
                                                         choose: careless)))
    var cirullaRng = SeededGenerator(seed: 34)
    out.append(reviewJ("normal-cirulla", await session(config(2, target: 21, house: [.cirulla]), seed: 15) { state in
        Bot().move(for: state.view(forSeat: state.round!.turnSeat), using: &cirullaRng)!
    }))
    out.append(reviewJ("careless-cirulla", await session(config(3, target: 21, house: [.cirulla]), seed: 16,
                                                         choose: careless)))
    return .arr(out)
}

func dailyFixture() async -> J {
    let days = ["2026-09-08", "2026-09-09", "2026-10-29", "2027-01-01", "1999-12-31", ""]
    let decks: [J] = days.map { day in
        var rng = DailyDeal.generator(for: day)
        return .obj([("day", .str(day)), ("seed", .u64(DailyDeal.seed(for: day))),
                     ("deck", enc(Rules.shuffledDeck(using: &rng)))])
    }
    var games: [J] = []
    for day in ["2026-10-29", "2026-11-01"] {
        let players = [Player(id: PlayerID(rawValue: "me"), name: "Me"),
                       Player(id: PlayerID(rawValue: "bot-daily"), name: "Dealer", isBot: true)]
        let table = try! GameConfiguration(players: players, teams: false, targetScore: 11, turnClock: .off,
                                           primiera: .mostSevens)
        games.append(await gameJ("daily-\(day)", table, seed: DailyDeal.seed(for: day), seats: [normal, hard], maxRounds: 1))
    }
    return .obj([("days", .arr(decks)), ("games", .arr(games))])
}

func practiceFixture() async -> J {
    var out: [J] = []
    for rule in HouseRule.allCases {
        let deal = rule.practice
        let table = try! GameConfiguration(players: players(deal.seats), teams: deal.teams, targetScore: 1, house: [deal.rule])
        let session = GameSession(configuration: table)
        var batches = [await session.startRound(deck: deal.deck)]
        var played: [J] = []
        for move in deal.moves {
            played.append(.int(deal.played(in: await session.state.view(forSeat: 0))))
            batches.append(try! await session.play(move))
        }
        out.append(.obj([
            ("rule", .str(rule.rawValue)), ("seats", .int(deal.seats)), ("teams", .bool(deal.teams)),
            ("deck", enc(deal.deck)), ("moves", enc(deal.moves)), ("botMoves", enc(deal.botMoves)),
            ("batches", .arr(batches.map { enc($0) })), ("final", enc(await session.state)),
            ("record", enc(await session.record)), ("played", .arr(played)),
        ]))
    }
    return .arr(out)
}

func scatouchFixture() async -> J {
    var states: [J] = []
    let tables: [(GameConfiguration, UInt64, Int)] = [
        (config(2), 41, 0), (config(3), 42, 4), (config(4, teams: true), 43, 6),
        (config(4, teams: true, house: [.scopone]), 44, 3), (config(2), 45, 30),
    ]
    for (table, seed, moves) in tables {
        var rng = SeededGenerator(seed: seed)
        var (state, _) = Rules.startRound(GameState(configuration: table), using: &rng)
        for _ in 0..<moves where state.phase == .playing {
            state = try! Rules.apply(Rules.automaticMove(in: state)!, to: state).0
        }
        var swaps: [J] = []
        if let round = state.round, state.phase == .playing {
            let seat = round.turnSeat
            let tries: [(Card, Card)] = [
                (round.hands[seat].first!, round.stock.first ?? round.table.first!),
                (round.hands[seat].last!, round.stock.last ?? round.table.first!),
                (round.table.first ?? Deck.standard[0], round.stock.first ?? Deck.standard[1]),
                (round.hands[seat].first!, round.table.first ?? Deck.standard[2]),
            ]
            for (held, wanted) in tries {
                let result: J
                do { result = enc(try state.swapping(held, inHandOf: seat, for: wanted)) } catch {
                    result = .str("\(error)")
                }
                swaps.append(.obj([("held", enc(held)), ("seat", .int(seat)), ("wanted", enc(wanted)), ("result", result)]))
            }
        }
        states.append(.obj([("state", enc(state)), ("upcomingDeals", enc(state.upcomingDeals)), ("swaps", .arr(swaps))]))
    }

    // The Swift test's own scenario: a swap mid-round and the record still replays.
    let session = GameSession(configuration: config(3), rng: SeededGenerator(seed: 21))
    await session.startRound()
    for _ in 0..<4 { _ = try! await session.play(Rules.automaticMove(in: await session.state)!) }
    let before = await session.state
    let held = before.round!.hands[1][0], wanted = before.round!.stock.last!
    try! await session.swap(held, inHandOf: 1, for: wanted)
    for _ in 0..<7 { _ = try! await session.play(Rules.automaticMove(in: await session.state)!) }
    let record = await session.record
    let scenario = J.obj([
        ("held", enc(held)), ("wanted", enc(wanted)), ("record", enc(record)), ("final", enc(await session.state)),
        ("replays", .bool(record.replay().final == (await session.state))),
    ])
    return .obj([("states", .arr(states)), ("scenario", scenario)])
}
