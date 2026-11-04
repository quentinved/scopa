import SwiftUI
import ScopaCore

/// The same words for a standing the ladder answered. See `StandingWords.swift`.
extension Ladder.RankAnswer.Standing {
    /// The same chip, from a standing the ladder answered.
    func chipLabel(locale: Locale) -> String {
        guard isGrand else { return ["I", "II", "III"][safe: division - 1] ?? "" }
        return progress > 0 ? progress.formatted(.number.locale(locale)) : ""
    }

    var isGrand: Bool { league == League.granMaestro.rawValue }

    /// "Gran Maestro · 340 pts", or the league title where there are divisions.
    func titleWithPoints(locale: Locale) -> String {
        guard isGrand, progress > 0 else { return leagueTitle(locale: locale) }
        return "\(leagueTitle(locale: locale)) · \(GrandWords.points(progress, locale: locale))"
    }
}

extension Ladder.RankAnswer {
    /// "340 pts · 4th" for a Gran Maestro, from the Worker's own count where it sent one.
    /// Nil below Gran Maestro.
    func grandLine(locale: Locale) -> String? {
        let standing = Ranking.standing(for: rating)
        guard let points = grand?.points ?? standing.points else { return nil }
        return GrandWords.line(points: points, place: grand?.place, locale: locale)
    }

    /// Whether this answer is a Campione's: top ten of Gran Maestro, with the points for it.
    var isCampione: Bool { grand?.campione ?? false }
}

/// "CAMPIONE", between the two halves of a laurel: the title in the house voice, the laurel
/// in gold. Said quietly, beside the place it was won by, never lit.
struct CampioneTag: View {
    var size: CGFloat = 12.5

    var body: some View {
        HStack(spacing: size * 0.3) {
            laurel("laurel.leading")
            Text(verbatim: "Campione")
                .textCase(.uppercase)
                .font(.system(size: size, weight: .bold))
                .tracking(size * 0.11)
                .foregroundStyle(Palette.onTable)
                .lineLimit(1)
                .fixedSize()
            laurel("laurel.trailing")
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "Campione"))
    }

    private func laurel(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: size * 1.15, weight: .semibold))
            .foregroundStyle(Palette.goldSheen)
            .accessibilityHidden(true)
    }
}
