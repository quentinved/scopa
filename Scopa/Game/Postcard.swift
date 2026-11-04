import Foundation
import ScopaCore
import ScopaRewards

/// Everything one postcard shows, settled when the game ends.
struct Postcard: Equatable {
    struct Line: Equatable {
        let name: String
        let score: Int
        let isYours: Bool
    }

    let moment: PostcardMoment
    /// Each side as the table names it, with its final score: yours first.
    let lines: [Line]
    /// Fanned across the picture, in the deck the player has on.
    let cards: [Card]
    /// Whoever sends it: your first name, under the note.
    let signature: String
    /// The day, not the minute, so the card drawn twice is the same card.
    let date: Date
    /// The town on the postmark: a campaign table's. Nil anywhere else.
    var place: String?

    /// Where the card sends people, and the share sheet with it.
    static let storeURL = URL(string: "https://apps.apple.com/app/id\(StoreVersion.appID)")!
}

extension Postcard {
    /// The postcard a finished game earned, or nil for an ordinary one. Read off the record,
    /// which lands with the game's last events, so it can be a beat behind the summary.
    @MainActor
    static func of(_ store: TableStore, view: PlayerView) -> Postcard? {
        guard let record = store.record, let tally = store.finishedTally, !store.isCalledOff else { return nil }
        let side = tally.side
        let story = GameStory(record: record, side: side)
        // The region the book says this game finished: a torneo's last game, never its first,
        // and only the first time, as the map celebrates it.
        let region = store.campaignBook.outcome.flatMap { $0.stage == store.campaignStage ? $0.finishedRegion : nil }
        guard let moment = PostcardMoment.of(story, won: tally.outcome == .won, region: region,
                                             league: promotion(store))
        else { return nil }
        let players = view.configuration.players
        return Postcard(moment: moment, lines: lines(view.configuration, scores: view.scores, side: side),
                        cards: moment.cards(from: story),
                        signature: firstName(players[safe: store.homeSeat]?.name ?? store.playerName),
                        date: Calendar.current.startOfDay(for: .now), place: store.campaignStage?.place)
    }

    /// The league a ranked game has just carried you into. Nil until the ladder answers.
    @MainActor
    private static func promotion(_ store: TableStore) -> League? {
        guard store.isRanked, let rank = store.rank, let change = store.rankChange, change > 0 else { return nil }
        let after = Ranking.standing(for: rank.rating).league
        return after > Ranking.standing(for: rank.rating - change).league ? after : nil
    }

    /// One line a side, yours first and the rest by score: first names, the way the table
    /// has them, partners joined with a plus. The hand's ampersand reads as a squiggle.
    static func lines(_ configuration: GameConfiguration, scores: [Int], side: Int) -> [Line] {
        let sides = (0..<configuration.sideCount).map { each in
            let names = configuration.players.indices
                .filter { configuration.side(ofSeat: $0) == each }
                .map { firstName(configuration.players[$0].name) }
            return Line(name: names.joined(separator: " + "), score: scores[safe: each] ?? 0, isYours: each == side)
        }
        return sides.filter(\.isYours) + sides.filter { !$0.isYours }.sorted { $0.score > $1.score }
    }

    static func firstName(_ name: String) -> String {
        String(name.split(separator: " ").first ?? Substring(name)).shortName()
    }
}
