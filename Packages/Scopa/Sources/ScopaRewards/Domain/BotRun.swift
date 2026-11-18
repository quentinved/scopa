import Foundation
import ScopaCore

/// Wins against the bots, one after another: the solo side's answer to the league's run.
///
/// A quick game used to be worth the same on the tenth win in a row as on the first, so
/// nothing rode on the next one. Now every win past the first pays a little more than the
/// last, a fifth win in a row leaves a pack in the album, and a loss ends it all. That is
/// the whole of it: no new table, no new rules, only a reason to deal one more.
///
/// Only a game you sat alone with the bots and played to the end counts, at whatever size
/// the quick game deals. The campaign keeps its stars, the daily deal its days and the
/// league its own run; none of them touch this one.
public struct BotRun: Hashable, Codable, Sendable {
    /// Wins standing in a row. Zero after a loss, and before the first win.
    public private(set) var wins: Int
    /// The longest run this player has had.
    public private(set) var best: Int
    /// The game that started the run, which names it: a pack is handed over once per run
    /// and per mark, however the summary is drawn.
    public private(set) var started: UUID?
    /// The last game counted, so a summary drawn twice counts its game once.
    public private(set) var lastGame: UUID?
    /// The best as it stood when this run started: the record the run is out to beat. The
    /// best itself climbs with the run, so it cannot be what a run is measured against.
    public private(set) var toBeat: Int

    public init(wins: Int = 0, best: Int = 0, started: UUID? = nil, lastGame: UUID? = nil, toBeat: Int? = nil) {
        self.wins = max(wins, 0)
        self.best = max(best, wins, 0)
        self.started = started
        self.lastGame = lastGame
        self.toBeat = toBeat ?? max(best, 0)
    }

    /// What one game did to the run.
    public struct Change: Hashable, Sendable {
        /// The run after the game: its length on a win, zero on a loss.
        public let wins: Int
        /// The run a loss just broke, when it was long enough to be worth saying.
        public let ended: Int?
        /// What this win adds to the game's own pay. Zero on the first win and on a loss.
        public let bonus: Denari
        /// The pack this win's mark leaves in the album, if it reached one.
        public let pack: PackTier?
        /// The run is longer than any before it, and the one it beat was a real run.
        public let isNewBest: Bool
        /// The run's name, for keying what it hands over.
        public let run: UUID?
    }

    // MARK: The rules

    /// Whether a table can count at all: one person and every other seat a bot. A table of
    /// friends passing the phone is theirs to win, and the daily deal has its own run of days.
    /// What else rides on the game — a stake, the league, the campaign — the caller knows.
    public static func counts(_ mode: TableMode) -> Bool {
        guard case .withBots(let seats, let bots) = mode else { return false }
        return bots > 0 && bots == seats - 1
    }

    /// Every win past the first adds this much more than the one before it. Sharper bots are
    /// worth more: an easy table is where a beginner learns, not where a purse is filled.
    public static func step(_ level: BotLevel) -> Denari {
        switch level {
        case .easy: 3
        case .normal: 5
        case .hard: 8
        }
    }

    /// How many steps a run climbs before it stops paying more, so a long run is a bonus
    /// and not a second income. On a normal table the sixth win on is worth a game again.
    public static let steps = 5

    /// Every this-many wins in a row, a pack.
    public static let packEvery = 5

    /// What the win that makes a run `length` long adds. The first win of a run adds nothing:
    /// it is the game's own pay, and the run is only starting.
    public static func bonus(forWin length: Int, level: BotLevel) -> Denari {
        step(level) * min(max(length - 1, 0), steps)
    }

    /// The pack a run's length earns: a Bottega at five, fifteen and so on, and a Velluto at
    /// every ten, so the long runs end on the better pack. Against easy bots the mark is the
    /// plain earned pack: a good player wins nearly every easy game, and a Bottega is worth
    /// about ten games' pay.
    public static func pack(at length: Int, level: BotLevel) -> PackTier? {
        guard length > 0, length.isMultiple(of: packEvery) else { return nil }
        if level == .easy { return .mazzetto }
        return length.isMultiple(of: packEvery * 2) ? .velluto : .bottega
    }

    /// A run of two is the shortest one worth naming when it ends, or setting as a best.
    public static let named = 2

    /// What the next win would add, said before it is played: on the lobby's door.
    public func nextBonus(_ level: BotLevel) -> Denari { Self.bonus(forWin: wins + 1, level: level) }

    /// Wins still to go to the next pack.
    public var toNextPack: Int { Self.packEvery - wins % Self.packEvery }

    // MARK: Counting

    /// Counts one finished game. Nil when that game was already counted.
    public mutating func record(game: UUID, won: Bool, level: BotLevel) -> Change? {
        guard game != lastGame else { return nil }
        lastGame = game
        guard won else {
            let broken = wins
            wins = 0
            started = nil
            return Change(wins: 0, ended: broken >= Self.named ? broken : nil, bonus: .zero, pack: nil,
                          isNewBest: false, run: nil)
        }
        if wins == 0 {
            started = game
            toBeat = best
        }
        wins += 1
        best = max(best, wins)
        // News once, on the win that passes the old record, and only when there was one.
        let isNewBest = toBeat >= Self.named && wins == toBeat + 1
        return Change(wins: wins, ended: nil, bonus: Self.bonus(forWin: wins, level: level),
                      pack: Self.pack(at: wins, level: level), isNewBest: isNewBest, run: started)
    }
}
