import SwiftUI
import ScopaRewards

/// The week's tasks as a row of short bars, one each, for places with room for one line.
/// A single bar averaged over three tasks would fill to a third with one of them done and
/// the other two untouched, which reads as a third of the way to nothing in particular.
struct TaskBars: View {
    @Environment(\.lift) private var lift
    let book: ChallengeBook
    var fresh: Set<Int> = []

    var body: some View {
        HStack(spacing: 4 * lift) {
            ForEach(book.goals.indices, id: \.self) { slot in
                TaskBar(progress: book.progress(slot), done: book.isFinished(slot),
                        flourish: fresh.contains(slot))
            }
        }
    }
}

/// One task's bar: how far along while it is open, a sealed gold ribbon once it is done.
struct TaskBar: View {
    let progress: Double
    let done: Bool
    var flourish = false
    var height: CGFloat = 6

    var body: some View {
        if done {
            DoneRibbon(height: height, flourish: flourish)
        } else {
            ProgressBar(progress: progress, height: height)
        }
    }
}

/// A finished task's bar: solid gold, a shade taller than the open ones, with a struck seal
/// at its end. A full bar on its own read as one that was nearly full.
///
/// The first time a finish is seen a light runs along the ribbon once and the seal is
/// struck; nothing moves after that, since the lobby keeps no forever animations.
struct DoneRibbon: View {
    @Environment(\.lift) private var lift
    var height: CGFloat = 6
    var flourish = false

    @State private var sweep: CGFloat = -0.6
    @State private var struck = true

    private var ribbon: CGFloat { (height + 2) * lift }
    private var seal: CGFloat { max(height * 2.2, 13) * lift }

    var body: some View {
        Capsule()
            .fill(Palette.goldSheen)
            .overlay { shine }
            .clipShape(.capsule)
            .overlay { Capsule().strokeBorder(Palette.goldLight.opacity(0.7), lineWidth: 0.5) }
            .frame(height: ribbon)
            .padding(.trailing, seal * 0.35)
            .overlay(alignment: .trailing) { DoneSeal(size: seal).scaleEffect(struck ? 1 : 0.2) }
            .frame(height: seal)
            .shadow(color: Palette.gold.opacity(0.45), radius: 3)
            .task(id: flourish) { await strike() }
            .sensoryFeedback(trigger: struck) { old, new in !old && new ? Haptic.step : nil }
    }

    /// A band of light, parked off the end until the flourish runs it across once.
    private var shine: some View {
        GeometryReader { proxy in
            LinearGradient(colors: [.clear, Palette.cream.opacity(0.9), .clear],
                           startPoint: .leading, endPoint: .trailing)
                .frame(width: proxy.size.width * 0.5)
                .offset(x: sweep * proxy.size.width)
        }
    }

    private func strike() async {
        guard flourish else { return }
        struck = false
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(.easeInOut(duration: 0.9)) { sweep = 1.1 }
        try? await Task.sleep(for: .milliseconds(550))
        withAnimation(.spring(duration: 0.45, bounce: 0.55)) { struck = true }
    }
}

/// The seal at the end of a finished task's ribbon: a gold disc with a tick struck in ink.
struct DoneSeal: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: size * 0.52, weight: .black))
            .foregroundStyle(Palette.ink)
            .frame(width: size, height: size)
            .background { Circle().fill(Palette.goldSheen) }
            .overlay { Circle().strokeBorder(Palette.goldDeep, lineWidth: max(size * 0.07, 1)) }
    }
}

/// "Done", in place of a finished task's count: "5/5" read too much like "4/5".
struct DoneTag: View {
    @Environment(\.lift) private var lift
    var size: CGFloat = 11

    var body: some View {
        Text("Done")
            .textCase(.uppercase)
            .font(.system(size: size * lift, weight: .heavy))
            .tracking(1)
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 8 * lift)
            .padding(.vertical, 3 * lift)
            .background { Capsule().fill(Palette.goldSheen) }
            .fixedSize()
    }
}

/// How far along, as a bar. Its own view because the lobby, the board and the summary all
/// want the same one and a rounded rectangle is easy to draw three slightly different ways.
struct ProgressBar: View {
    @Environment(\.lift) private var lift
    let progress: Double
    var height: CGFloat = 6

    /// The cloth under it, so the glass is tinted with the table's own shadow.
    @Environment(\.tableFelt) private var felt

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(felt.shade(0.45))
                Capsule()
                    .fill(Palette.goldSheen)
                    // Never a sliver of nothing: a bar showing one game's worth of progress
                    // should be visible, and zero should be honestly empty.
                    .frame(width: progress > 0 ? max(proxy.size.width * min(progress, 1), height) : 0)
            }
        }
        .frame(height: height)
        .overlay { Capsule().strokeBorder(Palette.goldDeep.opacity(0.35), lineWidth: 0.5) }
    }
}
