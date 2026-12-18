import SwiftUI
import ScopaCore
import ScopaRewards

/// The solo campaign: a road through Italy, region by region, a table at every stop.
///
/// Takes nothing at init: the table and the purse come down the environment from
/// `ContentView`. Opened from the lobby, and again on the walk back from a campaign game,
/// when the stars just won are struck and the next table's road is drawn in, once.
struct CampaignView: View {
    @Environment(TableStore.self) private var store
    @Environment(PurseStore.self) private var purse
    @Environment(\.dismiss) private var dismiss

    @State private var selected: CampaignStage?
    @State private var moment = CampaignMoment()
    /// The region whose last table was just won, for its prize card.
    @State private var prize: CampaignRegion?
    /// The sheet across, which the map's grounds fill.
    @State private var span: CGFloat = 0
    /// Who else sits at each table, by stage number.
    @State private var tables: [Int: Ladder.CampaignTable] = [:]
    @State private var showsBoard = DebugLaunch.showsCampaignBoard
    /// A house rule or mode being taught, before a table that brings it in or because it was asked for.
    @State private var lesson: Lesson?
    /// The table to deal once its lesson has been read and the sheet is gone.
    @State private var dealsAfterLesson: CampaignStage?
    /// The rule to practise once the lesson that asked for it is gone.
    @State private var practisesAfterLesson: HouseRule?
    /// The lives sheet, from the header's hearts or a table's card once they have run out.
    @State private var showsLives = DebugLaunch.livesSheet != nil
    /// Which half of the header's pill opened it.
    @State private var livesFocus: LivesSheet.Focus = DebugLaunch.livesSheet == .boosters ? .boosters : .lives
    /// A quick game to deal once the lives sheet is gone, as the map closes.
    @State private var quickAfterLives = false

    struct Lesson: Identifiable {
        let id = UUID()
        let pages: [LessonPage]
        /// The table the lesson stands in front of. Nil when it is only being read.
        var stage: CampaignStage?
    }

    private var book: CampaignBook { store.campaignBook }
    private var lives: CampaignLives { store.campaignLives }
    /// A phone's width, centred on an iPad.
    private static let maxWidth: CGFloat = 560
    /// The column the road is laid in.
    private var width: CGFloat { min(span, Self.maxWidth) }

    var body: some View {
        ScrollViewReader { proxy in
            SheetScaffold(title: "Campaign", subtitle: "A hundred and forty-four tables, across Italy, over the sea and home again. Win one to open the road to the next.",
                          close: close, bleeds: true, accessory: AnyView(headerButtons)) {
                content(proxy)
            } bottom: {
                card(proxy)
            }
            .overlay { prizeOverlay }
            .animation(.spring(duration: 0.45, bounce: 0.2), value: prize)
            .task { await walkBack(proxy) }
            .task { await meetTheRoad() }
            .sheet(isPresented: $showsBoard) { CampaignBoardSheet(store: store).coversBanner() }
            .sheet(item: $lesson, onDismiss: dealAfterLesson) { lesson in
                HouseRuleLesson(pages: lesson.pages, onFinish: lesson.stage.map { stage in
                    { HouseRuleLessons.learn(lesson.pages); dealsAfterLesson = stage }
                }, practise: { practisesAfterLesson = $0 })
                .coversBanner()
            }
            .sheet(isPresented: $showsLives, onDismiss: quickGameAfterLives) {
                LivesSheet(lives: lives, boosters: store.boosters, focus: livesFocus) { quickAfterLives = true }
            }
            .task { showDebugLesson() }
            .environment(\.practiseRule) { practise($0) }
            .livesClock(lives)
        }
    }

    /// The map is the sheet's surface, edge to edge: no card laid on the cloth, so nothing
    /// square sits inside the sheet's rounded corners. The tally stands on the head of the
    /// first region's plate, which runs on up under the header.
    private func content(_ proxy: ScrollViewProxy) -> some View {
        VStack(spacing: 0) {
            progress
                .frame(maxWidth: Self.maxWidth)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .frame(maxWidth: .infinity)
                .background(CampaignRegion.liguria.ground.light)
            if span > 0 {
                CampaignMap(book: book, width: width, span: span, selected: selected, moment: moment,
                            you: badge, tables: tables) { tap($0, proxy) }
            }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { span = $0 }
    }

    private var badge: SeatBadge {
        SeatBadge(name: store.playerName, tint: Palette.seat(0), size: 26, mark: store.seatMark,
                  cornice: store.cornice, livery: store.livery)
    }

    /// Stars over the whole road, and the table it has reached.
    private var progress: some View {
        HStack(spacing: 10) {
            Image(systemName: "star.fill")
                .foregroundStyle(Palette.goldLight)
            Text("\(book.totalStars) of \(CampaignBook.maxStars) stars")
                .monospacedDigit()
            Spacer(minLength: 8)
            Text(verbatim: "\(book.current.place) · \(book.current.number)/\(Campaign.stages.count)")
                .foregroundStyle(Palette.onTableSoft)
                .lineLimit(1)
        }
        .font(.system(size: 14, weight: .semibold))
        .foregroundStyle(Palette.onTable)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .glassPanel()
    }

    @ViewBuilder private func card(_ proxy: ScrollViewProxy) -> some View {
        if let selected {
            CampaignStageCard(stage: selected, stars: book.stars(of: selected), run: book.run(at: selected),
                              nextLife: lives.canPlay(selected) ? nil : lives.nextLife, showLives: openLives) {
                withAnimation(.spring(duration: 0.35, bounce: 0.15)) { self.selected = nil }
            } explain: { pages in
                lesson = Lesson(pages: pages)
            } play: {
                play(selected)
            }
            .frame(maxWidth: Self.maxWidth)
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .id(selected.id)
        }
    }

    /// The lives and the board, in the header beside the close button.
    private var headerButtons: some View {
        HStack(spacing: 8) {
            LivesPill(lives: lives, boosters: purse.isReady ? store.boosters.total(in: purse.purse) : nil) {
                livesFocus = $0
                showsLives = true
            }
            boardButton
        }
    }

    /// The board, in the header beside the close button.
    private var boardButton: some View {
        Button {
            Audio.shared.play(.tap)
            showsBoard = true
        } label: {
            Image(systemName: "trophy.fill")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Palette.goldLight)
                .frame(width: 34, height: 34)
                .glass(.riviera(), in: .circle)
                .overlay { Circle().strokeBorder(Palette.gold.opacity(0.30), lineWidth: 1) }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Campaign board")
    }

    /// Hands the road to the ladder in case it never heard it, and reads who sits where.
    private func meetTheRoad() async {
        CampaignStandings.report(book, store: store)
        let found = await CampaignStandings.tables()
        withAnimation(.easeOut(duration: 0.3)) { tables = found }
    }

    // MARK: Actions

    private func tap(_ stage: CampaignStage, _ proxy: ScrollViewProxy) {
        guard book.isUnlocked(stage), moment.unlocking != stage else { return Audio.shared.play(.refused) }
        Audio.shared.play(.tap)
        withAnimation(.spring(duration: 0.35, bounce: 0.15)) { selected = selected == stage ? nil : stage }
        withAnimation(.easeInOut(duration: 0.4)) { proxy.scrollTo(CampaignLayout.anchor(stage.id), anchor: Self.overCard) }
    }

    /// High enough on screen that the card at the foot does not cover the table it is about.
    private static let overCard = UnitPoint(x: 0.5, y: 0.3)

    /// A rule or mode nobody has taught this phone yet is taught first, and the cards follow.
    /// Out of lives, the lives sheet stands in front instead.
    private func play(_ stage: CampaignStage) {
        guard lives.canPlay(stage) else { return openLives() }
        let unlearned = HouseRuleLessons.unlearned(at: stage)
        guard unlearned.isEmpty else {
            lesson = Lesson(pages: unlearned, stage: stage)
            return
        }
        deal(stage)
    }

    private func openLives() {
        livesFocus = .lives
        showsLives = true
    }

    /// The lives sheet's quick game: the map goes, and the lobby's own deal follows.
    private func quickGameAfterLives() {
        guard quickAfterLives else { return }
        quickAfterLives = false
        book.showsMap = false
        dismiss()
        store.playQuickGame()
    }

    private func dealAfterLesson() {
        if let rule = practisesAfterLesson {
            practisesAfterLesson = nil
            dealsAfterLesson = nil
            return practise(rule)
        }
        guard let stage = dealsAfterLesson else { return }
        dealsAfterLesson = nil
        deal(stage)
    }

    /// `-houseLesson napola,rimonta` opens the lesson over the map.
    private func showDebugLesson() {
        let pages = DebugLaunch.lessonPages
        guard !pages.isEmpty else { return }
        lesson = Lesson(pages: pages, stage: Campaign.stages.first)
    }

    private func deal(_ stage: CampaignStage) {
        book.showsMap = false
        dismiss()
        store.playCampaign(stage)
    }

    /// The practice table for a rule. Leaving it comes back here.
    private func practise(_ rule: HouseRule) {
        book.showsMap = false
        dismiss()
        store.playPractice(rule)
    }

    private func close() {
        book.showsMap = false
        dismiss()
    }

    // MARK: The walk back

    /// Scrolls to where the road is, and if a game has just been played there, plays out
    /// what it did: the stars struck one by one, the road to the next table drawn in, the
    /// table opening, and a region's prize if that was its last.
    private func walkBack(_ proxy: ScrollViewProxy) async {
        try? await Task.sleep(for: .milliseconds(80))
        guard let outcome = book.takeOutcome() else {
            let shown = DebugLaunch.campaignCard.flatMap(Campaign.stage(number:))
            selected = shown
            proxy.scrollTo(CampaignLayout.anchor((shown ?? book.current).id), anchor: shown == nil ? .center : Self.overCard)
            return
        }
        let next = opened(by: outcome)
        moment = CampaignMoment(outcome: outcome, struck: outcome.before, unlocking: next)
        proxy.scrollTo(CampaignLayout.anchor(outcome.stage.id), anchor: .center)
        guard outcome.won else {
            // A loss opens the same table again, one tap from another go; so does a torneo's
            // game short of the last, its card now on the next one.
            if outcome.torneo == .next { Audio.shared.play(.step) }
            withAnimation(.spring(duration: 0.35, bounce: 0.15)) { selected = outcome.stage }
            return
        }
        await strikeStars(outcome)
        if let next { await openRoad(to: next, proxy) }
        if let region = outcome.finishedRegion {
            try? await Task.sleep(for: .milliseconds(350))
            Audio.shared.play(.purchase)
            prize = region
        }
        moment = CampaignMoment()
    }

    /// The table this game opened, for its road to be drawn in: the next one on a first win,
    /// or the first of a region whose stars it made up. None to a table won before, as after a
    /// region put in ahead of it, nor to one its stars still keep shut.
    private func opened(by outcome: CampaignBook.Outcome) -> CampaignStage? {
        if outcome.firstClear, let next = Campaign.stage(number: outcome.stage.number + 1),
           !book.isCleared(next), book.isUnlocked(next) { return next }
        let before = book.totalStars - (outcome.best - outcome.before)
        return Campaign.stages.first { !book.isCleared($0) && book.isUnlocked($0) && !$0.opens(holding: before) }
    }

    private func strikeStars(_ outcome: CampaignBook.Outcome) async {
        try? await Task.sleep(for: .milliseconds(650))
        for star in outcome.before..<outcome.best {
            moment.struck = star + 1
            Audio.shared.play(.step)
            try? await Task.sleep(for: .milliseconds(380))
        }
    }

    private func openRoad(to next: CampaignStage, _ proxy: ScrollViewProxy) async {
        try? await Task.sleep(for: .milliseconds(250))
        withAnimation(.easeInOut(duration: 0.6)) { proxy.scrollTo(CampaignLayout.anchor(next.id), anchor: .center) }
        withAnimation(.easeInOut(duration: 1.0)) { moment.roadDrawn = true }
        try? await Task.sleep(for: .milliseconds(1_000))
        moment.unlocking = nil
        moment.popped = next
        Audio.shared.play(.reveal)
        try? await Task.sleep(for: .milliseconds(420))
        moment.popped = nil
    }

    // MARK: A region won

    @ViewBuilder private var prizeOverlay: some View {
        if let prize {
            ZStack {
                Palette.ink.opacity(0.62).ignoresSafeArea()
                CampaignPrizeCard(region: prize, store: store) { self.prize = nil }
                    .padding(24)
                    .frame(maxWidth: 440)
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
            }
        }
    }
}
