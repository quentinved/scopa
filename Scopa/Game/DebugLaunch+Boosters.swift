import Foundation
import ScopaCore

/// The campaign's boosters, in a known state. Listed with the campaign's flags in
/// `DebugLaunch+Campaign`, since the boosters are only ever at a campaign table.
extension DebugLaunch {
    /// `-boosters 0`: that many of each, written down as uses against what the ledger holds.
    static var boosterCount: Int? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.firstIndex(of: "-boosters").flatMap { Int(arguments[safe: $0 + 1] ?? "") }
        #else
        return nil
        #endif
    }

    /// `-boosterTap hint,peek 4 [times]`: which chips, in turn, how many seconds in, and how
    /// many taps of each.
    static var boosterTap: (kinds: [Booster], after: Int, times: Int)? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-boosterTap") else { return nil }
        let kinds = (arguments[safe: index + 1] ?? "").split(separator: ",").compactMap { Booster(rawValue: String($0)) }
        guard !kinds.isEmpty else { return nil }
        let after = arguments[safe: index + 2].flatMap(Int.init) ?? 4
        return (kinds, after, max(arguments[safe: index + 3].flatMap(Int.init) ?? 1, 1))
        #else
        return nil
        #endif
    }

    #if DEBUG
    @MainActor private static var boostersSet = false
    @MainActor private static var boostersTapped = false
    #endif

    /// Applies `-boosters` once, when the purse has been read.
    @MainActor
    static func setBoosters(_ book: BoosterBook, purse: PurseStore) {
        #if DEBUG
        guard !boostersSet, purse.isReady, let count = boosterCount else { return }
        boostersSet = true
        book.pretend(count: count, in: purse.purse)
        #endif
    }

    /// Taps the chips `-boosterTap` names, once per launch: past the seconds given, as soon as
    /// each takes a tap, as many times as asked. `isBusy` is the screen's own word on cards in
    /// the air, read as it changes.
    ///
    /// Undo needs turns behind it, so for Undo the first `times` turns of yours are played
    /// here, a random legal card each, and then taken back one after the other. Each is
    /// written to `boosters-journal.txt` in the app's temporary folder, the table before and
    /// after, so a take-back can be checked without a second screenshot. A card is played
    /// after the last, to show the table carrying on from there. Not for `-autoPlay`, whose
    /// player keeps its own clock and would play into the turns being taken back.
    @MainActor
    static func tapBoosters(in store: TableStore, isBusy: () -> Bool, tap: (Booster) -> Bool) async {
        #if DEBUG
        guard let plan = boosterTap, !boostersTapped else { return }
        boostersTapped = true
        try? await Task.sleep(for: .seconds(plan.after))
        for kind in plan.kinds {
            if kind == .undo {
                for _ in 0..<plan.times { guard await playATurn(in: store, isBusy: isBusy) else { return } }
            }
            for _ in 0..<plan.times {
                guard let before = await tapWhenReady(kind, in: store, isBusy: isBusy, tap: tap) else { return }
                try? await Task.sleep(for: .seconds(1.2))
                if kind == .undo, let after = store.view { journal(before: before, after: after) }
            }
            if kind == .undo { _ = await playATurn(in: store, isBusy: isBusy) }
        }
        #endif
    }

    #if DEBUG
    /// Waits, half a minute at most, for your turn with nothing in the air: a bot's move and
    /// its flight come first.
    @MainActor
    private static func yourTurn(in store: TableStore, isBusy: () -> Bool) async -> PlayerView? {
        for _ in 0..<150 {
            if let view = store.view, view.isMyTurn, view.phase == .playing, !isBusy() { return view }
            try? await Task.sleep(for: .milliseconds(200))
            if Task.isCancelled { return nil }
        }
        return nil
    }

    @MainActor
    private static func playATurn(in store: TableStore, isBusy: () -> Bool) async -> Bool {
        guard let view = await yourTurn(in: store, isBusy: isBusy), let card = view.hand.randomElement() else { return false }
        try? await Task.sleep(for: .milliseconds(600))
        store.play(card, capturing: view.captureOptions(for: card).randomElement() ?? [])
        try? await Task.sleep(for: .seconds(1))
        return true
    }

    /// The table as it was when the tap took.
    @MainActor
    private static func tapWhenReady(_ kind: Booster, in store: TableStore, isBusy: () -> Bool,
                                     tap: (Booster) -> Bool) async -> PlayerView? {
        for _ in 0..<150 {
            if let view = await yourTurn(in: store, isBusy: isBusy), store.canUse(kind, in: view) {
                try? await Task.sleep(for: .milliseconds(400))
                if let view = store.view, tap(kind) { return view }
            }
            try? await Task.sleep(for: .milliseconds(200))
            if Task.isCancelled { return nil }
        }
        return nil
    }

    private static func journal(before: PlayerView, after: PlayerView) {
        func line(_ view: PlayerView) -> String {
            let hand = view.hand.map(\.description).joined(separator: " ")
            let table = view.table.map(\.description).joined(separator: " ")
            let others = view.opponents.map { "\($0.cardsInHand)" }.joined(separator: ",")
            return "round \(view.roundNumber) stock \(view.stockCount) hand [\(hand)] table [\(table)] "
                + "theirs [\(others)] piles \(view.captureCounts) scope \(view.scope) turn \(view.turnSeat ?? -1)"
        }
        let entry = "undo\n  before \(line(before))\n  after  \(line(after))\n"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("boosters-journal.txt")
        let old = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        try? (old + entry).write(to: url, atomically: true, encoding: .utf8)
    }
    #endif
}
