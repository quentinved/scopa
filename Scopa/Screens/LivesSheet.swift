import SwiftUI
import ScopaRewards

/// The campaign's lives, opened from the map's header or from a table's card once they have
/// run out: when the next one is back, all five for a few denari, one for a short video, and a
/// quick game to fill the wait.
///
/// One flow for paying: the refill when the purse holds enough, and when it does not, the bags
/// of denari right here, with the refill going through by itself once a bag has landed. Real
/// money is never asked for while the denari are already there.
struct LivesSheet: View {
    let lives: CampaignLives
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
    @State private var video: Video = .idle
    @State private var refilled = 0
    /// Reminders' question was asked from here and said yes to.
    @State private var willKnock = false
    /// The last refill tapped here was refused, so the purse's reason is shown.
    @State private var refused = false
    @State private var detent: PresentationDetent = DebugLaunch.livesSheet == .bags ? .large : .height(510)

    private enum Video { case idle, watching, noVideo }

    private var price: Denari { CampaignLives.refillPrice }
    private var isShort: Bool { purse.balance < price }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                heading
                if !lives.isFull { offers }
                footnote
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 16)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .background { TableGround().ignoresSafeArea() }
        .presentationDetents([.height(510), .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .livesClock(lives)
        .animation(.spring(duration: 0.4, bounce: 0.2), value: showsBags)
        .animation(.easeInOut(duration: 0.2), value: sale.state)
        .sensoryFeedback(.success, trigger: refilled)
        .task { if !lives.isFull { ads.prepareReward(.life) } }
        .task(id: showsBags) { if showsBags { await sale.loadProducts() } }
        .onChange(of: showsBags) { _, shown in if shown { detent = .large } }
        .onChange(of: purse.balance) { _, balance in
            if refillsOnArrival, balance >= price { Task { await refill() } }
        }
    }

    // MARK: Where they stand

    private var heading: some View {
        VStack(spacing: 10) {
            HeartRow(filled: lives.count, size: 30)
                .padding(.bottom, 4)
            Text(title)
                .font(.display(30))
                .foregroundStyle(Palette.onTable)
            if let next = lives.nextLife {
                Text("Next life in \(LifeCountdownText.text(until: next))")
                    .font(.system(size: 16, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.goldLight)
                if let full = lives.fullAt, lives.count < CampaignLives.most - 1 {
                    Text("All five back by \(full, style: .time)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Palette.onTableSoft)
                }
            }
        }
        .multilineTextAlignment(.center)
    }

    private var title: LocalizedStringKey {
        if lives.isOut { return "Out of lives" }
        if lives.isFull { return "All five lives" }
        return "Lives on the mend"
    }

    // MARK: Ways back to the table

    private var offers: some View {
        VStack(spacing: 12) {
            if isShort && !isRefilling { getDenari } else { refillButton }
            if showsBags && (isShort || isRefilling) { bags }
            if refused, let problem = purse.problem, !isRefilling {
                Text(problem)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Palette.terracotta)
            }
            videoButton
            if lives.isOut { quickGame }
            knockOffer
        }
    }

    private var refillButton: some View {
        Button { Task { await refill() } } label: {
            HStack(spacing: 8) {
                if isRefilling {
                    ProgressView().tint(Palette.ink)
                } else {
                    Image(systemName: "heart.fill")
                }
                Text("Refill all five")
                Text(verbatim: "·")
                DenariLabel(amount: price, size: 16, tint: Palette.ink)
            }
        }
        .buttonStyle(FilledButtonStyle(tint: Palette.gold, foreground: Palette.ink, minHeight: 54))
        .disabled(isRefilling)
    }

    /// Short of the refill: the bags, here rather than a shop away.
    private var getDenari: some View {
        VStack(spacing: 8) {
            Button {
                Audio.shared.play(.tap)
                showsBags.toggle()
            } label: {
                HStack(spacing: 8) {
                    CoinPile(count: 2, size: 18)
                    Text("Get denari")
                    Image(systemName: showsBags ? "chevron.up" : "chevron.down")
                        .font(.system(size: 13, weight: .bold))
                }
            }
            .buttonStyle(FilledButtonStyle(tint: Palette.gold, foreground: Palette.ink, minHeight: 54))
            Text("A refill is \(price.coins) denari and your purse holds \(purse.balance.coins). Pick a bag and the lives follow by themselves.")
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.onTableSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var bags: some View {
        if sale.isOnSale || DebugLaunch.livesSheet == .bags {
            VStack(spacing: 8) {
                ForEach(DenariBag.allCases) { bag in bagButton(bag) }
                if let note = saleNote {
                    Text(note)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(sale.state == .pending ? Palette.onTable : Palette.terracotta)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .transition(.move(edge: .top).combined(with: .opacity))
        } else {
            Text("Bags of denari are not on sale here. Your lives grow back on their own, and a game anywhere else fills the purse.")
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.onTableSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func bagButton(_ bag: DenariBag) -> some View {
        Button {
            refillsOnArrival = true
            Task { await sale.buy(bag, into: purse) }
        } label: {
            HStack(spacing: 12) {
                CoinPile(count: (DenariBag.allCases.firstIndex(of: bag) ?? 0) + 1, size: 22)
                    .frame(width: 30)
                Text(verbatim: bag.title)
                    .font(.display(19))
                    .foregroundStyle(Palette.onTable)
                DenariLabel(amount: bag.denari, size: 13, tint: Palette.goldLight)
                Spacer(minLength: 8)
                if sale.buying == bag {
                    ProgressView().tint(Palette.goldLight)
                } else {
                    DenariPriceTag(bag: bag)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .glassPanel(radius: GlassRadius.control)
        }
        .buttonStyle(.plain)
        .disabled(sale.state == .buying)
    }

    /// The App Store's word on the last bag, in the shop's own sentences.
    private var saleNote: LocalizedStringKey? {
        switch sale.state {
        case .pending: "Waiting for approval. The denari arrive as soon as it comes."
        case .failed: "The App Store could not finish that. Try again in a moment."
        case .notSaved: "Your denari are paid for but not saved yet. They arrive the next time Scopa opens."
        case .idle, .buying: nil
        }
    }

    /// Shown to everyone the opt-in video reaches, the no-ads pass included, as everywhere else.
    @ViewBuilder private var videoButton: some View {
        if ads.isReady {
            Button(action: watch) {
                HStack(spacing: 8) {
                    if video == .watching {
                        ProgressView().tint(Palette.onTable)
                    } else {
                        Image(systemName: "play.rectangle.fill")
                    }
                    Text(video == .noVideo ? "No video right now. Tap to try again" : "Watch a video · +1 life")
                }
            }
            .buttonStyle(OutlineButtonStyle(minHeight: 50))
            .disabled(video == .watching || isRefilling)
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

    private var footnote: some View {
        Text("A game lost on the road costs a life, and one grows back every 20 minutes. Wins never cost one, Liguria is on the house, and beating a region's last table fills them all.")
            .font(.system(size: 12))
            .foregroundStyle(Palette.onTableSoft)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 4)
    }

    // MARK: Actions

    private func refill() async {
        guard !isRefilling, !lives.isFull else { return }
        isRefilling = true
        refused = false
        refillsOnArrival = false
        let paid = await purse.spend(price, note: "campaign lives", key: "campaign/lives/\(UUID().uuidString)")
        guard paid else {
            isRefilling = false
            refused = true
            Audio.shared.play(.refused)
            return
        }
        withAnimation(.spring(duration: 0.45, bounce: 0.3)) { lives.refill() }
        Audio.shared.play(.purchase)
        refilled += 1
        try? await Task.sleep(for: .seconds(1.1))
        dismiss()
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
            // Out of lives, the one won back is a table to go to; otherwise more can be had.
            if wasOut {
                try? await Task.sleep(for: .seconds(0.9))
                dismiss()
            }
        }
    }
}

/// The countdown as a `Text`, for putting inside a sentence.
enum LifeCountdownText {
    static func text(until: Date) -> Text {
        Text(timerInterval: min(Date.now, until)...until, countsDown: true)
    }
}
