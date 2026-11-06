import SwiftUI
import ScopaCore
import ScopaRewards

/// The lobby's two ways to play: alone against the bots, or with other people.
///
/// There were three doors, Online, Campaign and "Friends & bots", over a panel, the album
/// and the day's board, and a player said they no longer knew where to tap. Two doors sort
/// every table by one question, who else is playing, and each opens a sheet with the
/// tables behind it.
private struct PlayDoorWords<Mark: View>: View {
    @Environment(\.lift) private var lift
    let title: LocalizedStringKey
    /// Where you stand: the campaign's stage, or the league.
    let standing: Text
    let detail: LocalizedStringKey
    @ViewBuilder var mark: Mark

    var body: some View {
        HStack(spacing: 14 * lift) {
            mark.frame(width: 54 * lift)
            VStack(alignment: .leading, spacing: 4 * lift) {
                HStack(spacing: 8 * lift) {
                    Text(title)
                        .font(.system(size: 19 * lift, weight: .bold))
                        .foregroundStyle(Palette.onTable)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 4 * lift)
                    PlayPill()
                }
                standing
                    .textCase(.uppercase)
                    .font(.system(size: 12.5 * lift, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(Palette.onTable)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(detail)
                    .font(.system(size: 11.5 * lift, weight: .medium))
                    .foregroundStyle(Palette.onTableSoft)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14 * lift)
        .padding(.vertical, 14 * lift)
    }
}

/// Playing alone: the campaign's seal and where its road has reached, in its sea glaze.
struct SoloDoor: View {
    @Environment(\.lift) private var lift
    let book: CampaignBook
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            PlayDoorWords(title: "Solo", standing: place,
                          detail: "The campaign, or a quick game against the bots.") {
                CampaignSeal(size: 50 * lift)
            }
            .glassPanel(radius: GlassRadius.panel, tint: Palette.seaGlaze.opacity(0.55))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    /// The stage the road has reached once one is won; until then, what the trip is.
    private var place: Text {
        guard book.totalStars > 0 else { return Text("A journey through Italy") }
        let stage = book.current
        return Text("Stage \(stage.number) · \(stage.region.title)")
    }
}

/// Playing with people: the league's medal and grade, in its metal, over the league and
/// every way to sit down with friends.
struct MultiplayerDoor: View {
    @Environment(\.lift) private var lift
    @Environment(\.locale) private var locale
    let rank: Ladder.RankAnswer?
    let open: () -> Void

    /// A new season answers no games, but the league kept is still there in the rating.
    private var played: Bool { (rank?.games ?? 0) > 0 || (rank?.rating ?? 0) > 0 }
    /// Nil before a ranked game: an unranked door must not wear bronze.
    private var league: Int? { played ? rank?.standing.league : nil }

    var body: some View {
        Button(action: open) {
            PlayDoorWords(title: "Multiplayer", standing: grade,
                          detail: "The online league, or a table with friends.") {
                LeagueMedal(league: league ?? 0, size: 50 * lift)
                    .opacity(played ? 1 : 0.5)
                    .grayscale(played ? 0 : 0.8)
            }
            .glassPanel(radius: GlassRadius.panel, tint: league.map { LeagueMetal.league($0).base.opacity(0.16) },
                        hairline: league == nil)
            .overlay {
                if let league {
                    LeagueRim(shape: RoundedRectangle(cornerRadius: GlassRadius.panel, style: .continuous),
                              league: league, weight: lift)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.3), value: league)
    }

    /// "Gran Maestro · 106 pts", "Gold II", or no league yet.
    private var grade: Text {
        guard let rank, played else { return Text("No league yet") }
        let title = rank.standing.titleWithPoints(locale: locale)
        return Text(verbatim: rank.isCampione ? "\(title) · Campione" : title)
    }
}

#Preview("The two doors") {
    VStack(spacing: 10) {
        SoloDoor(book: CampaignBook()) {}
        MultiplayerDoor(rank: nil) {}
    }
    .padding(20)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background { TableGround() }
}
