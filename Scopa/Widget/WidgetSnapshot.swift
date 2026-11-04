import Foundation

/// What the home screen widget knows about the player. The app writes it whenever any of it
/// changes, and the widget reads it in a process of its own, through the App Group they share.
///
/// Every file in `Scopa/Widget` is also compiled into the widget extension, as are the few
/// design files it borrows; the project lists them by name in the extension's exceptions, so a
/// file added here is added there too.
nonisolated struct WidgetSnapshot: Codable, Hashable, Sendable {
    /// The widget's kind, which is also how the app tells that one is on a screen.
    static let kind = "ScopaLeague"
    static let group = "group.com.quentinvedrenne.scopa"

    var name: String
    /// The ladder's rating as last heard. Nil before its first answer, which reads as
    /// Bronze III, as the Online sheet says it.
    var rating: Int?
    /// The UTC month the rating belongs to, "2026-11", and the instant it gives way.
    var season: String
    var seasonEnds: Date
    /// The last daily deal played on this phone, whichever day that was.
    var deal: Deal?
    /// The game's own language, nil to follow the phone's.
    var language: String?

    nonisolated struct Deal: Codable, Hashable, Sendable {
        /// "2026-11-04", in the player's calendar.
        let day: String
        /// Your points over the bot's.
        let margin: Int
        /// Where it placed on the day's ladder, once the ladder has said.
        var rank: Int?
        var played: Int?
    }

    var locale: Locale? { language.map(Locale.init(identifier:)) }
}

// MARK: - The shared file

extension WidgetSnapshot {
    /// Nil where the App Group is missing, as in a build signed without it.
    nonisolated static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("widget.json")
    }

    nonisolated static func read() -> WidgetSnapshot? {
        guard let url, let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    /// The bytes as written, so a writer can tell an unchanged snapshot from a new one.
    nonisolated var encoded: Data? { try? Self.encoder.encode(self) }

    private nonisolated static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys
        return encoder
    }()

    private nonisolated static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}

// MARK: - Seasons

/// A season is a calendar month in UTC, as the Worker counts it, so the widget can turn one
/// over at midnight on the first without asking anybody.
nonisolated enum Season {
    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }()

    /// "2026-11".
    static func name(of date: Date) -> String {
        let parts = utc.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", parts.year ?? 0, parts.month ?? 0)
    }

    /// The first instant of the next month in UTC, when the ladder resets.
    static func end(after date: Date) -> Date {
        let month = utc.dateInterval(of: .month, for: date)
        return month?.end ?? date.addingTimeInterval(30 * 86_400)
    }
}
