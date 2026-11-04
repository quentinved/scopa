import SwiftUI
import ScopaCore

/// The cloth behind a widget: the house green, lit from the top left like the table and the
/// icon. No burst and no grain at this size: the medal is what catches the eye.
struct WidgetCloth: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Palette.tableLight, Palette.table, Palette.tableDeep],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [.white.opacity(0.10), .clear],
                           center: UnitPoint(x: 0.12, y: 0.06), startRadius: 0, endRadius: 220)
        }
    }
}

/// The league's medal. On the home screen its rays and laurel spill into the system's margin,
/// so every league's disc sits in the same place and Gran Maestro takes no more room than
/// Bronze. The lock screen has no margin, so there it is laid out with the room they reach into.
struct WidgetMedal: View {
    let league: Int
    let size: CGFloat
    var bleeds = true

    var body: some View {
        let room = size * LeagueMedal.reach(league: league)
        LeagueMedal(league: league, size: size)
            .frame(width: room, height: room)
            .padding(bleeds ? -(room - size) / 2 : 0)
            .accessibilityHidden(true)
    }
}

/// A label in the house voice: tracked capitals in the quieter grade. Allowed to give a
/// little in a narrow column, where "La smazzata del giorno" would otherwise lose its end.
struct WidgetCaption: View {
    let text: Text

    var body: some View {
        text
            .font(.system(size: 11, weight: .semibold))
            .textCase(.uppercase)
            .tracking(1.1)
            .foregroundStyle(Palette.onTableSoft)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }
}

/// How long the season has left, in the gold the Online sheet says it in.
struct WidgetSeasonLine: View {
    let daysLeft: Int

    var body: some View {
        Text(daysLeft == 0 ? "Season ends today" : "Season ends in \(daysLeft) days")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Palette.goldLight.opacity(0.9))
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The division's road as a bar in the league's metal. Gran Maestro has no top: its bar is
/// full and the line under it says the points.
struct WidgetDivisionBar: View {
    let reading: WidgetReading

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.tableDeep.opacity(0.6))
                    Capsule()
                        .fill(LeagueMetal.league(reading.league).sheen)
                        .frame(width: max(proxy.size.width * reading.fraction, reading.fraction > 0 ? 6 : 0))
                }
            }
            .frame(height: 6)
            Text(verbatim: Ranking.climb(from: reading.rating, locale: locale))
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(Palette.onTableSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

/// Today's deal: still dealt and waiting, or what you made of it against Hugo.
struct WidgetDealLine: View {
    let deal: WidgetSnapshot.Deal?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            WidgetCaption(text: Text("Today's deal"))
            if let deal {
                played(deal)
            } else {
                Text("Dealt, and waiting for you")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Palette.onTable)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
        }
    }

    private func played(_ deal: WidgetSnapshot.Deal) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(verbatim: deal.margin > 0 ? "+\(deal.margin)" : "\(deal.margin)")
                .font(.display(24))
                .foregroundStyle(deal.margin > 0 ? Palette.goldLight : Palette.onTable)
            Group {
                if let rank = deal.rank, let played = deal.played {
                    Text("#\(rank) of \(played)")
                } else {
                    Text(deal.margin > 0 ? "Over Hugo" : "Against Hugo")
                }
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(Palette.onTableSoft)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
    }
}
