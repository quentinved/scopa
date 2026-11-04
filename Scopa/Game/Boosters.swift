import Foundation
import Observation
import ScopaCore
import ScopaRewards
import SwiftUI

/// The campaign's three boosters: take a card back, ask the coach, look at the stock.
/// Bought with denari, sold only at a campaign table, used only on your own turn.
enum Booster: String, CaseIterable, Identifiable {
    case undo, hint, peek

    var id: String { rawValue }

    var price: Denari {
        switch self {
        case .undo: 50
        case .hint: 30
        case .peek: 40
        }
    }

    /// The names the store's notes and What's new use: Annuler, Conseil and Coup d'œil in
    /// French, Annulla, Consiglio and Sbirciata in Italian.
    var name: LocalizedStringKey {
        switch self {
        case .undo: "Undo"
        case .hint: "Hint"
        case .peek: "Peek"
        }
    }

    var symbol: String {
        switch self {
        case .undo: "arrow.uturn.backward"
        case .hint: "lightbulb.fill"
        case .peek: "eye.fill"
        }
    }

    /// What it does, for the card that sells one.
    var detail: LocalizedStringKey {
        switch self {
        case .undo: "Takes back your last card, and whatever the table played after it. Nobody saw a thing."
        case .hint: "The coach stars the card worth playing, for this turn only."
        case .peek: "The next three cards of the stock, face up, for this turn. Act natural."
        }
    }

    /// Every purchase is one ledger entry under this, so a booster and the denari it cost
    /// can never come apart.
    var ledgerPrefix: String { "booster/\(rawValue)/" }
}

/// How many boosters this player has: three of each as a gift, plus every one bought or won
/// for a video, less every one used.
///
/// The purchases are read off the purse's ledger, the videos and the uses are counted on this
/// phone. A booster bought here and used on another device is still counted here, which is
/// the player's way round and not the house's.
@MainActor
@Observable
final class BoosterBook {
    /// The gift every new player starts with, of each.
    static let starter = 3

    private(set) var used: [Booster: Int]
    /// Won for a video, which pays no denari and so leaves nothing in the ledger.
    private(set) var given: [Booster: Int]
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        used = Dictionary(uniqueKeysWithValues: Booster.allCases.map { ($0, defaults.integer(forKey: Self.key($0))) })
        given = Dictionary(uniqueKeysWithValues: Booster.allCases.map { ($0, defaults.integer(forKey: Self.givenKey($0))) })
    }

    private static func key(_ kind: Booster) -> String { "booster.used.\(kind.rawValue)" }
    private static func givenKey(_ kind: Booster) -> String { "booster.given.\(kind.rawValue)" }

    func bought(_ kind: Booster, in purse: Purse) -> Int {
        let prefix = kind.ledgerPrefix
        return purse.keys.reduce(0) { $0 + ($1.hasPrefix(prefix) ? 1 : 0) }
    }

    func count(of kind: Booster, in purse: Purse) -> Int {
        max(Self.starter + bought(kind, in: purse) + (given[kind] ?? 0) - (used[kind] ?? 0), 0)
    }

    /// All three kinds together, for the map's header.
    func total(in purse: Purse) -> Int {
        Booster.allCases.reduce(0) { $0 + count(of: $1, in: purse) }
    }

    /// One more, for a video watched to the end.
    func give(_ kind: Booster) {
        let count = (given[kind] ?? 0) + 1
        given[kind] = count
        defaults.set(count, forKey: Self.givenKey(kind))
    }

    func use(_ kind: Booster) {
        record(kind, used: (used[kind] ?? 0) + 1)
    }

    /// One more, out of the purse. False, with the reason in `purse.problem`, when it cannot.
    func buy(_ kind: Booster, purse: PurseStore) async -> Bool {
        await purse.spend(kind.price, note: "booster \(kind.rawValue)", key: kind.ledgerPrefix + UUID().uuidString)
    }

    #if DEBUG
    /// Leaves `count` of each, for `-boosters`. Below the gift, by writing down uses; above
    /// it, by writing down fewer than none.
    func pretend(count: Int, in purse: Purse) {
        for kind in Booster.allCases { record(kind, used: Self.starter + bought(kind, in: purse) - count) }
    }
    #endif

    private func record(_ kind: Booster, used count: Int) {
        used[kind] = count
        defaults.set(count, forKey: Self.key(kind))
    }
}

/// What the boosters are doing at the table on screen: the turns Undo can go back to, and
/// the hint and the peek bought for this turn. Emptied with the table.
@MainActor
@Observable
final class BoosterTable {
    /// One of your turns as it stood before you played, and what the game had earned by
    /// then: a sweep taken back must not stay paid for.
    struct Turn {
        let snapshot: HotSeatTable.Snapshot
        let tally: RewardTally?
        let mark: TurnMark
    }

    /// A hint or a peek, and the turn it was bought for.
    struct Bought<Value> {
        let mark: TurnMark
        let value: Value
    }

    /// Your turns this round, oldest first. Only kept in a campaign game.
    private(set) var turns: [Turn] = []
    var hint: Bought<Set<Card>>?
    var peek: Bought<[Card]>?
    /// A booster is on its way: the tray takes no second tap until it lands.
    var isWorking = false

    func reset() {
        turns = []
        hint = nil
        peek = nil
        isWorking = false
    }

    /// Keeps a turn about to be played. A move the rules refused leaves the table as it
    /// was, so the same turn kept twice replaces itself. A new round starts the list again:
    /// a counted hand is never taken back.
    func keep(_ snapshot: HotSeatTable.Snapshot, tally: RewardTally?, seat: Int) {
        guard let mark = TurnMark(snapshot.state, seat: seat) else { return }
        turns.removeAll { $0.snapshot.state.roundNumber != snapshot.state.roundNumber }
        if turns.last?.snapshot.state == snapshot.state { turns.removeLast() }
        turns.append(Turn(snapshot: snapshot, tally: tally, mark: mark))
    }

    /// Whether there is a turn of yours before this one, in this round, to go back to.
    func canTakeBack(from view: PlayerView) -> Bool {
        let now = TurnMark(view)
        return turns.contains { $0.snapshot.state.roundNumber == view.roundNumber && $0.mark != now }
    }

    /// The turn to go back to from the table as it stands, taken off the list. A turn whose
    /// move was refused is the table as it stands, and is passed over.
    func takeBack(from now: GameState) -> Turn? {
        turns.removeAll { $0.snapshot.state.roundNumber != now.roundNumber }
        while turns.last?.snapshot.state == now { turns.removeLast() }
        return turns.popLast()
    }

    /// The hint and the peek belonged to the turn being taken back.
    func forgetThisTurn() {
        hint = nil
        peek = nil
    }
}

/// One turn told from the next: the round, the stock, your hand and the cloth. A turn
/// played and taken back comes round as the same mark.
struct TurnMark: Equatable {
    let round: Int
    let stock: Int
    let hand: [Card]
    let table: [Card]

    init(_ view: PlayerView) {
        round = view.roundNumber
        stock = view.stockCount
        hand = view.hand
        table = view.table
    }

    init?(_ state: GameState, seat: Int) {
        guard let deal = state.round, deal.hands.indices.contains(seat) else { return nil }
        round = state.roundNumber
        stock = deal.stock.count
        hand = deal.hands[seat]
        table = deal.table
    }
}
