import SwiftUI
import ScopaRewards

/// The balance, small, for the bar over a page that sells things. The shop's own purse sits
/// at the top of a page five screens long, and the album never showed one: players buying a
/// pack further down could not see what they had, nor what it had left them.
struct PurseChip: View {
    let purse: PurseStore

    var body: some View {
        HStack(spacing: 6) {
            DenariMark(size: 17)
            Text(verbatim: purse.balance.chipText)
                .font(.system(size: 15, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.onTable)
                .contentTransition(.numericText())
                .lineLimit(1)
                .fixedSize()
        }
        // Hidden until the ledger has been read, so nobody is shown a zero for a frame.
        .opacity(purse.isReady ? 1 : 0)
        .animation(.snappy, value: purse.balance)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(purse.balance.coins) denari"))
    }
}

extension View {
    /// Puts the balance in the navigation bar, top right, while `shows` holds.
    func purseInBar(_ purse: PurseStore, shows: Bool = true) -> some View {
        toolbar {
            if shows {
                ToolbarItem(placement: .topBarTrailing) { PurseChip(purse: purse) }
            }
        }
    }
}
