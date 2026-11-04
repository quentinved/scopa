import Foundation
import Observation
import ScopaRewards

/// The campaign's lives: five at most, one gone with each game lost on the road, one back
/// every twenty minutes. The forgiving kind: a win never costs one, Liguria never does, a
/// boss beaten fills them all, and a video brings back the one a loss took.
///
/// Two numbers in `UserDefaults`: the count as last written and when it was. What has grown
/// back since is worked out from the clock, so nothing has to run while the app is shut. A
/// third, while a game is under way, is the table it is at, so closing the app on a game is
/// charged like leaving it. On this phone only, like a torneo's run: a sitting, not a record.
@MainActor
@Observable
final class CampaignLives {
    static let most = 5
    /// How long one life takes to come back.
    static let regrowth: TimeInterval = 20 * 60
    /// All five back at once, out of the purse.
    static let refillPrice = Denari(60)

    /// A game lost that took a life, for the summary's offer to win it back with a video.
    struct Loss: Equatable {
        let gameID: UUID
        /// Lives left once this one went.
        let left: Int
        var kept = false
    }

    /// The count as last written, before anything grown back since.
    private(set) var stored: Int
    /// When `stored` was written, or the last life grown back counted into it.
    private(set) var since: Date
    /// Moved on whenever a life grows back while somebody is looking, so whatever reads
    /// `count` draws again. See `tick()`.
    private(set) var clock = Date.now
    /// The last loss that cost a life. Nil once its offer is answered or a new game starts.
    private(set) var loss: Loss?
    /// Games already charged, so a summary drawn twice takes one life.
    private var charged: Set<UUID> = []

    private let defaults: UserDefaults
    private static let countKey = "campaign.lives.count"
    private static let sinceKey = "campaign.lives.since"
    /// The stage number of a game dealt and not yet settled or left. Still there at launch,
    /// the app was closed on it: a walk-out by another door.
    private static let stakeKey = "campaign.lives.stake"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let written = defaults.object(forKey: Self.countKey) as? Int
        stored = min(max(written ?? Self.most, 0), Self.most)
        since = (defaults.object(forKey: Self.sinceKey) as? Date) ?? .now
        chargeClosedGame()
    }

    // MARK: Reading

    var count: Int { count(at: clock) }

    var isFull: Bool { count >= Self.most }

    var isOut: Bool { count == 0 }

    /// When the next life is back. Nil at five.
    var nextLife: Date? { nextLife(at: clock) }

    /// When all five are back. Nil at five.
    var fullAt: Date? {
        guard count(at: .now) < Self.most else { return nil }
        return since + Double(Self.most - stored) * Self.regrowth
    }

    func count(at date: Date) -> Int {
        min(Self.most, stored + grown(by: date))
    }

    func nextLife(at date: Date) -> Date? {
        guard count(at: date) < Self.most else { return nil }
        return since + Double(grown(by: date) + 1) * Self.regrowth
    }

    /// Whole lives grown back between `since` and `date`. A clock put back grows nothing.
    private func grown(by date: Date) -> Int {
        Int(max(0, date.timeIntervalSince(since)) / Self.regrowth)
    }

    /// Whether a game lost at this table takes a life. Liguria teaches the game, and never does.
    static func costs(at stage: CampaignStage) -> Bool { stage.region != .liguria }

    /// Whether `stage` can be dealt now: a life in hand, or a table that never asks for one.
    func canPlay(_ stage: CampaignStage) -> Bool { !isOut || !Self.costs(at: stage) }

    // MARK: Writing

    /// Takes a life for a game lost at `stage`, once per game. False when it took none.
    @discardableResult
    func spend(for game: UUID, at stage: CampaignStage) -> Bool {
        guard Self.costs(at: stage), !charged.contains(game) else { return false }
        charged.insert(game)
        settle()
        guard stored > 0 else { return false }
        // A full row starts its clock now; one already growing keeps what it had grown.
        if stored == Self.most { since = .now }
        stored -= 1
        write()
        loss = Loss(gameID: game, left: stored)
        return true
    }

    /// Hands back `lives`, keeping whatever the next one had already grown.
    func give(_ lives: Int = 1) {
        settle()
        stored = min(Self.most, stored + lives)
        if stored == Self.most { since = .now }
        write()
    }

    /// All five, at once.
    func refill() {
        stored = Self.most
        since = .now
        write()
    }

    /// The video on the summary watched: the life the loss took comes back.
    func keep(_ game: UUID) {
        guard var loss, loss.gameID == game, !loss.kept else { return }
        give()
        loss.kept = true
        self.loss = loss
    }

    /// The summary's offer is answered, or its table left.
    func forgetLoss() { loss = nil }

    /// A game dealt at `stage`, which closing the app on now costs what the X would.
    func stake(at stage: CampaignStage) {
        guard Self.costs(at: stage) else { return }
        defaults.set(stage.number, forKey: Self.stakeKey)
    }

    /// The game at stake is over, or left by a door that charged it already or never does.
    func release() { defaults.removeObject(forKey: Self.stakeKey) }

    /// A game the app was closed on is a game walked out of. No offer follows: there was
    /// no summary to make it on.
    private func chargeClosedGame() {
        guard let number = defaults.object(forKey: Self.stakeKey) as? Int else { return }
        release()
        guard let stage = Campaign.stage(number: number) else { return }
        spend(for: UUID(), at: stage)
        loss = nil
    }

    /// Counts what has grown back into `stored`, so the next change starts from the truth.
    private func settle() {
        let now = Date.now
        let back = grown(by: now)
        guard back > 0 || stored >= Self.most else { return }
        if stored + back >= Self.most {
            stored = Self.most
            since = now
        } else {
            stored += back
            since += Double(back) * Self.regrowth
        }
    }

    private func write() {
        clock = .now
        defaults.set(stored, forKey: Self.countKey)
        defaults.set(since, forKey: Self.sinceKey)
    }

    /// Moves the clock on, so a life grown back while the map is up is drawn.
    func tick() { clock = .now }

    #if DEBUG
    /// `-lives 2`: two lives, the next one twelve and a half minutes off. Memory only.
    func pretend(count: Int) {
        stored = min(max(count, 0), Self.most)
        since = stored == Self.most ? .now : .now - (Self.regrowth - 12.5 * 60)
        clock = .now
    }

    /// `-lifeOffer`: a loss just charged, for the summary's offer.
    func pretendLoss(_ game: UUID) {
        loss = Loss(gameID: game, left: count)
    }
    #endif
}
