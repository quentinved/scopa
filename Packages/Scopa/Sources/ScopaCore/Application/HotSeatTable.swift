/// One phone on the table. A seat is either a person taking the phone when their turn comes
/// or a bot, mixed freely, so two friends can share a table with a third hand dealt to the
/// machine. A driving adapter over `GameSession`, emitting the same `TableUpdate` stream as
/// the networked host and guest.
public actor HotSeatTable {
    public let updates: AsyncStream<TableUpdate>

    private let session: GameSession
    private let continuation: AsyncStream<TableUpdate>.Continuation
    /// Seats played by the machine.
    private let bots: Set<Int>
    private let bot: Bot
    /// How long a bot waits before playing, so its move can be watched rather than found
    /// already made. Zero in tests.
    ///
    /// It has to outlast the screen's capture animation, which plays a take out card by
    /// card and runs about two and a quarter seconds. A bot playing into that lands its
    /// card while the last one is still in the air.
    private let pace: Duration
    /// The wait after a move that took nothing, which is a much shorter piece of screen
    /// business: the card crosses, is held up to be read, and sits down. Waiting out the
    /// full pace after one of those is the table doing nothing at all.
    private var quickPace: Duration { pace * 3 / 5 }
    /// Whether the move just published took cards, which is what decides between the two.
    private var lastMoveTook = false
    /// Set while a fresh hand is still landing on the table, so the bot about to play waits
    /// out `dealPace` instead of `pace` and the three cards can be watched arriving.
    private var handIsLanding = false
    /// Set when that hand was dealt by the move that emptied the last one. See `refillPace`.
    private var handFollowsAMove = false
    private var rng: any RandomNumberGenerator & Sendable
    /// The seat whose cards are on screen. It follows the turn between people and stays put
    /// while a bot plays, because a bot's view would put its hand face up on the phone.
    private var shownSeat: Int
    private var isThinking = false
    private var isStopped = false
    /// See `holdBots(for:)`. A sleep the bots wait out, cancelled by a release.
    private var hold: Task<Void, Never>?
    /// Moves the bots make before thinking for themselves, in order. See `deal(stacked:botMoves:)`.
    private var botScript: [Move] = []
    /// Bot seats whose moves are handed in from outside instead of thought up. See `steer(_:)`.
    private var steered: Set<Int> = []
    /// A steered seat let off to think for itself, for one turn. See `letSteeredSeatPlay()`.
    private var freedSeat: Int?

    public init(
        configuration: GameConfiguration,
        bots: Set<Int> = [],
        strength: BotStrength = BotLevel.default.strength,
        pace: Duration = .milliseconds(2500),
        rng: any RandomNumberGenerator & Sendable = SeededGenerator(seed: UInt64.random(in: .min ... .max))
    ) {
        session = GameSession(configuration: configuration, rng: rng)
        self.bots = bots
        self.bot = Bot(strength: strength)
        self.pace = pace
        self.rng = Self.botStream(from: rng)
        self.shownSeat = (0..<configuration.seatCount).first { !bots.contains($0) } ?? 0
        (updates, continuation) = UpdateStream.make()
    }

    /// A table put back the way it was, after the app was closed mid-game and reopened.
    /// Nothing is published until `resume()` is called.
    public init(
        snapshot: Snapshot,
        bots: Set<Int> = [],
        strength: BotStrength = BotLevel.default.strength,
        pace: Duration = .milliseconds(2500),
        rng: any RandomNumberGenerator & Sendable = SeededGenerator(seed: UInt64.random(in: .min ... .max))
    ) {
        session = GameSession(state: snapshot.state, record: snapshot.record, rng: rng)
        self.bots = bots
        self.bot = Bot(strength: strength)
        self.pace = pace
        self.rng = Self.botStream(from: rng)
        self.shownSeat = (0..<snapshot.state.configuration.seatCount).first { !bots.contains($0) } ?? 0
        (updates, continuation) = UpdateStream.make()
    }

    /// The generator is a value, so the session holds a copy of it. The bots draw from a
    /// stream seeded off it instead: the same copy would have them replay the shuffle's
    /// numbers, and a searching bot would sample its guesses with the deck's own draws.
    /// Still derived from the seed, so a daily deal plays the same on every phone.
    private static func botStream(from rng: any RandomNumberGenerator & Sendable) -> SeededGenerator {
        var rng = rng
        return SeededGenerator(seed: rng.next())
    }

    public var state: GameState { get async { await session.state } }

    /// Everything needed to set this table up again later: the game as it stands and the
    /// record of how it got there. Small enough to write to disk after every move.
    public struct Snapshot: Hashable, Codable, Sendable {
        public let state: GameState
        public let record: GameRecord

        public init(state: GameState, record: GameRecord) {
            self.state = state
            self.record = record
        }
    }

    public var snapshot: Snapshot {
        get async { Snapshot(state: await session.state, record: await session.record) }
    }

    /// Shows the table as it stands and, if a bot was on the move when the game was put
    /// down, lets it play. The counterpart of `deal()` for a table built from a snapshot.
    public func resume() async {
        await publish([])
        await letBotsPlay()
    }

    /// The wait after a deal: half again as long as an ordinary move, so three cards have
    /// time to arrive and settle before the table moves on. Scaled from `pace` rather than
    /// fixed, so a table paced at zero still runs flat out.
    private var dealPace: Duration { pace + pace / 2 }

    /// What a hand dealt by the move that emptied the last one adds to that move's own
    /// wait. The screen lets the last card land before it shows the new hand and its banner,
    /// so a bot leading straight away would play under the banner.
    private var refillPace: Duration { pace * 4 / 5 }

    /// Deals the first round, or the next one after a scoreboard pause.
    public func deal() async {
        await publish(session.startRound())
        await letBotsPlay()
    }

    /// Deals a round laid out in advance and has the bots play `botMoves` in turn, for a
    /// practice table where every move is part of the lesson. A scripted move the rules
    /// refuse ends the script, and the bots think for themselves from there.
    public func deal(stacked deck: [Card], botMoves: [Move]) async {
        botScript = botMoves
        await publish(session.startRound(deck: deck))
        await letBotsPlay()
    }

    public func play(_ card: Card, capturing captures: [Card] = []) async throws(MoveError) {
        guard let seat = await session.state.round?.turnSeat else { throw .notPlaying }
        let events: [GameEvent]
        do {
            events = try await session.play(Move(seat: seat, card: card, captures: captures))
        } catch {
            // A refusal here never crossed a transport, so nothing else would ever report it
            // and the tap would look like it did nothing at all.
            continuation.yield(.rejected(error))
            throw error
        }
        await publish(events)
        await letBotsPlay()
    }

    /// Plays the best available move for the seat that ran out of time.
    /// Plays the best move for `seat` when its clock runs out. Nothing if the turn has
    /// moved on meanwhile: a tap landing with the clock would otherwise have the table play
    /// the next seat's move too.
    public func playAutomatically(for seat: Int) async {
        let current = await session.state
        guard current.round?.turnSeat == seat, let move = Rules.automaticMove(in: current) else { return }
        if let events = try? await session.play(move) { await publish(events) }
        await letBotsPlay()
    }

    public func stop() {
        isStopped = true
        hold?.cancel()
        continuation.finish()
    }

    /// Holds the bots back while the screen has something up the player must see first,
    /// such as what a ranked game pays. A deadline rather than a flag, so a release that never
    /// comes cannot stall the table for good.
    public func holdBots(for duration: Duration) {
        hold?.cancel()
        hold = Task { try? await Task.sleep(for: duration) }
    }

    public func releaseBots() {
        hold?.cancel()
        hold = nil
    }

    // MARK: Scatouch

    /// Bot seats that wait for their move to come in through `play` rather than thinking, for
    /// the quick game's god mode. Local only, like everything on this table.
    public func steer(_ seats: Set<Int>) async {
        steered = seats.intersection(bots)
        await letBotsPlay()
    }

    /// The steered seat on the move thinks for itself, this turn only.
    public func letSteeredSeatPlay() async {
        guard let seat = await session.state.round?.turnSeat, steered.contains(seat) else { return }
        freedSeat = seat
        await letBotsPlay()
    }

    /// Trades a card in a person's hand for one still in the stock, and shows the table again.
    public func swap(_ held: Card, inHandOf seat: Int, for wanted: Card) async throws(SwapError) {
        guard !bots.contains(seat) else { throw .cardNotInHand }
        try await session.swap(held, inHandOf: seat, for: wanted)
        await publish([])
    }

    // MARK: Bots

    /// Plays every bot seat in turn until the cards come back round to a person, or the
    /// round ends. Only ever one of these runs: the pause between moves is a suspension
    /// point, and a second pass started there would deal the same seat two cards.
    private func letBotsPlay() async {
        guard !isThinking else { return }
        isThinking = true
        defer { isThinking = false }

        while !isStopped, let waiting = await seatWaitingOnABot() {
            // A seat let off by hand has had its table watched already, so it barely waits.
            let moved = lastMoveTook ? pace : quickPace
            let paced = handIsLanding ? (handFollowsAMove ? moved + refillPace : dealPace) : moved
            let wait = freedSeat == waiting ? pace / 5 : paced
            handIsLanding = false
            handFollowsAMove = false
            try? await Task.sleep(for: wait)
            await waitOutHold()
            guard !isStopped, await seatWaitingOnABot() == waiting else { return }
            if freedSeat == waiting { freedSeat = nil }
            guard let move = await move(for: waiting),
                  let events = try? await session.play(move)
            else { return }
            await publish(events)
        }
    }

    /// The scripted move when the script has one for this seat, otherwise the bot's own.
    private func move(for seat: Int) async -> Move? {
        let state = await session.state
        if let next = botScript.first, next.seat == seat {
            botScript.removeFirst()
            if (try? Rules.validate(next, in: state)) != nil { return next }
            botScript = []
        }
        return bot.move(for: state.view(forSeat: seat, showingHands: bot.strength.seesHands), using: &rng)
    }

    /// Slept out rather than polled: a release cancels the sleep, so the bot still goes
    /// straight away. A hold made longer while waiting is waited out too.
    private func waitOutHold() async {
        while !isStopped, let current = hold {
            await current.value
            if hold == current { hold = nil }
        }
    }

    /// The seat the table is waiting on, when a bot is sitting in it.
    private func seatWaitingOnABot() async -> Int? {
        let state = await session.state
        guard state.phase == .playing, let seat = state.round?.turnSeat, bots.contains(seat),
              !steered.contains(seat) || freedSeat == seat else { return nil }
        return seat
    }

    // MARK: Plumbing

    /// The phone shows the seat about to play, unless a bot is about to play, in which case
    /// it keeps showing whoever passed it last.
    private func publish(_ events: [GameEvent]) async {
        // Only the move straight after a deal waits for it: a person playing first has
        // already watched the hand land.
        handIsLanding = events.contains(.dealt)
        handFollowsAMove = handIsLanding && events.contains { if case .played = $0 { true } else { false } }
        lastMoveTook = events.contains { if case .captured = $0 { true } else { false } }
        let state = await session.state
        if let seat = state.round?.turnSeat, !bots.contains(seat) { shownSeat = seat }
        continuation.yield(.view(state.view(forSeat: shownSeat)))
        if !events.isEmpty { continuation.yield(.events(events)) }
        // The end of a round as well as of the game: a one-round table like the daily deal
        // ends there, and wants reading back like any other.
        if state.round != nil, state.phase != .playing { continuation.yield(.record(await session.record)) }
    }
}
