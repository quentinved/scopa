import SwiftUI

/// Lozenges laid over a card, sorted by the sheet each is cut from, with their leads and
/// the points where the leads cross.
struct VetrataLattice {
    var sheets: [Path]
    var leads = Path()
    var crossings: [CGPoint] = []
    /// The middle of every lozenge.
    var hearts: [CGPoint] = []
}

/// The glass behind the pips and the figures: quarries of white glass for a numeral, a
/// mosaic of blue for a court, a meadow for a figure to stand on.
extension VetrataGlazier {
    /// Quarries: lozenges of white glass leaded on the diagonal, the way a plain window is
    /// glazed, a small flower painted in grisaille on each.
    func quarries(seed: UInt64) {
        let sheets = VetrataGlass.quarries
        let cells = lattice(across: 0.18, down: 0.24, count: sheets.count, seed: seed)
        lay(cells, sheets, reach: 0.055, weight: 0.7)
        guard w >= 50 else { return }
        var petals = Path(), hearts = Path()
        for c in cells.hearts {
            for k in 0..<4 { petals.addPath(ring(along(c, CGFloat(k) * .pi / 2, w * 0.015), w * 0.011)) }
            hearts.addPath(ring(c, w * 0.006))
        }
        context.stroke(petals, with: .color(VetrataGlass.trace.opacity(0.3)), lineWidth: brush * 0.8)
        context.fill(hearts, with: .color(VetrataGlass.trace.opacity(0.35)))
    }

    /// The ground of a figure window: small squares of blue set on the diagonal, from
    /// three sheets, and a ruby square at every crossing of their leads.
    func mosaicGround(seed: UInt64) {
        let sheets: [VetrataGlass] = [.cobaltDeep, .cobalt, .cobalt, .cobaltPale]
        let cells = lattice(across: 0.13, down: 0.13, count: sheets.count, seed: seed)
        lay(cells, sheets, reach: 0.04, weight: 0.6)
        var nodes = Path()
        let half = w * 0.016
        for c in cells.crossings { nodes.addRect(CGRect(x: c.x - half, y: c.y - half, width: 2 * half, height: 2 * half)) }
        flat(nodes, .ruby, weight: 0.55)
    }

    /// Lozenges `across` by `down` card widths over the whole card, laid from its middle,
    /// each from one of `count` sheets picked by a die seeded with the card.
    private func lattice(across: CGFloat, down: CGFloat, count: Int, seed: UInt64) -> VetrataLattice {
        let a = across * w, d = down * w
        let centre = CGPoint(x: w / 2, y: w * 0.75)
        var lattice = VetrataLattice(sheets: Array(repeating: Path(), count: count))
        var dice = MosaicoRandom(seed)
        let columns = Int(w / a) + 2, rows = Int(w * 1.5 / d) + 2
        for m in -columns...columns {
            for n in -rows...rows {
                let at = CGPoint(x: centre.x + CGFloat(m) * a / 2, y: centre.y + CGFloat(n) * d / 2)
                guard abs(at.x - centre.x) < w * 0.62, abs(at.y - centre.y) < w * 0.87 else { continue }
                if (m + n).isMultiple(of: 2) {
                    lattice.crossings.append(at)
                    continue
                }
                let lozenge = Path { path in
                    path.addLines([CGPoint(x: at.x, y: at.y - d / 2), CGPoint(x: at.x + a / 2, y: at.y),
                                   CGPoint(x: at.x, y: at.y + d / 2), CGPoint(x: at.x - a / 2, y: at.y)])
                    path.closeSubpath()
                }
                lattice.sheets[min(Int(dice.unit() * CGFloat(count)), count - 1)].addPath(lozenge)
                lattice.leads.addPath(lozenge)
                lattice.hearts.append(at)
            }
        }
        return lattice
    }

    /// Each sheet in one fill, the matting along every lead, then the leads.
    private func lay(_ lattice: VetrataLattice, _ sheets: [VetrataGlass], reach: CGFloat, weight: CGFloat) {
        for (path, glass) in zip(lattice.sheets, sheets) { context.fill(path, with: .color(glass.body)) }
        if fine {
            let deep = sheets[sheets.count / 2].deep
            context.stroke(lattice.leads, with: .color(deep.opacity(0.2)), lineWidth: w * reach)
            context.stroke(lattice.leads, with: .color(deep.opacity(0.2)), lineWidth: w * reach * 0.4)
        }
        context.stroke(lattice.leads, with: .color(VetrataGlass.lead), lineWidth: lead * weight)
    }

    /// A green mound for a figure to stand on, its turf leaded in a few panes and starred
    /// with white flowers.
    func meadow(at y: CGFloat) {
        let mound: [(CGFloat, CGFloat)] = [(-0.1, 1.7), (-0.1, y + 0.02), (0.25, y - 0.012), (0.55, y + 0.008),
                                           (0.8, y - 0.01), (1.1, y + 0.02), (1.1, 1.7)]
        let seams = lines([[(0.0, y + 0.075), (0.3, y + 0.055), (0.62, y + 0.085), (1.0, y + 0.065)],
                           [(0.34, y + 0.0), (0.37, y + 0.06)], [(0.70, y + 0.0), (0.66, y + 0.08)]])
        pane(outline(mound), .emerald, seams: seams)
        var petals = Path(), hearts = Path()
        for (x, dy) in [(0.18, 0.04), (0.82, 0.036), (0.56, 0.115), (0.27, 0.12)] as [(CGFloat, CGFloat)] {
            petals.addPath(oval(x, y + dy, 0.02, 0.02))
            hearts.addPath(oval(x, y + dy, 0.007, 0.007))
        }
        flat(petals, .white, weight: 0.6)
        context.fill(hearts, with: .color(VetrataGlass.amber.body))
    }
}
