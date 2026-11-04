import SwiftUI

/// The campaign's lives as drawn: a row of hearts, the pill on the map's header, and the
/// clock that keeps both honest while they are on screen. See `CampaignLives`.
enum LivesPalette {
    /// A warm rose, kept apart from the terracotta of buttons and your own chair.
    static let heart = Color(red: 0.89, green: 0.37, blue: 0.40)
    static let heartDeep = Color(red: 0.56, green: 0.19, blue: 0.23)
}

/// Five hearts, `filled` of them full. `broken` is the one a loss just took, drawn cracked.
struct HeartRow: View {
    let filled: Int
    var size: CGFloat = 22
    var broken: Int? = nil
    /// The colour of an empty heart: soft on the cloth, ink on paper.
    var empty: Color = Palette.onTableSoft.opacity(0.55)

    var body: some View {
        HStack(spacing: size * 0.2) {
            ForEach(0..<CampaignLives.most, id: \.self) { index in
                let full = index < filled
                Image(systemName: full ? "heart.fill" : index == broken ? "heart.slash" : "heart")
                    .font(.system(size: size, weight: .semibold))
                    .foregroundStyle(full ? LivesPalette.heart : empty)
                    .contentTransition(.symbolEffect(.replace))
                    .scaleEffect(full ? 1 : 0.86)
                    .animation(.spring(duration: 0.45, bounce: 0.55).delay(Double(index) * 0.06), value: filled)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The map header's count: a heart, how many, and how long until the next one.
struct LivesPill: View {
    let lives: CampaignLives
    let open: () -> Void

    var body: some View {
        Button {
            Audio.shared.play(.tap)
            open()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: lives.isOut ? "heart" : "heart.fill")
                    .foregroundStyle(LivesPalette.heart)
                    .contentTransition(.symbolEffect(.replace))
                Text(verbatim: "\(lives.count)")
                    .contentTransition(.numericText(value: Double(lives.count)))
                if let next = lives.nextLife {
                    LifeCountdown(until: next)
                        .foregroundStyle(Palette.onTableSoft)
                }
            }
            .font(.system(size: 13, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(Palette.onTable)
            .padding(.horizontal, 11)
            .frame(height: 34)
            .glass(.riviera(), in: .capsule)
            .overlay { Capsule().strokeBorder(Palette.gold.opacity(0.30), lineWidth: 1) }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .animation(.snappy, value: lives.count)
        .accessibilityLabel(Text("Lives: \(lives.count) of \(CampaignLives.most)"))
    }
}

/// Minutes and seconds to `until`, kept up by the system rather than a timer of ours.
struct LifeCountdown: View {
    let until: Date

    var body: some View {
        Text(timerInterval: min(Date.now, until)...until, countsDown: true)
            .monospacedDigit()
    }
}

extension View {
    /// Moves the lives' clock on as the next one comes back, and on every return to the app,
    /// so a life grown back while this is on screen is drawn. One wake per life, never a tick.
    func livesClock(_ lives: CampaignLives) -> some View {
        modifier(LivesClock(lives: lives))
    }
}

private struct LivesClock: ViewModifier {
    let lives: CampaignLives

    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onAppear { lives.tick() }
            .onChange(of: scenePhase) { _, phase in if phase == .active { lives.tick() } }
            .task(id: lives.nextLife) {
                guard let next = lives.nextLife else { return }
                try? await Task.sleep(for: .seconds(max(0, next.timeIntervalSinceNow) + 0.1))
                guard !Task.isCancelled else { return }
                withAnimation(.spring(duration: 0.4, bounce: 0.3)) { lives.tick() }
            }
    }
}
