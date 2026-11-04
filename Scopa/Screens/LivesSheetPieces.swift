import SwiftUI
import ScopaRewards

/// The lives sheet's parts: the hearts on top, the row every offer is drawn in, its pill
/// button, the rules, and the bags of denari for a purse short of the refill.

/// Where the hearts stand, on a plate of their own at the top.
struct LivesHero: View {
    let lives: CampaignLives

    var body: some View {
        VStack(spacing: 10) {
            HeartRow(filled: lives.count, size: 34)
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
            } else {
                Text("Ready for the road. Each game lost on it takes one.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Palette.onTableSoft)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, 22)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
        .glassPanel(tint: LivesPalette.heart.opacity(0.10))
    }

    private var title: LocalizedStringKey {
        if lives.isOut { return "Out of lives" }
        if lives.isFull { return "All five lives" }
        return "Lives on the mend"
    }
}

/// One offer or one fact: a symbol in a disc, what it is, a line on it, and whatever it takes.
struct KitRow<Trailing: View>: View {
    let symbol: String
    var tint: Color = Palette.goldLight
    let title: LocalizedStringKey
    let detail: Text
    /// How many are in hand, on the disc's shoulder.
    var badge: Int? = nil
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(Circle().fill(tint.opacity(0.16)))
                .overlay(alignment: .topTrailing) { if let badge { count(badge) } }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundStyle(Palette.onTable)
                detail
                    .font(.system(size: 12.5))
                    .foregroundStyle(Palette.onTableSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            trailing()
        }
        .padding(.vertical, 11)
    }

    private func count(_ badge: Int) -> some View {
        Text(verbatim: "\(badge)")
            .font(.system(size: 11.5, weight: .heavy))
            .monospacedDigit()
            .foregroundStyle(badge > 0 ? Palette.ink : Palette.onTable)
            .contentTransition(.numericText(value: Double(badge)))
            .frame(minWidth: 20, minHeight: 20)
            .background(Circle().fill(badge > 0 ? Palette.goldLight : Palette.ink.opacity(0.6)))
            .offset(x: 6, y: -5)
    }
}

extension KitRow where Trailing == EmptyView {
    init(symbol: String, tint: Color = Palette.goldLight, title: LocalizedStringKey, detail: Text) {
        self.init(symbol: symbol, tint: tint, title: title, detail: detail) { EmptyView() }
    }
}

/// A row's action, as a small filled capsule.
struct KitPillStyle: ButtonStyle {
    var tint: Color = Palette.gold
    var foreground: Color = Palette.ink

    func makeBody(configuration: Configuration) -> some View {
        KitPill(label: configuration.label, tint: tint, foreground: foreground, isPressed: configuration.isPressed)
    }
}

private struct KitPill<Label: View>: View {
    let label: Label
    let tint: Color
    let foreground: Color
    let isPressed: Bool

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        label
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(foreground)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 13)
            .frame(minWidth: 60, minHeight: 34)
            .background(Capsule().fill(tint))
            .opacity(isEnabled ? 1 : 0.4)
            .scaleEffect(isPressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.12), value: isPressed)
    }
}

/// Where a row's button would be, when there is nothing to fill.
struct KitFull: View {
    var body: some View {
        Text("Full")
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Palette.onTableSoft)
            .frame(minWidth: 60)
    }
}

/// How a life goes and what spares one, in four lines.
struct LivesRules: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Caption(text: "How lives work")
            VStack(alignment: .leading, spacing: 12) {
                line("heart.slash.fill", "A game lost on the road takes a life. A win never does.")
                line("door.left.hand.open", "Leaving a game once it is dealt counts as a loss, and so does closing Scopa on it.")
                line("sailboat.fill", "Liguria's tables teach the game, and never take one.")
                line("play.rectangle.fill", "Lost one? The game's summary offers a video to win it back.")
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassPanel(radius: GlassRadius.control)
        }
    }

    private func line(_ symbol: String, _ text: LocalizedStringKey) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(LivesPalette.heart)
                .frame(width: 20)
            Text(text)
                .font(.system(size: 13.5))
                .foregroundStyle(Palette.onTable)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The bags of denari, for a purse short of the refill. A bag tapped here pays for the refill
/// as soon as its denari land.
struct LivesBags: View {
    @Binding var refillsOnArrival: Bool

    @Environment(PurseStore.self) private var purse
    @Environment(DenariSale.self) private var sale

    var body: some View {
        Group {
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
            } else {
                Text("Bags of denari are not on sale here. Your lives grow back on their own, and a game anywhere else fills the purse.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Palette.onTableSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .transition(.move(edge: .top).combined(with: .opacity))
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
}
