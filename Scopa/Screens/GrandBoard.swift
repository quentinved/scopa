import SwiftUI
import ScopaCore
import ScopaRewards

/// Gran Maestro's own board, as the season's board shows it on its third tab: every Gran
/// Maestro of the season, best first, with their points, which are the one number the ladder
/// shows anywhere. Places one to ten sit in the Campioni's band, the rest under their own caption.
struct GrandBoardRows: View {
    let board: Ladder.SeasonBoard
    /// The reader as a row of the board, for when their place is past the end of it.
    let mine: Ladder.SeasonBoard.Row?

    @Environment(\.locale) private var locale

    /// A row and the place it holds: the Worker's, or its order on a board without one.
    struct Placed: Identifiable {
        let place: Int
        let row: Ladder.SeasonBoard.Row
        var id: String { row.id }
    }

    /// Gran Maestri only: a Worker from before the tier sends the whole season instead.
    private var top: [Placed] {
        board.top.filter(\.standing.isGrand).enumerated().map { Placed(place: $1.place ?? $0 + 1, row: $1) }
    }

    var body: some View {
        let top = top
        let rest = top.filter { $0.place > Ranking.campioni }
        LazyVStack(spacing: 8) {
            CampioniBand(rows: top.filter { $0.place <= Ranking.campioni }, you: board.you?.rank)
            if !rest.isEmpty { caption("Gran Maestri").padding(.top, 8) }
            ForEach(rest) { GrandRow(place: $0.place, row: $0.row, isYou: board.you?.rank == $0.place) }
            // A hundred rows come back. A reader placed below them gets their own, pinned.
            if let rank = board.you?.rank, rank > top.count, let mine {
                GrandRow(place: rank, row: mine, isYou: true)
                    .padding(.top, 6)
            }
            footnote
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
    }

    private func caption(_ words: String) -> some View {
        Caption(verbatim: words)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
    }

    private var footnote: some View {
        VStack(spacing: 4) {
            if board.you?.rank == nil {
                Text("Past Maestro I, a ranked game this season puts you here.")
                    .foregroundStyle(Palette.goldLight.opacity(0.9))
            }
            if let days = board.daysLeft {
                Text(days == 0 ? "Season ends today" : "Season ends in \(days) days")
            }
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(Palette.onTableSoft)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 14)
    }
}

/// One Gran Maestro: place, medal and name, the season's wins and losses under the name, and
/// the points on the right where a division's bar would be.
struct GrandRow: View {
    let place: Int
    let row: Ladder.SeasonBoard.Row
    let isYou: Bool

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 8) {
            GrandPlace(place: place, isCampione: row.campione == true)
                .frame(width: 30)
            // Struck smaller than on the season's board: every row here wears the same medal,
            // and at full size its rays pressed on the plate and the name either side.
            LeagueMedal(league: row.standing.league, size: 25)
                .frame(width: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: row.name)
                    .font(.system(size: 15, weight: isYou ? .bold : .semibold))
                    .foregroundStyle(Palette.onTable)
                    .lineLimit(1)
                Text("\(row.wins) won · \(row.games - row.wins) lost")
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Palette.onTableSoft)
                    .lineLimit(1)
                    // Beside the laurel, "30 perdues" ran out of room inside the band.
                    .minimumScaleFactor(0.85)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 4) {
                Text(verbatim: GrandWords.points(points, locale: locale))
                    .font(.system(size: 15, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.onTable)
                    .lineLimit(1)
                    .fixedSize()
                campione
            }
        }
        .ladderPanel(isYou: isYou)
        .accessibilityElement(children: .combine)
    }

    private var points: Int { row.standing.progress }

    /// Under the points, inside the Campioni's band: the laurel, or how far it still is.
    @ViewBuilder private var campione: some View {
        if row.campione == true {
            CampioneTag(size: 9.5)
        } else if place <= Ranking.campioni, points < Ranking.campionePoints {
            Text("\(Ranking.campionePoints - points) to go")
                .font(.system(size: 11.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.goldLight.opacity(0.9))
                .lineLimit(1)
                .fixedSize()
        }
    }
}

/// Places one to ten, in a band of gold whether anyone holds the points for it yet or not:
/// Campione is a place on this board, so this is where it is seen, said and paid.
private struct CampioniBand: View {
    let rows: [GrandBoardRows.Placed]
    let you: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Caption(verbatim: "Campioni")
                Text("The top \(Ranking.campioni) with \(Ranking.campionePoints) points or more wear the laurel, and take +\(SeasonReward.campioneBonus.coins) denari when the season ends.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Palette.onTableSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 6)
            .padding(.top, 4)
            ForEach(rows) { GrandRow(place: $0.place, row: $0.row, isYou: you == $0.place) }
        }
        .padding(8)
        .background {
            RoundedRectangle(cornerRadius: GlassRadius.panel, style: .continuous)
                .fill(Palette.gold.opacity(0.1))
                .overlay {
                    RoundedRectangle(cornerRadius: GlassRadius.panel, style: .continuous)
                        .strokeBorder(Palette.gold.opacity(0.5), lineWidth: 1)
                }
        }
    }
}

/// A place on Gran Maestro's board. A Campione's is struck on a small plate of the league's
/// gold, so the title is told by the object and not by lit type; every other place is
/// written plainly, as on the season's board.
struct GrandPlace: View {
    let place: Int
    let isCampione: Bool

    private var metal: LeagueMetal { .granMaestro }

    var body: some View {
        if isCampione {
            Text(verbatim: "\(place)")
                .font(.system(size: 13, weight: .heavy))
                .monospacedDigit()
                .foregroundStyle(Palette.ink)
                .frame(width: 26, height: 21)
                .background { plate }
                .accessibilityLabel(Text(verbatim: "\(place), Campione"))
        } else {
            Text(verbatim: "\(place)")
                .font(.system(size: 15, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(Palette.onTableSoft)
        }
    }

    /// Struck gold with a sunk line inside its edge, like the medal's face.
    private var plate: some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(metal.sheen)
            .overlay {
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .strokeBorder(metal.dark.opacity(0.45), lineWidth: 0.75)
                    .padding(2)
            }
            .overlay {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(metal.dark.opacity(0.8), lineWidth: 1)
            }
    }
}

extension Ladder.SeasonBoard.Row {
    /// The reader, as a row of a board they are past the end of.
    init(you rank: Ladder.RankAnswer, name: String, place: Int) {
        self.init(id: rank.playerID ?? "you", name: name, rating: rank.rating, games: rank.games, wins: rank.wins,
                  standing: rank.standing, place: place, campione: rank.isCampione)
    }
}

#if DEBUG
extension Ladder.SeasonBoard {
    /// A dozen Gran Maestri, four of them Campioni, a Campione short of the points for it,
    /// and the reader placed past the end, for `-season grand`.
    static var grandSample: Self {
        grand(points: [1_240, 860, 515, 302, 288, 240, 190, 150, 96, 64, 30, 0],
              you: DebugLaunch.grandPlace ?? 17, endsAt: "2026-11-01T00:00:00.000Z")
    }

    /// A season's third day: three Gran Maestri, none with the points for Campione yet, for
    /// `-season grand -seasonEarly`. The reader is on it only at a `-rankPlace`.
    static var grandEarlySample: Self {
        grand(points: [200, 68, 49], you: DebugLaunch.grandPlace, endsAt: "2026-12-01T00:00:00.000Z")
    }

    private static func grand(points: [Int], you place: Int?, endsAt: String) -> Self {
        let names = ["Giulia", "Marco", "Élodie", "Salvo", "Nonna Pina", "Luca",
                     "Chiara", "Théo", "Ada", "Renzo", "Bea", "Tommaso"]
        let top = zip(names, points).enumerated().map { index, pair in
            let standing = Ranking.standing(for: Ranking.grandFloor + pair.1)
            return Row(id: "grand-\(index)", name: pair.0, rating: Ranking.grandFloor + pair.1, games: 90 - index * 5,
                       wins: 60 - index * 4,
                       standing: .init(league: standing.league.rawValue, division: standing.division,
                                       progress: standing.progress, step: standing.step, title: standing.title),
                       place: index + 1, campione: Ranking.isCampione(place: index + 1, points: pair.1))
        }
        return .init(season: "2026-10", seasonEndsAt: endsAt, top: top,
                     you: .init(played: max(points.count, place ?? 0), rank: place, percentile: nil))
    }
}
#endif
