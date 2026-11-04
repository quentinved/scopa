import ScopaRewards
import SwiftUI

/// The foot of a pack's tally: what it put in the purse, and the purse it went into, counted
/// up from what it held before. One plate rather than a figure in a corner, so the balance
/// reads as where the denari went.
struct PackPursePlate: View {
    let paid: Denari
    var purse: PurseStore?

    /// The balance has been counted up to what it holds now.
    @State private var counted = false

    var body: some View {
        HStack(spacing: 12) {
            CoinPile(count: pile, size: 24)
            if paid.isCredit { intoThePurse }
            Spacer(minLength: 8)
            if let purse, purse.isReady { balance(purse) }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .glassPanel(radius: GlassRadius.control, tint: Palette.gold.opacity(0.12))
        .task {
            try? await Task.sleep(for: .milliseconds(550))
            withAnimation(.snappy(duration: 0.7)) { counted = true }
        }
    }

    /// One coin for a spare's worth, three for a suit or more.
    private var pile: Int {
        switch paid.coins {
        case ..<50: 1
        case ..<150: 2
        default: 3
        }
    }

    private var intoThePurse: some View {
        VStack(alignment: .leading, spacing: 2) {
            Caption(text: "Into the purse")
            Text(verbatim: "+\(paid.coins)")
                .font(.display(26))
                .monospacedDigit()
                .foregroundStyle(Palette.goldLight)
        }
    }

    private func balance(_ purse: PurseStore) -> some View {
        let shown = counted ? purse.balance : purse.balance - paid
        return VStack(alignment: .trailing, spacing: 2) {
            Caption(text: "Your purse")
            Text(verbatim: shown.chipText)
                .font(.display(26))
                .monospacedDigit()
                .foregroundStyle(Palette.onTable)
                .contentTransition(.numericText(value: Double(shown.coins)))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(purse.balance.coins) denari"))
    }
}
