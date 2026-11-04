import SwiftUI
import ScopaRewards

/// The boosters on the lives sheet: how many of each, what each does, and two ways to one
/// more, for its price in denari or for a video. Bought here, they wait in the tray over your
/// hand at the next campaign table.
struct BoosterOffers: View {
    let boosters: BoosterBook

    @Environment(PurseStore.self) private var purse
    @Environment(AdsStore.self) private var ads

    /// The booster being bought or watched for, which takes no second tap until it lands.
    @State private var working: Booster?
    /// The video asked for had nothing to show.
    @State private var noVideo = false
    /// The last purchase was refused, so the purse's reason is shown.
    @State private var refused = false
    @State private var landed = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Caption(text: "Boosters")
                Spacer(minLength: 8)
                DenariLabel(amount: purse.balance, size: 13, tint: Palette.goldLight)
                    .opacity(purse.isReady ? 1 : 0)
            }
            Text("Three tricks for a hard table. They wait in the tray over your hand at campaign tables, for your own turn.")
                .font(.system(size: 13))
                .foregroundStyle(Palette.onTableSoft)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 0) {
                ForEach(Booster.allCases) { kind in
                    row(kind)
                    if kind != Booster.allCases.last { Rule() }
                }
            }
            .padding(.horizontal, 14)
            .glassPanel(radius: GlassRadius.control)
            if let note { Text(note).font(.system(size: 13, weight: .medium)).foregroundStyle(Palette.terracotta) }
        }
        .sensoryFeedback(.success, trigger: landed)
        .task { if ads.adsAreOn { ads.prepareReward(.booster) } }
    }

    private var note: LocalizedStringKey? {
        if refused, let problem = purse.problem { return problem }
        return noVideo ? "No video to show right now. Try again in a moment." : nil
    }

    private func row(_ kind: Booster) -> some View {
        let count = boosters.count(of: kind, in: purse.purse)
        return KitRow(symbol: kind.symbol, title: kind.name, detail: Text(kind.detail), badge: count) {
            VStack(alignment: .trailing, spacing: 6) {
                if working == kind {
                    ProgressView().tint(Palette.goldLight).frame(width: 60, height: 34)
                } else {
                    buttons(kind)
                }
            }
        }
        .animation(.snappy, value: count)
    }

    @ViewBuilder private func buttons(_ kind: Booster) -> some View {
        Button { buy(kind) } label: {
            DenariLabel(amount: kind.price, size: 13, weight: .bold, tint: Palette.ink)
        }
        .buttonStyle(KitPillStyle())
        .disabled(working != nil || !purse.isReady)
        if ads.adsAreOn {
            Button { watch(for: kind) } label: {
                Label("Free", systemImage: "play.rectangle.fill")
            }
            .buttonStyle(KitPillStyle(tint: Palette.cream.opacity(0.16), foreground: Palette.onTable))
            .disabled(working != nil || !ads.isReady)
        }
    }

    // MARK: Actions

    private func buy(_ kind: Booster) {
        working = kind
        refused = false
        noVideo = false
        Task {
            let paid = await boosters.buy(kind, purse: purse)
            working = nil
            guard paid else {
                refused = true
                return Audio.shared.play(.refused)
            }
            Audio.shared.play(.purchase)
            landed += 1
        }
    }

    private func watch(for kind: Booster) {
        working = kind
        refused = false
        noVideo = false
        Task {
            let outcome = await ads.watchRewarded(.booster)
            working = nil
            switch outcome {
            case .watched: break
            case .unavailable: noVideo = true; return
            case .closedEarly: return
            }
            boosters.give(kind)
            Audio.shared.play(.purchase)
            landed += 1
        }
    }
}
