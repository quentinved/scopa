import Foundation
import WidgetKit

/// One moment of the widget's timeline: the snapshot, read at that date.
nonisolated struct LeagueEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

/// Hands WidgetKit a week of the snapshot the app last wrote, one entry per local midnight,
/// when today's deal changes, plus the instant the season ends. Nothing is fetched and
/// nothing ticks: the app asks for a fresh timeline whenever what it wrote changes.
nonisolated struct SnapshotTimeline: TimelineProvider {
    func placeholder(in context: Context) -> LeagueEntry {
        LeagueEntry(date: .now, snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (LeagueEntry) -> Void) {
        completion(LeagueEntry(date: .now, snapshot: WidgetSnapshot.read() ?? .sample))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LeagueEntry>) -> Void) {
        let snapshot = WidgetSnapshot.read() ?? .blank
        let entries = Self.turns(from: .now, seasonEnds: snapshot.seasonEnds).map {
            LeagueEntry(date: $0, snapshot: snapshot)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    /// Now, the next seven local midnights, and the season's end when it falls among them.
    static func turns(from now: Date, seasonEnds: Date, calendar: Calendar = .current) -> [Date] {
        var midnight = calendar.startOfDay(for: now)
        var dates = [now]
        for _ in 0..<7 {
            guard let next = calendar.date(byAdding: .day, value: 1, to: midnight) else { break }
            dates.append(next)
            midnight = next
        }
        if seasonEnds > now, seasonEnds < midnight { dates.append(seasonEnds) }
        return dates.sorted()
    }
}
