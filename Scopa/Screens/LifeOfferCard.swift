import SwiftUI
import ScopaRewards

/// Over the summary of a campaign game lost: the life it took, and a short video to win it
/// back. Once per loss, never during a game. Drawn like `KeepRunCard`, with the hearts on
/// top: the one lost cracked while it is asked, whole again once it is kept.
struct LifeOfferCard: View {
    enum Phase: Equatable {
        case offered
        case watching
        /// The tap found no video to show.
        case noVideo
        case kept
    }

    /// Lives left once the loss took its one.
    let left: Int
    let phase: Phase
    /// A video can be offered at all. Without one the card only says where the lives stand.
    let canWatch: Bool
    let keep: () -> Void
    let letGo: () -> Void

    @Environment(\.tableFelt) private var felt
    @State private var isIn = false

    var body: some View {
        ZStack {
            Color.black.opacity(isIn ? 0.5 : 0)
                .ignoresSafeArea()
                .onTapGesture { if phase != .watching { letGo() } }
                .accessibilityHidden(true)
            if isIn {
                card.transition(.scale(scale: 0.88).combined(with: .opacity))
            }
        }
        .onAppear { withAnimation(.spring(duration: 0.34, bounce: 0.22)) { isIn = true } }
        .sensoryFeedback(.impact(weight: .light), trigger: isIn) { _, now in now }
        .sensoryFeedback(.success, trigger: phase) { _, now in now == .kept }
    }

    private var card: some View {
        VStack(spacing: 20) {
            HeartRow(filled: phase == .kept ? left + 1 : left, size: 26, broken: phase == .kept ? nil : left)
            VStack(spacing: 8) {
                Text(phase == .kept ? "Life kept" : "−1 life · \(left) left")
                    .font(.display(26))
                    .foregroundStyle(Palette.onTable)
                Text(message)
                    .font(.system(size: 15))
                    .foregroundStyle(Palette.onTableSoft)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            if phase != .kept { buttons }
        }
        .padding(22)
        .frame(maxWidth: 360)
        .glassPanel(tint: felt.shade(0.85))
        .padding(.horizontal, 24)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { if phase != .watching { letGo() } }
    }

    private var message: LocalizedStringKey {
        switch phase {
        case .offered, .watching:
            canWatch ? "Watch a short video and it comes back. The game still counts as lost."
                : "It grows back on its own in 20 minutes."
        case .noVideo: "No video to show right now. Try again in a moment."
        case .kept: "Back in the row. Have another go."
        }
    }

    @ViewBuilder private var buttons: some View {
        VStack(spacing: 10) {
            if canWatch {
                Button(action: keep) {
                    HStack(spacing: 8) {
                        if phase == .watching {
                            ProgressView().tint(Palette.ink)
                        } else {
                            Image(systemName: "play.rectangle.fill")
                        }
                        Text("Watch a video to keep it")
                    }
                }
                .buttonStyle(FilledButtonStyle(tint: Palette.gold, foreground: Palette.ink, minHeight: 50))
                .disabled(phase == .watching)
            }
            Button(action: letGo) { Text(canWatch ? "Let it go" : "Carry on") }
                .buttonStyle(.plain)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Palette.onTableSoft)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
                .disabled(phase == .watching)
        }
    }
}

/// Hangs `LifeOfferCard` over a finished campaign table, as `KeepRunCard` hangs over a ranked
/// one: up 3.2 seconds into the summary of a game that cost a life, so the loss is read
/// before it is softened. Never over a game still being played.
struct CampaignLifeOffer: View {
    @Environment(TableStore.self) private var store
    @Environment(AdsStore.self) private var ads

    @State private var phase: LifeOfferCard.Phase?
    @State private var offered: CampaignLives.Loss?

    private var lives: CampaignLives { store.campaignLives }

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .overlay {
                if let phase, let offered {
                    LifeOfferCard(left: offered.left, phase: phase, canWatch: ads.isReady, keep: keep, letGo: letGo)
                        .transition(.opacity)
                }
            }
            .task(id: lives.loss?.gameID) { await offer() }
    }

    /// The loss of the game whose summary is up, if it cost a life and is not yet answered.
    private var standing: CampaignLives.Loss? {
        guard let loss = lives.loss, !loss.kept, store.route == .table,
              loss.gameID == store.finishedTally?.gameID || DebugLaunch.showsLifeOffer else { return nil }
        return loss
    }

    private func offer() async {
        guard let loss = standing, offered != loss else { return }
        ads.prepareReward(.life)
        try? await Task.sleep(for: .seconds(3.2))
        guard !Task.isCancelled, standing == loss else { return }
        offered = loss
        withAnimation(.easeOut(duration: 0.2)) { phase = .offered }
    }

    private func keep() {
        guard let offered, phase == .offered || phase == .noVideo else { return }
        phase = .watching
        Task {
            switch await ads.watchRewarded(.life) {
            case .watched: break
            case .unavailable: phase = .noVideo; return
            case .closedEarly: phase = .offered; return
            }
            lives.keep(offered.gameID)
            Audio.shared.play(.purchase)
            phase = .kept
            try? await Task.sleep(for: .seconds(1.8))
            withAnimation(.easeOut(duration: 0.25)) { phase = nil }
            lives.forgetLoss()
        }
    }

    private func letGo() {
        withAnimation(.easeOut(duration: 0.2)) { phase = nil }
        lives.forgetLoss()
    }
}
