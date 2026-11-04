import SwiftUI
import WidgetKit

@main
struct ScopaWidgetBundle: WidgetBundle {
    var body: some Widget {
        LeagueWidget()
    }
}

/// Your league, the days left in the season and today's deal, on the home screen or the lock
/// screen. A tap opens the game where it was left: nothing deeper is routed.
struct LeagueWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSnapshot.kind, provider: SnapshotTimeline()) { entry in
            LeagueWidgetFace(reading: WidgetReading(entry.snapshot, at: entry.date))
                .environment(\.locale, entry.snapshot.locale ?? .autoupdatingCurrent)
        }
        .configurationDisplayName("Your league")
        .description("Your league, the days left in the season and today's deal.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

/// Picks the face for the size the widget was placed at, on the cloth for the home screen
/// and on nothing for the lock screen, which draws its own.
private struct LeagueWidgetFace: View {
    let reading: WidgetReading

    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryRectangular:
            WidgetLockFace(reading: reading)
                .containerBackground(for: .widget) { Color.clear }
        case .systemMedium:
            WidgetMediumFace(reading: reading)
                .containerBackground(for: .widget) { WidgetCloth() }
        default:
            WidgetSmallFace(reading: reading)
                .containerBackground(for: .widget) { WidgetCloth() }
        }
    }
}
