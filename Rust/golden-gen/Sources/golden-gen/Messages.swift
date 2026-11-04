import Foundation
@testable import ScopaCore

/// What crosses a table's socket: every `GameMessage` case, the `Envelope` around it and the
/// `Lobby` inside one, as `JSONEncoder` writes them; what older builds sent; and what Swift
/// refuses, which is an envelope a phone drops. Written for `scopa-wire`.
func messagesFixture() async -> J {
    var samples: [J] = []
    func sample<T: Encodable>(_ type: String, _ value: T) {
        samples.append(.obj([("type", .str(type)), ("swift", enc(value))]))
    }
    func legacy<T: Codable>(_ type: String, _ kind: T.Type, _ input: String) {
        let value = try! JSONDecoder().decode(kind, from: Data(input.utf8))
        samples.append(.obj([("type", .str(type)), ("input", .str(input)), ("swift", enc(value))]))
    }
    var refused: [J] = []
    func refuse<T: Codable>(_ type: String, _ kind: T.Type, _ input: String) {
        let decoded = (try? JSONDecoder().decode(kind, from: Data(input.utf8))) != nil
        precondition(!decoded, "Swift read \(input)")
        refused.append(.obj([("type", .str(type)), ("input", .str(input))]))
    }

    let ada = Player(id: PlayerID(rawValue: "gc:T1"), name: "Ada", mark: "sail", livery: "iride")
    let bea = Player(id: PlayerID(rawValue: "a_01J"), name: "Bea")
    let bot = Player(id: PlayerID(rawValue: "bot-2"), name: "Lucas", isBot: true)
    let caro = Player(id: PlayerID(rawValue: "a_02K"), name: "Caro", plays: Set(HouseRule.allCases))
    let three = Card(.three, of: .cups), seven = Card.settebello

    // A game to take a view, events and a record from.
    let table = config(2)
    let session = GameSession(configuration: table, rng: SeededGenerator(seed: 61))
    await session.startRound()
    let view = await session.state.view(forSeat: 1)
    var events: [GameEvent] = []
    while await !session.state.isFinished {
        let state = await session.state
        if state.phase != .playing { await session.startRound(); continue }
        events = try! await session.play(Rules.automaticMove(in: state)!)
    }
    let record = await session.record

    let full = Lobby(host: ada, players: [ada, bea, bot], teams: false, turnClock: .brisk, targetScore: 21,
                     primiera: .classic, ties: .shared, house: [.napola], gameID: "6F1C2A8E-0000-4000-8000-000000000001",
                     houseStep: 4, takesForfeits: true, leftEarly: bea.id)
    let plain = Lobby(host: ada)
    let genova = Lobby(host: caro, players: [caro, bot], targetScore: 51, house: [.cirulla, .reBello])

    for reaction in Reaction.allCases { sample("Reaction", reaction) }
    sample("Lobby", plain)
    sample("Lobby", full)
    sample("Lobby", genova)

    let messages: [GameMessage] = [
        .join(ada), .join(bot), .leave(bea.id), .play(Move(seat: 1, card: three)),
        .play(Move(seat: 0, card: seven, captures: [three, Card(.four, of: .clubs)])),
        .react(.bravo), .react(.confetti), .forfeit, .lobby(plain), .lobby(full), .joinRefused, .view(view),
        .events(events), .events([]), .rejected(.notYourTurn(expectedSeat: 2)), .rejected(.cardNotInHand),
        .playerLeft(bea.id), .reacted(player: ada.id, reaction: .fortuna), .record(record),
        .playerReturned(bea.id), .tableClosed, .join(caro), .lobby(genova),
        .events([.dealt, .declared(seat: 0, call: .quindici, cards: [three, seven, Card(.five, of: .cups)]),
                 .declared(seat: 1, call: .decino, cards: [three, three, .matta])]),
    ]
    for message in messages { sample("GameMessage", message) }
    for message in [GameMessage.join(ada), .forfeit, .reacted(player: bea.id, reaction: .no)] {
        sample("Envelope", Envelope(from: ada.id, message: message))
    }

    // A record past `Wire.plainLimit` goes compressed; the record beside it is what it unpacks to.
    let json = try! JSONEncoder().encode(record)
    let packed = try! (json as NSData).compressed(using: .zlib) as Data
    precondition(Wire.unpack(packed) == record)
    samples.append(.obj([("type", .str("Packed")), ("swift", enc(GameMessage.packedRecord(packed))),
                         ("record", enc(record))]))

    // Older builds, and newer ones: unknown reactions shrug, unknown house rules drop.
    legacy("Reaction", Reaction.self, #""wink""#)
    legacy("Lobby", Lobby.self, #"{"host":{"id":"a","name":"A"},"players":[{"id":"a","name":"A"}],"teams":false}"#)
    legacy("Lobby", Lobby.self,
           #"{"host":{"id":"a","name":"A"},"players":[{"id":"a","name":"A"}],"teams":true,"turnClock":"relaxed","targetScore":16,"house":["cirulla","reBello"],"gameID":null,"owner":"a","hosted":true}"#)
    legacy("GameMessage", GameMessage.self, #"{"react":{"_0":"wink"}}"#)
    legacy("GameMessage", GameMessage.self, #"{"forfeit":{}}"#)
    legacy("Envelope", Envelope.self, #"{"message":{"tableClosed":{}},"from":"srv","proto":2}"#)

    refuse("GameMessage", GameMessage.self, #"{"configure":{"_0":{}}}"#)
    refuse("GameMessage", GameMessage.self, #"{"forfeit":{},"tableClosed":{}}"#)
    refuse("GameMessage", GameMessage.self, #"{"leave":{}}"#)
    refuse("GameMessage", GameMessage.self, #"{"reacted":{"player":"a"}}"#)
    refuse("GameMessage", GameMessage.self, #""forfeit""#)
    refuse("Envelope", Envelope.self, #"{"message":{"forfeit":{}}}"#)
    refuse("Lobby", Lobby.self, #"{"host":{"id":"a","name":"A"},"teams":false}"#)
    refuse("Lobby", Lobby.self, #"{"host":{"id":"a","name":"A"},"players":[],"teams":false,"turnClock":"slow"}"#)

    return .obj([("samples", .arr(samples)), ("refused", .arr(refused))])
}
