import SwiftUI

// MARK: Rosoni

extension TapisWeave {
    /// Rose windows: wheels of twelve lights in gold tracery, each light pointed at its head
    /// like a lancet and glazed a shade lighter or darker than the next, leaded into a
    /// field of quarries. One rose on the middle of the screen, the rest in a half drop.
    func rosoni(_ context: inout GraphicsContext, whole: CGRect, visible: CGRect) {
        let radius = pt(27)
        let centres = halfDrop(in: whole, centredOn: visible, across: pt(86), down: pt(100))
        quarryLeads(&context, whole: whole, visible: visible, clear: centres, radius: radius * 1.06)
        var glass = RosoneGlass()
        for centre in centres { tracery(centre, radius: radius, into: &glass) }
        glaze(glass, in: &context, light: visible)
    }

    /// The quarries' leads on the diagonal, kept off the roses.
    private func quarryLeads(_ context: inout GraphicsContext, whole: CGRect, visible: CGRect,
                             clear centres: [CGPoint], radius: CGFloat) {
        let across = pt(21.5), down = pt(25)
        let reach = whole.width + whole.height
        var leads = Path()
        var x = visible.midX - across * ((visible.midX - whole.minX + reach) / across).rounded(.up)
        while x < whole.maxX + reach {
            for rise in [down / across, -down / across] {
                leads.move(to: CGPoint(x: x - reach, y: visible.midY - rise * reach))
                leads.addLine(to: CGPoint(x: x + reach, y: visible.midY + rise * reach))
            }
            x += across
        }
        var field = Path(whole)
        for centre in centres { field.addPath(disc(at: centre, radius: radius)) }
        var outside = context
        outside.clip(to: field, style: FillStyle(eoFill: true))
        outside.stroke(leads, with: .color(.black.opacity(0.1)), lineWidth: hair(0.8))
        outside.stroke(leads.offsetBy(dx: max(pt(0.7), 0.35), dy: max(pt(0.7), 0.35)),
                       with: Self.cream(0.035), lineWidth: hair(0.5))
    }

    /// One rose: a rim, twelve lights on spokes from a hub, a small oculus over each light's
    /// head, and a boss at the centre.
    private func tracery(_ c: CGPoint, radius r: CGFloat, into glass: inout RosoneGlass) {
        let count = 12, hub = r * 0.3
        glass.rims.addPath(disc(at: c, radius: r))
        glass.rims.addPath(disc(at: c, radius: r * 0.92))
        for k in 0..<count {
            let from = Double(k) * 2 * .pi / Double(count) - .pi / 2
            let to = from + 2 * .pi / Double(count), mid = (from + to) / 2
            var light = Path()
            light.move(to: offset(c, by: unit(from), hub))
            light.addLine(to: offset(c, by: unit(from), r * 0.66))
            light.addQuadCurve(to: offset(c, by: unit(mid), r * 0.8), control: offset(c, by: unit(from + 0.03), r * 0.77))
            light.addQuadCurve(to: offset(c, by: unit(to), r * 0.66), control: offset(c, by: unit(to - 0.03), r * 0.77))
            light.addRelativeArc(center: c, radius: hub, startAngle: .radians(to), delta: .radians(from - to))
            light.closeSubpath()
            if k.isMultiple(of: 2) { glass.pale.addPath(light) } else { glass.dark.addPath(light) }
            glass.lines.addPath(light)
            glass.oculi.addPath(disc(at: offset(c, by: unit(mid), r * 0.865), radius: r * 0.045))
        }
        glass.lines.addPath(disc(at: c, radius: hub))
        glass.bosses.addPath(knot(at: c, reach: hub * 0.62))
    }

    /// The glass in the felt's own light, then the tracery raised a hair off it in gold.
    private func glaze(_ glass: RosoneGlass, in context: inout GraphicsContext, light: CGRect) {
        context.fill(glass.rims, with: Self.cream(0.035), style: FillStyle(eoFill: true))
        context.fill(glass.pale, with: Self.cream(0.05))
        context.fill(glass.dark, with: .color(.black.opacity(0.07)))
        raise(glass.lines, in: &context, with: gilt(in: light, 0.24), width: 0.7, height: 0.5)
        raise(glass.rims, in: &context, with: gilt(in: light, 0.3), width: 0.8, height: 0.6)
        raiseFill(glass.oculi, in: &context, with: gilt(in: light, 0.26))
        raiseFill(glass.bosses, in: &context, with: gilt(in: light, 0.4))
    }
}

/// Everything a field of roses is cut into, gathered so each is laid in one pass.
private struct RosoneGlass {
    var rims = Path()
    var pale = Path()
    var dark = Path()
    var lines = Path()
    var oculi = Path()
    var bosses = Path()
}
