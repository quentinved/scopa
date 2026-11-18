import Foundation
import Observation
import ScopaCore
import ScopaRewards

/// The run of wins against the bots, as the lobby's Solo door and the summary read it. The
/// rules are `BotRun`'s; this keeps it.
///
/// Written as one line of JSON under one key, so it travels to the player's other devices
/// as a single preference: the latest run wins whole, rather than one device's length with
/// the other's name.
@MainActor
@Observable
final class BotRunBook {
    nonisolated static let stored = "botRun"

    private(set) var run: BotRun
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        run = DebugLaunch.plantedBotRun ?? Self.read(from: defaults)
    }

    /// Counts a finished game against the bots. Nil when it was already counted.
    func record(game: UUID, won: Bool, level: BotLevel) -> BotRun.Change? {
        var next = run
        guard let change = next.record(game: game, won: won, level: level) else { return nil }
        run = next
        save()
        return change
    }

    /// A game against the bots thrown away before it was finished: the run ends as it would
    /// on a loss. Otherwise a game going badly could be left and dealt again, and no run
    /// would ever end. Answers the run that ended, when there was one worth naming.
    @discardableResult
    func walkedOut(of game: UUID?, level: BotLevel) -> Int? {
        guard run.wins > 0 else { return nil }
        return record(game: game ?? UUID(), won: false, level: level)?.ended
    }

    /// After the account sync has written the other device's run into the defaults.
    func readStoredAgain() {
        run = Self.read(from: defaults)
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(run), let text = String(data: data, encoding: .utf8) else { return }
        defaults.set(text, forKey: Self.stored)
    }

    private static func read(from defaults: UserDefaults) -> BotRun {
        guard let text = defaults.string(forKey: stored), let data = text.data(using: .utf8),
              let run = try? JSONDecoder().decode(BotRun.self, from: data) else { return BotRun() }
        return run
    }
}
