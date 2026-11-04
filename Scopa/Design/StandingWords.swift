import Foundation
import ScopaCore

// How a standing is said, with nothing of the ladder's answers in it: the widget extension
// borrows this file, and `LeagueWords.swift` says the rest.

extension League {
    /// "Silver", in the interface's language.
    func title(locale: Locale) -> String {
        switch self {
        case .bronze: String(localized: "Bronze", locale: locale)
        case .silver: String(localized: "Silver", locale: locale)
        case .gold: String(localized: "Gold", locale: locale)
        case .platinum: String(localized: "Platinum", locale: locale)
        case .diamond: String(localized: "Diamond", locale: locale)
        case .maestro: String(localized: "Maestro", locale: locale)
        case .granMaestro: String(localized: "Gran Maestro", locale: locale)
        }
    }
}

/// How a standing is said. Below Gran Maestro it is a league and a division's numeral; past
/// it the league alone, with its points and its place, because there are no divisions left to
/// number. The rating itself is never said anywhere. Gran Maestro's points are the one number
/// shown, since they are the whole point of the tier.
extension Standing {
    /// "Silver II", or "Gran Maestro", in the interface's language. Twin of the ladder's own
    /// title in `Language.swift`, for a standing worked out on the phone.
    func leagueTitle(locale: Locale) -> String {
        guard league.hasDivisions else { return league.title(locale: locale) }
        return "\(league.title(locale: locale)) \(["I", "II", "III"][safe: division - 1] ?? "")"
    }

    /// What a chip beside a medal has room for: the division's numeral, or Gran Maestro's
    /// points. None at nought, where the medal says it alone.
    func chipLabel(locale: Locale) -> String {
        guard let points else { return ["I", "II", "III"][safe: division - 1] ?? "" }
        return points > 0 ? points.formatted(.number.locale(locale)) : ""
    }

    /// "Gran Maestro · 340 pts", or the league title where there are divisions.
    func titleWithPoints(locale: Locale) -> String {
        guard let points, points > 0 else { return leagueTitle(locale: locale) }
        return "\(leagueTitle(locale: locale)) · \(GrandWords.points(points, locale: locale))"
    }
}

/// Gran Maestro's points and place, in words.
enum GrandWords {
    /// "340 pts".
    static func points(_ points: Int, locale: Locale) -> String {
        String(localized: "\(points) pts", locale: locale)
    }

    /// "4th", the way the reader writes a place: "4e" in French, "4º" in Italian.
    static func place(_ place: Int, locale: Locale) -> String {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .ordinal
        return formatter.string(from: place as NSNumber) ?? "\(place)"
    }

    /// "340 pts · 4th", or the points alone before the season's first game, which has no place.
    static func line(points: Int, place: Int?, locale: Locale) -> String {
        let said = Self.points(points, locale: locale)
        guard let place else { return said }
        return "\(said) · \(Self.place(place, locale: locale))"
    }
}

extension Ranking {
    /// "45 to Gold III": what the next division costs from where a rating stands. Used by
    /// the lobby as well as the summary. In Gran Maestro there is no next division, so it is
    /// the points.
    static func climb(from rating: Int, locale: Locale) -> String {
        if let points = standing(for: rating).points { return GrandWords.points(points, locale: locale) }
        let toGo = pointsPerDivision - standing(for: rating).progress
        let next = standing(for: rating + toGo)
        return String(localized: "\(toGo) to \(next.leagueTitle(locale: locale))", locale: locale)
    }
}
