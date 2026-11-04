import Foundation
@testable import ScopaCore

/// Plays seeded games between the app's bots, hands hidden as at any table, and keeps every
/// position of every last deal from the chair to move.
enum Harvest {
    /// Who sits down: mostly the medium bot, with the easy one for the rounds a beginner
    /// leaves behind. The hard bot plays a sharper round but is a hundred times slower.
    static let strengths: [BotLevel] = [.normal, .normal, .easy]

    static let table = try! GameConfiguration(
        players: [Player(id: PlayerID(rawValue: "a"), name: "A", isBot: true),
                  Player(id: PlayerID(rawValue: "b"), name: "B", isBot: true)],
        targetScore: 11, turnClock: .off, primiera: .mostSevens)

    /// Every game is seeded on its own number, so the result is the same however the games
    /// are shared out between threads. The same position met twice is kept once.
    static func positions(games: Int, seed: UInt64) -> [Position] {
        let found = parallelMap(Array(0..<games)) { play(game: $0, seed: seed) }
        var seen = Set<String>()
        return found.joined().filter { seen.insert($0.key).inserted }
    }

    private static func play(game: Int, seed: UInt64) -> [Position] {
        var rng = SeededGenerator(seed: seed &+ UInt64(game) &* 0x9E37_79B9)
        let bots = (0..<2).map { _ in Bot(level: strengths.randomElement(using: &rng)!) }
        var state = GameState(configuration: table, dealerSeat: game % 2)
        var out: [Position] = []
        while !state.isFinished {
            state = Rules.startRound(state, using: &rng).0
            while state.phase == .playing {
                let round = state.round!
                if round.stock.isEmpty { out.append(Position(state)) }
                let move = bots[round.turnSeat].move(for: state.view(forSeat: round.turnSeat), using: &rng)!
                state = Rules.applyLegal(move, to: state).0
            }
        }
        return out
    }
}

/// `transform` over `items` on a few threads, in order. Few, because the Mac is shared.
func parallelMap<T, U>(_ items: [T], threads: Int = 4, _ transform: (T) -> U) -> [U] {
    var out = [U?](repeating: nil, count: items.count)
    let lock = NSLock()
    let chunk = max(1, (items.count + threads * 8 - 1) / (threads * 8))
    let chunks = (items.count + chunk - 1) / chunk
    DispatchQueue.concurrentPerform(iterations: chunks) { index in
        let range = index * chunk..<min(items.count, (index + 1) * chunk)
        let done = range.map { transform(items[$0]) }
        lock.lock()
        for (offset, value) in zip(range, done) { out[offset] = value }
        lock.unlock()
    }
    return out.map { $0! }
}
