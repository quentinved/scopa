import Foundation
import ScopaCore

/// The snapshot as it stands at one moment of a timeline: the season turned over if it has
/// ended since the app last wrote, and the deal only if it was today's.
nonisolated struct WidgetReading: Hashable, Sendable {
    let name: String
    let standing: Standing
    /// The rating behind `standing`, for what the next division costs.
    let rating: Int
    let daysLeft: Int
    /// Today's deal, played. Nil while it waits.
    let deal: WidgetSnapshot.Deal?

    init(_ snapshot: WidgetSnapshot, at date: Date, calendar: Calendar = .current) {
        name = snapshot.name
        var rating = snapshot.rating ?? 0
        var ends = snapshot.seasonEnds
        if date >= ends {
            // The ladder keeps the league and hands the divisions back: `resetForSeason`.
            rating = Ranking.floor(of: Ranking.standing(for: rating).league)
            ends = Season.end(after: date)
        }
        self.rating = rating
        standing = Ranking.standing(for: rating)
        daysLeft = max(calendar.dateComponents([.day], from: date, to: ends).day ?? 0, 0)
        deal = snapshot.deal?.day == DailyDeal.day(for: date, calendar: calendar) ? snapshot.deal : nil
    }

    /// The league's index into `LeagueMetal.ladder`, which is how the medal is asked for.
    var league: Int { standing.league.rawValue }

    /// How far into the division, 0 to 1. Gran Maestro has no top, so its bar stays full.
    var fraction: Double {
        guard standing.league.hasDivisions else { return 1 }
        return Double(standing.progress) / Double(Ranking.pointsPerDivision)
    }
}

extension WidgetSnapshot {
    /// What the widget gallery and a widget placed before the app has written show: a player
    /// partway up Silver, with today's deal still to play.
    nonisolated static let sample = WidgetSnapshot(name: "", rating: 445, season: Season.name(of: .now),
                                                   seasonEnds: Season.end(after: .now))

    /// A player the app has said nothing about yet: Bronze III and nothing played.
    nonisolated static let blank = WidgetSnapshot(name: "", season: Season.name(of: .now),
                                                  seasonEnds: Season.end(after: .now))
}
