import SwiftUI
import ScopaCore

/// Behind the lobby's Solo door: every table played against the bots alone. The campaign
/// heads it, with its map a sheet above, and the quick game deals at once from under it.
struct SoloSheet: View {
    let store: TableStore

    @Environment(\.dismiss) private var dismiss
    @State private var showsCampaign = false

    var body: some View {
        SheetScaffold(title: "Solo", subtitle: "Against the bots: the road through Italy, or a quick game.",
                      close: { dismiss() }) {
            VStack(alignment: .leading, spacing: 12) {
                CampaignDoor(book: store.campaignBook) { showsCampaign = true }
                quickGame
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .sound(trigger: showsCampaign) { _, open in open ? .tap : nil }
        .sheet(isPresented: $showsCampaign) {
            CampaignView().environment(store)
                .coversBanner()
        }
        .presentationDetents([.medium, .large])
    }

    /// The bots at whichever table the chip shows, dealt at once.
    private var quickGame: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
                store.playQuickGame()
            } label: {
                DoorWords(title: "Quick game", detail: "Deals against the bots") {
                    BotFace(tint: Palette.goldLight, size: 30)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            QuickTableChip(table: Bindable(store).quickTable)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .glassPanel(radius: GlassRadius.panel, tint: Palette.terracotta.opacity(0.78))
    }
}
