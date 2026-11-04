import Foundation
@testable import ScopaCore

/// Who plays a seat in a generated game.
enum Seat {
    case auto
    case bot(BotStrength)
}

func seatJ(_ seat: Seat) -> J {
    switch seat {
    case .auto: .obj([("auto", .bool(true))])
    case .bot(let strength): strengthJ(strength)
    }
}

struct Played {
    let record: GameRecord
    let state: GameState
    let batches: [[GameEvent]]
}

/// A game played the way `HotSeatTable` plays one: the session shuffles from the seeded
/// generator, and the bots draw from a stream seeded off a copy of it.
func play(_ table: GameConfiguration, seed: UInt64, dealer: Int = 0, seats: [Seat], maxRounds: Int = 100) async -> Played {
    let rng = SeededGenerator(seed: seed)
    let session = GameSession(state: GameState(configuration: table, dealerSeat: dealer),
                              record: GameRecord(configuration: table, dealerSeat: dealer), rng: rng)
    var copy = rng
    var botRng = SeededGenerator(seed: copy.next())
    var batches: [[GameEvent]] = []
    var rounds = 0
    loop: while true {
        let state = await session.state
        switch state.phase {
        case .finished:
            break loop
        case .awaitingDeal, .roundOver:
            if rounds >= maxRounds { break loop }
            rounds += 1
            batches.append(await session.startRound())
        case .playing:
            let seat = state.round!.turnSeat
            let move: Move
            switch seats[seat] {
            case .auto: move = Rules.automaticMove(in: state)!
            case .bot(let strength): move = Bot(strength: strength).move(for: state.view(forSeat: seat), using: &botRng)!
            }
            batches.append(try! await session.play(move))
        }
    }
    return Played(record: await session.record, state: await session.state, batches: batches)
}

func gameJ(_ name: String, _ table: GameConfiguration, seed: UInt64, dealer: Int = 0, seats: [Seat],
           maxRounds: Int = 100) async -> J {
    let started = Date()
    let played = await play(table, seed: seed, dealer: dealer, seats: seats, maxRounds: maxRounds)
    print("  \(name): \(played.record.rounds.count) rounds, \(String(format: "%.1f", Date().timeIntervalSince(started)))s")
    return .obj([
        ("name", .str(name)), ("configuration", enc(table)), ("seed", .u64(seed)), ("dealerSeat", .int(dealer)),
        ("seats", .arr(seats.map(seatJ))), ("maxRounds", .int(maxRounds)),
        ("batches", .arr(played.batches.map { enc($0) })),
        ("digests", .arr(played.batches.map { digestJ(EventDigest($0)) })),
        ("record", enc(played.record)), ("final", enc(played.state)),
        ("signature", .u64(played.record.signature)),
        ("replays", .bool(played.record.replay().final == played.state)),
    ])
}

let easy = Seat.bot(BotLevel.easy.strength)
let normal = Seat.bot(BotLevel.normal.strength)
let hard = Seat.bot(BotLevel.hard.strength)

func house(_ step: Int, losing: Int = 0) -> Seat { .bot(BotStrength.house(atStep: step, losing: losing)) }

func gamesFixture() async -> J {
    let rich = [
        Player(id: PlayerID(rawValue: "gc:T1234"), name: "Ada \"la\" Rossa", isBot: false, mark: "rosa", partner: "gc:T9",
               honour: "2026-W40", cornice: "oro", companion: "gatto", livery: "smeraldo", flourish: "coriandoli",
               plays: Set(HouseRule.allCases)),
        Player(id: PlayerID(rawValue: "bot-1"), name: "Hugo", isBot: true),
    ]
    var games: [J] = []
    games.append(await gameJ("classic2-normal", config(2), seed: 1, seats: [normal, normal]))
    games.append(await gameJ("classic2-normal-dealer1", config(2), seed: 2, dealer: 1, seats: [normal, normal]))
    games.append(await gameJ("classic2-easy", config(2), seed: 3, seats: [easy, easy]))
    games.append(await gameJ("classic2-hard-normal", config(2), seed: 4, seats: [hard, normal]))
    games.append(await gameJ("classic-primiera-shared-ties", config(2, primiera: .classic, ties: .shared), seed: 5,
                             seats: [easy, hard]))
    games.append(await gameJ("three-mixed", config(3), seed: 6, seats: [easy, normal, hard]))
    games.append(await gameJ("four-teams", config(4, teams: true), seed: 7, seats: [normal, easy, normal, easy]))
    games.append(await gameJ("four-free-dealer2", config(4), seed: 8, dealer: 2, seats: [easy, normal, easy, normal]))
    games.append(await gameJ("four-teams-hard", config(4, teams: true, target: 5), seed: 9,
                             seats: [hard, normal, hard, normal]))
    games.append(await gameJ("scopone", config(4, teams: true, house: [.scopone]), seed: 10,
                             seats: [normal, easy, normal, easy]))
    games.append(await gameJ("scopone-hard", config(4, teams: true, target: 5, house: [.scopone]), seed: 11,
                             seats: [hard, normal, normal, normal]))
    games.append(await gameJ("re-bello", config(2, house: [.reBello]), seed: 12, seats: [normal, hard]))
    games.append(await gameJ("napola", config(2, house: [.napola]), seed: 13, seats: [easy, normal]))
    games.append(await gameJ("asso", config(2, house: [.assoPigliaTutto]), seed: 14, seats: [normal, normal]))
    games.append(await gameJ("asso-hard", config(2, house: [.assoPigliaTutto]), seed: 15, seats: [hard, easy]))
    games.append(await gameJ("three-all-house", config(3, house: [.reBello, .napola, .assoPigliaTutto]), seed: 16,
                             seats: [normal, hard, easy]))
    games.append(await gameJ("scopone-everything", config(4, teams: true, ties: .shared,
                                                           house: [.scopone, .napola, .assoPigliaTutto, .reBello]),
                             seed: 17, seats: [normal, easy, normal, house(9)]))
    games.append(await gameJ("rimonta-open", config(2, target: 7, headStart: [0, 3], openHands: true), seed: 18,
                             seats: [hard, normal]))
    games.append(await gameJ("open-four", config(4, teams: true, target: 5, openHands: true), seed: 19,
                             seats: [hard, easy, normal, easy]))
    games.append(await gameJ("una-mano", config(2, target: 1), seed: 20, seats: [normal, normal]))
    games.append(await gameJ("house-ladder", config(2), seed: 21, seats: [house(0), house(17)]))
    games.append(await gameJ("house-relief", config(2), seed: 22, seats: [house(14, losing: 2), house(6)]))
    games.append(await gameJ("sloppy-search", config(2), seed: 23,
                             seats: [.bot(BotStrength(searches: true, follows: 0.7)), normal]))
    games.append(await gameJ("sloppy-search-four", config(4), seed: 28,
                             seats: [.bot(BotStrength(searches: true, follows: 0.85)), normal, house(10), easy]))
    games.append(await gameJ("auto-51-two", config(2, target: 51), seed: 5, seats: [.auto, .auto]))
    games.append(await gameJ("auto-51-four", config(4, teams: true, target: 51), seed: 5,
                             seats: [.auto, .auto, .auto, .auto]))
    games.append(await gameJ("auto-three", config(3), seed: 9, seats: [.auto, .auto, .auto]))
    games.append(await gameJ("rich-players", config(2, clock: .brisk, players: rich), seed: 27, seats: [normal, easy]))
    games.append(await gameJ("max-seed", config(2), seed: .max, seats: [easy, normal]))
    games += await cirullaGames()
    return .arr(games)
}

/// Cirulla at every table size and level, and where it meets the rules it clashes with.
func cirullaGames() async -> [J] {
    var games: [J] = []
    games.append(await gameJ("cirulla", config(2, target: 51, house: [.cirulla]), seed: 41, seats: [normal, normal]))
    games.append(await gameJ("cirulla-dealer1", config(2, target: 31, house: [.cirulla]), seed: 42, dealer: 1,
                             seats: [easy, normal]))
    games.append(await gameJ("cirulla-hard", config(2, target: 31, house: [.cirulla]), seed: 43, seats: [hard, easy]))
    games.append(await gameJ("cirulla-three", config(3, target: 31, house: [.cirulla, .reBello]), seed: 44,
                             seats: [normal, hard, easy]))
    games.append(await gameJ("cirulla-four-teams", config(4, teams: true, target: 31, house: [.cirulla]), seed: 45,
                             seats: [hard, normal, easy, normal]))
    games.append(await gameJ("cirulla-auto", config(2, target: 51, house: [.cirulla]), seed: 46, seats: [.auto, .auto]))
    games.append(await gameJ("cirulla-asso", config(2, target: 31, house: [.cirulla, .assoPigliaTutto, .napola]),
                             seed: 47, seats: [normal, easy]))
    games.append(await gameJ("cirulla-scopone", config(4, teams: true, target: 21, house: [.cirulla, .scopone]),
                             seed: 48, seats: [normal, easy, normal, easy]))
    games.append(await gameJ("cirulla-house", config(2, target: 31, house: [.cirulla]), seed: 49,
                             seats: [house(12), .bot(BotStrength(searches: true, follows: 0.8))]))
    return games
}
