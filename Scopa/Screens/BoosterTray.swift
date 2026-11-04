import SwiftUI
import ScopaCore
import ScopaRewards

/// The campaign's three boosters, in the slot over your hand that the action button leaves
/// empty while no card is picked up. Nothing at any other table.
struct BoosterTray: View {
    let store: TableStore
    let purse: PurseStore
    let stage: Stage
    /// A card still in the air, or a hand still landing: nothing is used over the top of it.
    let busy: Bool
    /// The table was taken back a turn, so the screen's pick and clock go back with it.
    let rewound: () -> Void

    var body: some View {
        if store.sellsBoosters, let view = store.view, view.phase == .playing {
            BoosterShelf(store: store, purse: purse, view: view, stage: stage, busy: busy, rewound: rewound)
        }
    }
}

/// The chips themselves, the peek when one was bought, and the offer to buy one more.
private struct BoosterShelf: View {
    let store: TableStore
    let purse: PurseStore
    let view: PlayerView
    let stage: Stage
    let busy: Bool
    let rewound: () -> Void

    /// The booster a tap at none of it asked to buy.
    @State private var selling: Booster?
    @State private var offers = false
    /// The last purchase did not go through, so the offer comes back saying why.
    @State private var refused = false
    /// `busy`, kept where a tap made from a task started earlier still reads it as it is now.
    @State private var isBusy = false

    var body: some View {
        // Laid over the slot rather than sized by it, so a peek stacked above the chips
        // sideways spills upwards without moving the chips or anything else.
        Color.clear
            .overlay(alignment: stage.pick(tall: .center, wide: .trailing)) { content.fixedSize() }
            .animation(.spring(duration: 0.4, bounce: 0.25), value: peeked)
            .confirmation(isPresented: $offers) { offer() }
            .task(id: purse.isReady) { DebugLaunch.setBoosters(store.boosters, purse: purse) }
            .onChange(of: busy, initial: true) { _, now in isBusy = now }
            .task { await DebugLaunch.tapBoosters(in: store, isBusy: { isBusy }) { tap($0) } }
    }

    private var peeked: [Card]? { store.peekedCards(in: view) }

    /// Upright, the slot is a row of its own and the peek sits beside the chips. Sideways it
    /// is the corner beside the hand, too narrow for both, so the peek goes up into the room
    /// above the chips.
    @ViewBuilder private var content: some View {
        if stage.isWide {
            VStack(alignment: .trailing, spacing: 6) {
                if let peeked { PeekPlate(cards: peeked) }
                chips
            }
            // Held to the chips' height and sat on its foot, so the peek overflows upwards.
            .frame(height: BoosterChip.height, alignment: .bottom)
        } else {
            HStack(spacing: 10) {
                chips
                if let peeked { PeekPlate(cards: peeked) }
            }
        }
    }

    private var chips: some View {
        HStack(spacing: 6) {
            ForEach(Booster.allCases) { kind in
                BoosterChip(kind: kind, count: store.boosters.count(of: kind, in: purse.purse),
                            isOn: isOn(kind), isReady: !busy && isReady(kind)) { _ = tap(kind) }
            }
        }
    }

    /// Read off the store rather than `view`: the debug taps hold on to the shelf they started
    /// with, and the table has moved on since.
    private func isReady(_ kind: Booster) -> Bool {
        guard let current = store.view else { return false }
        return purse.isReady && !isBusy && store.canUse(kind, in: current)
    }

    /// Lit while what it bought is on the table.
    private func isOn(_ kind: Booster) -> Bool {
        switch kind {
        case .undo: false
        case .hint: store.boosterMarks(in: view) != nil
        case .peek: peeked != nil
        }
    }

    /// One in hand is used. None left, and the tap offers one more for its price. False
    /// when the chip takes no tap just now.
    @discardableResult
    private func tap(_ kind: Booster) -> Bool {
        guard isReady(kind) else { return false }
        if store.boosters.count(of: kind, in: purse.purse) > 0 {
            use(kind)
        } else {
            selling = kind
            offers = true
        }
        return true
    }

    private func use(_ kind: Booster) {
        Task {
            guard await store.useBooster(kind, purse: purse.purse) else { return }
            Audio.shared.play(kind.sound)
            if kind == .undo { rewound() }
        }
    }

    /// Bought, then used straight away: the tap that asked was meant as a use.
    private func buy(_ kind: Booster) {
        Task {
            guard await store.boosters.buy(kind, purse: purse) else {
                refused = true
                offers = true
                return
            }
            Audio.shared.play(.purchase)
            use(kind)
        }
    }

    private func offer() -> Confirmation? {
        guard let kind = selling else { return nil }
        if refused {
            refused = false
            return Confirmation(Text(kind.name), message: purse.problem.map { Text($0) },
                                actions: [.init(title: Text("Keep playing"), role: .cancel)])
        }
        let short = kind.price - purse.balance
        guard !short.isCredit else {
            return Confirmation(Text("Not enough denari yet"), message: Text("You are \(short.coins) denari short."),
                                actions: [.init(title: Text("Keep playing"), role: .cancel)])
        }
        return Confirmation(Text(kind.name), message: Text(kind.detail), actions: [
            .init(title: Text("Buy for \(kind.price.coins) denari")) { buy(kind) },
            .init(title: Text("Not now"), role: .cancel),
        ])
    }
}

/// One booster: its symbol and how many are left, or the price once there are none.
private struct BoosterChip: View {
    static let height: CGFloat = 32

    let kind: Booster
    let count: Int
    let isOn: Bool
    let isReady: Bool
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            HStack(spacing: 5) {
                Image(systemName: kind.symbol)
                    .font(.system(size: 13, weight: .semibold))
                if count > 0 {
                    Text(verbatim: "\(count)")
                        .font(.system(size: 13, weight: .bold))
                        .monospacedDigit()
                        .fixedSize()
                } else {
                    DenariLabel(amount: kind.price, size: 11, weight: .bold,
                                tint: isOn ? Palette.ink : Palette.onTable)
                }
            }
            .foregroundStyle(isOn ? Palette.ink : Palette.onTable)
            .padding(.horizontal, 11)
            .frame(height: Self.height)
            .glassCapsule(tint: isOn ? Palette.goldLight : nil)
        }
        .buttonStyle(ChipPress())
        // Lit chips stay bright: what they bought is still on the table.
        .opacity(isReady || isOn ? 1 : 0.45)
        .disabled(!isReady)
        .accessibilityLabel(Text(kind.name))
        .accessibilityValue(count > 0 ? Text("\(count) left to use") : Text("\(kind.price.coins) denari"))
        .accessibilityHint(Text(kind.detail))
    }
}

/// Drawn by hand, like the app's other glass buttons: the material has no press of its own.
private struct ChipPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// The next cards off the stock, face up, beside the chips.
private struct PeekPlate: View {
    let cards: [Card]

    @Environment(\.tableFelt) private var felt

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: Booster.peek.symbol)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Palette.goldLight)
            HStack(spacing: 3) {
                ForEach(cards) { CardView(card: $0, width: 25) }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .glassPanel(radius: GlassRadius.chip, tint: felt.shade(0.8))
        .transition(.scale(scale: 0.85).combined(with: .opacity))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Next from the stock: \(cards.map(\.spoken).formatted(.list(type: .and)))"))
    }
}

private extension Booster {
    var sound: Sound {
        switch self {
        case .undo: .deal
        case .hint: .notice
        case .peek: .pick
        }
    }
}
