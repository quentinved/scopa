import SwiftUI

/// Where the widget is told about: how to put it on the home screen. Settings rather than
/// the lobby, which has no room for a door that only explains something. The house's denari
/// for placing one are not promised here: they arrive as a surprise, with a thank-you.
struct HomeWidgetGroup: View {
    var body: some View {
        SettingsGroup(caption: "Widget",
                      footnote: "Touch and hold an empty spot on your home screen, tap Edit › Add Widget (or +), then pick Scopa.") {
            HStack(spacing: 12) {
                SymbolCoin(symbol: "square.grid.2x2.fill", tint: Palette.gold, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Scopa on your home screen")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Palette.onTable)
                    Text("Your league and today's deal at a glance")
                        .font(.system(size: 12))
                        .foregroundStyle(Palette.onTableSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .accessibilityElement(children: .combine)
        }
    }
}
