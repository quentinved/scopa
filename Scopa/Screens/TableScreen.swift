import SwiftUI
import ScopaCore
import ScopaRewards

/// The game itself. Tap a card in hand, then confirm the take.
struct TableScreen: View {
    let store: TableStore
    let ads: AdsStore
    let purse: PurseStore

    @State private var selection = HandSelection()
    @Environment(\.locale) private var locale
    @State private var showsScopa = false
    /// A take worth a plate: the seven of coins, or a house rule's moment. A sweep's own
    /// rides above its band instead: see `scopaPrize`.
    @State private var highlight: HighlightMoment?
    @State private var showsDeal = false
    @State private var dealtHand = 1
    /// What each side took in the hand just played, told on the deal banner.
    @State private var lastHandTaken: [HandTake] = []
    /// Each side's pile when the last hand was dealt, and the round it was dealt in.
    @State private var pilesAtDeal: (round: Int, counts: [Int]) = (0, [])
    /// What a ranked table is worth, over the opening deal. Nil on every other table, and
    /// on a ranked one until the ladder has said where the other chairs stand.
    @State private var stakes: RankedStakes.Odds?
    /// Said once per table: a second round is not a second game, and the price of the
    /// game has not changed since the first deal.
    @State private var stakesTold = false
    /// From the moment the stakes are on their way until they are put away: the cloth takes
    /// no cards and the bots wait, so nobody plays before the game has been priced.
    @State private var holdsForStakes = false
    /// Where each table card sits, for finding the one under a dragged card. A box rather
    /// than state: the frames move on every frame of a table animation, and writing one
    /// must not redraw the table.
    /// Set while a drag is what picked the card up, so a touch that goes nowhere can tell
    /// a first tap from a second. See `dropHand`.
    @State private var liftedByDrag = false
    /// When the card in hand was last picked up, so only a quick second tap plays it. See `tapHand`.
    @State private var pickedAt: Date?
    /// When one tap last played a card, so the second half of a double tap made from habit
    /// is not taken for a tap of its own. See `playsOnFirstTap`.
    @State private var playedAt: Date?
    /// The card a tap last put back down, and when, so a quick tap after it plays it. See `tapHand`.
    @State private var putDownAt: (card: Card, time: Date)?
    /// On the way out of a finished game. A second tap on the way out counted the game
    /// twice and left the table under the ad the first tap had put up.
    @State private var isLeaving = false
    /// What takes the sweep or the deal banner down. Replaced, never stacked: two sweeps
    /// inside two seconds cut the second banner short.
    @State private var scopaTimer: Task<Void, Never>?
    @State private var dealTimer: Task<Void, Never>?
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var tableFrames = FrameBox()
    /// Where each card in your own hand sits, for the same reason: a card you lay down
    /// flies out of the slot it was in rather than appearing on the cloth.
    @State private var handFrames = FrameBox()
    /// Where the cloth and every player are on screen, so a capture can start in the
    /// right place and fly to the right person.
    @State private var anchors = TableAnchors()
    /// The cards currently in the air, on their way to whoever took them.
    @State private var flight: CardFlight?
    /// The round's last cards, held where they lay while the play that ended the round
    /// finishes crossing the cloth. See `follow(_:with:)` and `CardHoldLayer`.
    @State private var held: [CardFlight.Placed] = []
    /// The round is over but its last cards are still flying. The summary waits for them.
    @State private var holdsSummary = false
    /// The deal whose hand is on screen. A hand dealt again is a deal past it until let in:
    /// see `holdsHand`.
    @State private var shownDeal: DealMark?
    /// A held deal whose move has been seen, so the wait is now for that move to land.
    @State private var flownDeal: DealMark?
    /// The last summary announced. See `announce`.
    @State private var announced: Announced?
    /// Whether the game that just ended earned a pack, for the line under the summary.
    @State private var earnedPack = false
    /// What the game that just ended did to the run against the bots, for its line on the
    /// summary. Nil at any other table.
    @State private var botRunChange: BotRun.Change?
    /// What the game that just ended was worth in experience, for the summary.
    @State private var gainedExperience: Experience.Gain?
    /// News from the game that just ended, held back until the summary has told who won:
    /// a level reached says how the game went before the headline does.
    @State private var pendingToasts: [Toast] = []
    @Environment(Toaster.self) private var toaster
    /// The summary on screen has finished counting the round out, so the totals in the
    /// strip behind it can stop holding back. See `stripScore`.
    @State private var summaryToldIt = false
    @State private var hovered: Card?
    @State private var deadline: Date?
    /// Who swept, on the banner. Empty when it was you.
    @State private var scopaBy = ""
    /// The flourish of whoever swept: yours, or the one their seat carries to the table.
    @State private var scopaFlourish = Flourish.stendardo
    /// What else the sweep took, on its plate above the band.
    @State private var scopaPrize: TableHighlight?
    /// The top of the last move's row, on screen. In portrait a sweep's prize goes above
    /// it, so the tag and the cards fanned out on the cloth below stay in sight.
    @State private var lastMoveTop: CGFloat?
    /// The last move anyone made, kept in the corner of the cloth until the next one. The
    /// move itself is played out by the cards: see `CardFlight`.
    @State private var lastMove: TableStore.Play?
    /// A card laid down whose place the cloth holds while the flight carries it in. Laid
    /// out but not drawn, so the same card is never on screen twice at once.
    @State private var settling: Card?
    /// What the coach made of that move, worked out as it landed: the table has moved on
    /// by the time the reading fades, and one taken later would be of another table.
    @State private var reading: Coach.Reading?
    /// Your own take, counted up beside the pile.
    @State private var pilePop: PilePop?
    /// The pile, opened: what has been taken so far and what it is worth.
    @State private var showsPile = false
    @State private var showsReactions = false
    @State private var showsRules = false
    @State private var showsReview = false
    /// What the finished game paid. Empty until it has been settled, and empty for good if
    /// this game was already settled once: the ledger will not pay for it twice.
    @State private var earnings: [PayoutLine] = []
    /// The opt-in ad on the last summary is out, or has paid. Once per game: the ledger
    /// would refuse a second payment anyway.
    @State private var isDoubling = false
    @State private var doubled = false
    /// The last tap on the doubling found no video to show.
    @State private var noVideo = false
    /// The offer to carry on the run a ranked loss broke, while it is up. See `KeepRunCard`.
    @State private var runOffer: KeepRunCard.Phase?
    @State private var runOffered: Ladder.RankAnswer.KeepableRun?
    /// The ranked game whose run a video carried on, so its verdict says the run was kept.
    @State private var keptRunFor: String?
    /// A run of doubled games is being bought on the last summary, or was: bought there,
    /// it doubled this game too. See `boostOffer`.
    @State private var isBuyingBoost = false
    @State private var boughtBoost = false
    /// Asked before leaving a table with a stake on it, because the stake stays behind.
    @State private var confirmsLeave = false
    /// When the X was tapped. A ranked game's first two minutes are judged from it, so the
    /// dialog's word holds however long it stays up.
    @State private var leaveAskedAt: Date?
    /// The seat the phone is being handed to, on a table shared between people. While it
    /// is set, a curtain hides the cards until that player says the phone is theirs.
    @State private var curtainSeat: Int?
    /// Where your animal has been sent on the cloth, in the table's space. `nil` is its
    /// square in the status row. See `RoamingCompanion`.
    @State private var companionSpot: CGPoint?
    /// That square, in the same space.
    @State private var companionHome: CGPoint?

    @Environment(\.verticalSizeClass) private var heightClass
    @Environment(\.horizontalSizeClass) private var widthClass
    /// The screen's own shape, handed down from the root: an iPad is `.regular` both ways
    /// round, so the size classes alone cannot tell it on its side from upright.
    @Environment(\.screenSize) private var screenSize
    /// The cloth in play, so the clock and the disabled action bar are shaded with it.
    @Environment(\.tableFelt) private var felt
    private var stage: Stage { Stage(heightClass, size: screenSize) }
    /// One factor over every point size on the cloth: 1 on a phone, more on an iPad.
    private var lift: CGFloat { Stage.lift(widthClass, heightClass) }

    private static let tableSpace = "table"

    /// How long the coach's word on somebody else's move stays in the strip. Long enough
    /// to read while the cards it is about are still crossing the cloth.
    private static let readingDuration: Duration = .seconds(2.8)

    private var view: PlayerView? { store.view }

    /// Every hand was just dealt again, but the move that emptied them is still crossing the
    /// cloth. Your new cards wait for it to land, as the banner that brings them does, and so
    /// does the turn they bring: "Your turn" over an empty hand read as cards gone missing.
    ///
    /// Read off the view rather than set when the move arrives. Online the move trails its
    /// view, and the new hand came up in between, then went again for the flight.
    private var holdsHand: Bool {
        guard let view, let shownDeal else { return false }
        return DealMark(view).follows(shownDeal)
    }

    /// The deal being held back, which keys the wait that lets it in.
    private var heldDeal: DealMark? { holdsHand ? view.map(DealMark.init) : nil }

    /// Your turn as the screen tells it, which waits for the hand that brings it.
    private func turnIsShown(_ view: PlayerView) -> Bool { view.isMyTurn && !holdsHand }

    /// The seat the table is shown waiting on. While the hand that brings your turn is held,
    /// the move that dealt it is still on the cloth, so the turn stays with whoever made it:
    /// the seat before yours, since play only ever passes on to the next.
    private func shownTurnSeat(_ view: PlayerView) -> Int? {
        guard view.isMyTurn, holdsHand else { return view.turnSeat }
        let count = view.configuration.seatCount
        return (view.seat + count - 1) % count
    }

    /// The colour of one chair, counted from this phone's own so yours is the terracotta of
    /// "Your turn" and nobody else's is. In teams it is the side's colour rather than the
    /// seat's, so the face across from you reads as yours. See `Palette.seat(_:teams:)`.
    private func seatTint(_ seat: Int) -> Color {
        guard let view else { return Palette.seat(seat) }
        return Palette.seat(seat, teams: view.configuration.teams, home: store.homeSeat)
    }

    /// Changes on a fresh hand and on every turn. Only the debug flag that picks a card
    /// for you uses it, and it is a string so the type checker has nothing to work out.
    private var handAndTurn: String {
        guard let view else { return "" }
        return view.hand.map(\.description).joined(separator: ",") + "@\(view.turnSeat ?? -1)"
    }

    /// Every card in hand, weighed. Empty unless the coach is on, so nothing is spent
    /// thinking at the levels that would not show it.
    private var counsels: [Coach.Counsel] {
        // Under Scatouch, the hand of the bot being played for when it is the one at the bottom.
        guard selection.assist.explains, let view, !gameIsOver else { return [] }
        let hand = acting(view)
        return hand.isMyTurn ? Coach.hand(hand) : []
    }

    /// What is on the table at a wager game, for the warning before walking away from it.
    private var stakedCoins: Int { store.stake?.amount.coins ?? 0 }

    private var gameIsOver: Bool {
        if case .finished = view?.phase { true } else { false }
    }

    /// The game is over, so the way out passes the ad. False while it is on, and at a
    /// practice table, which is left in one tap with no ad on the way out.
    private var leavesPastAnAd: Bool {
        guard let view, store.practice == nil else { return false }
        switch view.phase {
        case .finished: return true
        case .roundOver: return store.isDailyDeal
        default: return false
        }
    }

    /// The table and what sits on it, then everything that reacts to it. Kept in separate
    /// expressions because one chain of forty modifiers is more than the type checker will
    /// take in reasonable time.
    var body: some View {
        curtained(reacting(canvas))
            // The cloth lit for the hour, worked out as the table comes up and again on each
            // return to the app, unless the campaign's table is set at an hour of its own. See `TableHour`.
            .followsTheHour(store.campaignStage?.hour)
    }

    private var canvas: some View {
        banners(tableLayers)
    }

    /// The cloth itself, the cards in the air over it, and the glow that says it is your turn.
    private var tableLayers: some View {
        Group {
            if let view {
                switch stage {
                case .tall: tallLayout(view)
                case .wide: wideLayout(view)
                }
            } else {
                ProgressView().tint(Palette.onTable)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .top, spacing: 0) {
            if let view { topStrip(view).padding(.horizontal, 20).frame(maxWidth: Stage.column(widthClass, heightClass)) }
        }
        .background { TableGround() }
        // Your turn, said by the whole screen: a terracotta glow around the edge. The pill
        // says it in words, this says it from across the room.
        .overlay { TurnEdge(isOn: (view.map(turnIsShown) ?? false) && !gameIsOver) }
        .overlay { roamingCompanion }
        // Turned sideways the cloth is somewhere else entirely, so the animal goes home.
        .onChange(of: stage) { companionSpot = nil }
        // The cards in the air must go inside the named space rather than after it: an
        // overlay hung on the coordinate-space view is that space's sibling, not its child,
        // and every frame it was given would be read against the screen.
        .overlay { if !held.isEmpty { CardHoldLayer(cards: held) } }
        .overlay { if let flight { CardFlightLayer(flight: flight) } }
        .coordinateSpace(.named(Self.tableSpace))
    }

    /// Everything laid over the cloth: the callouts, the sheets and the way out.
    private func banners(_ content: some View) -> some View {
        content
            .overlay { highlightPlate }
            .overlay {
                if showsScopa {
                    ScopaBanner(by: scopaBy, flourish: scopaFlourish, prize: scopaPrize,
                                prizeFloor: stage.isWide ? nil : lastMoveTop)
                }
            }
            .overlay { if showsDeal { DealBanner(hand: dealtHand, taken: lastHandTaken) } }
            .task { await repeatMoments() }
            .overlay { stakesBanner }
            .onChange(of: stakes == nil) { _, gone in if gone, stakesTold { holdForStakes(false) } }
            .overlay(alignment: .topTrailing) { ReactionBubbles(store: store) }
            // Mid-game is when a rule is actually in question, so the ? follows you here.
            .sheet(isPresented: $showsRules) { RulesView(house: view?.configuration.house ?? []) }
            .sheet(isPresented: $showsReview) { ReviewView(store: store) }
            .onChange(of: store.review == nil) { _, missing in
                if !missing, DebugLaunch.showsReview { showsReview = true }
            }
            .confirmation(isPresented: $confirmsLeave) {
                Confirmation(Text("Leave the table?"), message: leaving.map { Text($0.cost) }, actions: [
                    .init(title: Text(leaving?.action ?? "Leave"), role: .destructive) {
                        store.chargeWalkOut()
                        store.leaveTable(askedAt: leaveAskedAt)
                    },
                    .init(title: Text("Keep playing"), role: .cancel),
                ])
            }
            .overlay { roundOverlay }
            .overlay { keepRunOverlay }
            .task(id: store.keepableRun) { await offerToKeepRun() }
            // A campaign loss's life, offered back for a video. See `LifeOfferCard`.
            .overlay { CampaignLifeOffer() }
            .overlay { passCurtain }
            // A deck or a cloth tried for a game is used up by the first one to finish.
            .onChange(of: store.finishedTally?.gameID) { _, id in if let id { store.tryOn.spend(on: id) } }
    }

    /// Placed rather than centred: see `highlightHeight`. The reader stays outside the `if`
    /// so the plate itself is the view being inserted and its own transition runs.
    private var highlightPlate: some View {
        GeometryReader { proxy in
            if let highlight {
                HighlightPlate(highlight: highlight.kind, by: highlight.by)
                    .id(highlight.id)
                    .frame(width: proxy.size.width)
                    .position(x: proxy.size.width / 2,
                              y: proxy.size.height * highlightHeight)
            }
        }
        .allowsHitTesting(false)
    }

    /// `-sweep` and `-highlight` play their moment every few seconds, `-theirs` as an
    /// opponent's, so it can be watched without waiting for a real one. Both together are a
    /// sweep that took the prize; `-holdSweep` plays it once and leaves it up.
    private func repeatMoments() async {
        // Once the table is dealt, so the book opens on its house rules.
        if DebugLaunch.opensTableRules { try? await Task.sleep(for: .seconds(2)); showsRules = true }
        let sweeps = DebugLaunch.repeatsSweep
        let kind = DebugLaunch.highlight
        guard sweeps || kind != nil else { return }
        let by = DebugLaunch.showsTheirMoment ? "Lucia" : ""
        while !Task.isCancelled {
            if sweeps { announceScopa(by: by, prize: kind) } else if let kind { showHighlight(kind, by: by) }
            if sweeps, DebugLaunch.holdsSweep { return }
            try? await Task.sleep(for: .seconds(1.9))
        }
    }

    /// Placed high rather than centred: the bot is already thinking by the time this comes
    /// up, and a banner over the middle of the cloth covers the cards being played. While it
    /// is up the cloth is dimmed and takes no cards, and a tap anywhere puts it away.
    private var stakesBanner: some View {
        GeometryReader { proxy in
            if let stakes {
                Color.black.opacity(0.28)
                    .ignoresSafeArea()
                    .contentShape(.rect)
                    .onTapGesture { withAnimation(.easeOut(duration: 0.25)) { self.stakes = nil } }
                    .transition(.opacity)
                // Wrapped, so the banner keeps its own width and sits in the middle of the
                // cloth rather than being stretched to the screen's edges.
                ZStack { RankedStakes(odds: stakes) }
                    .frame(width: proxy.size.width)
                    .position(x: proxy.size.width / 2,
                              y: proxy.size.height * stage.pick(tall: 0.27, wide: 0.30))
                    .allowsHitTesting(false)
            }
        }
        .allowsHitTesting(holdsForStakes || stakes != nil)
    }

    @ViewBuilder private var passCurtain: some View {
        if let seat = curtainSeat, let view, let player = view.configuration.players[safe: seat] {
            PassCurtain(name: player.name, mark: SeatMark(player), cornice: Cornice(player),
                        livery: SeatLivery(player),
                        tint: seatTint(seat)) {
                withAnimation(.easeOut(duration: 0.3)) { curtainSeat = nil }
            }
        }
    }

    /// Everything the table does in answer to a change. Split in four groups because one
    /// chain of forty modifiers is more than the type checker will take in reasonable time.
    private func reacting(_ content: some View) -> some View {
        sessionReactions(clockReactions(playReactions(noticeReactions(content))))
    }

    /// The banners: a round dealt away, a sweep called, a hand dealt again.
    private func noticeReactions(_ content: some View) -> some View {
        content
            .onChange(of: view?.roundNumber) { _, _ in startRound() }
            .onChange(of: store.notice) { _, notice in handleNotice(notice) }
            .onChange(of: view.map(DealMark.init), initial: true) { _, deal in noteDeal(deal) }
            .task(id: [heldDeal, flownDeal]) { await letHandIn() }
    }

    /// A move landing: the cards in the air, the haptics, the coach and the pile pop.
    private func playReactions(_ content: some View) -> some View {
        content
            .onChange(of: store.lastPlay?.id) { _, _ in announceLastPlay() }
            .task(id: lastMove?.id) { await fadeReading() }
            .task(id: flight?.id) { await runFlight() }
            .task(id: pilePop?.id) { await fadePilePop() }
            .task(id: highlight?.id) { await fadeHighlight() }
            .task(id: store.declarations?.id) { await announceDeclarations() }
            .sensoryFeedback(trigger: store.lastPlay?.id) { _, _ in playFeedback() }
            .sensoryFeedback(trigger: selection.card) { _, picked in picked == nil ? nil : Haptic.pick }
            .onChange(of: view.map(turnIsShown) == true && !gameIsOver) { was, now in feelTurn(was: was, now: now) }
            .tableSounds(store, view: view, picked: selection.card)
    }

    /// The turn clock and the coach level, both of which restart on a change of turn.
    private func clockReactions(_ content: some View) -> some View {
        content
            .onChange(of: view?.turnSeat) { _, _ in handleTurn() }
            // A hand let in starts the clock its turn was waiting on.
            .onChange(of: holdsHand) { _, held in if !held { restartClock() } }
            .onChange(of: view?.phase) { _, _ in restartClock() }
            // The match-found moment covers the table: the turn under it starts when it lifts.
            .onChange(of: store.matchFound == nil) { _, _ in restartClock() }
            .onAppear { restartClock() }
            .task(id: deadline) { await runClock() }
            .onAppear { selection.assist = store.tableAssist }
            .onChange(of: store.assist) { _, level in handleAssist(level) }
            .onChange(of: view?.configuration.house, initial: true) { _, house in selection.house = house ?? [] }
    }

    /// The table's own housekeeping: debug hands, the ads warm-up, opponent ranks, the
    /// pile sheet and the payout of a game that has been dealt away.
    private func sessionReactions(_ content: some View) -> some View {
        content
            .task(id: [view?.turnSeat, holdsHand ? 1 : 0]) { await playForMe() }
            .task(id: view?.phase) { await dealForMe() }
            .task(id: handAndTurn) { await selectFirstCard() }
            .onChange(of: view?.hand, initial: true) { _, hand in noticeSevens(hand) }
            .task { warmAds() }
            // Again at every round's start and end, a game dealt again included: a load that
            // failed or went stale gets another try well before the game is over.
            .onChange(of: view?.phase == .playing) { _, _ in ads.prepareForEndOfGame() }
            .task(id: store.view?.configuration.players.map(\.id)) { await loadRanks() }
            .sheet(isPresented: $showsPile) { if let view = store.view { PileSheet(view: view) } }
            .onChange(of: store.view?.isFinished) { was, now in clearEarnings(was: was, finished: now) }
    }

    // MARK: - Notices

    /// A fresh round puts the strip back to holding its points back, so the next summary
    /// is the one that gives them out. See `stripScore`.
    private func startRound() {
        summaryToldIt = false
        held = []
        holdsSummary = false
    }

    private func handleNotice(_ notice: TableStore.Notice?) {
        switch notice {
        case .scopa(let name): announceScopa(by: name)
        case .dealt: announceDeal()
        default: break
        }
    }

    /// `prize` stands in for what the sweep took, for `-sweep -highlight`.
    private func announceScopa(by name: String, prize: TableHighlight? = nil) {
        let seat = store.lastPlay?.seat
        // No play behind it is `-sweep`, which names its own sweeper.
        scopaBy = seat != nil && seat == view?.seat ? "" : name
        scopaFlourish = flourish(ofSeat: seat)
        scopaPrize = prize ?? sweptPrize
        withAnimation(.spring(duration: 0.35)) { showsScopa = true }
        feelPrize(scopaPrize, mine: scopaBy.isEmpty)
        scopaTimer?.cancel()
        let length = ScopaBanner.length(for: scopaFlourish)
        scopaTimer = Task {
            try? await Task.sleep(for: .seconds(length))
            guard !Task.isCancelled, !DebugLaunch.holdsSweep else { return }
            withAnimation(.easeOut(duration: 0.3)) { showsScopa = false }
            store.clearNotice()
        }
    }

    /// What else the sweep just called took, for the plate over its band.
    private var sweptPrize: TableHighlight? {
        guard let play = store.lastPlay, play.sweeps, let view else { return nil }
        return TableHighlight.of(play, in: view)
    }

    /// Felt as the plate lands over the band, once the sweep's own pattern has had its say.
    private func feelPrize(_ prize: TableHighlight?, mine: Bool) {
        guard let prize else { return }
        Task {
            try? await Task.sleep(for: .seconds(ScopaBanner.prizeTime))
            prize.feel(mine: mine, afterSweep: true)
        }
    }

    /// Your own sweep plays the flourish chosen in this phone's shop, so a change there shows
    /// at once; anyone else's plays the one their seat brought. A seat from a build that
    /// sends none, and every bot, gets the plain band.
    private func flourish(ofSeat seat: Int?) -> Flourish {
        guard let seat, let view else { return .stendardo }
        if seat == view.seat { return store.flourish }
        let worn = view.configuration.players[safe: seat]?.flourish
        return worn.flatMap(Flourish.init(rawValue:)) ?? .stendardo
    }

    /// Once the move that emptied the hands has landed: the banner sits over the middle of
    /// the cloth, where that card is held up to be read.
    private func announceDeal() {
        dealtHand = view?.handNumber ?? 1
        lastHandTaken = takenSinceLastDeal()
        dealTimer?.cancel()
        dealTimer = Task {
            await waitForTheCardsToLand()
            guard !Task.isCancelled else { return }
            withAnimation(.spring(duration: 0.4, bounce: 0.28)) { showsDeal = true }
            try? await Task.sleep(for: .seconds(1.9))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.3)) { showsDeal = false }
            store.clearNotice()
        }
    }

    // MARK: - The last move

    private func announceLastPlay() {
        // A round dealt away takes its last move with it.
        settling = nil
        guard let play = store.lastPlay, let view else {
            withAnimation(.easeOut(duration: 0.25)) { lastMove = nil }
            return
        }
        // First, before anything else looks at the cloth: this is the last moment the
        // cards this play took are still where the layout put them.
        if view.phase == .playing {
            if holdsHand { flownDeal = DealMark(view) }
            sendFlight(for: play, in: view)
        } else {
            endRound(on: play, in: view)
        }
        feel(play, in: view)
        // A sweep's prize rides on its band. See `announceScopa`.
        if !play.sweeps, let kind = TableHighlight.of(play, in: view) {
            showHighlight(kind, by: play.seat == view.seat ? "" : play.name)
        }
        withAnimation(.spring(duration: 0.38, bounce: 0.22)) { lastMove = play }
        if play.seat == view.seat { popPile(for: play) } else { readCoach(on: play, in: view) }
    }

    /// A sweep and a bare lay-down of your own are felt as the move is called. An ordinary
    /// take waits until the cards land, which is `settleCapture`.
    private func feel(_ play: TableStore.Play, in view: PlayerView) {
        if play.sweeps {
            Rumble.shared.sweep(mine: play.seat == view.seat)
        } else if play.captures.isEmpty, play.seat == view.seat {
            Rumble.shared.lay(mine: true)
        }
    }

    private func popPile(for play: TableStore.Play) {
        guard !play.captures.isEmpty else { return }
        withAnimation(.spring(duration: 0.4, bounce: 0.35)) {
            pilePop = PilePop(cards: play.captures.count + 1, settebello: play.tookSettebello)
        }
    }

    /// Read from the view this play produced: two seconds later the bot has moved again
    /// and the reading would be of another table.
    private func readCoach(on play: TableStore.Play, in view: PlayerView) {
        reading = selection.assist.explains
            ? Coach.reading(of: play.card, taking: play.captures, sweeps: play.sweeps, in: view)
            : nil
    }

    private func fadeReading() async {
        guard lastMove != nil else { return }
        try? await Task.sleep(for: Self.readingDuration)
        guard !Task.isCancelled else { return }
        // The tag in the corner stays; only the coach's word on the move goes.
        withAnimation(.easeOut(duration: 0.3)) { reading = nil }
    }

    /// A hand dealt again mid-round leaves the deal before it on screen until `letHandIn`.
    /// Anything else, a round's first deal or a table sat down at, shows as it comes.
    private func noteDeal(_ deal: DealMark?) {
        guard let deal else { return }
        if let shownDeal, deal.follows(shownDeal) { return }
        shownDeal = deal
    }

    /// How long a held hand waits for the move that dealt it to turn up behind its view. A
    /// view with no move behind it, sent again after a lost line, waits only this.
    private static let moveLag: TimeInterval = 1.5
    /// The most the cards in the air are waited for, so a flight that never lands cannot
    /// keep a hand, a banner or a turn off the screen.
    private static let landingLimit: TimeInterval = 4

    /// Keeps the hand just dealt off the screen until the move that emptied every hand has
    /// landed. Three new cards arriving while it was still in the air hid it, and a quick
    /// tap on one of them knocked it out of the air. A few seconds at most, whatever happens.
    private func letHandIn() async {
        guard let deal = heldDeal else { return }
        // Seeing the move restarts this, past the wait.
        if flownDeal != deal { try? await Task.sleep(for: .seconds(Self.moveLag)) }
        await waitForTheCardsToLand()
        guard !Task.isCancelled else { return }
        shownDeal = deal
    }

    /// Returns once nothing is in the air or settling into the row, a few seconds at most.
    /// A beat first: a card laid down takes to the air a couple of frames after its move.
    private func waitForTheCardsToLand() async {
        try? await Task.sleep(for: .milliseconds(80))
        let deadline = Date.now.addingTimeInterval(Self.landingLimit)
        while flight != nil || settling != nil, Date.now < deadline, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(80))
        }
    }

    // MARK: - Cards in the air

    private func runFlight() async {
        guard let current = flight else { return }
        if current.laysDown { await settleLayDown(current) } else { await settleCapture(current) }
    }

    /// A card laid down: the row takes over drawing it on the very frame the flight stops.
    private func settleLayDown(_ current: CardFlight) async {
        if current.isMine {
            try? await Task.sleep(for: .seconds(current.duration))
        } else {
            try? await Task.sleep(for: .seconds(current.travel + current.hold))
            guard !Task.isCancelled else { return }
            Rumble.shared.lay(mine: false)
            try? await Task.sleep(for: .seconds(CardFlight.settle))
        }
        guard !Task.isCancelled else { return }
        flight = nil
        settling = nil
    }

    private func settleCapture(_ current: CardFlight) async {
        if current.isMine {
            // Your own cards land a full second after the move that won them, so the phone
            // waits with them rather than thumping while they are still in the air.
            try? await Task.sleep(for: .seconds(current.duration - 0.1))
            guard !Task.isCancelled else { return }
            // A sweep already spoke at the moment it was called.
            if !current.sweeps {
                Rumble.shared.gather(count: current.taken.count + (current.played == nil ? 0 : 1))
            }
            try? await Task.sleep(for: .seconds(0.18))
        } else {
            try? await Task.sleep(for: .seconds(current.duration + 0.08))
        }
        guard !Task.isCancelled else { return }
        flight = nil
        if current.endsTheRound { releaseSummary() }
    }

    /// Keeps the summary back while the round's last cards cross the cloth. Let go once they
    /// land, or after a few seconds whatever happens, so a flight that never finishes cannot
    /// keep the round from ending.
    private func holdSummary() {
        holdsSummary = true
        let round = view?.roundNumber
        Task {
            try? await Task.sleep(for: .seconds(8))
            if view?.roundNumber == round { holdsSummary = false }
        }
    }

    /// The empty cloth for a beat, then the summary over it.
    private func releaseSummary() {
        Task {
            try? await Task.sleep(for: .seconds(CardFlight.roundBeat))
            holdsSummary = false
        }
    }

    private func fadePilePop() async {
        guard pilePop != nil else { return }
        try? await Task.sleep(for: .seconds(1.4))
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.3)) { pilePop = nil }
    }

    private func showHighlight(_ kind: TableHighlight, by name: String) {
        withAnimation(.spring(duration: 0.32, bounce: 0.3)) { highlight = HighlightMoment(kind: kind, by: name) }
        kind.feel(mine: name.isEmpty)
    }

    /// Cirulla's declarations at a deal, one plate after another once the cards are down:
    /// after the move that emptied the hands and the deal's banner, when there was one.
    private func announceDeclarations() async {
        guard let calls = store.declarations, let view else { return }
        try? await Task.sleep(for: .seconds(calls.afterAPlay ? 3.2 : 1.2))
        for call in calls.calls where !Task.isCancelled {
            let kind = TableHighlight.declared(call.call, call.cards)
            let mine = call.seat == view.seat
            showHighlight(kind, by: mine ? "" : call.name)
            try? await Task.sleep(for: .seconds(kind.length(mine: mine) + 0.5))
        }
    }

    /// Shorter than the sweep's banner: a prize is worth stopping for, not worth
    /// stopping the game for.
    private func fadeHighlight() async {
        guard let moment = highlight else { return }
        try? await Task.sleep(for: .seconds(moment.kind.length(mine: moment.by.isEmpty)))
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.3)) { highlight = nil }
    }

    // MARK: - Haptics

    /// Soft for cards moving, a thud for the seven of coins. A sweep is a pattern played by
    /// `Rumble`, and a take of your own is felt when the cards land.
    private func playFeedback() -> SensoryFeedback? {
        guard let play = store.lastPlay, let view else { return nil }
        if play.sweeps { return nil }
        let mine = play.seat == view.seat
        // Your own seven is the prize pattern `TableHighlight.feel` plays.
        if play.tookSettebello { return mine ? nil : Haptic.settebello }
        if play.captures.isEmpty { return mine ? Haptic.play : Haptic.pick }
        return mine ? nil : Haptic.theirTake
    }

    /// Fires on the edge into your turn and never while it lasts, so a phone face down on
    /// the table speaks once. A pattern rather than a tap: one tap among a game of taps
    /// is not noticed from across a room.
    private func feelTurn(was: Bool, now: Bool) {
        guard !was, now else { return }
        Rumble.shared.yourTurn()
    }

    // MARK: - Clock and coach level

    private func handleTurn() {
        selection.clear()
        restartClock()
    }

    private func handleAssist(_ level: AssistLevel) {
        selection.assist = level
        selection.clear()
    }

    // MARK: - Session

    private func playForMe() async {
        guard DebugLaunch.playsItself, let view, turnIsShown(view) else { return }
        // A person's pace rather than a machine's, so the flights and pops that follow the
        // other side's moves can actually be watched.
        try? await Task.sleep(for: .milliseconds(2600))
        // A practice hand only takes the move it teaches.
        if let move = store.practice?.expected(in: view) { return store.play(move.card, capturing: move.captures) }
        guard let card = view.hand.randomElement() else { return }
        let capture = view.captureOptions(for: card).randomElement() ?? []
        store.play(card, capturing: capture)
    }

    private func dealForMe() async {
        guard DebugLaunch.playsItself, store.isHost, !store.isDailyDeal, let view else { return }
        if case .roundOver = view.phase {
            // Long enough for the summary to tell the whole round before it is dealt away.
            try? await Task.sleep(for: .seconds(14))
            store.dealNextRound()
        } else if case .finished = view.phase, DebugLaunch.playsAgain {
            try? await Task.sleep(for: .seconds(20))
            #if DEBUG
            store.playAgain()
            #endif
        }
    }

    /// Keyed on the turn as well as the hand: the turn coming back round clears the
    /// selection, so picking only at the deal showed the action bar for one move.
    private func selectFirstCard() async {
        guard DebugLaunch.selectsFirstCard, let view, view.isMyTurn else { return }
        try? await Task.sleep(for: .milliseconds(120))
        guard !Task.isCancelled, selection.isEmpty, let card = view.hand.first else { return }
        selection.select(card, on: view.table)
    }

    /// Three sevens in a hand held by a person on this phone, at a table that counts for achievements.
    private func noticeSevens(_ hand: [Card]?) {
        guard let hand, let view, store.tally != nil, store.reviewableSeats.contains(view.seat) else { return }
        Achievements.hold(hand)
    }

    /// Warmed on arrival: the first round can already end the game, so the ad cannot wait
    /// for a round to finish.
    private func warmAds() {
        ads.prepareForEndOfGame()
        ads.prepareReward()
    }

    /// Keyed on who is sitting down rather than run once: a seat can still be filling when
    /// the screen appears, and a chair that arrives late should get its medal too.
    private func loadRanks() async {
        await store.loadOpponentRanks()
        await tellStakes()
    }

    /// The host dealt again: the payout and the offer belonged to the game that ended.
    ///
    /// A guest is dealt the next game by the host's "Play again" and never passes a button
    /// of its own, so the ad that follows every game comes here, as the new one is dealt.
    private func clearEarnings(was: Bool?, finished: Bool?) {
        guard finished == false else { return }
        if was == true, !store.isHost, !isLeaving { Task { await ads.endOfGame() } }
        earnings = []
        doubled = false
        isDoubling = false
        noVideo = false
        isBuyingBoost = false
        boughtBoost = false
        gainedExperience = nil
        earnedPack = false
        botRunChange = nil
    }

    /// The phone changing hands, on a table shared between people. Its own step in the
    /// chain: `reacting` is already as long as the type checker will take.
    ///
    /// Whoever set the table up is holding it, so their own first hand comes up uncovered;
    /// every other seat's does not, including on a game picked back up in the lobby with
    /// somebody else's turn pending.
    private func curtained(_ content: some View) -> some View {
        content
            .onChange(of: view?.seat, initial: true) { old, new in
                guard store.passesThePhone, let new else { return }
                if old == nil || old == new, new == store.deviceSeat { return }
                withAnimation(.easeOut(duration: 0.25)) { curtainSeat = new }
            }
            .sensoryFeedback(.selection, trigger: curtainSeat)
            .sound(trigger: curtainSeat) { _, seat in seat == nil ? nil : .notice }
    }

    // MARK: Layouts

    /// The seat the cards at the bottom play for: yours, or under Scatouch the bot on the
    /// move, once nothing is still in the air.
    private func acting(_ view: PlayerView) -> PlayerView {
        guard flight == nil, settling == nil, let puppet = store.scatouch?.puppet(over: view) else { return view }
        return puppet
    }

    /// Portrait: one column, read top to bottom the way the cards are dealt.
    private func tallLayout(_ view: PlayerView) -> some View {
        let counsels = counsels
        return VStack(spacing: 0) {
            opponents(view).padding(.top, 10)
            if showsTurnClock(view) { turnClockBar(view) }
            tableArea(view)
            reactionRow
            statusRow(view)
            VStack(spacing: 0) {
                actionBar(acting(view))
                handCards(acting(view), counsels: counsels)
            }
            advice(view, counsels: counsels)
        }
        // Anchored to the top, so anything that will not fit spills off the bottom. A
        // stack centres its overflow by default, which lifts the score row up under the
        // clock. An iPad has height to spare, so there the same column sits in the middle
        // of the screen at the phone's width.
        .frame(maxHeight: .infinity, alignment: widthClass == .regular ? .center : .top)
        .padding(.horizontal, 20)
        .frame(maxWidth: Stage.column(widthClass, heightClass))
    }

    /// Landscape: the same table folded sideways.
    ///
    /// Turning the phone halves the height, so rows come out of the column: the reactions
    /// go up into the top strip, the last three come down side by side (piles, hand, button)
    /// and the other players move into a rail down each side of the cloth, where they would
    /// be sitting.
    private func wideLayout(_ view: PlayerView) -> some View {
        let seated = seating(view)
        return VStack(spacing: 0) {
            if showsTurnClock(view) { turnClockBar(view) }
            HStack(spacing: 10 * lift) {
                rail(seated.left, in: view, alignment: .leading)
                tableArea(view)
                rail(seated.right, in: view, alignment: .trailing)
            }
            bottomRow(view)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .padding(.horizontal, 20)
        // Held to a table's width on an iPad, so the seats stay beside the cloth. See
        // `Stage.spreadWidth`.
        .frame(maxWidth: Stage.spread(widthClass, heightClass))
    }

    /// How wide a side rail is, before the lift. Both are the same whether anybody is
    /// sitting there, so the cloth stays in the middle of the screen at a table for two as
    /// well as one for four.
    private static let railWidth: CGFloat = 76

    /// Where everyone else is sitting, counted round the table from this seat. Play passes
    /// to the right, as it does in Italy, so the seat that plays after this one is on the
    /// right, the one that plays before it is on the left, and at a table for four the seat
    /// opposite, your partner's in teams, goes across the top.
    ///
    /// Both orientations draw from this, and so does the waiting room, so every phone at the
    /// table sees the turn go the same way round. Laid out by seat number instead, portrait
    /// put the next player on the right on one phone and in the middle on another, and a
    /// partner anywhere but across.
    private func seating(_ view: PlayerView) -> (left: PlayerView.Opponent?, across: PlayerView.Opponent?, right: PlayerView.Opponent?) {
        let count = view.configuration.seatCount
        let ordered = (1..<max(count, 1)).compactMap { step -> PlayerView.Opponent? in
            let seat = (view.seat + step) % count
            return view.opponents.first { $0.seat == seat }
        }
        switch ordered.count {
        case 0: return (nil, nil, nil)
        case 1: return (nil, nil, ordered[0])
        case 2: return (ordered[1], nil, ordered[0])
        default: return (ordered[2], ordered[1], ordered[0])
        }
    }

    /// One side of the cloth: whoever is sitting there, held to the middle of the height.
    @ViewBuilder private func rail(_ opponent: PlayerView.Opponent?, in view: PlayerView,
                                   alignment: HorizontalAlignment) -> some View {
        VStack(spacing: 0) {
            if let opponent {
                railTag(opponent, in: view, alignment: alignment)
                    .seatAnchor(opponent.seat, in: Self.tableSpace, into: anchors)
            }
        }
        .frame(width: Self.railWidth * lift, alignment: alignment == .leading ? .leading : .trailing)
        .frame(maxHeight: .infinity)
    }

    /// An opponent stood up in a side rail: their cards, their face, their name and what
    /// they have taken, in a column narrow enough to leave the cloth the room it needs.
    private func railTag(_ opponent: PlayerView.Opponent, in view: PlayerView,
                         alignment: HorizontalAlignment) -> some View {
        let isTheirTurn = shownTurnSeat(view) == opponent.seat
        // A rail on an iPad is the same rail, drawn at the size the rest of the cloth is:
        // left at the phone's points it read as a row of specks beside cards half a foot tall.
        return VStack(alignment: alignment, spacing: 5 * lift) {
            SeatHand(count: opponent.cardsInHand,
                     cards: opponent.hand ?? store.scatouch?.hand(ofSeat: opponent.seat, in: view),
                     width: 20 * lift)
            PlayerBadge(name: opponent.player.name, isBot: store.isBot(opponent.player),
                        tint: seatTint(opponent.seat), size: 24 * lift, mark: SeatMark(opponent.player),
                        honoured: ChallengeBook.honours(opponent.player.honour, on: store.challenges.week),
                        cornice: Cornice(opponent.player), livery: SeatLivery(opponent.player))
                .overlay { if isTheirTurn { TurnRing(padding: 3 * lift) } }
            Text(opponent.player.name)
                .font(.system(size: 12 * lift, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(isTheirTurn ? Palette.goldLight : Palette.onTable)
            PileCount(count: view.captureCounts[view.configuration.side(ofSeat: opponent.seat)], width: 11 * lift)
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }

    /// The landscape floor: what you have taken, what you are holding, what to press.
    /// The two outer columns share whatever the cards leave, so the hand stays centred.
    private func bottomRow(_ view: PlayerView) -> some View {
        let counsels = counsels
        return HStack(alignment: .bottom, spacing: 14 * lift) {
            VStack(alignment: .leading, spacing: 4) {
                statusRow(view)
                advice(view, counsels: counsels)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            handCards(acting(view), counsels: counsels)
            actionBar(acting(view))
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.bottom, 6)
    }

    // MARK: Rows

    /// What the strip says a side has.
    ///
    /// The round's points land on the totals the instant it ends, but the summary spends
    /// the next several seconds giving them away one category at a time. While it counts,
    /// the strip still reads where the round started.
    private func stripScore(_ side: Int, in view: PlayerView) -> Int {
        guard !summaryToldIt else { return view.scores[side] }
        let round: RoundScore? = switch view.phase {
        case .roundOver(let score): score
        // The phase only carries the winner, so the breakdown comes from the store.
        case .finished: store.lastRoundScore
        default: nil
        }
        guard let round else { return view.scores[side] }
        return view.scores[side] - (round.points[safe: side] ?? 0)
    }

    /// The strip along the top: who is winning, and the ways out of the game.
    ///
    /// In landscape it also carries the opponents and the reactions, which have no row of
    /// their own once the height halves.
    private func topStrip(_ view: PlayerView) -> some View {
        HStack(spacing: 8) {
            scoreChips(view)
                // The scores keep their width; the spacer and the buttons give way first.
                .layoutPriority(1)
            Spacer(minLength: 6)
            if stage.isWide { wideStripExtras(view) }
            RulesButton { showsRules = true }
            leaveButton
        }
        .padding(.top, stage.pick(tall: 12, wide: 4))
    }

    private func scoreChips(_ view: PlayerView) -> some View {
        HStack(spacing: 5) {
            // Your own side reads first, whichever seat holds the device.
            ForEach([view.mySide] + view.scores.indices.filter { $0 != view.mySide }, id: \.self) { side in
                ScoreChip(
                    label: view.scores.count > 2 ? nil : sideName(side, in: view),
                    badge: view.scores.count > 2 ? sideName(side, in: view) : nil,
                    tint: Palette.side(side, teams: view.configuration.teams, home: store.homeSeat),
                    score: stripScore(side, in: view),
                    emphasised: side == view.mySide,
                    swatch: view.configuration.teams
                )
            }
        }
    }

    /// What the landscape strip takes in from the rows portrait has and it does not.
    @ViewBuilder private func wideStripExtras(_ view: PlayerView) -> some View {
        // The seat opposite, which is the only one a side rail cannot hold.
        if let across = seating(view).across {
            opponentTag(across, in: view)
                .seatAnchor(across.seat, in: Self.tableSpace, into: anchors)
                // Sized before the two spacers around it. Without this the strip's flexible
                // space took its share first and the name was squeezed to an ellipsis — on
                // a table in teams, of the one player who is on your side.
                .layoutPriority(1)
            Spacer(minLength: 8)
        }
        reactionRow
    }

    /// What walking out costs, which is what the dialog has to say before it does. Nil when
    /// leaving costs nothing and the X needs no dialog at all.
    ///
    /// A ranked game is lost the moment it is left — see `TableStore.leaveTable` — so the
    /// wording is what happens, not a warning that something might. In its first two minutes
    /// it is not, and the dialog still comes up to say so: a stranger's game ended by a stray
    /// tap is worth a second one.
    private var leaving: (action: LocalizedStringKey, cost: LocalizedStringKey)? {
        guard !gameIsOver else { return nil }
        // A campaign game under way costs a life to walk out of. See `TableStore+Lives`.
        if let walkOut = store.campaignWalkOut { return walkOut }
        let free = store.leavesFree(at: leaveAskedAt ?? .now)
        if free, store.stake == nil {
            return ("Leave", "In its first two minutes a ranked game can be left for nothing: no points lost, and your run stands.")
        }
        let ranked = store.isRanked && store.ladderTable != nil && !free
        switch (ranked, store.stake != nil) {
        case (true, true):
            return ("Leave, and lose the game and the stake",
                    "The ladder counts a game left as a loss, and your stake of \(stakedCoins) denari stays on the table.")
        case (true, false):
            return ("Leave, and lose the game", "The ladder counts a game left as a loss.")
        case (false, true):
            return ("Leave, and lose the stake", "Your stake of \(stakedCoins) denari stays on the table.")
        case (false, false):
            return nil
        }
    }

    private var leaveButton: some View {
        Button {
            // A finished game leaves the way the summary's button does, ad pacing and all.
            leaveAskedAt = .now
            if leavesPastAnAd {
                leave()
            } else if leaving != nil {
                confirmsLeave = true
            } else {
                store.leaveTable()
            }
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 38, height: 38)
                .glass(.riviera(), in: .circle)
                .contentShape(.circle)
        }
        .foregroundStyle(Palette.onTable)
    }

    /// The row along the top in portrait: left, across and right, as they sit. The turn
    /// leaves you to the right, crosses the row and comes back from the left.
    private func opponents(_ view: PlayerView) -> some View {
        let seated = seating(view)
        return HStack(alignment: stage.pick(tall: VerticalAlignment.bottom, wide: .center),
                      spacing: stage.pick(tall: 16, wide: 12)) {
            ForEach([seated.left, seated.across, seated.right].compactMap { $0 }, id: \.seat) { opponent in
                opponentTag(opponent, in: view)
                    .seatAnchor(opponent.seat, in: Self.tableSpace, into: anchors)
            }
        }
        // Centred across the screen in portrait, where it is a row of its own. In the
        // landscape strip it sits between two spacers instead and takes only its width.
        .frame(maxWidth: stage.isWide ? nil : .infinity)
    }

    /// One opponent: what they are still holding, and whether the table is waiting on them.
    /// Portrait stands the pieces up, landscape lays them on their side.
    @ViewBuilder private func opponentTag(_ opponent: PlayerView.Opponent, in view: PlayerView) -> some View {
        let side = view.configuration.side(ofSeat: opponent.seat)
        if stage.isWide {
            HStack(spacing: 6) {
                seatBadge(opponent, in: view)
                seatName(opponent, in: view)
                overTheirSeat(opponent, in: view, width: 15 * lift)
                seatFoot(opponent, in: view)
            }
            .animation(.spring(duration: 0.4, bounce: 0.25), value: view.scope[side])
        } else {
            // Three seats across a phone leave each about a hundred points, and a pile in
            // double figures with a broom beside it cut the names to two letters. At four
            // the tally gets its own line, from the deal on, so the cloth never drops mid-game.
            let crowded = view.opponents.count > 2
            VStack(spacing: 6) {
                overTheirSeat(opponent, in: view, width: 26 * lift)
                HStack(spacing: 6) {
                    seatBadge(opponent, in: view)
                    seatName(opponent, in: view)
                    if !crowded { seatFoot(opponent, in: view) }
                }
                if crowded {
                    HStack(spacing: 6) { seatFoot(opponent, in: view) }
                }
            }
            .animation(.spring(duration: 0.4, bounce: 0.25), value: view.scope[side])
        }
    }

    private func seatBadge(_ opponent: PlayerView.Opponent, in view: PlayerView) -> some View {
        PlayerBadge(name: opponent.player.name, isBot: store.isBot(opponent.player),
                    tint: seatTint(opponent.seat),
                    size: stage.pick(tall: 22, wide: 20), mark: SeatMark(opponent.player),
                    honoured: ChallengeBook.honours(opponent.player.honour, on: store.challenges.week),
                    cornice: Cornice(opponent.player), livery: SeatLivery(opponent.player))
            .overlay { if shownTurnSeat(view) == opponent.seat { TurnRing(padding: 3) } }
    }

    /// The face already says it is a bot, and a tag beside the name would crowd four seats.
    private func seatName(_ opponent: PlayerView.Opponent, in view: PlayerView) -> some View {
        Text(opponent.player.name)
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            // A long name in the landscape strip gives up a little size before it gives up
            // letters: four names and two buttons share that row.
            .minimumScaleFactor(0.75)
            .foregroundStyle(shownTurnSeat(view) == opponent.seat ? Palette.goldLight : Palette.onTable)
    }

    /// What goes under a seat's name: their side's tally, or for your partner the word
    /// partner. A partner's pile is your own, already counted by your hand as "taken by us".
    @ViewBuilder private func seatFoot(_ opponent: PlayerView.Opponent, in view: PlayerView) -> some View {
        let side = view.configuration.side(ofSeat: opponent.seat)
        if view.configuration.teams, side == view.mySide {
            PartnerTag(tint: seatTint(opponent.seat))
        } else {
            seatTally(ofSide: side, in: view)
        }
    }

    /// What that side has taken, and how often it has swept. Sweeps are counted by side
    /// like the pile, so in teams both opponents show their side's total.
    @ViewBuilder private func seatTally(ofSide side: Int, in view: PlayerView) -> some View {
        PileCount(count: view.captureCounts[side], width: 11)
        if (view.scope[safe: side] ?? 0) > 0 {
            SweepTally(count: view.scope[side], width: 17 * lift)
        }
    }

    /// What sits over one opponent's seat: their league, what they are still holding, and
    /// whoever they brought.
    ///
    /// All three ride the line above the name rather than beside it: the name row is four
    /// names wide at a four-handed table, and a medal and an animal in it cost three letters
    /// of each name.
    @ViewBuilder private func overTheirSeat(_ opponent: PlayerView.Opponent, in view: PlayerView,
                                            width: CGFloat) -> some View {
        let pet = Companion(opponent.player)
        HStack(alignment: .bottom, spacing: 3) {
            opponentLeague(opponent.player)
            SeatHand(count: opponent.cardsInHand,
                     cards: opponent.hand ?? store.scatouch?.hand(ofSeat: opponent.seat, in: view),
                     width: width)
            if pet != .nessuno {
                CompanionView(companion: pet, size: width,
                              mood: companionMood(ofSeat: opponent.seat, in: view), calm: true)
            }
        }
    }

    /// The league over an opponent's seat, at a ranked table and nowhere else.
    ///
    /// A medal and a numeral rather than the full name: "Silver II" beside a name beside a
    /// pile count is more words than a chair four seats wide has room for. The full name is
    /// in the accessibility label.
    ///
    /// Kept off the name row and away from the pile count: "Hugo II 2" is two numerals in a
    /// row and neither of them looks like a league. Gran Maestro has no numeral: its points
    /// stand there instead, and its laurel is given room so it does not run into them.
    @ViewBuilder private func opponentLeague(_ player: Player) -> some View {
        if let standing = store.rank(of: player)?.standing {
            HStack(spacing: 3) {
                LeagueMedal(league: standing.league, size: 15)
                    .padding(.horizontal, standing.isGrand ? 3 : 0)
                Text(verbatim: standing.chipLabel(locale: locale))
                    .font(.system(size: 10, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(LeagueMetal.league(standing.league).light)
            }
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: standing.titleWithPoints(locale: locale)))
        }
    }

    /// How big a card on the cloth is. One size, for the whole game.
    ///
    /// It used to step down as the table filled, which reflowed the row on the cheapest
    /// move in the game and, because `CardArt` rasterises from its width, redrew every court
    /// face on every frame of the spring. Nothing here changes size any more. See `OverlapRow`.
    ///
    /// Landscape has the room across to spread the cards and none downwards, so it takes the
    /// smaller size.
    private var tableCardWidth: CGFloat { stage.pick(tall: 76, wide: 56) * lift }

    /// The turn each card takes where it lies. A degree or two, derived from the card so it
    /// never shifts under you: a tight row at one angle reads as a striped block.
    private func tilt(_ card: Card) -> Double {
        let seed = card.rank.rawValue * 7 + Int(card.suit.initial.asciiValue ?? 0)
        return Double(seed % 5) - 2
    }

    /// The cloth: the last move, the cards on the table, and what is left in the stock.
    private func tableArea(_ view: PlayerView) -> some View {
        let gap = stage.pick(tall: 30, wide: 12) * lift
        // The tall column on an iPad already has more height than it needs. Letting this
        // band swallow the rest opened one hole of green between the stock and the hand;
        // left at its own height instead, the whole column floats in the middle of the
        // screen and the spare is shared out around it by the centring in `tallLayout`.
        // Folded sideways there is no spare, so there the band stretches as it always did.
        let steady = widthClass == .regular && stage == .tall
        return VStack(spacing: 10) {
            // A row of its own at the top rather than an overlay over the cards: laid over,
            // it cropped the top card of a two-row table.
            lastMoveRow(view)
            // On a phone the slack in this band belongs above the cards, so the cloth sits
            // low, near the hand that feeds it. An iPad's band is half the screen, so there
            // the spacer is capped at both ends and the cards sit in the middle of it.
            Spacer(minLength: 4)
                .frame(maxHeight: widthClass == .regular ? gap : nil)
            clothRow(acting(view))
            stockLabel(view)
            // Capped, so the slack falls mostly above the cards and the cloth sits low in
            // its band rather than in the middle of all that green.
            Spacer(minLength: 4).frame(maxHeight: gap)
        }
        // The full width, not the cards': with one card left on the cloth this column
        // shrank to the width of "Table is clear", and the tag over it with it.
        .frame(maxWidth: .infinity)
        .frame(maxHeight: steady ? nil : .infinity)
        .background { pasture }
    }

    /// The empty cloth, which sends your animal wherever it is tapped. Behind the cards, so
    /// a tap on one is still a tap on the card.
    @ViewBuilder private var pasture: some View {
        if store.companion != .nessuno {
            Color.clear
                .contentShape(.rect)
                .onTapGesture(coordinateSpace: .named(Self.tableSpace)) { point in
                    // Its feet where the finger was, not its middle.
                    companionSpot = CGPoint(x: point.x, y: point.y - Self.companionSize / 2)
                }
        }
    }

    /// The cards on the table, in one row that never wraps.
    private func clothRow(_ view: PlayerView) -> some View {
        // A practice hand outlines what the starred card is to take before it is even picked.
        let takeable = capturable.union(store.practice?.expected(in: view)?.captures ?? [])
        let cardWidth = tableCardWidth
        return OverlapRow(spacing: 12) {
            ForEach(Array(view.table.enumerated()), id: \.element) { index, card in
                clothCard(card, at: index, in: view, width: cardWidth, takeable: takeable)
            }
        }
        // A gutter of its own inside the column's. Past six cards the row is as wide as it
        // is allowed to get, and without this the outermost cards sit flush against the
        // screen edge, with their tilt and the swell of a chosen one crossing it.
        .padding(.horizontal, 8)
        .animation(.spring(duration: 0.55, bounce: 0.18), value: view.table)
        // The middle of the cloth, where a played card is shown before it is carried off.
        // Read from the row of cards, so it follows them as the table fills.
        .clothAnchor(in: Self.tableSpace, into: anchors)
    }

    private func clothCard(_ card: Card, at index: Int, in view: PlayerView,
                           width: CGFloat, takeable: Set<Card>) -> some View {
        let chosen = selection.chosen.contains(card)
        let underFinger = hovered == card
        return CardView(
            card: card,
            width: width,
            highlighted: chosen || underFinger,
            outlined: !chosen && takeable.contains(card)
        )
        .rotationEffect(.degrees(tilt(card)))
        .scaleEffect(underFinger ? 1.12 : (chosen ? 1.06 : 1))
        // Lifted as well as grown: on a tight row a card that only swells is still tucked
        // under its neighbour.
        .offset(y: underFinger ? -10 : (chosen ? -6 : 0))
        // The card laid last lies over the one before it, so a card landing never changes
        // the look of anything already down. A card being chosen comes above the lot.
        .zIndex(chosen || underFinger ? 100 : Double(index))
        // Laid out, holding its place, but not drawn: the copy still crossing the cloth is
        // the one being watched. See `settling`.
        .opacity(settling == card ? 0 : 1)
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .named(Self.tableSpace))
        } action: { frame in
            tableFrames.frames[card] = frame
        }
        // A taken card fades where it sat, quickly, while the copy `CardFlightLayer` draws
        // over the top carries it away. Anything slower and the card is visible twice.
        .transition(.asymmetric(
            insertion: .scale(scale: 0.5).combined(with: .opacity)
                .animation(.spring(duration: 0.5, bounce: 0.3)),
            removal: .opacity.animation(.easeOut(duration: 0.1))
        ))
        .onTapGesture { tapCloth(card, in: view) }
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(card.spoken)
        .accessibilityHint(chosen ? "Double tap to leave it" : "Double tap to take it")
    }

    /// A tap puts a card into the take or takes it back out. The take that a tap finishes
    /// goes straight out in the checked mode, so the only tap that ever plays is one that
    /// adds the last card: a card already in the take can always be let go of.
    private func tapCloth(_ card: Card, in view: PlayerView) {
        withAnimation(.snappy(duration: 0.2)) { selection.toggle(card, on: view.table) }
        playIfTakeIsComplete(in: view)
    }

    private func stockLabel(_ view: PlayerView) -> some View {
        HStack(spacing: 16) {
            if let scatouch = store.scatouch {
                ScatouchStock(scatouch: scatouch, count: view.stockCount, lift: lift) {
                    selection.clear()
                }
            } else {
                HStack(spacing: 6) {
                    CardBack(width: 14 * lift)
                    Text("\(view.stockCount) left")
                }
            }
            if view.table.isEmpty { Text("Table is clear") }
        }
        .font(.system(size: 12))
        .foregroundStyle(Palette.onTableSoft)
    }

    /// The last move, in the top corner of the cloth: the record of what `CardFlight` has
    /// just played out. The row is there whether or not anybody has played, so the cards
    /// below it do not shift when it arrives.
    private func lastMoveRow(_ view: PlayerView) -> some View {
        HStack(spacing: 0) {
            if let lastMove, store.showsLastMove {
                LastMoveTag(play: lastMove, tint: seatTint(lastMove.seat),
                            isMine: lastMove.seat == view.seat, compact: stage.isWide)
                    .fixedSize()
                    // A move at a time, swapped whole: left to match itself up, the tag
                    // cross-faded its pieces.
                    .id(lastMove.id)
                    .transition(.opacity.combined(with: .scale(scale: 0.92, anchor: .leading)))
            }
            Spacer(minLength: 0)
        }
        .frame(height: LastMoveTag.height(compact: stage.isWide), alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { lastMoveTop = $0 }
    }

    // MARK: Cards in the air

    /// How big a card is held up in the middle of the cloth while the move is being shown.
    /// Bigger than a card on the table: on a phone between four people it has to be readable
    /// from the other side of it.
    private var flightCardWidth: CGFloat { stage.pick(tall: 104, wide: 74) * lift }

    /// Sends a capture across the cloth to whoever won it.
    ///
    /// Called the moment the play lands, and it has to be: the next layout pass takes those
    /// cards off the table and overwrites the positions `tableFrames` holds.
    private func sendFlight(for play: TableStore.Play, in view: PlayerView) {
        guard !play.captures.isEmpty else {
            sendLayDown(play, in: view)
            return
        }
        if let take = captureFlight(for: play, in: view, endsTheRound: false) { flight = take }
    }

    private func captureFlight(for play: TableStore.Play, in view: PlayerView, endsTheRound: Bool) -> CardFlight? {
        let placed = play.captures.compactMap { card in
            tableFrames.frames[card].map { CardFlight.Placed(card: card, frame: $0) }
        }
        // No frames means the cards were never drawn: a move read back from a saved game,
        // or a table that has not laid out yet.
        guard !placed.isEmpty, let destination = anchors.seats[play.seat] else { return nil }
        return CardFlight(played: play.card, taken: placed,
                          origin: play.seat == view.seat ? nil : anchors.seats[play.seat],
                          from: cloth(around: placed), to: destination,
                          cardWidth: flightCardWidth,
                          tint: seatTint(play.seat),
                          caption: nil, sweeps: play.sweeps, endsTheRound: endsTheRound,
                          isMine: play.seat == view.seat)
    }

    /// The round's last move, then its leftovers, then a beat of empty cloth, then the
    /// summary. The model has already swept the cloth, so all of it is told from here.
    ///
    /// A last card that takes nothing never had a place in the row: it leads the leftovers
    /// across instead, rather than vanishing into them unseen as it used to.
    private func endRound(on play: TableStore.Play, in view: PlayerView) {
        let laid = play.captures.isEmpty ? play : nil
        let leftovers = store.leftovers.flatMap { leftoverFlight($0, in: view, laid: laid) }
        let take = laid == nil ? captureFlight(for: play, in: view, endsTheRound: leftovers == nil) : nil
        guard let first = take ?? leftovers else { return }
        holdSummary()
        flight = first
        if let take, let leftovers { follow(take, with: leftovers) }
    }

    /// Carries a card that took nothing to the place the cloth has made for it.
    ///
    /// Somebody else's crosses the table from their badge, face down, turns over on the way
    /// and is held up in the middle long enough to be read: a bot's used to appear on the
    /// cloth between two glances. Your own flies out of the slot it was sitting in, face up
    /// the whole way, straight to its place. See `CardFlight.travel` and `CardFlight.hold`.
    ///
    /// Where it is going is not known yet, since the row has to make room for it first, so
    /// the card is hidden until the cloth reports the place it made.
    private func sendLayDown(_ play: TableStore.Play, in view: PlayerView) {
        let mine = play.seat == view.seat
        guard let origin = origin(of: play, in: view), mine || anchors.cloth != .zero else { return }
        settling = play.card
        Task { await flyLayDown(play, from: origin, mine: mine) }
    }

    private func flyLayDown(_ play: TableStore.Play, from origin: CGPoint, mine: Bool) async {
        // Two frames, which is a layout pass and the geometry read that follows it.
        try? await Task.sleep(for: .milliseconds(40))
        guard settling == play.card else { return }
        // Something else took to the air in the meantime, and it has the floor.
        guard flight == nil else {
            settling = nil
            return
        }
        // Never drawn, so there is nowhere to set it down. Show it plainly.
        guard let slot = tableFrames.frames[play.card] else {
            settling = nil
            return
        }
        let place = CGPoint(x: slot.midX, y: slot.midY)
        flight = CardFlight(played: play.card, taken: [], origin: origin,
                            // Yours goes to its place and settles there. Somebody else's is
                            // held up in the middle of the cloth first.
                            from: mine ? place : anchors.cloth,
                            to: place,
                            cardWidth: flightCardWidth,
                            tint: seatTint(play.seat),
                            caption: nil, sweeps: false, endsTheRound: false,
                            isMine: mine, laysDown: true, restingWidth: slot.width)
    }

    /// Sends the round's last cards after the take that ended the round, rather than
    /// knocking it out of the air, a beat clear of its own tidying up. Nobody plays them,
    /// so nothing else on the table would ever show them moving.
    private func follow(_ take: CardFlight, with last: CardFlight) {
        // Off the cloth already and not in the air for another second: held where they lay
        // in between, rather than fading out and coming back to be taken.
        held = last.taken
        Task {
            try? await Task.sleep(for: .seconds(take.duration + 0.2))
            // Handed over on one frame: the flight's own copies start at these very places,
            // at this very size.
            flight = last
            held = []
        }
    }

    /// The leftovers on their way to the side that took last, led by the round's last card
    /// when it was `laid` down and took nothing.
    private func leftoverFlight(_ leftovers: TableStore.Leftovers, in view: PlayerView,
                                laid: TableStore.Play?) -> CardFlight? {
        let placed = leftovers.cards.filter { $0 != laid?.card }.compactMap { card in
            tableFrames.frames[card].map { CardFlight.Placed(card: card, frame: $0) }
        }
        guard !placed.isEmpty || laid != nil, let seat = seat(onSide: leftovers.side, in: view),
              let destination = anchors.seats[seat] else { return nil }
        let name = seat == view.seat
            ? String(localized: "you", locale: locale)
            : (view.configuration.players[safe: seat]?.name ?? "").shortName()
        var last = CardFlight(played: laid?.card, taken: placed, origin: laid.flatMap { origin(of: $0, in: view) },
                              from: cloth(around: placed), to: destination,
                              cardWidth: flightCardWidth,
                              tint: seatTint(seat),
                              caption: String(localized: "Last cards to \(name)", locale: locale),
                              sweeps: false, endsTheRound: true, isMine: seat == view.seat)
        if let laid { last.laidByYou = laid.seat == view.seat }
        return last
    }

    /// A side put back on a seat: yours if it is yours, otherwise whoever from that side is
    /// on screen. At a table of four either partner will do, since the pile is shared.
    private func seat(onSide side: Int, in view: PlayerView) -> Int? {
        view.configuration.side(ofSeat: view.seat) == side
            ? view.seat
            : view.opponents.first { view.configuration.side(ofSeat: $0.seat) == side }?.seat
    }

    /// Where a played card comes from: the slot it left in your hand, or the badge of
    /// whoever else laid it. Read after the card has already gone from your hand, which is
    /// why the frames are a box: what it last reported stays behind.
    private func origin(of play: TableStore.Play, in view: PlayerView) -> CGPoint? {
        guard play.seat == view.seat else { return anchors.seats[play.seat] }
        return handFrames.frames[play.card].map { CGPoint(x: $0.midX, y: $0.midY) }
    }

    /// Where a played card lands, and where a caption sits: the middle of the cloth, or the
    /// middle of the cards leaving it when the cloth has never reported itself.
    private func cloth(around placed: [CardFlight.Placed]) -> CGPoint {
        guard anchors.cloth == .zero, !placed.isEmpty else { return anchors.cloth }
        let sum = placed.reduce(CGPoint.zero) { total, card in
            CGPoint(x: total.x + card.frame.midX, y: total.y + card.frame.midY)
        }
        return CGPoint(x: sum.x / CGFloat(placed.count), y: sum.y / CGFloat(placed.count))
    }

    /// Whose move it is, and what you have taken so far. The old "Your pile · 12 cards"
    /// pill said the second and nobody could tell what a pile was, so this draws it.
    private func statusRow(_ view: PlayerView) -> some View {
        HStack(spacing: 8) {
            TurnPill(view: view, seat: shownTurnSeat(view), name: turnName(view), home: store.homeSeat,
                     steered: acting(view).seat != view.seat)
            Spacer(minLength: 0)
            // Whoever you brought with you lives in the slack above your own hand.
            companionSquare
            Spacer(minLength: 0)
            sweepTally(view)
            pileButton(view)
        }
        .animation(.spring(duration: 0.4, bounce: 0.25), value: view.scope[view.mySide])
        // Portrait sets the row off the hand below it. Landscape puts it beside it.
        .padding(.bottom, stage.pick(tall: 10, wide: 0))
    }

    @ViewBuilder private func sweepTally(_ view: PlayerView) -> some View {
        if view.scope[view.mySide] > 0 {
            HStack(spacing: 4) {
                BroomMark(size: 13, tint: Palette.cream)
                Text("\(view.scope[view.mySide])")
                    .font(.system(size: 12, weight: .bold))
                    .contentTransition(.numericText())
            }
            .foregroundStyle(Palette.cream)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .glassCapsule(tint: Palette.terracotta)
            .transition(.scale.combined(with: .opacity))
        }
    }

    private func pileButton(_ view: PlayerView) -> some View {
        Button { showsPile = true } label: {
            PileTag(count: view.captureCounts[view.mySide], teams: view.configuration.teams, pop: pilePop,
                    showsLabel: stage.pick(tall: true, wide: false))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(view.configuration.teams
                            ? Text("\(view.captureCounts[view.mySide]) cards taken by us")
                            : Text("\(view.captureCounts[view.mySide]) cards taken"))
        .accessibilityHint("Shows what you have taken so far")
        // Your own captures fly here, which is also where they are counted.
        .seatAnchor(view.seat, in: Self.tableSpace, into: anchors)
    }

    private static let companionSize: CGFloat = 34

    /// Where your animal sits when it is not out on the cloth. Empty: the animal is drawn
    /// over it by `roamingCompanion`, and while it is away a tap here calls it back.
    private var companionSquare: some View {
        Color.clear
            .frame(width: Self.companionSize, height: Self.companionSize)
            .contentShape(.rect)
            .onTapGesture { companionSpot = nil }
            .allowsHitTesting(companionSpot != nil)
            .onGeometryChange(for: CGPoint.self) { proxy in
                let frame = proxy.frame(in: .named(Self.tableSpace))
                return CGPoint(x: frame.midX, y: frame.midY)
            } action: { point in
                companionHome = point
            }
    }

    @ViewBuilder private var roamingCompanion: some View {
        if let view, let home = companionHome, store.companion != .nessuno {
            RoamingCompanion(companion: store.companion, size: Self.companionSize,
                             mood: companionMood(ofSeat: view.seat, in: view),
                             home: home, spot: companionSpot)
                // A fresh one on a turn, so nothing hops home from where the cloth used to be.
                .id(stage)
        }
    }

    /// What the animal at one seat is doing: watching while that player decides, pleased
    /// when they sweep, asleep otherwise. `CompanionView` times the stirring in between.
    ///
    /// By seat rather than by `view`, so each animal reacts to its own player.
    private func companionMood(ofSeat seat: Int, in view: PlayerView) -> Companion.Mood {
        if showsScopa, store.lastPlay?.seat == seat { return .delighted }
        return shownTurnSeat(view) == seat && !gameIsOver ? .watching : .resting
    }

    /// Whose turn it is, by name. Blank when it is yours, which the pill says itself.
    private func turnName(_ view: PlayerView) -> String {
        guard let seat = shownTurnSeat(view), seat != view.seat else { return "" }
        return (view.configuration.players[safe: seat]?.name ?? "").shortName()
    }

    /// The three cards you are holding. The button that plays them is `actionBar`, which
    /// portrait stacks above and landscape sets beside, so the cards are their own view.
    ///
    /// The drag lives inside `HandCards`, and the screen only hears about it at the moments
    /// that change something up here: a card picked up, the finger crossing onto a table
    /// card, the card let go.
    private func handCards(_ view: PlayerView, counsels: [Coach.Counsel]) -> some View {
        HandCards(
            hand: holdsHand ? [] : view.hand,
            picked: selection.card,
            marks: store.practice?.marks(in: view) ?? store.boosterMarks(in: view)
                ?? Dictionary(counsels.map { ($0.card, $0.standing) }, uniquingKeysWith: { first, _ in first }),
            playsAtOnce: selection.playsOnTap(in: view, oneTap: store.oneTapPlays),
            isMyTurn: view.isMyTurn,
            stage: stage,
            lift: lift,
            space: Self.tableSpace,
            frames: handFrames,
            tap: { card, time in tapHand(card, at: time, in: view) },
            pick: { card, time in pickUpHand(card, at: time, in: view) },
            hover: { point in hoverTable(at: point, in: view) },
            drop: { card, point, travel, time in dropHand(card, at: point, travel: travel, time: time, in: view) }
        )
    }

    /// How soon the second tap has to follow the first to play the card rather than put it down.
    private static let doubleTap: TimeInterval = 0.45

    /// First tap picks the card up. A quick second tap plays it when it allows one move
    /// only; a slow one puts it back down. Any second tap used to play it, so a player who
    /// had picked the wrong card had no way to change their mind but the other card.
    ///
    /// A quick second tap that cannot play — two ways to take, or the turn not come yet —
    /// leaves the card up. It was meant as "play", and the card dropping back read as the
    /// double tap failing. VoiceOver's activations are never quick, so there every second
    /// tap counts, and one that cannot play puts the card down.
    ///
    /// A double tap on a card already up puts it down on the first tap, so the quick second
    /// one plays it as if it had been picked fresh, or lifts it again when there is a choice.
    ///
    /// With one tap set to play, the first tap already does what the second would have.
    /// Whatever it cannot play falls through to all of the above unchanged.
    private func tapHand(_ card: Card, at time: Date, in view: PlayerView) {
        // A tap right behind the one that played is the tail of the same burst: the hand on
        // screen has not caught up, and it would pick the played card back up.
        if let playedAt, time.timeIntervalSince(playedAt) < Self.doubleTap { return }
        if store.oneTapPlays, playsOnFirstTap(card, at: time, in: view) { return }
        let quick = pickedAt.map { time.timeIntervalSince($0) < Self.doubleTap } ?? false
        if quick || voiceOver, selection.tapInHand(card, in: view) == .play {
            commit(in: view)
            // On the touch's own clock, which is the one the next tap is measured on.
            playedAt = time
            return
        }
        if quick, !voiceOver, selection.card == card { return }
        if !voiceOver, putDown(card, before: time), playsOnFirstTap(card, at: time, in: view) { return }
        let wasUp = selection.card == card
        withAnimation(.snappy(duration: 0.22)) { selection.select(card, on: view.table) }
        pickedAt = selection.card == nil ? nil : time
        putDownAt = wasUp && selection.card == nil ? (card, time) : nil
    }

    /// Whether the last tap put this card down a moment ago, which makes this tap a double tap's second half.
    private func putDown(_ card: Card, before time: Date) -> Bool {
        guard let putDownAt, putDownAt.card == card else { return false }
        return time.timeIntervalSince(putDownAt.time) < Self.doubleTap
    }

    /// Plays the card when it has one move only, and says whether the tap is spent. A tap
    /// quick on the heels of one that played is the rest of a double tap made from habit:
    /// it is dropped, rather than lifting whichever card slid under the finger or sending
    /// the same card twice before the table has caught up.
    private func playsOnFirstTap(_ card: Card, at time: Date, in view: PlayerView) -> Bool {
        if let playedAt, time.timeIntervalSince(playedAt) < Self.doubleTap { return true }
        var attempt = selection
        guard attempt.tapToPlay(card, in: view) == .play else { return false }
        selection = attempt
        commit(in: view)
        playedAt = time
        return true
    }

    private func pickUpHand(_ card: Card, at time: Date, in view: PlayerView) {
        liftedByDrag = selection.card != card
        guard liftedByDrag else { return }
        withAnimation(.snappy(duration: 0.18)) { selection.select(card, on: view.table) }
        pickedAt = time
    }

    private func hoverTable(at point: CGPoint, in view: PlayerView) {
        let over = tableCard(under: point, in: view)
        if over != hovered { withAnimation(.snappy(duration: 0.15)) { hovered = over } }
    }

    /// How far the finger has to carry a card before the touch is taken for a drag. The
    /// gesture itself starts at twelve points, which is less than a tap that is not quick
    /// drifts, so a slow second tap was being swallowed: the card was picked up again and
    /// never played. Ending this close to where it began means nothing was carried
    /// anywhere, and the touch goes back to being the tap it was meant to be.
    private static let wander: CGFloat = 24

    /// `time` is the touch's own, the clock every tap on the hand is measured on.
    private func dropHand(_ card: Card, at point: CGPoint, travel: CGSize, time: Date, in view: PlayerView) {
        let target = tableCard(under: point, in: view)
        hovered = nil
        guard let target else {
            if hypot(travel.width, travel.height) < Self.wander {
                // The card this touch picked up is a first tap and stays picked up; one
                // that was already up is the second tap, which plays it. With one tap set
                // to play, a first tap is a tap like any other.
                // A card lifted again just after a tap put it down is a double tap's second half too.
                if !liftedByDrag || store.oneTapPlays || putDown(card, before: time) {
                    tapHand(card, at: time, in: view)
                }
            } else if travel.height < -60 {
                throwToTable(card, in: view)
            }
            return
        }
        if let finished = selection.completing(with: target, in: view) {
            selection = finished
            commit(in: view)
        } else {
            withAnimation(.snappy(duration: 0.2)) { selection.toggle(target, on: view.table) }
            playIfTakeIsComplete(in: view)
        }
    }

    /// The one thing to press once a card is picked. It fills whatever it is given: the
    /// screen in portrait, the right-hand column in landscape.
    @ViewBuilder private func actionBar(_ view: PlayerView) -> some View {
        if view.isMyTurn, let action = selection.action(in: view) {
            Button { commit(in: view) } label: {
                HStack(spacing: 8) {
                    if selection.assist.highlightsCaptures, case .take(_, true) = action {
                        BroomMark(size: 18, tint: Palette.cream)
                    }
                    Text(title(for: action))
                        .contentTransition(.opacity)
                }
            }
            .buttonStyle(FilledButtonStyle(
                tint: action.isPlayable ? Palette.terracotta : felt.shade(0.55),
                foreground: action.isPlayable ? Palette.cream : Palette.onTableSoft,
                minHeight: stage.pick(tall: 52, wide: 46)
            ))
            .disabled(!action.isPlayable)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        } else if let scatouch = store.scatouch, view.seat != self.view?.seat {
            ScatouchTurnBar(name: (view.configuration.players[safe: view.seat]?.name ?? "").shortName(),
                            height: stage.pick(tall: 52, wide: 46)) { scatouch.letBotPlay() }
        } else {
            Color.clear.frame(height: stage.pick(tall: 52, wide: 46))
                // The campaign's boosters, in the slot no card is picked to fill.
                .overlay { BoosterTray(store: store, purse: purse, stage: stage, busy: flight != nil || settling != nil || holdsHand, rewound: handleTurn) }
        }
    }

    /// Only drawn while somebody is on the move. Left up on the summaries, it sat there
    /// drained to empty as though the winner were running out of time.
    private func showsTurnClock(_ view: PlayerView) -> Bool {
        view.configuration.turnClock.seconds != nil && view.phase == .playing
    }

    /// The clock, drawn as a bar that drains.
    ///
    /// Four steps a second rather than twenty: every step redraws the bar and its glass for
    /// thirty seconds of every turn. A smooth animation would be worse still, since it keeps
    /// the screen compositing for the whole turn. Stops at empty, which a remote player's
    /// move can be a long while behind.
    private func turnClockBar(_ view: PlayerView) -> some View {
        TimelineView(.explicit(Self.clockTicks(until: deadline))) { timeline in
            let remaining = deadline.map { max($0.timeIntervalSince(timeline.date), 0) } ?? 0
            let total = Double(view.configuration.turnClock.seconds ?? 1)
            let fraction = min(remaining / total, 1)
            VStack(spacing: 4) {
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Palette.cream.opacity(0.12))
                        Capsule()
                            .fill(fraction < 0.25 ? Palette.terracotta : felt.accent)
                            .frame(width: geometry.size.width * fraction)
                    }
                    .glassCapsule()
                }
                .frame(height: 7)
                if fraction < 0.25 {
                    Text(view.isMyTurn ? "Hurry up" : "They are running out of time")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Palette.terracotta)
                }
            }
            .padding(.top, stage.pick(tall: 12, wide: 6))
        }
    }

    private static func clockTicks(until deadline: Date?) -> [Date] {
        guard let deadline else { return [] }
        return Array(stride(from: Date.now, to: deadline, by: 0.25)) + [deadline]
    }

    private func restartClock() {
        guard let seconds = view?.configuration.turnClock.seconds, view?.phase == .playing,
              store.matchFound == nil else {
            deadline = nil
            return
        }
        // A hand held back has not been dealt as far as anyone can see: the clock waits full
        // past the longest hold, and starts again when the cards come in.
        let hold = holdsHand ? Self.moveLag + Self.landingLimit + 1 : 0
        deadline = Date().addingTimeInterval(TimeInterval(seconds) + hold)
    }

    /// When the clock runs out, the table plays the best move for whoever was thinking.
    private func runClock() async {
        guard let deadline else { return }
        let wait = deadline.timeIntervalSinceNow
        guard wait > 0 else { return }
        try? await Task.sleep(for: .seconds(wait))
        guard !Task.isCancelled, let view, view.isMyTurn, view.phase == .playing else { return }
        selection.clear()
        store.playAutomatically(for: view.seat)
    }

    /// The things this player can say without typing: five for everybody, more with a pack.
    ///
    /// Lines, not faces. A sentence takes a capsule where an emoji took a circle, so the row
    /// scrolls rather than shrinking the words down to something nobody can read, and the
    /// button that opens it stays put on the right.
    private var reactionRow: some View {
        HStack(spacing: 8) {
            if showsReactions { reactionChoices }
            Button {
                withAnimation(.spring(duration: 0.42, bounce: 0.25)) { showsReactions.toggle() }
            } label: {
                // An emoji here would be interface, not content, so this one is a symbol.
                Image(systemName: showsReactions ? "xmark" : "face.smiling")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Palette.onTable)
                    .frame(width: 38, height: 38)
            }
            .buttonStyle(.plain)
            .glass(.riviera(), in: .circle)
            .contentShape(.circle)
        }
        .padding(.bottom, stage.pick(tall: 6, wide: 0))
    }

    /// Only what this player owns: the five everybody has, plus any pack.
    private var reactionChoices: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(purse.reactions, id: \.self) { reaction in
                    Button {
                        store.react(reaction)
                        withAnimation(.spring(duration: 0.42, bounce: 0.25)) { showsReactions = false }
                    } label: {
                        SaidLine(reaction: reaction, size: 13)
                            .padding(.horizontal, 13)
                            .frame(height: 38)
                    }
                    .buttonStyle(.plain)
                    .glass(.riviera(), in: .capsule)
                    .contentShape(.capsule)
                }
            }
            .padding(.vertical, 3)
        }
        .scrollClipDisabled()
    }

    @ViewBuilder private func advice(_ view: PlayerView, counsels: [Coach.Counsel]) -> some View {
        if let practice = store.practice {
            PracticeCoach(store: store, practice: practice, view: view, stage: stage)
                .padding(.top, stage.pick(tall: 8, wide: 0))
                .padding(.bottom, stage.pick(tall: 10, wide: 0))
        } else if selection.assist.explains {
            CoachStrip(say: say(in: view, counsels: counsels), stage: stage, oneTap: store.oneTapPlays)
                .padding(.top, stage.pick(tall: 8, wide: 0))
                .padding(.bottom, stage.pick(tall: 10, wide: 0))
        } else {
            hint(view)
        }
    }

    /// What the coach has to say, which is only ever one thing: the card in the air if
    /// there is one, what the hand holds if there is not, and otherwise whoever the table
    /// is waiting on.
    private func say(in view: PlayerView, counsels: [Coach.Counsel]) -> CoachSay {
        guard !gameIsOver, view.phase == .playing else { return .quiet }
        if let card = selection.card, let counsel = counsels.first(where: { $0.card == card }) {
            return .counsel(counsel)
        }
        // While their move is still being shown on the cloth, the strip belongs to them:
        // a learner needs telling what just happened before being asked what to do about it.
        if let reading, let lastMove, lastMove.seat != view.seat {
            return .theirMove(reading, name: lastMove.name.shortName(), yoursNext: turnIsShown(view))
        }
        guard acting(view).isMyTurn, !holdsHand else { return .waiting(turnName(view)) }
        return .lookingAt(counsels)
    }

    private func hint(_ view: PlayerView) -> some View {
        Text(hintText(view))
            .font(.system(size: 12))
            .foregroundStyle(Palette.onTableSoft)
            // Its own line under the hand in portrait; beside the piles in landscape,
            // where it reads as the second line of the same little column.
            .multilineTextAlignment(stage.pick(tall: TextAlignment.center, wide: .leading))
            .padding(.top, stage.pick(tall: 8, wide: 0))
            .padding(.bottom, stage.pick(tall: 12, wide: 0))
    }

    // MARK: Round and game end

    @ViewBuilder private var roundOverlay: some View {
        // The round's leftovers are still crossing the cloth, which is exactly the moment
        // the rule is worth watching, so the summary waits.
        if let view, !holdsSummary {
            switch view.phase {
            case _ where store.practice?.summarises(view.phase) == true:
                practiceSummary(in: view).onAppear { announce(.round(view.roundNumber)) }
            case .roundOver(let score) where store.isDailyDeal:
                dailySummary(score, in: view).onAppear { announce(.round(view.roundNumber)) }
            case .roundOver(let score):
                roundSummary(score, in: view).onAppear { announce(.round(view.roundNumber)) }
            case .finished(let winner):
                finalSummary(winner: winner, in: view).onAppear { announce(.game(view.roundNumber)) }
            default: EmptyView()
            }
        }
    }

    /// Which summary has already been announced, so that one round is announced once.
    private enum Announced: Equatable {
        case round(Int), game(Int)
    }

    /// The sound a summary arrives on.
    ///
    /// It used to sit on `RoundSummary`'s own `onAppear`, which is one appearance too
    /// many. A round with leftovers takes the panel off screen again the moment it is
    /// built — the cards are still crossing the cloth to whoever swept them up, and
    /// `endRound` holds the summary back for them — and then builds it a second time
    /// when they land. Two panels, one round: the chime was heard opening and closing.
    /// Whether it happened at all came down to whether a frame was drawn between the two
    /// halves of the round's arrival, which is why it was only sometimes.
    private func announce(_ summary: Announced) {
        guard announced != summary else { return }
        announced = summary
        Audio.shared.play(.roundOver)
    }

    @ViewBuilder private func practiceSummary(in view: PlayerView) -> some View {
        if let practice = store.practice {
            PracticeSummary(store: store, practice: practice, view: view, totalsTold: $summaryToldIt)
        }
    }

    /// Today's deal is one round, so its end is the end: the same final summary, with the
    /// margin over the bot for a headline.
    private func dailySummary(_ score: RoundScore, in view: PlayerView) -> some View {
        RoundSummary(score: score, view: view, home: store.homeSeat, showsAction: true,
                     caption: String(localized: "Today's deal", locale: locale),
                     title: dailyHeadline(score, in: view),
                     isFinal: true, totalsTold: $summaryToldIt,
                     earnings: earnings, doubling: doubling, boost: boostOffer,
                     experience: gainedExperience,
                     review: store.review == nil ? nil : { showsReview = true },
                     glance: reviewGlance(),
                     showsTarget: false,
                     postcard: Postcard.of(store, view: view),
                     leaveTitle: "Back to the lobby") {
            leave()
        }
        .task(id: store.finishedTally?.gameID) {
            guard let tally = store.finishedTally else { return }
            let paid = await settleDaily(tally)
            if !paid.isEmpty { withAnimation(.spring(duration: 0.45, bounce: 0.2)) { earnings = paid } }
        }
        .onChange(of: summaryToldIt && !pendingToasts.isEmpty) { _, ready in if ready { deliverToasts() } }
    }

    /// Only the host can deal the next round, so only the host gets a button. The review so
    /// far is offered here too: a lesson from round one is worth more before round two.
    private func roundSummary(_ score: RoundScore, in view: PlayerView) -> some View {
        RoundSummary(score: score, view: view, home: store.homeSeat, showsAction: store.isHost,
                     caption: String(localized: "Round \(view.roundNumber)", locale: locale),
                     title: roundHeadline(score, in: view), isFinal: false,
                     totalsTold: $summaryToldIt,
                     review: store.review == nil ? nil : { showsReview = true },
                     glance: reviewGlance(round: view.roundNumber),
                     showsTarget: view.configuration.targetScore > 1) {
            store.dealNextRound()
        }
    }

    /// The game is over for everyone, so every player can leave, host or not. The breakdown
    /// comes from the store: the phase only carries the winner.
    private func finalSummary(winner: Int, in view: PlayerView) -> some View {
        RoundSummary(score: store.lastRoundScore, view: view, home: store.homeSeat, showsAction: true,
                     caption: store.campaignStage?.place ?? String(localized: "Game over", locale: locale),
                     title: winnerHeadline(winner, in: view),
                     isFinal: true, totalsTold: $summaryToldIt,
                     earnings: earnings, doubling: doubling, boost: boostOffer,
                     experience: gainedExperience,
                     review: store.review == nil ? nil : { showsReview = true },
                     glance: reviewGlance(),
                     // A single round's race to one point says nothing the totals do not.
                     showsTarget: view.configuration.targetScore > 1,
                     footnote: summaryFootnote,
                     rivalry: RecordBook.shared.standing(after: store.finishedTally?.gameID)?.line(locale: locale),
                     botRun: botRunChange.flatMap { BotRunLine($0, level: store.botLevel) },
                     verdict: rankedMove(won: winner == view.mySide),
                     awaitingLadder: store.isAwaitingLadder,
                     postcard: Postcard.of(store, view: view),
                     again: playAgainIfAllowed,
                     leaveTitle: store.campaignStage == nil ? "Back to the lobby" : "Back to the map") {
            leave()
        }
        // Paid the moment the summary appears, so the denari are banked by the time anyone
        // taps away. Safe to run twice, because settling is — but the second run pays
        // nothing, so it must not wipe the lines the first one put up.
        .task(id: store.finishedTally?.gameID) {
            guard let tally = store.finishedTally else { return }
            // Read before the first await: leaving the table meanwhile clears it.
            let stage = store.campaignStage
            let countsForRun = store.finishedGameCountsForBotRun
            RecordBook.shared.record(tally, at: store)
            if store.isRanked { store.reportRanked(winnerSeat: winner) }
            var paid = await settle(tally, won: winner == view.mySide, players: view.configuration.seatCount)
            // The tally's side is this phone's seat, whichever seat the view is following.
            if countsForRun { paid += await settleBotRun(tally, won: tally.outcome == .won) }
            paid += await settleChallenge(tally, won: winner == view.mySide)
            Achievements.record(tally, won: winner == view.mySide, streak: store.dailyStreak)
            paid += await recordProgress(tally)
            paid += await CampaignPayout.settle(tally, at: stage, in: view, store: store, purse: purse,
                                                locale: locale)
            if !paid.isEmpty { withAnimation(.spring(duration: 0.45, bounce: 0.2)) { earnings = paid } }
            // Counted for the rating ask, which the lobby makes on the way back in.
            ReviewPrompt.count(tally.gameID, won: winner == view.mySide)
        }
        .onChange(of: summaryToldIt && !pendingToasts.isEmpty) { _, ready in if ready { deliverToasts() } }
    }

    // MARK: Selection

    private var capturable: Set<Card> {
        guard let view else { return [] }
        return selection.capturable(on: view.table)
    }

    private func title(for action: HandSelection.Action) -> LocalizedStringKey {
        switch action {
        case .lay: return selection.assist.highlightsCaptures ? "Lay it on the table" : "Play"
        case .chooseWhatToTake: return "Choose what to take"
        case .notAllowed: return "That take is not allowed"
        case .take(let cards, let sweeps):
            // Naming the take is itself a hint, so only beginners get it.
            guard selection.assist.highlightsCaptures else { return "Take" }
            return sweeps ? "Take \(cards.rankList) and sweep" : "Take \(cards.rankList)"
        }
    }

    /// Which table card the finger is over, if any. Beginners can only drop on a card a take could use.
    ///
    /// The cards overlap, so a finger is over two or three at once. The last one is the
    /// card being pointed at, since the one laid latest lies over the rest. See `OverlapRow`.
    private func tableCard(under point: CGPoint, in view: PlayerView) -> Card? {
        let under = view.table.filter { tableFrames.frames[$0]?.contains(point) == true }
        guard selection.assist.highlightsCaptures else { return under.last }
        // For a beginner, the last one the take could actually use: a drop refused because
        // the card lying over it is not part of the take has no visible reason.
        return under.last { capturable.contains($0) }
    }

    /// Plays the card outright when the take is unambiguous, otherwise leaves it picked to choose from.
    private func throwToTable(_ card: Card, in view: PlayerView) {
        guard view.isMyTurn else { return }
        var attempt = selection
        if attempt.flick(card, in: view) == .play {
            selection = attempt
            commit(in: view)
        } else {
            withAnimation(.snappy(duration: 0.2)) { selection = attempt }
        }
    }

    /// In the checked mode, a finished take plays itself. No legal take contains another, so this is unambiguous.
    private func playIfTakeIsComplete(in view: PlayerView) {
        guard selection.assist.checksBeforeSending, case .take = selection.action(in: view) else { return }
        commit(in: view)
    }

    private func commit(in view: PlayerView) {
        guard view.isMyTurn, let move = selection.move(in: view) else { return }
        // The table and the hand each animate off their own value, so wrapping the whole
        // update in a bouncing spring made the score row overshoot under the status bar.
        store.play(move.card, capturing: move.captures)
        pickedAt = nil
        withAnimation(.snappy(duration: 0.2)) { selection.clear() }
    }

    // MARK: Copy

    private func sideName(_ side: Int, in view: PlayerView) -> String {
        guard view.configuration.teams else {
            return view.configuration.players[safe: side]?.name
                ?? String(localized: "Seat \(side + 1)", locale: locale)
        }
        return side == view.mySide
            ? String(localized: "Us", locale: locale)
            : String(localized: "Them", locale: locale)
    }

    /// What each side took since the last deal, you first, and the piles noted for the next.
    /// A new round's piles start again from nothing.
    private func takenSinceLastDeal() -> [HandTake] {
        guard let view else { return [] }
        let now = view.captureCounts
        let before = pilesAtDeal.round == view.roundNumber && pilesAtDeal.counts.count == now.count
            ? pilesAtDeal.counts : Array(repeating: 0, count: now.count)
        pilesAtDeal = (view.roundNumber, now)
        // The first hand of a round has nothing before it to count.
        guard view.handNumber > 1 else { return [] }
        let sides = now.indices.sorted { a, b in a == view.mySide ? true : b == view.mySide ? false : a < b }
        return sides.map { side in
            let name = side == view.mySide && !view.configuration.teams
                ? String(localized: "You", locale: locale) : sideName(side, in: view)
            return HandTake(side: side, name: name, cards: max(now[side] - before[side], 0))
        }
    }

    /// Where a highlight's plate sits, as a fraction of the table's height.
    ///
    /// Not centred: the prize is on its way to somebody's pile, so the banner sits on that
    /// side of the table. An opponent's rides up over their end, covering the last-play chip.
    /// Yours stays down between the table and the status row, covering the stock count
    /// whole, since your hand must not be covered at the moment the seven is called.
    ///
    /// Landscape sits both a little higher: the table comes out of about 390 points there
    /// instead of 850, so the same fraction is much further down the cloth.
    private var highlightHeight: CGFloat {
        highlight?.by.isEmpty ?? true
            ? stage.pick(tall: 0.485, wide: 0.45)
            : stage.pick(tall: 0.22, wide: 0.18)
    }

    /// The finished game read back, for the seat whose phone this is. Nil until the review
    /// has landed, which on a phone is well before the summary has finished telling.
    ///
    /// `round` scopes it to one round, for the panel headed with one. Without it the
    /// accuracy on "Round 3" was the average over rounds one to three, which converges to
    /// the same figure every time.
    private func reviewGlance(round: Int? = nil) -> GameReview.Summary? {
        guard let review = store.review, let seat = store.reviewedSeat else { return nil }
        return review.summary(forSeat: seat, round: round)
    }

    /// The small line under the summary: what the ladder made of a ranked game, or the
    /// pack this one earned.
    ///
    /// The league wins where there is one. A ranked game is the one table with something
    /// at stake beyond the hand, and a pack does not go anywhere — the album is where it
    /// is opened, and the lobby's own door is already wearing a count of what is waiting.
    private var summaryFootnote: String? {
        if let rank = rankFootnote { return rank }
        guard earnedPack else { return nil }
        return String(localized: "A pack is waiting in the album", locale: locale)
    }

    /// "Silver II · +20", or "Gran Maestro · 340 pts · +15", once the ladder has answered a
    /// ranked game.
    private var rankFootnote: String? {
        if store.isRanked, store.isCalledOff {
            return String(localized: "Off the ladder: somebody left early", locale: locale)
        }
        guard store.isRanked, let rank = store.rank else { return nil }
        let title = rank.standing.titleWithPoints(locale: locale)
        guard let change = store.rankChange else { return title }
        return "\(title) · \(change >= 0 ? "+" : "−")\(abs(change))"
    }

    /// Where the league stood before this ranked game and where it stands now, which is
    /// everything `RankedVerdict` needs to run the bar. Nil until the ladder has answered,
    /// and nil for a game it answered without moving anybody.
    private func rankedMove(won: Bool) -> RankedVerdict.Move? {
        guard store.isRanked, let rank = store.rank, let change = store.rankChange else { return nil }
        // The change the Worker sends is the one it *applied*, floor and ceiling included,
        // so the rating before the game is exactly the rating after it less the change.
        return RankedVerdict.Move(before: rank.rating - change, after: rank.rating, won: won,
                                  streak: rank.streak ?? 0, isHouse: store.ladderTable == .house,
                                  wasSaved: keptRunFor == store.rankedID.uuidString,
                                  place: rank.grand?.place, isCampione: rank.isCampione)
    }

    // MARK: Keeping a run

    @ViewBuilder private var keepRunOverlay: some View {
        if let runOffer, let runOffered {
            KeepRunCard(run: runOffered.run, phase: runOffer, keep: keepRun) {
                withAnimation(.easeOut(duration: 0.2)) { self.runOffer = nil }
            }
            .transition(.opacity)
        }
    }

    /// Asked once per ranked loss that broke a run of two or more, after the verdict's bar
    /// has run: the loss is told before it is softened.
    private func offerToKeepRun() async {
        guard let keep = store.keepableRun, ads.isReady, runOffered != keep else { return }
        ads.prepareReward(.keepRun)
        try? await Task.sleep(for: .seconds(3.2))
        guard !Task.isCancelled, store.keepableRun == keep, !isLeaving else { return }
        runOffered = keep
        withAnimation(.easeOut(duration: 0.2)) { runOffer = .offered }
    }

    /// The video, then the ladder. A ladder out of reach is asked again without a second video.
    private func keepRun() {
        guard let phase = runOffer, phase != .watching, phase != .kept, let gameID = runOffered?.gameID else { return }
        runOffer = .watching
        Task {
            if phase != .unsent {
                switch await ads.watchRewarded(.keepRun) {
                case .watched: break
                case .unavailable: runOffer = .noVideo; return
                case .closedEarly: runOffer = .offered; return
                }
            }
            guard await store.keepRun() else { runOffer = .unsent; return }
            keptRunFor = gameID
            Audio.shared.play(.purchase)
            runOffer = .kept
            try? await Task.sleep(for: .seconds(1.8))
            withAnimation(.easeOut(duration: 0.25)) { runOffer = nil }
        }
    }

    /// What this ranked table pays, over the deal that opens it.
    ///
    /// Held back until the ladder has answered for the other chairs, since a banner that
    /// said "vs Unranked" and then corrected itself is worse than silence. Shown once, on
    /// the first deal of the table.
    private func tellStakes() async {
        // Only where the ladder is watching, and only ever for what it will actually pay:
        // a table against the house pays a win in full while the day's allowance lasts, and
        // nothing once it is spent. The banner says whichever it is.
        guard store.ladderTable != nil, !stakesTold, let odds = rankedOdds() else { return }
        holdForStakes(true)
        // Behind the hand banner, which owns the first beat of a deal, and never under the
        // match-found moment, which covers the table while it is up.
        try? await Task.sleep(for: .milliseconds(2600))
        while store.matchFound != nil, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(150)) }
        // Marked told only once it is actually being told: this task is keyed on who is
        // sitting at the table, and a chair filling during the wait cancels it.
        guard !Task.isCancelled, !stakesTold else { return holdForStakes(false) }
        stakesTold = true
        withAnimation(.spring(duration: 0.4, bounce: 0.28)) { stakes = odds }
        Audio.shared.play(.notice, gain: 0.7)
        // Long enough for two medals and two numbers; a tap puts it away sooner.
        try? await Task.sleep(for: .seconds(2.8))
        // Cleared whether or not the wait was cut short: a banner left up is worse than
        // one cut off.
        withAnimation(.easeOut(duration: 0.35)) { stakes = nil }
    }

    /// Holds or lets go of the table for the stakes. The bots' hold carries a deadline past
    /// the banner's own time, so a release lost on the way cannot leave them waiting.
    private func holdForStakes(_ holds: Bool) {
        holdsForStakes = holds
        if holds { store.holdBots(for: .seconds(8)) } else { store.releaseBots() }
    }

    /// Both sides of a ranked table as the ladder rates them. Nil where this phone does
    /// not know its own league yet, which is every ranked game before the first one.
    private func rankedOdds() -> RankedStakes.Odds? {
        guard let mine = store.rank, let view = store.view, let kind = store.ladderTable else { return nil }
        // The other side, not the other seats: `opponents` holds your partner too at a duo,
        // and averaging them in would price the game against your own friend's league.
        let facing = view.opponents.filter { view.configuration.side(ofSeat: $0.seat) != view.mySide }
        var odds: RankedStakes.Odds
        switch kind {
        case .people:
            // Only the real chairs across the table, because only they are rated. The house
            // wears a rosette so its seat does not give itself away (see `houseRank`), and
            // counting one in would promise points for beating a machine.
            let rated = facing.filter { !$0.player.isBot }.compactMap { store.rank(of: $0.player) }
            odds = RankedStakes.odds(mine: mine.rating, theirs: rated.map(\.rating), streak: mine.streak ?? 0)
            odds.theirRecord = rated.count == 1 ? RankedStakes.Record(rated[0]) : nil
        case .house:
            let across = facing.compactMap { store.rank(of: $0.player) }.first
            odds = RankedStakes.houseOdds(mine: mine.rating, theirs: across?.rating,
                                          counting: mine.house?.isCounting ?? true, streak: mine.streak ?? 0,
                                          win: mine.house?.win, loss: mine.house?.loss)
            odds.housePlayed = mine.house?.playedToday
            odds.housePerDay = mine.house?.perDay ?? Ranking.houseGamesPerDay
            odds.theirRecord = facing.count == 1 ? across.flatMap { RankedStakes.Record($0) } : nil
        }
        odds.myRecord = RankedStakes.Record(mine)
        return odds
    }

    /// The one ad anybody asks for, on the last summary: watch it and the game pays out
    /// again, or the ad's own `reward` if the game paid less. Only a game that paid
    /// something, only once, and never a wager.
    private var doubling: Doubling? {
        let total = gameEarned
        guard !doubled, store.stake == nil, total.isCredit, ads.isReady,
              let gameID = store.finishedTally?.gameID else { return nil }
        let amount = max(total, ads.reward)
        return Doubling(amount: amount, repeatsGame: amount == total, isWatching: isDoubling,
                        noVideo: noVideo) { double(amount, gameID: gameID) }
    }

    /// Only what the game itself earned. A level, a task, a streak or a campaign prize is
    /// paid once, so neither an ad nor a run of doubled games pays it a second time.
    private var gameEarned: Denari {
        earnings.filter { Earning(rawValue: $0.id) != nil }.reduce(Denari.zero) { $0 + $1.value }
    }

    /// A run of doubled games, offered where it pays: under a game that just paid, while no
    /// run is going and the purse can cover one. Never on a wager, which pays only the pot.
    private var boostOffer: BoostOffer? {
        guard store.stake == nil, gameEarned.isCredit, let gameID = store.finishedTally?.gameID else { return nil }
        let left = purse.purse.boostedGamesLeft
        let phase: BoostOffer.Phase
        if boughtBoost {
            phase = .running(left: left)
        } else if isBuyingBoost {
            phase = .buying
        } else if left == 0, purse.purse.canAffordBoost {
            // This game spent the last of a run: a new one starts with the next game.
            phase = .offered(renews: earnings.contains { $0.id == Boost.note })
        } else {
            return nil
        }
        return BoostOffer(phase: phase, leaves: purse.balance - Boost.price) { buyBoost(gameID: gameID) }
    }

    /// Today's deal, paid: the deal itself, and the mark on the run if this one reached it.
    private func settleDaily(_ tally: RewardTally) async -> [PayoutLine] {
        RecordBook.shared.record(tally, at: store)
        let awards = await purse.settle(tally)
        var paid = awards.map { PayoutLine($0, locale: locale) }
        paid += await boosts(on: awards, gameID: tally.gameID)
        if let milestone = store.streakMilestone, let day = store.dailyDay,
           let credited = await purse.award(milestone, day: day) {
            paid.append(PayoutLine(id: "streak", title: streakTitle(milestone), value: credited))
        }
        // Settling twice hands nothing over the second time, so it must not clear the first.
        // The card waits in the lobby, turned over when it is tapped there.
        if let day = store.dailyDay, let gift = await DailyCardPayout.settle(
            tally, day: day, store: store, purse: purse, toaster: toaster, locale: locale, offersVideo: ads.isReady),
           gift.hasCard {
            store.waitingDailyCard = gift
        }
        paid += await settleChallenge(tally, won: tally.outcome == .won)
        Achievements.record(tally, won: tally.outcome == .won, streak: store.dailyStreak)
        paid += await recordProgress(tally)
        return paid
    }

    /// The slow progress a finished game makes: experience on the bar, and a game towards
    /// the next pack. Both are shown on the summary; a level or a pack is also news.
    ///
    /// Returns what the levels reached paid, for the payout on the summary. Every level
    /// crossed is paid, not only the last, and a milestone among them leaves its pack in the
    /// album — but only when its denari were fresh, since the ledger is what knows whether
    /// this level was already reached and paid on the player's other device.
    private func recordProgress(_ tally: RewardTally) async -> [PayoutLine] {
        var paid: [PayoutLine] = []
        if let gain = Experience.record(tally) {
            withAnimation(.spring(duration: 0.45, bounce: 0.2)) { gainedExperience = gain }
            var gifted: PackTier?
            for number in stride(from: gain.before.number + 1, through: gain.after.number, by: 1) {
                guard let credited = await purse.awardLevel(number) else { continue }
                paid.append(PayoutLine(id: "level.\(number)",
                                       title: String(localized: "Level \(number) reached", locale: locale),
                                       value: credited))
                if Level.isMilestone(number) {
                    store.albumBook.give(Level.milestonePack)
                    gifted = Level.milestonePack
                }
            }
            if gain.levelledUp {
                let detail = if let gifted {
                    String(localized: "A \(gifted.title) pack is waiting in the album", locale: locale)
                } else {
                    String(localized: "\(gain.after.toGo) XP to level \(gain.after.number + 1)", locale: locale)
                }
                pendingToasts.append(Toast(
                    symbol: "star.fill", tint: Palette.gold,
                    title: String(localized: "Level \(gain.after.number) reached", locale: locale),
                    detail: detail))
            }
            if gifted != nil { earnedPack = true }
        }
        if store.albumBook.countFinishedGame() {
            earnedPack = true
            pendingToasts.append(Toast(
                symbol: "gift.fill", tint: Palette.terracotta,
                title: String(localized: "You earned a pack", locale: locale),
                detail: String(localized: "Open it in the album", locale: locale)))
        }
        if summaryToldIt { deliverToasts() }
        return paid
    }

    /// Hands the held news to the toaster, a beat after the totals so the headline is read
    /// first. Not tied to this screen: leaving the table in that beat must not lose it.
    private func deliverToasts() {
        guard !pendingToasts.isEmpty else { return }
        let news = pendingToasts
        pendingToasts = []
        let toaster = toaster
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            news.forEach(toaster.post)
        }
    }

    /// The week's tasks, counted, and paid for each one this game finished — plus the bonus
    /// if it finished the last of them.
    ///
    /// Every finished game goes through here, whatever kind of table it was: the week counts
    /// across all of them, unlike the daily deal.
    private func settleChallenge(_ tally: RewardTally, won: Bool) async -> [PayoutLine] {
        guard let finish = store.recordChallenge(tally, won: won) else { return [] }
        let week = store.challenges.week
        let goals = store.challenges.goals
        var paid: [PayoutLine] = []
        for slot in finish.slots {
            guard let credited = await purse.award(goals[slot], slot: slot, week: week) else { continue }
            paid.append(PayoutLine(id: "challenge.\(slot)",
                                   title: String(localized: "A task for the week", locale: locale),
                                   value: credited))
        }
        if finish.week, let credited = await purse.awardWeek(week) {
            paid.append(PayoutLine(id: "challenge.week",
                                   title: String(localized: "Every task this week", locale: locale),
                                   value: credited))
        }
        return paid
    }

    /// The run against the bots: this game counted, what a win on it adds, and the pack every
    /// fifth win in a row leaves in the album. A run's packs are keyed on the run and its
    /// length, so the same mark is never handed over twice.
    ///
    /// The bonus is paid once, like a level or a task: it is not the game's own pay, so
    /// neither the ad nor a run of doubled games pays it again.
    private func settleBotRun(_ tally: RewardTally, won: Bool) async -> [PayoutLine] {
        guard let change = store.botRunBook.record(game: tally.gameID, won: won, level: store.botLevel) else { return [] }
        withAnimation(.spring(duration: 0.45, bounce: 0.2)) { botRunChange = change }
        var paid: [PayoutLine] = []
        if let credited = await purse.awardBotRun(change.bonus, gameID: tally.gameID) {
            paid.append(PayoutLine(id: "botRun",
                                   title: String(localized: "\(change.wins) wins in a row", locale: locale),
                                   value: credited))
        }
        if let pack = change.pack, let run = change.run,
           await purse.claim("botrun/\(run.uuidString)/\(change.wins)") == true {
            store.albumBook.give(pack)
            earnedPack = true
            pendingToasts.append(Toast(
                symbol: "flame.fill", tint: Palette.terracotta,
                title: String(localized: "\(change.wins) wins in a row", locale: locale),
                detail: String(localized: "A \(pack.title) pack is waiting in the album", locale: locale)))
        } else if change.isNewBest {
            pendingToasts.append(Toast(
                symbol: "flame.fill", tint: Palette.gold,
                title: String(localized: "Your best run yet", locale: locale),
                detail: String(localized: "\(change.wins) wins in a row against the bots", locale: locale)))
        }
        return paid
    }

    private func streakTitle(_ milestone: Streaks.Milestone) -> String {
        if let felt = milestone.felt {
            return String(localized: "\(milestone.days) days in a row · \(felt.title) felt", locale: locale)
        }
        return String(localized: "\(milestone.days) days in a row", locale: locale)
    }

    /// Back to the lobby, with whatever ad the pacing allows on the way. Once per game.
    private func leave() {
        guard !isLeaving else { return }
        isLeaving = true
        Task {
            await ads.endOfGame()
            if let toast = endTrial() { toaster.hold(toast) }
            store.leaveTable()
            isLeaving = false
        }
    }

    /// Takes off what was tried for the game just finished, and says what keeping it costs.
    private func endTrial() -> Toast? {
        guard let item = store.tryOn.endIfSpent() else { return nil }
        return Toast(symbol: "tag.fill", tint: Palette.gold,
                     title: String(localized: "\(item.title) went back to the shop", locale: locale),
                     detail: String(localized: "Yours to keep for \(item.price.coins) denari", locale: locale))
    }

    /// The button's action, or nothing where this phone cannot deal again.
    private var playAgainIfAllowed: (() -> Void)? {
        store.canPlayAgain ? { playAgain() } : nil
    }

    /// The same seats, a new hand, with whatever ad the pacing allows in between. Players
    /// who only ever tapped "Play again" never met one, however many games they played.
    private func playAgain() {
        guard !isLeaving else { return }
        isLeaving = true
        Task {
            await ads.endOfGame()
            if let toast = endTrial() { toaster.post(toast) }
            store.playAgain()
            isLeaving = false
        }
    }

    private func double(_ amount: Denari, gameID: UUID) {
        guard !isDoubling else { return }
        isDoubling = true
        noVideo = false
        Task {
            defer { isDoubling = false }
            // Paid on the network's word that it was watched to the end, and keyed on the
            // game, so the same game can never be doubled twice however the taps land.
            switch await ads.watchRewarded() {
            case .watched: break
            case .unavailable: noVideo = true; return
            case .closedEarly: return
            }
            // A save that failed shows through the purse's problem, not as a payout.
            guard await purse.earnFromAd(amount, key: "double/\(gameID.uuidString)") else { return }
            withAnimation(.spring(duration: 0.45, bounce: 0.2)) {
                earnings.append(PayoutLine(id: "double", title: String(localized: "Watched an ad", locale: locale), value: amount))
                doubled = true
            }
            Audio.shared.play(.purchase)
        }
    }

    /// Buys the run on the summary and spends its first game on this one, so the double lands
    /// in the payout as the player watches and the total goes up by it. A game that already
    /// spent the last of a run is not paid again: the ledger has its double.
    private func buyBoost(gameID: UUID) {
        guard !isBuyingBoost, !boughtBoost else { return }
        let earned = gameEarned
        isBuyingBoost = true
        Task {
            defer { isBuyingBoost = false }
            // A shortfall or a failed save shows through the purse's problem.
            guard await purse.buyBoost() else { return }
            let lines = await boosts(on: earned, gameID: gameID, counting: false)
            // Beside the game's own lines and the pass's, not under a level or a task: the
            // double is those lines again.
            let slot = earnings.lastIndex { Earning(rawValue: $0.id) != nil || $0.id == Boost.passNote }
            withAnimation(.spring(duration: 0.45, bounce: 0.2)) {
                earnings.insert(contentsOf: lines, at: slot.map { $0 + 1 } ?? earnings.endIndex)
                boughtBoost = true
            }
            Audio.shared.play(.purchase)
        }
    }

    /// What the game paid. A wager table pays the pot and nothing else; the stake is
    /// already gone, so a loss is shown as the loss it was rather than as nothing.
    private func settle(_ tally: RewardTally, won: Bool, players: Int) async -> [PayoutLine] {
        guard let stake = store.stake else {
            let awards = await purse.settle(tally)
            return awards.map { PayoutLine($0, locale: locale) } + (await boosts(on: awards, gameID: tally.gameID))
        }
        if won, let pot = await purse.payOut(stake, players: players, gameID: store.wagerID) {
            return [PayoutLine(id: "pot", title: String(localized: "The pot", locale: locale), value: pot)]
        }
        if !won {
            return [PayoutLine(id: "stake", title: String(localized: "Stake lost", locale: locale), value: -stake.amount)]
        }
        return []
    }

    /// The no-ads pass's half again and a bought run's double, on what the game itself just
    /// paid. Nothing when it paid nothing fresh, so a summary drawn twice adds no line.
    private func boosts(on awards: [Award], gameID: UUID) async -> [PayoutLine] {
        await boosts(on: awards.reduce(Denari.zero) { $0 + $1.value }, gameID: gameID)
    }

    /// `counting` puts the games left on the double's line. Not for a run bought on the
    /// summary, whose ticket already says it.
    private func boosts(on earned: Denari, gameID: UUID, counting: Bool = true) async -> [PayoutLine] {
        await purse.boost(earned, gameID: gameID, withPass: ads.pass.isOwned).map { entry in
            guard case .granted(Boost.note) = entry.reason else {
                return PayoutLine(id: Boost.passNote, title: String(localized: "Ad-free bonus", locale: locale),
                                  value: entry.amount)
            }
            return PayoutLine(id: Boost.note, title: boostTitle(counting: counting), value: entry.amount)
        }
    }

    private func boostTitle(counting: Bool) -> String {
        let left = purse.purse.boostedGamesLeft
        guard counting else { return String(localized: "Double winnings", locale: locale) }
        if left == 0 { return String(localized: "Double winnings · last game", locale: locale) }
        return String(localized: "Double winnings · \(left) left", locale: locale)
    }

    /// Who won the game, said to whoever is holding the phone.
    private func winnerHeadline(_ winner: Int, in view: PlayerView) -> String {
        // Ranked is told in the ladder's own words: what follows the headline there is a
        // league moving rather than a row of denari. Not a game called off, which moved nothing.
        if store.isRanked, !store.isCalledOff {
            return winner == view.mySide
                ? String(localized: "Victory", locale: locale)
                : String(localized: "Defeat", locale: locale)
        }
        if winner == view.mySide {
            return String(localized: view.configuration.teams ? "We win!" : "You win!", locale: locale)
        }
        return view.configuration.teams
            ? String(localized: "They win", locale: locale)
            : String(localized: "\(sideName(winner, in: view)) wins", locale: locale)
    }

    /// The margin over the bot, which is what today's deal is scored on. Level is a
    /// loss on the ladder, and the headline says so rather than calling it square.
    private func dailyHeadline(_ score: RoundScore, in view: PlayerView) -> String {
        let margin = (score.points[safe: 0] ?? 0) - (score.points[safe: 1] ?? 0)
        if margin > 0 { return String(localized: "You, by \(margin)", locale: locale) }
        if margin < 0 { return String(localized: "Hugo, by \(-margin)", locale: locale) }
        return String(localized: "Level, so Hugo", locale: locale)
    }

    /// Who came out ahead this round, said the way a person would say it.
    private func roundHeadline(_ score: RoundScore, in view: PlayerView) -> String {
        guard let best = score.points.max(), best > 0 else {
            return String(localized: "Nobody scored", locale: locale)
        }
        let leaders = score.points.indices.filter { score.points[$0] == best }
        guard leaders.count == 1, let side = leaders.first else {
            return String(localized: "All square", locale: locale)
        }
        if side == view.mySide {
            return String(localized: view.configuration.teams ? "We take the round" : "You take the round", locale: locale)
        }
        return view.configuration.teams
            ? String(localized: "They take the round", locale: locale)
            : String(localized: "\(sideName(side, in: view)) takes the round", locale: locale)
    }

    private func hintText(_ view: PlayerView) -> LocalizedStringKey {
        // The turn pill already names who is playing, so there is nothing to add.
        guard turnIsShown(view) else { return " " }
        switch selection.action(in: view) {
        case .none: return store.oneTapPlays ? "Tap a card to play it" : "Tap a card, or swipe it up to play"
        case .lay:
            return selection.assist.highlightsCaptures ? "Nothing on the table matches it" : "Tap the cards to take, or play it down"
        case .chooseWhatToTake:
            return selection.assist.highlightsCaptures ? "Tap the outlined cards to take them" : "Tap the cards you want to take"
        case .notAllowed, .take: return "Swipe the card up, or use the button"
        }
    }
}

// MARK: - Pieces

extension String {
    /// A name cut short enough to sit inside a chip beside other things. Game Center display
    /// names have no length limit, and left whole one like "Massimiliano Bartolomeo" pushed
    /// the pile count off the end of the status row.
    func shortName(_ limit: Int = 12) -> String {
        guard count > limit else { return self }
        return prefix(limit).trimmingCharacters(in: .whitespaces) + "…"
    }
}
