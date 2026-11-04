import Foundation
@testable import ScopaCore

/// A year of puzzles, one a day, harder through the week: Monday is one move to find,
/// Sunday three in a row.
enum Year {
    struct Day {
        let date: String
        /// 1 on a Monday to 7 on a Sunday.
        let level: Int
        let candidate: Candidate
    }

    /// The first day: a Monday.
    static let first = DateComponents(year: 2026, month: 11, day: 9)
    static let length = 365

    /// Each level's share of the puzzles, by length and then by difficulty within it:
    /// (moves, from, to) as fractions of that length's puzzles, easiest first.
    static let bands: [Int: (moves: Int, from: Double, to: Double)] = [
        1: (1, 0.0, 0.5), 2: (1, 0.5, 1.0),
        3: (2, 0.0, 0.34), 4: (2, 0.34, 0.67), 5: (2, 0.67, 1.0),
        6: (3, 0.0, 0.5), 7: (3, 0.5, 1.0),
    ]

    /// The year's days from `keep.from` on, none of them a position already kept.
    static func days(from candidates: [Candidate], keep: Keep = .none) -> [Day] {
        var rng = SeededGenerator(seed: 2026_11_09)
        let fresh = candidates.filter { !keep.positions.contains($0.position.key) }
        var pools = bands.mapValues { band in pool(fresh, band).shuffled(using: &rng) }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let start = calendar.date(from: first)!
        var out: [Day] = []
        for offset in 0..<length {
            let date = calendar.date(byAdding: .day, value: offset, to: start)!
            let name = DailyDeal.day(for: date, calendar: calendar)
            if let from = keep.from, name < from { continue }
            // Gregorian weekdays count from Sunday as 1.
            let level = (calendar.component(.weekday, from: date) + 5) % 7 + 1
            guard !pools[level]!.isEmpty else { fatalError("Level \(level) ran out on day \(offset): play more games") }
            // Not the goal of either of the last two days, where the pool allows.
            let recent = Set(out.suffix(2).map(\.candidate.solution.goal.kind))
            let index = pools[level]!.firstIndex { !recent.contains($0.solution.goal.kind) } ?? 0
            out.append(Day(date: name, level: level, candidate: pools[level]!.remove(at: index)))
        }
        return out
    }

    private static func pool(_ candidates: [Candidate], _ band: (moves: Int, from: Double, to: Double)) -> [Candidate] {
        let sorted = candidates.filter { $0.moves == band.moves }.sorted { $0.difficulty < $1.difficulty }
        let from = Int(Double(sorted.count) * band.from), to = Int(Double(sorted.count) * band.to)
        return Array(sorted[from..<to])
    }
}
