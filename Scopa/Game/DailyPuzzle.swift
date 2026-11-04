import Foundation
import ScopaCore
import ScopaRewards

/// The day's puzzle: the last deal of a round, both hands face up, a goal, and the line that
/// meets it however Hugo answers. Found and solved offline by `Tools/make-puzzles.sh`, a year
/// at a time, into `Content/puzzles.json`, so nothing is searched on the phone and everyone
/// gets the same one.
struct DailyPuzzle: Hashable, Identifiable {
    let day: String
    /// 1 on a Monday to 7 on a Sunday.
    let level: Int
    /// How many of your moves are asked. Each is the only one that meets the goal.
    let moves: Int
    let goal: PuzzleGoal
    let hand: [Card]
    let hugo: [Card]
    let table: [Card]
    /// What each side has taken so far: yours, then Hugo's.
    let piles: [[Card]]
    let scope: [Int]
    /// The side that took last, and so sweeps up what is left at the end.
    let lastTaker: Int?
    /// Every move to the end of the round, yours first.
    let line: [Move]

    var id: String { day }

    /// Where your asked moves fall in `line`: you lead, so every other move from the first.
    var asked: [Int] { (0..<moves).map { $0 * 2 } }

    /// The most cards the cloth holds along the line, a take's card counted as it lands, so
    /// the table can keep that much room from the start and never push your hand down.
    var peakTable: Int {
        var count = table.count, peak = count
        for move in line {
            peak = max(peak, count + 1)
            count += move.captures.isEmpty ? 1 : -move.captures.count
        }
        return peak
    }

    /// What solving it pays: a little more for every move asked. A game pays twenty-odd.
    var denari: Denari { Denari(10 + 5 * moves) }

    /// The table it is played on: today's deal's rules, with both hands face up.
    static let configuration = try! GameConfiguration(
        players: [Player(id: PlayerID(rawValue: "you"), name: "You"),
                  Player(id: PlayerID(rawValue: "bot-daily"), name: BotNames.dealer, isBot: true)],
        targetScore: 11, turnClock: .off, primiera: .mostSevens, openHands: true)

    /// The position as a game in play. `Round` has no public initialiser, so a deal is made
    /// and every part of it replaced.
    var start: GameState {
        var state = Rules.deal(Deck.standard, into: GameState(configuration: Self.configuration)).0
        state.round?.stock = []
        state.round?.table = table
        state.round?.hands = [hand, hugo]
        state.round?.captures = piles
        state.round?.scope = scope
        state.round?.turnSeat = 0
        state.round?.lastCaptureSide = lastTaker
        return state
    }

    /// Every puzzle there is, by day.
    static let all: [String: DailyPuzzle] = Dictionary(
        ContentFile.load("puzzles", PuzzleFile.decode).map { ($0.day, $0) }, uniquingKeysWith: { first, _ in first })

    static func on(_ day: String) -> DailyPuzzle? { all[day] }
}

/// What a puzzle asks of you, judged when the round is over.
enum PuzzleGoal: Hashable {
    /// Finish the round with at least this many points, scope included.
    case points(Int)
    /// More points than Hugo this round.
    case win
    /// Hugo finishes the round with this many points at most.
    case hold(Int)
    /// One more scopa before the round is out.
    case sweep
    /// A scopa, and the settebello in your pile.
    case sweepSettebello

    /// Whether a round that ended on `score`, with your pile and scope as they are, meets it.
    func isMet(by score: RoundScore, pile: [Card], scope: Int, from start: Int) -> Bool {
        switch self {
        case .points(let least): score.points[0] >= least
        case .win: score.points[0] > score.points[1]
        case .hold(let most): score.points[1] <= most
        case .sweep: scope > start
        case .sweepSettebello: scope > start && pile.contains(.settebello)
        }
    }
}
