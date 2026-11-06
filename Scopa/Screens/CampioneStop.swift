import SwiftUI
import ScopaCore
import ScopaRewards

/// The road's last stop, past Gran Maestro: the Campioni, its ten best with 300 points.
///
/// Campione is a place on the season's board rather than a league, so the road used to end
/// at Gran Maestro. Players told "194 more to be Campione" came here to look for it and found
/// nothing, so the road ends on it, saying what it takes and what it pays.
struct CampioneStop: View {
    let state: RoadPlace
    let line: String
    /// Drawn under the laurel when the reader is a Campione.
    let pin: AnyView?

    private var isAhead: Bool { state == .ahead }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 6) {
                node
                pin
            }
            .frame(width: 50)
            VStack(alignment: .leading, spacing: 10) {
                header
                HStack(alignment: .top, spacing: 8) {
                    laurel
                    pay
                }
            }
            .padding(.top, 6)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "Campione")
                    .font(.display(26))
                    .foregroundStyle(isAhead ? Palette.onTableSoft : Palette.onTable)
                Spacer(minLength: 4)
                if state == .here {
                    Text("You are here")
                        .textCase(.uppercase)
                        .font(.system(size: 11, weight: .heavy))
                        .tracking(1.2)
                        .foregroundStyle(Palette.goldLight)
                }
            }
            Text(verbatim: line)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Palette.onTableSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// A laurel struck on a gold coin: the title's own mark, as a medal is a league's.
    private var node: some View {
        Circle()
            .fill(Palette.goldSheen)
            .overlay { Circle().strokeBorder(Palette.goldDeep, lineWidth: 2) }
            .overlay { Laurels(size: 17, tint: AnyShapeStyle(Palette.ink.opacity(0.75))) }
            .frame(width: 42, height: 42)
            .saturation(isAhead ? 0 : 1)
            .opacity(isAhead ? 0.5 : 1)
            .frame(width: 50, height: 50)
            .background {
                if state == .here {
                    Circle()
                        .fill(Palette.gold.opacity(0.25))
                        .overlay { Circle().strokeBorder(Palette.goldLight.opacity(0.7), lineWidth: 1.5) }
                        .frame(width: 60, height: 60)
                }
            }
    }

    /// The laurel a Campione wears beside their name on the board.
    private var laurel: some View {
        RoadPrize(label: "Laurel", isEarned: state == .here, isChosen: false,
                  metal: .league(League.granMaestro.rawValue)) {
            Audio.shared.play(state == .here ? .toggle : .refused)
        } art: {
            Laurels(size: 22, tint: AnyShapeStyle(Palette.goldSheen))
        }
    }

    /// The Campione's bonus, paid on top of Gran Maestro's season pay.
    private var pay: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                DenariMark(size: 15)
                Text(verbatim: "+\(SeasonReward.campioneBonus.coins)")
                    .font(.system(size: 14, weight: .heavy))
                    .monospacedDigit()
                    .foregroundStyle(Palette.goldLight)
                    .lineLimit(1)
            }
            .frame(height: 40)
            Text("on top, each season")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(Palette.onTableSoft)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.8)
        }
        .padding(8)
        .frame(width: 80)
    }
}

/// The two halves of a laurel, side by side.
private struct Laurels: View {
    let size: CGFloat
    let tint: AnyShapeStyle

    var body: some View {
        HStack(spacing: -size * 0.1) {
            Image(systemName: "laurel.leading")
            Image(systemName: "laurel.trailing")
        }
        .font(.system(size: size, weight: .bold))
        .foregroundStyle(tint)
        .accessibilityHidden(true)
    }
}
