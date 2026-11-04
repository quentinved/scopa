import SwiftUI
import ScopaRewards

/// The campaign's lives and boosters, opened from the map's header or from a table's card
/// once the lives have run out: where the hearts stand, every way to get more, the boosters
/// with a price and a video each, and the rules in a few lines.
///
/// One flow for paying: the refill when the purse holds enough, and when it does not, the bags
/// of denari right here, with the refill going through by itself once a bag has landed. Real
/// money is never asked for while the denari are already there.
struct LivesSheet: View {
    enum Focus: Hashable { case lives, boosters }

    let lives: CampaignLives
    let boosters: BoosterBook
    /// Which half the sheet opens on: the boosters' half of the header pill scrolls to them.
    var focus: Focus = .lives
    /// Closes the map and deals a quick game, once this sheet is gone.
    let playQuick: () -> Void

    @Environment(PurseStore.self) private var purse
    @Environment(DenariSale.self) private var sale
    @Environment(AdsStore.self) private var ads
    @Environment(Reminders.self) private var reminders: Reminders?
    @Environment(\.dismiss) private var dismiss

    @State private var showsBags = DebugLaunch.livesSheet == .bags
    @State private var isRefilling = false
    /// A bag was tapped here, so its denari pay for the refill as soon as they land.
    @State private var refillsOnArrival = false
    @State private var video: LivesVideo = .idle
    @State private var refilled = 0
    /// Reminders' question was asked from here and said yes to.
    @State private var willKnock = false
    /// The last refill tapped here was refused, so the purse's reason is shown.
    @State private var refused = false

    private var price: Denari { CampaignLives.refillPrice }
    private var isShort: Bool { purse.balance < price }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 24) {
                    LivesHero(lives: lives)
                    moreLives
                    BoosterOffers(boosters: boosters).id(Focus.boosters)
                    LivesRules()
                    knockOffer
                }
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 24)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .task { await openOn(focus, proxy) }
        }
        .scrollIndicators(.hidden)
        .background { TableGround().ignoresSafeArea() }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .livesClock(lives)
        .animation(.spring(duration: 0.4, bounce: 0.2), value: showsBags)
        .animation(.easeInOut(duration: 0.2), value: sale.state)
        .sensoryFeedback(.success, trigger: refilled)
        .task { if !lives.isFull { ads.prepareReward(.life) } }
        .task(id: showsBags) { if showsBags { await sale.loadProducts() } }
        .onChange(of: purse.balance) { _, balance in
            if refillsOnArrival, balance >= price { Task { await refill() } }
        }
    }

    private func openOn(_ focus: Focus, _ proxy: ScrollViewProxy) async {
        guard focus == .boosters else { return }
        try? await Task.sleep(for: .milliseconds(350))
        withAnimation(.easeInOut(duration: 0.45)) { proxy.scrollTo(Focus.boosters, anchor: .top) }
    }

    // MARK: Ways back to the table

    private var moreLives: some View {
        VStack(alignment: .leading, spacing: 10) {
            Caption(text: "More lives")
            VStack(spacing: 0) {
                if ads.adsAreOn {
                    videoRow
                    Rule()
                }
                refillRow
                Rule()
                KitRow(symbol: "crown.fill", title: "Beat a region's boss",
                       detail: Text("Its last table fills all five, however many were left."))
                Rule()
                waitRow
            }
            .padding(.horizontal, 14)
            .glassPanel(radius: GlassRadius.control)
            if showsBags && (isShort || isRefilling) { LivesBags(refillsOnArrival: $refillsOnArrival) }
            if refused, let problem = purse.problem, !isRefilling {
                Text(problem)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.terracotta)
            }
            if lives.isOut { quickGame }
        }
    }

    /// Shown to everyone the opt-in video reaches, the no-ads pass included, as everywhere else.
    private var videoRow: some View {
        KitRow(symbol: "play.rectangle.fill", title: "Watch a video", detail: Text(video.line)) {
            if lives.isFull {
                KitFull()
            } else if video == .watching {
                ProgressView().tint(Palette.goldLight).frame(width: 60)
            } else {
                Button(action: watch) {
                    Label { Text(verbatim: "+1") } icon: { Image(systemName: "heart.fill") }
                }
                .buttonStyle(KitPillStyle())
                .disabled(!ads.isReady || isRefilling)
            }
        }
    }

    private var refillRow: some View {
        KitRow(symbol: "arrow.clockwise.heart.fill", title: "Refill all five",
               detail: Text("\(price.coins) denari from your purse, which holds \(purse.balance.coins)")) {
            if lives.isFull {
                KitFull()
            } else if isRefilling {
                ProgressView().tint(Palette.goldLight).frame(width: 60)
            } else if isShort {
                Button {
                    Audio.shared.play(.tap)
                    showsBags.toggle()
                } label: { Text("Get denari") }
                .buttonStyle(KitPillStyle(tint: Palette.terracotta, foreground: Palette.cream))
            } else {
                Button { Task { await refill() } } label: {
                    DenariLabel(amount: price, size: 14, weight: .bold, tint: Palette.ink)
                }
                .buttonStyle(KitPillStyle())
            }
        }
    }

    private var waitRow: some View {
        KitRow(symbol: "hourglass", title: "Or simply wait",
               detail: Text("One grows back every 20 minutes, even with Scopa closed.")) {
            if let next = lives.nextLife {
                LifeCountdown(until: next)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Palette.goldLight)
            }
        }
    }

    private var quickGame: some View {
        Button {
            Audio.shared.play(.tap)
            playQuick()
            dismiss()
        } label: {
            Label("Play a quick game meanwhile", systemImage: "suit.club.fill")
        }
        .buttonStyle(OutlineButtonStyle(minHeight: 50))
        .disabled(isRefilling)
        .padding(.top, 4)
    }

    /// Reminders' own question, while it has never been asked: it is only asked once.
    @ViewBuilder private var knockOffer: some View {
        if let reminders, !reminders.isOn, !reminders.wasOffered {
            Button {
                Task { willKnock = await reminders.turnOn() }
            } label: {
                Label("Tell me when they're back", systemImage: "bell")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Palette.goldLight)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        } else if willKnock {
            Label("I'll let you know when all five are back", systemImage: "bell.fill")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(Palette.onTableSoft)
        }
    }

    // MARK: Actions

    private func refill() async {
        guard !isRefilling, !lives.isFull else { return }
        let wasOut = lives.isOut
        isRefilling = true
        refused = false
        refillsOnArrival = false
        let paid = await purse.spend(price, note: "campaign lives", key: "campaign/lives/\(UUID().uuidString)")
        isRefilling = false
        guard paid else {
            refused = true
            Audio.shared.play(.refused)
            return
        }
        withAnimation(.spring(duration: 0.45, bounce: 0.3)) { lives.refill() }
        Audio.shared.play(.purchase)
        refilled += 1
        showsBags = false
        await backToTheTable(ifWasOut: wasOut)
    }

    private func watch() {
        guard video != .watching else { return }
        let wasOut = lives.isOut
        video = .watching
        Task {
            switch await ads.watchRewarded(.life) {
            case .watched: break
            case .unavailable: video = .noVideo; return
            case .closedEarly: video = .idle; return
            }
            withAnimation(.spring(duration: 0.45, bounce: 0.3)) { lives.give() }
            Audio.shared.play(.purchase)
            refilled += 1
            video = .idle
            await backToTheTable(ifWasOut: wasOut)
        }
    }

    /// Out of lives, the sheet stood between a table and its Play button, so the first life
    /// back sends it away. Otherwise it stays, for a booster or another heart.
    private func backToTheTable(ifWasOut wasOut: Bool) async {
        guard wasOut else { return }
        try? await Task.sleep(for: .seconds(1.0))
        dismiss()
    }
}

/// Where the lives sheet's video stands, and what its row says for it.
enum LivesVideo {
    case idle, watching, noVideo

    var line: LocalizedStringKey {
        switch self {
        case .idle, .watching: "One life back for each video, as often as you like."
        case .noVideo: "No video to show right now. Try again in a moment."
        }
    }
}

/// The countdown as a `Text`, for putting inside a sentence.
enum LifeCountdownText {
    static func text(until: Date) -> Text {
        Text(timerInterval: min(Date.now, until)...until, countsDown: true)
    }
}
