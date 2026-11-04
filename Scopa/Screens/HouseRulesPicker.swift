import SwiftUI
import ScopaCore

/// The regional rules a table may add, two by two, and Cirulla on a row of its own: a game
/// of its own, which takes off the rules it clashes with and counts the napola itself.
/// Scopone needs four at the table, and Cirulla every phone on a build that plays it, so
/// otherwise each sits greyed with the reason underneath.
struct HouseRulesPicker: View {
    let selection: Set<HouseRule>
    /// How many sit at the table.
    let seats: Int
    /// False for a guest, who sees what the host chose but cannot change it.
    var enabled = true
    /// The names of whoever at the table is on a build that cannot play each rule.
    var held: [HouseRule: [String]] = [:]
    let change: (Set<HouseRule>) -> Void

    private let columns = [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Caption(text: "House rules")
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(HouseRule.allCases.filter { $0 != .cirulla }, id: \.self) { rule in
                    chip(rule)
                }
            }
            chip(.cirulla)
            explanations
        }
        .animation(.spring(duration: 0.35, bounce: 0.2), value: selection)
        .sensoryFeedback(.selection, trigger: selection)
        .sound(.toggle, trigger: selection)
    }

    private func offered(_ rule: HouseRule) -> Bool {
        (rule != .scopone || seats == 4) && (held[rule] ?? []).isEmpty
    }

    /// Played already as part of another rule that is on: the napola at Cirulla.
    private func included(_ rule: HouseRule) -> Bool {
        selection.contains { $0.includes.contains(rule) }
    }

    private func chip(_ rule: HouseRule) -> some View {
        let picked = selection.contains(rule) || included(rule)
        return Button {
            change(selection.contains(rule) ? selection.subtracting([rule]) : selection.picking(rule))
        } label: {
            Text(rule.label)
                .font(.system(size: 14, weight: picked ? .semibold : .medium))
                .foregroundStyle(picked ? Palette.cream : Palette.onTableSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 38)
                .glass(picked ? .riviera(tint: Palette.terracotta.opacity(0.8)) : .identity,
                       in: .rect(cornerRadius: GlassRadius.chip))
                .overlay {
                    if !picked {
                        RoundedRectangle(cornerRadius: GlassRadius.chip)
                            .strokeBorder(Palette.onTableSoft.opacity(0.25))
                    }
                }
                .contentShape(.rect(cornerRadius: GlassRadius.chip))
        }
        .buttonStyle(.plain)
        .disabled(!enabled || !offered(rule) || included(rule))
        .opacity(offered(rule) && !included(rule) ? 1 : (picked ? 0.75 : 0.4))
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    /// What each chosen rule changes, or that nothing does.
    @ViewBuilder private var explanations: some View {
        let chosen = HouseRule.allCases.filter(selection.contains)
        VStack(alignment: .leading, spacing: 4) {
            if chosen.isEmpty {
                line("None: Scopa as the rulebook has it")
            }
            ForEach(chosen, id: \.self) { line($0.explanation) }
            if !offered(.scopone), enabled, (held[.scopone] ?? []).isEmpty {
                line("Scopone needs four at the table")
            }
            ForEach(HouseRule.allCases.filter { !(held[$0] ?? []).isEmpty }, id: \.self) { rule in
                line("\(rule.name) needs the latest Scopa on every phone: \((held[rule] ?? []).formatted(.list(type: .and))) should update first")
            }
        }
    }

    private func line(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Palette.onTableSoft)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension Set where Element == HouseRule {
    /// The score to play to once a table's rules go from `old` to these: Cirulla's 51 when it
    /// comes on, a round of it being worth four of the classic game, and the classic 11 again
    /// when it goes. Otherwise whatever was set.
    func target(from old: Set<HouseRule>, was target: Int) -> Int {
        let cirulla = HouseRule.cirulla.playedTo ?? target
        if contains(.cirulla), !old.contains(.cirulla) { return Swift.max(target, cirulla) }
        if !contains(.cirulla), old.contains(.cirulla), target == cirulla { return 11 }
        return target
    }
}
