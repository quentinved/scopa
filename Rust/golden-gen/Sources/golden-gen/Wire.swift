import Foundation
@testable import ScopaCore

/// What `JSONEncoder` writes for every type the Rust side reads and writes, what it makes of
/// JSON from older builds, and what it refuses.
func wireFixture() async -> J {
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

    let seven = Card.settebello, three = Card(.three, of: .cups), king = Card(.king, of: .swords)
    sample("Card", seven)
    sample("Move", Move(seat: 1, card: three))
    sample("Move", Move(seat: 0, card: seven, captures: [three, Card(.four, of: .clubs)]))
    for error in [MoveError.notPlaying, .notYourTurn(expectedSeat: 2), .cardNotInHand, .captureNotOnTable,
                  .captureIsMandatory, .invalidCapture] { sample("MoveError", error) }

    let scores = [
        Scoring.score(captures: [[seven, three], [king]], scope: [1, 0]),
        Scoring.score(captures: [[seven, .reBello, Card(.ace, of: .coins), Card(.two, of: .coins), Card(.three, of: .coins)],
                                 [king], [three]], scope: [0, 2, 0], primiera: .mostSevens, ties: .shared,
                      house: [.reBello, .napola]),
        Scoring.score(captures: [[], []], scope: [0, 0], ties: .shared),
    ]
    for score in scores { sample("RoundScore", score) }
    for event in [GameEvent.dealt, .played(seat: 1, card: three), .captured(seat: 0, cards: [king, three]),
                  .captured(seat: 2, cards: []), .scopa(seat: 3), .leftoverSwept(side: 1, cards: [seven]),
                  .roundEnded(scores[1]), .gameEnded(winnerSide: 0),
                  .declared(seat: 1, call: .buona, cards: [three, .matta, Card(.ace, of: .swords)]),
                  .declared(seat: 0, call: .trenta, cards: [king, king, seven, three])] { sample("GameEvent", event) }
    for phase in [Phase.awaitingDeal, .playing, .roundOver(scores[0]), .finished(winnerSide: 1)] { sample("Phase", phase) }

    sample("Player", Player(id: PlayerID(rawValue: "a"), name: "A"))
    sample("Player", Player(id: PlayerID(rawValue: "bot-2"), name: "Lucas", isBot: true))
    sample("Player", Player(id: PlayerID(rawValue: "gc:T1"), name: "Ada", mark: "m", partner: "p", honour: "h",
                            cornice: "c", companion: "dog", livery: "l", flourish: "f"))
    sample("Player", Player(id: PlayerID(rawValue: "gc:T2"), name: "Bea", plays: Set(HouseRule.allCases)))
    sample("Player", Player(id: PlayerID(rawValue: "gc:T3"), name: "Caro", plays: []))

    let tables = [
        config(2),
        config(4, teams: true, target: 21, clock: .brisk, primiera: .classic, ties: .shared,
               house: [.scopone, .napola, .reBello, .assoPigliaTutto]),
        config(2, target: 7, clock: .relaxed, headStart: [0, 3], openHands: true),
        config(3, house: [.napola, .reBello]),
        config(2, target: 51, house: [.cirulla, .reBello]),
    ]
    for table in tables { sample("GameConfiguration", table) }

    // States and views at every phase of a game.
    for (table, seed) in [(config(2), UInt64(51)), (config(4, teams: true, openHands: true), 52),
                          (config(3, house: [.napola]), 53), (config(2, target: 21, house: [.cirulla]), 54)] {
        let session = GameSession(configuration: table, rng: SeededGenerator(seed: seed))
        var states = [await session.state]
        await session.startRound()
        var moves = 0
        while await !session.state.isFinished {
            let state = await session.state
            if state.phase != .playing {
                if case .roundOver = state.phase { states.append(state) }
                await session.startRound()
                continue
            }
            if moves == 5 || moves == 23 { states.append(state) }
            _ = try! await session.play(Rules.automaticMove(in: state)!)
            moves += 1
        }
        states.append(await session.state)
        for state in states {
            sample("GameState", state)
            for seat in table.players.indices { sample("PlayerView", state.view(forSeat: seat)) }
        }
        sample("GameRecord", await session.record)
    }

    var pad = ScorePad(sides: ["Anna", "Marco"], target: 5)
    var hand = ScorePad.Hand(sides: 2)
    hand.cards = 0
    hand.settebello = 1
    hand.scope = [1, 0]
    pad.add(hand)
    pad.add(ScorePad.Hand(sides: 2))
    sample("ScorePad", pad)
    sample("ScorePad", ScorePad(sides: ["A", "B", "C"]))
    sample("Standing", Ranking.standing(for: 420))
    sample("Standing", Ranking.standing(for: 5_000))

    // Older builds.
    legacy("Player", Player.self, #"{"id":"a","name":"A"}"#)
    legacy("Player", Player.self, #"{"id":"a","name":"A","isBot":false,"mark":"x"}"#)
    legacy("Player", Player.self, #"{"id":"a","name":"A","isBot":true,"flourish":null,"future":1}"#)
    let two = #"[{"id":"a","name":"A"},{"id":"b","name":"B"}]"#
    legacy("GameConfiguration", GameConfiguration.self, #"{"players":\#(two),"teams":false,"targetScore":11}"#)
    legacy("GameConfiguration", GameConfiguration.self,
           #"{"players":\#(two),"teams":false,"targetScore":11,"house":["reBello","cirulla"]}"#)
    legacy("GameConfiguration", GameConfiguration.self,
           #"{"players":\#(two),"teams":false,"targetScore":9,"turnClock":"brisk","primiera":"classic","ties":"shared","house":[],"headStart":[],"openHands":false}"#)
    legacy("RoundScore", RoundScore.self,
           #"{"points":[2,1],"categoryWinners":["cards",0,"coins",null,"settebello",1,"primiera",0],"scope":[0,0]}"#)
    legacy("RoundScore", RoundScore.self,
           #"{"points":[0,0],"categoryWinners":[],"scope":[0,0],"tallies":["cards",[0,0]]}"#)
    legacy("Phase", Phase.self, #"{"finished":{"winnerSide":1}}"#)
    legacy("GameEvent", GameEvent.self, #"{"dealt":{}}"#)
    legacy("Move", Move.self, #"{"seat":0,"card":{"suit":"cups","rank":3},"captures":[]}"#)
    legacy("ScorePad", ScorePad.self, #"{"sides":["A","B"],"target":11,"hands":[{"scope":[0,1],"cards":0}]}"#)
    let config2 = #"{"players":\#(two),"teams":false,"targetScore":11}"#
    legacy("GameState", GameState.self,
           #"{"configuration":\#(config2),"scores":[0,0],"roundNumber":0,"dealerSeat":0,"round":null,"phase":{"awaitingDeal":{}}}"#)
    legacy("PlayerView", PlayerView.self,
           #"{"seat":0,"hand":[{"suit":"coins","rank":7}],"table":[],"opponents":[{"seat":1,"player":{"id":"b","name":"B"},"cardsInHand":3}],"stockCount":30,"captureCounts":[0,0],"scope":[0,0],"scores":[1,2],"phase":{"playing":{}},"roundNumber":2,"configuration":\#(config2)}"#)

    refuse("GameConfiguration", GameConfiguration.self, #"{"players":\#(two),"teams":false,"targetScore":11,"turnClock":"slow"}"#)
    refuse("GameConfiguration", GameConfiguration.self, #"{"players":\#(two),"teams":false}"#)
    refuse("Card", Card.self, #"{"suit":"coins","rank":11}"#)
    refuse("Card", Card.self, #"{"suit":"hearts","rank":1}"#)
    refuse("Player", Player.self, #"{"id":"a"}"#)
    refuse("RoundScore", RoundScore.self, #"{"points":[0],"categoryWinners":["cards"],"scope":[0]}"#)
    refuse("RoundScore", RoundScore.self, #"{"points":[0],"categoryWinners":["hearts",1],"scope":[0]}"#)
    refuse("GameEvent", GameEvent.self, #"{"dealt":{},"scopa":{"seat":1}}"#)
    refuse("GameEvent", GameEvent.self, #"{"sweep":{"seat":1}}"#)
    refuse("Phase", Phase.self, #""playing""#)
    refuse("ScorePad", ScorePad.self, #"{"sides":["A","B"],"target":11}"#)

    return .obj([("samples", .arr(samples)), ("refused", .arr(refused))])
}
