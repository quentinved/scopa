#if DEBUG
import SwiftUI

/// The widget's faces drawn in the app, for `-widgets`: the small and medium ones at an
/// iPhone's home screen sizes on the cloth, inside the system's margins, and the lock screen's
/// rectangle under a clock, drained of colour as the lock screen drains it.
struct WidgetRehearsal: View {
    let store: TableStore

    /// The snapshot read back from the App Group once the feed has written it, which also
    /// shows the shared file works. Nil until then, or where the group is missing.
    @State private var readBack: WidgetSnapshot?

    private var snapshot: WidgetSnapshot { readBack ?? WidgetSnapshot(store: store) ?? .blank }
    private var reading: WidgetReading { WidgetReading(snapshot, at: .now) }

    /// The same, with today's deal played, so both halves of the deal line can be seen.
    private var played: WidgetReading {
        var copy = snapshot
        if copy.deal?.day != store.today { copy.deal = .init(day: store.today, margin: 3) }
        return WidgetReading(copy, at: .now)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                note(readBack == nil ? "from the store: nothing read back from the App Group"
                                     : "read back from the App Group")
                home(WidgetSmallFace(reading: reading), width: 158)
                home(WidgetMediumFace(reading: reading), width: 338)
                home(WidgetMediumFace(reading: played), width: 338)
                lock
            }
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity)
        }
        .background { wallpaper.ignoresSafeArea() }
        .onAppear { store.dailyBook.load() }
        .task(id: WidgetSnapshot(store: store)) {
            try? await Task.sleep(for: .milliseconds(400))
            readBack = WidgetSnapshot.read()
        }
    }

    /// The system's 16 point margins, the cloth, and the home screen's rounded corners.
    private func home(_ face: some View, width: CGFloat) -> some View {
        face
            .padding(16)
            .frame(width: width, height: 158)
            .background { WidgetCloth() }
            .clipShape(.rect(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
    }

    private var lock: some View {
        VStack(spacing: 6) {
            Text(Date.now, format: .dateTime.hour().minute())
                .font(.system(size: 72, weight: .semibold, design: .rounded))
            WidgetLockFace(reading: played)
                .frame(width: 172, height: 76)
        }
        .foregroundStyle(.white)
        .saturation(0)
        .padding(.top, 8)
    }

    private func note(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.white.opacity(0.7))
    }

    private var wallpaper: some View {
        LinearGradient(colors: [Color(red: 0.13, green: 0.17, blue: 0.29), Color(red: 0.40, green: 0.28, blue: 0.34)],
                       startPoint: .top, endPoint: .bottom)
    }
}
#endif
