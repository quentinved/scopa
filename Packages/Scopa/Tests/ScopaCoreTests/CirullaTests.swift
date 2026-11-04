import Foundation
import Testing
@testable import ScopaCore

private func c(_ rank: Rank, _ suit: Suit = .clubs) -> Card { Card(rank, of: suit) }

private func players(_ count: Int) -> [Player] {
    (0..<count).map { Player(id: .init(rawValue: "p\($0)"), name: "P\($0)") }
}

private func cirulla(seats: Int = 2, teams: Bool = false, also: Set<HouseRule> = []) throws -> GameConfiguration {
    try GameConfiguration(players: players(seats), teams: teams, targetScore: 51, house: also.union([.cirulla]))
}

/// A round in progress with seat 0 to play `hand` over `table`.
private func state(hand: [Card], table cards: [Card], stock: Int = 6,
                   house: Set<HouseRule> = [.cirulla]) throws -> GameState {
    var state = GameState(configuration: try GameConfiguration(players: players(2), house: house))
    state.round = Round(stock: Array(repeating: c(.king, .swords), count: stock), table: cards,
                        hands: [hand, [c(.king, .cups)]], captures: [[], []], scope: [0, 0],
                        turnSeat: 0, lastCaptureSide: nil)
    state.phase = .playing
    return state
}

private func options(_ card: Card, _ table: [Card]) -> [Set<Card>] {
    Rules.captureOptions(for: card, on: table, house: [.cirulla]).map(Set.init)
}

@Suite struct CirullaTakes {
    @Test func aCardTakesWhatMakesFifteenWithIt() {
        // A 5 and a king make fifteen; so do the 5, the 4 and the 6.
        let table = [c(.king, .swords), c(.four), c(.six, .cups)]
        #expect(Set(options(c(.five, .coins), table)) == [[c(.king, .swords)], [c(.four), c(.six, .cups)]])
    }

    @Test func aSumAndAFifteenAreBothThere() {
        // The 7 takes the 3 and 4 as ever, or the 8 for fifteen.
        let table = [c(.three), c(.four, .cups), c(.knave, .swords)]
        #expect(Set(options(c(.seven, .coins), table)) == [[c(.three), c(.four, .cups)], [c(.knave, .swords)]])
    }

    @Test func aCardOfItsOwnRankMustStillBeTaken() {
        // The king takes the king, not the 5 that makes fifteen with it.
        let table = [c(.king, .swords), c(.five), c(.five, .cups)]
        #expect(options(c(.king, .coins), table) == [[c(.king, .swords)]])
    }

    @Test func anAceSweepsATableWithNoAceOnIt() {
        let table = [c(.five), c(.knave, .cups), c(.three, .swords)]
        #expect(Rules.captureOptions(for: c(.ace), on: table, house: [.cirulla]) == [table])
        #expect(Rules.captureOptions(for: c(.ace), on: [], house: [.cirulla]).isEmpty)
    }

    @Test func anAceMeetingAnAceTakesItOrMakesFifteen() {
        let table = [c(.ace, .swords), c(.king), c(.four, .cups), c(.two)]
        // The ace alone, or fourteen's worth with it: the king and the 4.
        #expect(Set(options(c(.ace, .cups), table)) == [[c(.ace, .swords)], [c(.king), c(.four, .cups)]])
    }

    @Test func fifteensAreToldFromSumsAndSweeps() {
        #expect(Cirulla.isFifteen(playing: c(.five), taking: [c(.king)]))
        #expect(!Cirulla.isFifteen(playing: c(.seven), taking: [c(.three), c(.four)]))
        #expect(!Cirulla.isFifteen(playing: c(.ace), taking: [c(.king), c(.four)]), "an ace that met no ace swept")
        #expect(Cirulla.isFifteen(playing: c(.ace), taking: [c(.ace, .cups), c(.king), c(.three)]))
    }

    @Test func theAcesSweepIsAScopa() throws {
        let table = [c(.five), c(.king, .cups)]
        let before = try state(hand: [c(.ace), c(.two)], table: table)
        #expect(before.view(forSeat: 0).isScopa(playing: c(.ace), taking: table))
        let (after, events) = try Rules.apply(Move(seat: 0, card: c(.ace), captures: table), to: before)
        #expect(after.round?.scope == [1, 0])
        #expect(events.contains(.scopa(seat: 0)))
    }

    @Test func aFifteenThatClearsTheTableIsAScopa() throws {
        let before = try state(hand: [c(.five), c(.two)], table: [c(.king, .cups)])
        let (after, _) = try Rules.apply(Move(seat: 0, card: c(.five), captures: [c(.king, .cups)]), to: before)
        #expect(after.round?.scope == [1, 0])
    }

    @Test func cirullasAceGovernsWhereAssoPigliaTuttoIsOnToo() throws {
        let house: Set<HouseRule> = [.cirulla, .assoPigliaTutto]
        let table = [c(.ace, .swords), c(.king)]
        #expect(Rules.captureOptions(for: c(.ace), on: table, house: house) == [[c(.ace, .swords)]])
        #expect(house.sweepScores(playing: c(.ace)))
    }

    @Test func aClassicTableTakesAsItAlwaysDid() {
        let table = [c(.king, .swords), c(.four), c(.six, .cups)]
        #expect(Rules.captureOptions(for: c(.five, .coins), on: table).isEmpty)
    }
}

@Suite struct CirullaDeclarations {
    @Test func aHandOfNineOrLessIsABuona() {
        #expect(Cirulla.declaration(for: [c(.two), c(.three, .cups), c(.four)]) == .buona)
        #expect(Cirulla.declaration(for: [c(.two), c(.three, .cups), c(.five)]) == nil)
        #expect(Declaration.buona.scope == 3)
    }

    @Test func threeOfAKindIsADecinoEvenWhenItIsLowToo() {
        #expect(Cirulla.declaration(for: [c(.king), c(.king, .cups), c(.king, .swords)]) == .decino)
        #expect(Cirulla.declaration(for: [c(.two), c(.two, .cups), c(.two, .swords)]) == .decino)
        #expect(Declaration.decino.scope == 10)
    }

    @Test func theMattaIsWhateverHelps() {
        #expect(Cirulla.declaration(for: [.matta, c(.knight), c(.knight, .coins)]) == .decino)
        #expect(Cirulla.declaration(for: [.matta, c(.three), c(.five, .coins)]) == .buona, "an ace: 1 + 3 + 5")
        #expect(Cirulla.declaration(for: [.matta, c(.four), c(.five, .coins)]) == nil, "an ace still makes ten")
        // The seven of coins is a plain seven.
        #expect(Cirulla.declaration(for: [.matta, c(.two), c(.ace, .coins)]) == .buona)
        #expect(Cirulla.declaration(for: [.settebello, c(.two), c(.ace, .coins)]) == nil)
    }

    @Test func theDealersTableDeclaresFifteenOrThirty() {
        #expect(Cirulla.declaration(forTable: [c(.two), c(.three), c(.four), c(.six)]) == .quindici)
        #expect(Cirulla.declaration(forTable: [c(.king), c(.king, .cups), c(.five), c(.five, .cups)]) == .trenta)
        #expect(Cirulla.declaration(forTable: [c(.king), c(.king, .cups), c(.five), c(.six)]) == nil)
        // The matta makes up whatever is missing, thirty before fifteen.
        #expect(Cirulla.declaration(forTable: [.matta, c(.two), c(.three), c(.four)]) == .quindici)
        #expect(Cirulla.declaration(forTable: [.matta, c(.king), c(.king, .cups), c(.three)]) == .trenta)
        #expect(Cirulla.declaration(forTable: [.matta, c(.king), c(.king, .cups), c(.king, .swords)]) == nil)
    }
}

@Suite struct CirullaDeal {
    /// Seat 0 deals, so seat 1 plays first.
    private func dealt(table: [Card], hands: [[Card]], config: GameConfiguration? = nil) throws -> (GameState, [GameEvent]) {
        let rest = Deck.standard.filter { !(table + hands.joined()).contains($0) }.prefix(6)
        let deck = Deck.stacked(table: table, deals: [hands, [Array(rest.prefix(3)), Array(rest.suffix(3))]])
        return Rules.deal(deck, into: GameState(configuration: try config ?? cirulla()))
    }

    @Test func theDealerTakesATableOfFifteen() throws {
        let table = [c(.two), c(.three), c(.four), c(.six)]
        let (state, events) = try dealt(table: table, hands: [[c(.king), c(.king, .cups), c(.knave)],
                                                              [c(.seven, .coins), c(.six, .cups), c(.knight)]])
        let round = try #require(state.round)
        #expect(round.table.isEmpty)
        #expect(round.captures[0] == table)
        #expect(round.scope == [1, 0])
        #expect(round.lastCaptureSide == 0)
        #expect(events == [.dealt, .declared(seat: 0, call: .quindici, cards: table)])
    }

    @Test func handsAreDeclaredInTheOrderTheyPlay() throws {
        let mine = [c(.ace), c(.two, .cups), c(.three)]
        let theirs = [c(.six), c(.six, .cups), c(.six, .swords)]
        let (state, events) = try dealt(table: [c(.king), c(.knave, .cups), c(.seven, .swords), c(.four, .swords)],
                                        hands: [mine, theirs])
        #expect(state.round?.scope == [3, 10])
        #expect(events == [.dealt, .declared(seat: 1, call: .decino, cards: theirs),
                           .declared(seat: 0, call: .buona, cards: mine)])
    }

    @Test func aHandDealtMidRoundIsDeclaredToo() throws {
        let low = [c(.ace), c(.two, .cups), c(.four)]
        var state = GameState(configuration: try cirulla())
        state.round = Round(stock: [c(.king), c(.knight, .cups), c(.knave)] + low, table: [c(.king, .swords)],
                            hands: [[c(.two, .swords)], []], captures: [[], []], scope: [0, 0],
                            turnSeat: 0, lastCaptureSide: nil)
        state.phase = .playing
        let (after, events) = try Rules.apply(Move(seat: 0, card: c(.two, .swords)), to: state)
        #expect(after.round?.hands[0] == low)
        #expect(events.suffix(2) == [.dealt, .declared(seat: 0, call: .buona, cards: low)])
        #expect(after.round?.scope == [3, 0])
    }

    @Test func noTwoAcesAreDealtFaceUp() throws {
        let config = try cirulla()
        for seed in UInt64(1)...200 {
            var rng = SeededGenerator(seed: seed)
            let deck = Rules.shuffledDeck(for: config, using: &rng)
            #expect(deck.suffix(4).count { $0.rank == .ace } < 2)
        }
    }

    @Test func scoponeDealsNothingToDeclare() throws {
        let config = try cirulla(seats: 4, teams: true, also: [.scopone])
        var rng = SeededGenerator(seed: 4)
        let (state, events) = Rules.startRound(GameState(configuration: config), using: &rng)
        #expect(events == [.dealt])
        #expect(state.round?.scope == [0, 0])
    }

    @Test func aClassicTableDeclaresNothing() throws {
        let config = try GameConfiguration(players: players(2))
        let deck = Deck.stacked(table: [c(.two), c(.three), c(.four), c(.six)],
                                deals: [[[c(.ace), c(.two, .cups), c(.three)], [c(.six), c(.six, .cups), c(.six, .swords)]]])
        #expect(Rules.deal(deck, into: GameState(configuration: config)).1 == [.dealt])
    }
}

@Suite struct CirullaScoring {
    @Test func thePiccolaIsTheNapola() {
        let run = [c(.ace, .coins), c(.two, .coins), c(.three, .coins), c(.four, .coins)]
        let score = Scoring.score(captures: [run, [c(.two)]], scope: [0, 0], house: [.cirulla])
        #expect(score.points(for: .napola, side: 0) == 4)
        let both = Scoring.score(captures: [run, [c(.two)]], scope: [0, 0], house: [.cirulla, .napola])
        #expect(both.points == score.points, "counted once")
    }

    @Test func declaredScopeAreScoredAsScope() throws {
        var state = GameState(configuration: try cirulla())
        state.round = Round(stock: [], table: [], hands: [[c(.two)], []], captures: [[], [c(.three)]],
                            scope: [3, 10], turnSeat: 0, lastCaptureSide: 1)
        state.phase = .playing
        let (after, _) = try Rules.apply(Move(seat: 0, card: c(.two)), to: state)
        guard case .roundOver(let score) = after.phase else { Issue.record("round did not end"); return }
        #expect(score.scope == [3, 10])
        #expect(score.points[1] >= 10)
    }
}

@Suite struct CirullaAtTheTable {
    @Test func theDigestKeepsTheDeclarationsInOrder() {
        let mine = [c(.ace), c(.two, .cups), c(.three)]
        let digest = EventDigest([.dealt, .declared(seat: 1, call: .quindici, cards: [c(.five), c(.king)]),
                                  .declared(seat: 0, call: .buona, cards: mine)])
        #expect(digest.declarations.map(\.seat) == [1, 0])
        #expect(digest.declarations.map(\.call) == [.quindici, .buona])
        #expect(digest.declarations.last?.cards == mine)
        #expect(digest.startsARound && !digest.sweeps)
    }

    @Test func cirullaIsPlayedToFiftyOne() {
        #expect(HouseRule.cirulla.playedTo == 51)
        #expect(HouseRule.allCases.filter { $0.playedTo != nil } == [.cirulla])
        #expect(GameConfiguration.targetRange.contains(51))
    }
}

@Suite struct CirullaPicking {
    @Test func cirullaTakesOffWhatClashesWithIt() {
        let rules: Set<HouseRule> = [.scopone, .napola, .assoPigliaTutto, .reBello]
        #expect(rules.picking(.cirulla) == [.cirulla, .reBello])
        #expect(Set<HouseRule>([.cirulla, .reBello]).picking(.scopone) == [.scopone, .reBello])
        #expect(Set<HouseRule>([.cirulla]).picking(.reBello) == [.cirulla, .reBello])
        #expect(HouseRule.cirulla.includes == [.napola])
    }
}

@Suite struct CirullaOnTheWire {
    @Test func aDeclarationRoundTrips() throws {
        let event = GameEvent.declared(seat: 1, call: .decino, cards: [c(.six), c(.six, .cups), .matta])
        #expect(try JSONDecoder().decode(GameEvent.self, from: JSONEncoder().encode(event)) == event)
    }

    @Test func aPlayerSaysWhatTheirBuildPlays() throws {
        let player = Player(id: .init(rawValue: "a"), name: "A", plays: Set(HouseRule.allCases))
        let back = try JSONDecoder().decode(Player.self, from: JSONEncoder().encode(player))
        #expect(back.plays == Set(HouseRule.allCases))
        #expect(back.canPlay([.cirulla, .reBello]))
    }

    @Test func anOlderBuildPlaysOnlyTheFirstFour() throws {
        let old = try JSONDecoder().decode(Player.self, from: Data(#"{"id":"a","name":"A"}"#.utf8))
        #expect(old.plays == nil)
        #expect(old.canPlay(HouseRule.original))
        #expect(!old.canPlay([.cirulla]))
        #expect(Player(id: .init(rawValue: "b"), name: "B", isBot: true).canPlay([.cirulla]))
        // A player who never says leaves nothing on the wire.
        #expect(!String(decoding: try JSONEncoder().encode(old), as: UTF8.self).contains("plays"))
    }

    @Test func aRuleFromALaterBuildIsNotOneThisBuildPlays() throws {
        let later = try JSONDecoder().decode(Player.self, from: Data(#"{"id":"a","name":"A","plays":["cirulla","briscola"]}"#.utf8))
        #expect(later.plays == [.cirulla])
    }

    @Test func aLobbyWithAnOlderGuestCannotDealCirulla() {
        let host = Player(id: .init(rawValue: "h"), name: "H")
        let old = Player(id: .init(rawValue: "o"), name: "O")
        var lobby = Lobby(host: host, players: [host, old], house: [.cirulla])
        #expect(!lobby.canStart)
        #expect(lobby.whoCannotPlay([.cirulla]) == [old])
        lobby.players[1].plays = Set(HouseRule.allCases)
        #expect(lobby.canStart)
    }
}

@Suite struct CirullaBots {
    @Test(arguments: [(2, false), (3, false), (4, true)])
    func everyLevelPlaysLegallyToTheEnd(_ table: (seats: Int, teams: Bool)) throws {
        let config = try cirulla(seats: table.seats, teams: table.teams)
        for (index, level) in BotLevel.allCases.enumerated() {
            var rng = SeededGenerator(seed: UInt64(index + 1))
            var (state, _) = Rules.startRound(GameState(configuration: config), using: &rng)
            while state.phase == .playing {
                let seat = try #require(state.round?.turnSeat)
                let move = try #require(Bot(level: level).move(for: state.view(forSeat: seat), using: &rng))
                (state, _) = try Rules.apply(move, to: state)
            }
            #expect(state.round?.captures.map(\.count).reduce(0, +) == 40)
        }
    }

    @Test func theCoachNamesAFifteen() throws {
        let view = try state(hand: [c(.five), c(.two, .cups)], table: [c(.king, .cups), c(.three, .swords)])
            .view(forSeat: 0)
        let five = try #require(Coach.counsel(for: c(.five), in: view))
        #expect(five.captures == [c(.king, .cups)])
        #expect(five.reasons.contains(.makesFifteen))
    }

    @Test func theBotTakesTheFifteenThatSweeps() throws {
        let view = try state(hand: [c(.five), c(.king, .swords)], table: [c(.six, .cups), c(.four, .swords)])
            .view(forSeat: 0)
        var rng = SeededGenerator(seed: 2)
        let move = Bot(level: .normal).move(for: view, using: &rng)
        #expect(move?.card == c(.five))
        #expect(Set(move?.captures ?? []) == [c(.six, .cups), c(.four, .swords)])
    }
}

@Suite struct CirullaPractice {
    @Test func theHandDeclaresSweepsAndMakesFifteen() async throws {
        let deal = HouseRule.cirulla.practice
        let config = try GameConfiguration(players: players(2), targetScore: 1, house: [.cirulla])
        let session = GameSession(configuration: config)
        var events = await session.startRound(deck: deal.deck)
        #expect(events.contains { if case .declared(0, .buona, _) = $0 { true } else { false } })
        for move in deal.moves { events += try await session.play(move) }
        #expect(events.count { if case .scopa(0) = $0 { true } else { false } } == 2)
        #expect(Cirulla.isFifteen(playing: deal.moves[3].card, taking: deal.moves[3].captures))
        #expect(await session.state.phase == .finished(winnerSide: 0))
    }
}
