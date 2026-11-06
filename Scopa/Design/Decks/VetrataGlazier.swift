import SwiftUI

/// The bench a Vetrata face is glazed on: a drawing context and the card's width, which
/// every measure follows. Places are in card widths, x across 0...1 and y down 0...1.5,
/// drawn with the Tarocchi panel's geometry.
struct VetrataGlazier {
    let panel: TarocchiPanel

    init(context: GraphicsContext, w: CGFloat) { panel = TarocchiPanel(context: context, w: w) }

    var context: GraphicsContext { panel.context }
    var w: CGFloat { panel.w }
    /// Matting, painted line and pearls. Below this the glass lies flat in its leads.
    var fine: Bool { w >= 40 }
    /// The came between two panes.
    var lead: CGFloat { max(0.5, w * 0.013) }
    /// A line of trace paint.
    var brush: CGFloat { max(0.35, w * 0.0065) }

    /// The same bench, glazing only inside `shape`.
    func within(_ shape: Path) -> VetrataGlazier {
        var inside = context
        inside.clip(to: shape)
        return VetrataGlazier(context: inside, w: w)
    }

    /// The same bench turned about `centre` by `angle`.
    func turned(_ angle: CGFloat, about centre: CGPoint) -> VetrataGlazier {
        var turned = context
        turned.translateBy(x: centre.x, y: centre.y)
        turned.rotate(by: .radians(angle))
        turned.translateBy(x: -centre.x, y: -centre.y)
        return VetrataGlazier(context: turned, w: w)
    }
}

// MARK: Glazing

extension VetrataGlazier {
    /// One piece of glass in its came: the sheet's colour, brighter where the light comes
    /// through its middle, the matting painted thick along every lead and thinning inward,
    /// then the lead. `seams` are leads across the piece where a window joins two sheets;
    /// `folds` are painted on it in trace.
    func pane(_ piece: Path, _ glass: VetrataGlass, seams: Path = Path(), folds: Path = Path(),
              eo: Bool = false, weight: CGFloat = 1) {
        let style = FillStyle(eoFill: eo)
        context.fill(piece, with: .color(glass.body), style: style)
        var inside = context
        inside.clip(to: piece, style: style)
        if fine {
            let box = piece.boundingRect
            streak(inside, box, glass)
            glow(inside, box, glass)
            var edges = piece
            edges.addPath(seams)
            // Matting is brushed to the pane's size, so a blade's narrow glass is not all shadow.
            let reach = min(w * 0.07, min(box.width, box.height) * 0.42)
            inside.stroke(edges, with: .color(glass.deep.opacity(0.28)), lineWidth: reach)
            inside.stroke(edges, with: .color(glass.deep.opacity(0.36)), lineWidth: reach * 0.37)
            // A fold is matted broad and soft, then traced along its deepest line.
            inside.stroke(folds, with: .color(glass.deep.opacity(0.3)),
                          style: StrokeStyle(lineWidth: w * 0.032, lineCap: .round, lineJoin: .round))
            inside.stroke(folds, with: .color(VetrataGlass.trace.opacity(0.62)),
                          style: StrokeStyle(lineWidth: brush, lineCap: .round, lineJoin: .round))
        }
        inside.stroke(seams, with: .color(VetrataGlass.lead), lineWidth: lead * weight * 0.85)
        context.stroke(piece, with: .color(VetrataGlass.lead),
                       style: StrokeStyle(lineWidth: lead * weight, lineJoin: .round))
    }

    private func glow(_ inside: GraphicsContext, _ box: CGRect, _ glass: VetrataGlass) {
        let centre = CGPoint(x: box.midX - box.width * 0.1, y: box.midY - box.height * 0.14)
        let reach = (box.width + box.height) * 0.34
        inside.fill(Path(box), with: .radialGradient(Gradient(colors: [glass.light.opacity(0.5), glass.light.opacity(0)]),
                                                     center: centre, startRadius: 0, endRadius: reach))
    }

    /// No two sheets are blown alike: a wash across each pane, lighter one way and darker
    /// the other, at an angle drawn from where the pane lies.
    private func streak(_ inside: GraphicsContext, _ box: CGRect, _ glass: VetrataGlass) {
        let hash = sin(box.minX * 12.9898 + box.minY * 78.233) * 43758.5453
        let angle = (hash - hash.rounded(.down)) * 2 * .pi
        let half = max(box.width, box.height) / 2
        let (dx, dy) = (cos(angle) * half, sin(angle) * half)
        let colours = [glass.light.opacity(0.38), glass.light.opacity(0), glass.deep.opacity(0.24)]
        inside.fill(Path(box), with: .linearGradient(Gradient(colors: colours),
                                                     startPoint: CGPoint(x: box.midX - dx, y: box.midY - dy),
                                                     endPoint: CGPoint(x: box.midX + dx, y: box.midY + dy)))
    }

    /// Glass too small to matte: a jewel, a pearl, a node in a ground.
    func flat(_ piece: Path, _ glass: VetrataGlass, weight: CGFloat = 0.7) {
        context.fill(piece, with: .color(glass.body))
        context.stroke(piece, with: .color(VetrataGlass.lead), lineWidth: lead * weight)
    }

    /// A narrow strip of glass along a line, leaded both sides: a rein, a strap, a rod.
    func strip(_ line: Path, _ glass: VetrataGlass, width: CGFloat) {
        let style = StrokeStyle(lineWidth: width * w + lead, lineCap: .round, lineJoin: .round)
        context.stroke(line, with: .color(VetrataGlass.lead), style: style)
        context.stroke(line, with: .color(glass.body),
                       style: StrokeStyle(lineWidth: width * w, lineCap: .round, lineJoin: .round))
    }

    /// White pearls, each a drop of glass in its own lead.
    func beads(_ centres: [CGPoint], radius r: CGFloat, _ glass: VetrataGlass = .white) {
        var drops = Path()
        for c in centres { drops.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)) }
        context.fill(drops, with: .color(glass.body))
        context.stroke(drops, with: .color(VetrataGlass.lead), lineWidth: lead * 0.6)
    }

    /// A line in trace paint, drawn over whatever glass it crosses.
    func paint(_ path: Path, weight: CGFloat = 1, opacity: Double = 0.88) {
        context.stroke(path, with: .color(VetrataGlass.trace.opacity(opacity)),
                       style: StrokeStyle(lineWidth: brush * weight, lineCap: .round, lineJoin: .round))
    }

    /// Daylight through the whole window, strongest high on it.
    func daylight() {
        var lit = context
        lit.blendMode = .plusLighter
        lit.fill(Path(CGRect(x: 0, y: 0, width: w, height: w * 1.5)),
                 with: .radialGradient(Gradient(colors: [.white.opacity(0.13), .white.opacity(0)]),
                                       center: p(0.42, 0.32), startRadius: 0, endRadius: w * 1.15))
    }
}

// MARK: Geometry

extension VetrataGlazier {
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { panel.p(x, y) }
    func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path { panel.oval(x, y, rx, ry) }
    func limb(_ spine: [(CGFloat, CGFloat)], _ widths: [CGFloat]) -> Path { panel.limb(spine, widths) }
    func outline(_ points: [(CGFloat, CGFloat)]) -> Path { panel.outline(points) }
    func polygon(_ points: [(CGFloat, CGFloat)]) -> Path { panel.polygon(points) }
    func mirrored(_ points: [(CGFloat, CGFloat)]) -> [(CGFloat, CGFloat)] { panel.mirrored(points) }
    func rounded(_ inset: CGFloat) -> Path { panel.rounded(inset) }
    func curve(_ points: [(CGFloat, CGFloat)]) -> Path { panel.curve(points) }

    /// Open lines through points, as one path: leads across a piece, or folds painted on it.
    func lines(_ spines: [[(CGFloat, CGFloat)]]) -> Path {
        var path = Path()
        for spine in spines { path.addPath(panel.curve(spine)) }
        return path
    }

    /// A band of even width along a spine.
    func band(_ spine: [(CGFloat, CGFloat)], _ width: CGFloat) -> Path {
        limb(spine, Array(repeating: width, count: spine.count))
    }

    func ring(_ c: CGPoint, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
    }

    /// The point `distance` from `c` at `angle`, 0 pointing right and growing clockwise.
    func along(_ c: CGPoint, _ angle: CGFloat, _ distance: CGFloat) -> CGPoint {
        CGPoint(x: c.x + cos(angle) * distance, y: c.y + sin(angle) * distance)
    }

    /// Points `pitch` apart round a closed line, spaced to fit it exactly.
    func stations(round line: [CGPoint], pitch: CGFloat) -> [CGPoint] {
        guard let first = line.first, line.count > 1 else { return [] }
        let closed = line + [first]
        let lengths = closed.runningLengths
        let total = lengths[lengths.count - 1]
        let count = max(1, Int((total / pitch).rounded()))
        var points: [CGPoint] = [], segment = 0
        for index in 0..<count {
            let distance = CGFloat(index) * total / CGFloat(count)
            while segment < closed.count - 2 && lengths[segment + 1] < distance { segment += 1 }
            let a = closed[segment], b = closed[segment + 1]
            let t = (distance - lengths[segment]) / max(lengths[segment + 1] - lengths[segment], 0.0001)
            points.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
        }
        return points
    }
}
