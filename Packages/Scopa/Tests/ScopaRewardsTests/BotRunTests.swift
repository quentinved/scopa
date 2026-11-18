import Foundation
import Testing
import ScopaCore
@testable import ScopaRewards

@Suite struct BotRuns {
    /// Plays `results` in order on a fresh run, each a new game.
    private func played(_ results: [Bool], level: BotLevel = .normal) -> (BotRun, [BotRun.Change]) {
        var run = BotRun()
        let changes = results.compactMap { run.record(game: UUID(), won: $0, level: level) }
        return (run, changes)
    }

    @Test func theFirstWinStartsARunAndPaysNothingExtra() {
        let (run, changes) = played([true])
        #expect(run.wins == 1)
        #expect(changes[0].bonus == .zero)
        #expect(changes[0].run != nil)
    }

    @Test func eachWinInARowPaysOneStepMoreThanTheLast() {
        let (_, changes) = played(Array(repeating: true, count: 4))
        #expect(changes.map(\.bonus) == [0, 5, 10, 15])
    }

    @Test func theBonusStopsClimbingAtTheCap() {
        let (_, changes) = played(Array(repeating: true, count: 9))
        let top = BotRun.step(.normal) * BotRun.steps
        #expect(changes.map(\.bonus).max() == top)
        #expect(changes.suffix(3).allSatisfy { $0.bonus == top })
    }

    @Test func sharperBotsPayMoreForTheSameRun() {
        #expect(BotRun.bonus(forWin: 3, level: .easy) < BotRun.bonus(forWin: 3, level: .normal))
        #expect(BotRun.bonus(forWin: 3, level: .normal) < BotRun.bonus(forWin: 3, level: .hard))
    }

    @Test func aLossEndsTheRunAndSaysHowLongItWas() {
        let (run, changes) = played([true, true, true, false])
        #expect(run.wins == 0)
        #expect(changes.last?.ended == 3)
        #expect(changes.last?.bonus == .zero)
        #expect(run.best == 3)
    }

    @Test func aSingleWinLostIsNotARunWorthNaming() {
        let (_, changes) = played([true, false])
        #expect(changes.last?.ended == nil)
    }

    @Test func everyFifthWinInARowLeavesAPackAndTheTenthABetterOne() {
        let (_, changes) = played(Array(repeating: true, count: 20))
        let packs = changes.enumerated().compactMap { index, change in change.pack.map { (index + 1, $0) } }
        #expect(packs.map(\.0) == [5, 10, 15, 20])
        #expect(packs.map(\.1) == [.bottega, .velluto, .bottega, .velluto])
    }

    /// Easy bots are nearly every win for a good player, so their mark is the plain pack.
    @Test func aRunAgainstEasyBotsEarnsThePlainPack() {
        let (_, changes) = played(Array(repeating: true, count: 10), level: .easy)
        #expect(changes.compactMap(\.pack) == [.mazzetto, .mazzetto])
        #expect(BotRun.pack(at: 5, level: .hard) == .bottega)
    }

    /// The summary is drawn more than once for the same game, and must count it once.
    @Test func theSameGameCountsOnce() {
        var run = BotRun()
        let game = UUID()
        #expect(run.record(game: game, won: true, level: .normal) != nil)
        #expect(run.record(game: game, won: true, level: .normal) == nil)
        #expect(run.wins == 1)
    }

    @Test func aNewBestIsOnlyNewsWhenItBeatsARealRun() {
        let (_, first) = played([true, true, true])
        #expect(first.allSatisfy { !$0.isNewBest })
        let (_, second) = played([true, true, false, true, true, true])
        #expect(second.map(\.isNewBest) == [false, false, false, false, false, true])
        // Past the record, the run is news once, not on every win after it.
        let (_, third) = played([true, true, false, true, true, true, true])
        #expect(third.filter(\.isNewBest).count == 1)
    }

    /// The run is named by the game that started it, so its packs are keyed per run.
    @Test func aNewRunHasANewName() {
        var run = BotRun()
        let first = run.record(game: UUID(), won: true, level: .normal)?.run
        _ = run.record(game: UUID(), won: false, level: .normal)
        let second = run.record(game: UUID(), won: true, level: .normal)?.run
        #expect(first != nil && second != nil && first != second)
    }

    @Test func theDoorSaysWhatTheNextWinIsWorth() {
        let (run, _) = played([true, true])
        #expect(run.nextBonus(.normal) == BotRun.bonus(forWin: 3, level: .normal))
        #expect(run.toNextPack == 3)
    }

    @Test func onlyYouAloneWithTheBotsCounts() {
        #expect(BotRun.counts(.withBots(seats: 2, bots: 1)))
        #expect(BotRun.counts(.withBots(seats: 4, bots: 3)))
        // Two people on one phone with a bot each: a game between friends.
        #expect(!BotRun.counts(.withBots(seats: 4, bots: 2)))
        #expect(!BotRun.counts(.hotSeat(seats: 2)))
        #expect(!BotRun.counts(.multipeer(players: 2)))
        #expect(!BotRun.counts(.dailyDeal(day: "2026-11-18")))
    }

    @Test func aRunSurvivesBeingSavedAndRead() throws {
        let (run, _) = played([true, true, false, true])
        let read = try JSONDecoder().decode(BotRun.self, from: JSONEncoder().encode(run))
        #expect(read == run)
    }
}
