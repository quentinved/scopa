import SwiftUI

/// The small widget: the medal, the league, and how long the season has left. Drawn inside
/// the system's margins, on `WidgetCloth`.
struct WidgetSmallFace: View {
    let reading: WidgetReading

    var body: some View {
        WidgetLeagueColumn(reading: reading, medal: 46)
    }
}

/// The medium widget: the small one's column, then the road through the division and
/// today's deal beside it.
struct WidgetMediumFace: View {
    let reading: WidgetReading

    var body: some View {
        HStack(spacing: 12) {
            WidgetLeagueColumn(reading: reading, medal: 46)
            Rectangle()
                .fill(Palette.gold.opacity(0.28))
                .frame(width: 1)
                .padding(.vertical, 2)
            VStack(alignment: .leading, spacing: 0) {
                if !reading.name.isEmpty {
                    WidgetCaption(text: Text(verbatim: reading.name))
                        .padding(.bottom, 7)
                }
                WidgetDivisionBar(reading: reading)
                Spacer(minLength: 8)
                WidgetDealLine(deal: reading.deal)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// The league, said once for both sizes: the medal at the top, the title and the season's
/// days at the foot, where the eye lands on a home screen.
struct WidgetLeagueColumn: View {
    let reading: WidgetReading
    let medal: CGFloat

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            WidgetMedal(league: reading.league, size: medal)
            Spacer(minLength: 6)
            Text(verbatim: reading.standing.leagueTitle(locale: locale))
                .font(.display(26))
                .foregroundStyle(Palette.onTable)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            WidgetSeasonLine(daysLeft: reading.daysLeft)
                .padding(.top, 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }
}

/// The lock screen's rectangle: the same three facts in the system's own type, which the
/// lock screen tints to match the clock.
struct WidgetLockFace: View {
    let reading: WidgetReading

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 8) {
            WidgetMedal(league: reading.league, size: 22, bleeds: false)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: reading.standing.leagueTitle(locale: locale))
                    .font(.system(size: 15, weight: .bold))
                    .lineLimit(1)
                Group {
                    // Two lines if it needs them: "Fin de la saison dans 26 jours" is too
                    // long for one at a size the lock screen can still be read at.
                    Text(reading.daysLeft == 0 ? "Season ends today" : "Season ends in \(reading.daysLeft) days")
                        .lineLimit(2)
                    deal
                        .lineLimit(1)
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            }
            .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var deal: some View {
        if let deal = reading.deal {
            HStack(spacing: 4) {
                Text("Today's deal")
                Text(verbatim: deal.margin > 0 ? "+\(deal.margin)" : "\(deal.margin)")
            }
        } else {
            Text("Today's deal is ready")
        }
    }
}
