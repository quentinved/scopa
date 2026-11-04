import Foundation
import Observation
import ScopaCore

/// One day's puzzle, tried. There is one try, so the first answer is the one kept.
struct PuzzleResult: Codable, Hashable, Identifiable {
    /// "2026-11-09", which names both the puzzle and the result.
    let day: String
    let triedAt: Date
    let solved: Bool
    /// The move a missed puzzle was answered with, "7d:3c+4b". Nil when solved.
    var tried: String?

    var id: String { day }
}

/// Every puzzle this phone has tried, on disk in its own file beside the daily deal's,
/// written as a version and a flat list the same way.
@MainActor
@Observable
final class PuzzleBook {
    private struct Wrapper: Codable {
        var version: Int
        var results: [PuzzleResult]
    }

    static let version = 1

    private(set) var results: [PuzzleResult] = []
    private(set) var isLoaded = false
    private var url: URL?

    init(url: URL?) {
        self.url = url
    }

    /// The real book, next to the ledger in Application Support.
    convenience init() {
        let folder = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        self.init(url: folder?.appendingPathComponent("puzzle.json"))
    }

    func load() {
        guard !isLoaded else { return }
        isLoaded = true
        guard let url, let data = try? Data(contentsOf: url),
              let wrapper = try? Self.decoder.decode(Wrapper.self, from: data),
              wrapper.version <= Self.version
        else { return }
        results = wrapper.results.sorted { $0.day < $1.day }
    }

    func result(for day: String) -> PuzzleResult? {
        results.first { $0.day == day }
    }

    /// Writes a day's answer, or leaves the one already there: one try.
    func record(_ result: PuzzleResult) {
        guard self.result(for: result.day) == nil else { return }
        results.append(result)
        results.sort { $0.day < $1.day }
        save()
    }

    /// Days solved in a row, counting back from `day`, or from the day before while `day`
    /// itself is still to be tried. A miss ends the run.
    func streak(endingOn day: String, calendar: Calendar = .current) -> Int {
        let solved = Set(results.filter(\.solved).map(\.day))
        guard var date = PuzzleDay.date(day, calendar: calendar) else { return 0 }
        if result(for: day) == nil, let before = calendar.date(byAdding: .day, value: -1, to: date) {
            date = before
        }
        var count = 0
        while solved.contains(DailyDeal.day(for: date, calendar: calendar)) {
            count += 1
            guard let before = calendar.date(byAdding: .day, value: -1, to: date) else { break }
            date = before
        }
        return count
    }

    /// Plants a day's answer for a debug launch, and from then on keeps the whole book in
    /// memory, so a rehearsal never reaches the simulator's real one.
    func pretend(_ result: PuzzleResult?, for day: String) {
        load()
        url = nil
        results.removeAll { $0.day == day }
        if let result { results.append(result) }
    }

    private func save() {
        guard let url, let data = try? Self.encoder.encode(Wrapper(version: Self.version, results: results)) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
