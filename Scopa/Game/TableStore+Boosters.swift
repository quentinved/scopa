import os
import SwiftUI
import ScopaCore
import ScopaRewards

/// The campaign's boosters at the table. See `Booster`, `BoosterBook` and `BoosterTable`.
///
/// Only a campaign game on this phone sells them, and only your own turn takes one: never
/// a quick game, ranked, friends, today's deal, a practice, a shared phone or Scatouch.
extension TableStore {
    /// A campaign game, one person against the house, on this phone.
    var sellsBoosters: Bool {
        campaignStage != nil && practice == nil && scatouch == nil && localTable != nil && !passesThePhone
    }

    /// Whether `kind` can be used right now, in `view`, by what the table knows. The screen
    /// adds what only it knows: whether a card is still in the air.
    func canUse(_ kind: Booster, in view: PlayerView) -> Bool {
        guard sellsBoosters, view.phase == .playing, view.isMyTurn, !boosterTable.isWorking else { return false }
        let mark = TurnMark(view)
        switch kind {
        case .undo: return boosterTable.canTakeBack(from: view)
        // The coach already stars the best card at the coached level, and one card is no choice.
        case .hint: return boosterTable.hint?.mark != mark && !tableAssist.explains && view.hand.count > 1
        case .peek: return boosterTable.peek?.mark != mark && view.stockCount > 0
        }
    }

    /// Spends one of the boosters in hand on this turn. False, and nothing spent, when it
    /// cannot be used or the table moved on before it could.
    @discardableResult
    func useBooster(_ kind: Booster, purse: Purse) async -> Bool {
        guard let view, canUse(kind, in: view), boosters.count(of: kind, in: purse) > 0 else { return false }
        boosterTable.isWorking = true
        defer { boosterTable.isWorking = false }
        let used: Bool
        switch kind {
        case .undo: used = await takeBackLastPlay()
        case .hint: used = showHint(in: view)
        case .peek: used = await peekAtStock(from: view)
        }
        if used { boosters.use(kind) }
        Log.table.info("Booster \(kind.rawValue, privacy: .public): \(used ? "used" : "refused", privacy: .public)")
        return used
    }

    /// The hint bought for this turn, as the coach's marks on the hand. Nil without one.
    func boosterMarks(in view: PlayerView) -> [Card: Coach.Standing]? {
        guard view.isMyTurn, let hint = boosterTable.hint, hint.mark == TurnMark(view) else { return nil }
        return Dictionary(uniqueKeysWithValues: hint.value.map { ($0, .best) })
    }

    /// The next cards of the stock, top first, when a peek was bought for this turn.
    func peekedCards(in view: PlayerView) -> [Card]? {
        guard view.isMyTurn, let peek = boosterTable.peek, peek.mark == TurnMark(view) else { return nil }
        return peek.value
    }

    /// Writes down the turn about to be played, so Undo can go back to it. Called with the
    /// move, before it is sent: nothing changes on the table during your own turn, so this
    /// is the turn as it started, with everything earned before it already counted.
    func keepTurnForUndo(_ table: HotSeatTable) async {
        guard campaignStage != nil, practice == nil, scatouch == nil else { return }
        let tally = self.tally
        let snapshot = await table.snapshot
        guard snapshot.state.phase == .playing, snapshot.state.round?.turnSeat == deviceSeat else { return }
        boosterTable.keep(snapshot, tally: tally, seat: deviceSeat)
    }

    // MARK: Each booster

    /// The table put back to the start of your last turn, the bots' answers since with it.
    private func takeBackLastPlay() async -> Bool {
        guard let stage = campaignStage, let table = localTable else { return false }
        let now = await table.state
        // The table could have been left, or the round counted, while the state was read.
        guard localTable === table, now.phase == .playing, now.round?.turnSeat == deviceSeat,
              let turn = boosterTable.takeBack(from: now) else { return false }
        boosterTable.forgetThisTurn()
        // The rival of the torneo game being played, which a game in progress never changes.
        rewind(to: turn.snapshot, tally: turn.tally, strength: stage.strength(game: campaignBook.run(at: stage).game))
        return true
    }

    /// The coach's pick, the same star `RulePractice` puts on a hand: every card nothing else
    /// in the hand beats.
    private func showHint(in view: PlayerView) -> Bool {
        let best = Coach.hand(view).filter { $0.standing == .best }.map(\.card)
        guard !best.isEmpty else { return false }
        boosterTable.hint = .init(mark: TurnMark(view), value: Set(best))
        return true
    }

    /// The top of the stock is dealt first, so the cards come off in the order shown.
    private func peekAtStock(from view: PlayerView) async -> Bool {
        guard let table = localTable else { return false }
        let state = await table.state
        guard localTable === table, let round = state.round, !round.stock.isEmpty,
              TurnMark(state, seat: deviceSeat) == TurnMark(view) else { return false }
        boosterTable.peek = .init(mark: TurnMark(view), value: Array(round.stock.suffix(3).reversed()))
        return true
    }
}
