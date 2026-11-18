import SwiftUI
import ScopaCore
import ScopaRewards

/// The glass a lobby door stands on. One place, so the four of them line up however
/// differently they are filled in.
private extension View {
    func doorPlate(lift: CGFloat, tint: Color?, league: Int?) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(12 * lift)
            .glassPanel(radius: GlassRadius.panel, tint: tint, hairline: league == nil)
            .overlay {
                if let league {
                    LeagueRim(shape: RoundedRectangle(cornerRadius: GlassRadius.panel, style: .continuous),
                              league: league, weight: lift)
                }
            }
    }
}

/// What a door says: its mark and its name on one line, and one line on what is behind it.
///
/// The mark used to stand on a line of its own above the name, which made every door two
/// thumbs tall and the lobby a wall of them. Beside the name it costs no height at all.
struct DoorWords<Mark: View>: View {
    @Environment(\.lift) private var lift
    let title: LocalizedStringKey
    var detail: LocalizedStringKey?
    /// Set where the line is a figure the ladder answered rather than a sentence.
    var detailIsGold = false
    @ViewBuilder var mark: Mark

    var body: some View {
        VStack(alignment: .leading, spacing: 5 * lift) {
            HStack(spacing: 9 * lift) {
                mark.frame(width: 30 * lift, height: 30 * lift)
                Text(title)
                    .font(.system(size: 16 * lift, weight: .bold))
                    .foregroundStyle(Palette.onTable)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            if let detail {
                Text(detail)
                    .font(.system(size: 11.5 * lift, weight: .medium))
                    .foregroundStyle(detailIsGold ? Palette.goldLight.opacity(0.9) : Palette.onTableSoft)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One way into a game, as half a row: a mark, a name, and a line under it.
///
/// The lobby sets four of these out in two rows that each answer a different question —
/// what the game is worth on the top row, who is at the table on the bottom one. They used
/// to be one wide tile over a row of three small ones, which put the quick game and the
/// league at different sizes without saying why.
struct ModeDoor<Mark: View>: View {
    @Environment(\.lift) private var lift
    let title: LocalizedStringKey
    var detail: LocalizedStringKey? = nil
    var detailIsGold = false
    var tint: Color? = nil
    /// The league whose edge this door wears. Nil for the doors with no grade behind them.
    var league: Int? = nil
    /// A third of a row rather than half: the mark over the name, centred, and no line.
    var compact = false
    /// A compact door's grade under its name, "Gold II", struck in the league's own metal.
    var grade: String? = nil
    @ViewBuilder var mark: Mark
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if compact {
                VStack(spacing: 6 * lift) {
                    mark.frame(width: 30 * lift, height: 30 * lift)
                    Text(title)
                        .font(.system(size: 13.5 * lift, weight: .bold))
                        .foregroundStyle(Palette.onTable)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    if let grade, let league {
                        Text(verbatim: grade)
                            .textCase(.uppercase)
                            .font(.system(size: 10 * lift, weight: .heavy))
                            .tracking(0.8)
                            .foregroundStyle(LeagueMetal.league(league).light)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.top, -3 * lift)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.vertical, 12 * lift)
                .padding(.horizontal, 6 * lift)
                .glassPanel(radius: GlassRadius.control, tint: tint, hairline: league == nil)
                .overlay {
                    if let league {
                        LeagueRim(shape: RoundedRectangle(cornerRadius: GlassRadius.control, style: .continuous),
                                  league: league, weight: lift)
                    }
                }
            } else {
                DoorWords(title: title, detail: detail, detailIsGold: detailIsGold) { mark }
                .doorPlate(lift: lift, tint: tint, league: league)
            }
        }
        .buttonStyle(.plain)
    }
}

/// The game saved on this phone, as a row across the top of the doors.
struct ResumeDoor: View {
    let saved: SavedGame
    let resume: () -> Void
    let forget: () -> Void

    var body: some View {
        ComebackRow(title: "Resume", detail: Self.detail(saved), forgetLabel: "Forget this game",
                    action: resume, forget: forget) {
            HStack(spacing: -12) {
                CardBack(width: 20).rotationEffect(.degrees(-8))
                CardBack(width: 20).rotationEffect(.degrees(6))
            }
        }
    }

    /// "Hugo · 3 – 1 · Round 2": who, where it stands, how far in.
    static func detail(_ saved: SavedGame) -> LocalizedStringKey {
        let names = saved.opponentNames.formatted(.list(type: .and, width: .short))
        return "\(names) · \(saved.ownScore) – \(saved.bestOtherScore) · Round \(saved.state.roundNumber)"
    }
}

/// A room game the app was closed in the middle of, offered back the way a saved one is.
/// It floated over the foot of the lobby once, on top of the ladder and under the thumb;
/// as a row of the column it is measured with everything else and never covers a door.
struct RejoinDoor: View {
    let hostName: String
    let rejoin: () -> Void
    let forget: () -> Void

    var body: some View {
        ComebackRow(title: "Rejoin", detail: "At \(hostName)'s table", forgetLabel: "Forget that game",
                    action: rejoin, forget: forget) {
            Image(systemName: "arrow.uturn.backward.circle.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Palette.cream)
        }
    }
}

/// A game waiting to be picked back up, as a slim terracotta row: one tap back to the
/// table, with an × to let it go. A new deal over it was a dialog in the way of the resume;
/// dealing after the × is one tap more and never loses a table by mistake.
private struct ComebackRow<Mark: View>: View {
    @Environment(\.lift) private var lift
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let forgetLabel: LocalizedStringKey
    let action: () -> Void
    let forget: () -> Void
    /// Drawn at its size on a phone and lifted with the rest on an iPad.
    @ViewBuilder var mark: Mark

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12 * lift) {
                DoorWords(title: title, detail: detail) { mark.scaleEffect(lift) }
                // Clear of the ×.
                Spacer(minLength: 28 * lift)
            }
            .padding(.horizontal, 14 * lift)
            .padding(.vertical, 12 * lift)
            .glassPanel(radius: GlassRadius.panel, tint: Palette.terracotta.opacity(0.92))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .trailing) { forgetButton.padding(.trailing, 12 * lift) }
    }

    private var forgetButton: some View {
        Button(action: forget) {
            Image(systemName: "xmark")
                .font(.system(size: 11 * lift, weight: .bold))
                .foregroundStyle(Palette.cream.opacity(0.9))
                .frame(width: 28 * lift, height: 28 * lift)
                .background { Circle().fill(Palette.ink.opacity(0.2)) }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(forgetLabel)
    }
}

/// The campaign's answer to the league medal: the map struck on a sea-glaze coin with a
/// gold rim. Metal on the edge only, since the road is a journey and not a grade.
struct CampaignSeal: View {
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(Palette.seaGlaze)
            .overlay { Circle().fill(Palette.ink.opacity(0.18)).padding(size * 0.12) }
            .overlay { Circle().strokeBorder(Palette.goldSheen, lineWidth: size * 0.06) }
            .overlay {
                Image(systemName: "map.fill")
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(Palette.goldLight)
            }
            .frame(width: size, height: size)
            .shadow(color: Palette.ink.opacity(0.3), radius: size * 0.06, y: size * 0.04)
    }
}

/// "Play" on a gold pill, at the end of each way to play. A chevron there read
/// as "more about this", so the league looked like a stats card rather than a game to sit at.
/// The door around it is the button; this only says what it does. The album's says Open.
struct PlayPill: View {
    @Environment(\.lift) private var lift
    var title: LocalizedStringKey = "Play"
    var symbol = "play.fill"

    var body: some View {
        HStack(spacing: 5 * lift) {
            Image(systemName: symbol)
                .font(.system(size: 10 * lift, weight: .bold))
            Text(title)
                .textCase(.uppercase)
                .font(.system(size: 12 * lift, weight: .heavy))
                .tracking(0.8)
                .lineLimit(1)
                .fixedSize()
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, 11 * lift)
        .frame(height: 28 * lift)
        .background { Capsule().fill(Palette.goldSheen) }
        .accessibilityHidden(true)
    }
}

/// How far through the division you are, in the league's metal. Fixed width, so the chip
/// does not breathe as the rating moves.
struct LeagueBar: View {
    @Environment(\.lift) private var lift
    let metal: LeagueMetal
    let progress: Double
    var width: CGFloat = 46

    /// The cloth under it, so the glass is tinted with the table's own shadow.
    @Environment(\.tableFelt) private var felt

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(felt.shade(0.45))
            Capsule().fill(metal.sheen)
                .frame(width: max(width * lift * min(max(progress, 0), 1), progress > 0 ? 5 : 0))
        }
        .frame(width: width * lift, height: 5 * lift)
        .overlay { Capsule().strokeBorder(metal.dark.opacity(0.5), lineWidth: 0.5) }
        .animation(.snappy, value: progress)
    }
}
