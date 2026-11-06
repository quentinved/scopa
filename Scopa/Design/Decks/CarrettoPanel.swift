import SwiftUI

/// The board a Carretto face is painted on: a drawing context and the card's width, which
/// every measure follows. Places are in card widths, x across 0...1 and y down 0...1.5.
struct CarrettoPanel {
    let context: GraphicsContext
    let w: CGFloat

    /// Dots, fringes, veins and folds. Below this the colours lie flat in their black.
    var fine: Bool { w >= 40 }
    /// The black every colour is ringed in: a cart painter's line, heavier than a miniaturist's.
    var line: CGFloat { max(0.45, w * 0.0095) }

    // MARK: Painting

    /// Colour laid flat inside the black; `line` scales the black, and 0 leaves it off.
    func paint(_ shape: Path, _ colour: Color, line weight: CGFloat = 1) {
        context.fill(shape, with: .color(colour))
        guard weight > 0 else { return }
        context.stroke(shape, with: .color(CarrettoPaint.nero),
                       style: StrokeStyle(lineWidth: line * weight, lineJoin: .round))
    }

    /// An open line through points, `weight` card widths across: a fold, a brow, a vein.
    func draw(_ spine: [(CGFloat, CGFloat)], _ colour: Color, _ weight: CGFloat) {
        stroke(curve(spine), colour, weight)
    }

    func stroke(_ path: Path, _ colour: Color, _ weight: CGFloat) {
        context.stroke(path, with: .color(colour),
                       style: StrokeStyle(lineWidth: max(0.3, w * weight), lineCap: .round, lineJoin: .round))
    }

    /// Dots `radius` points across at each centre, dabbed as one fill.
    func dots(_ centres: [CGPoint], radius: CGFloat, _ colour: Color) {
        var marks = Path()
        for c in centres {
            marks.addEllipse(in: CGRect(x: c.x - radius, y: c.y - radius, width: 2 * radius, height: 2 * radius))
        }
        context.fill(marks, with: .color(colour))
    }

    /// Dots `pitch` points apart along a path, as one dotted stroke.
    func dotRow(_ path: Path, radius: CGFloat, pitch: CGFloat, _ colour: Color) {
        context.stroke(path, with: .color(colour),
                       style: StrokeStyle(lineWidth: radius * 2, lineCap: .round, dash: [0.001, pitch]))
    }

    /// The same panel, painting only inside `shape`.
    func within(_ shape: Path) -> CarrettoPanel {
        var inside = context
        inside.clip(to: shape)
        return CarrettoPanel(context: inside, w: w)
    }

    /// The same panel turned about `centre` by `angle`.
    func turned(_ angle: CGFloat, about centre: CGPoint) -> CarrettoPanel {
        var turned = context
        turned.translateBy(x: centre.x, y: centre.y)
        turned.rotate(by: .radians(angle))
        turned.translateBy(x: -centre.x, y: -centre.y)
        return CarrettoPanel(context: turned, w: w)
    }

    /// The same panel seen in a mirror stood on the card's centre line.
    var mirror: CarrettoPanel {
        var turned = context
        turned.translateBy(x: w, y: 0)
        turned.scaleBy(x: -1, y: 1)
        return CarrettoPanel(context: turned, w: w)
    }
}

// MARK: Drawing

extension CarrettoPanel {
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * w) }

    func oval(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: (x - rx) * w, y: (y - ry) * w, width: 2 * rx * w, height: 2 * ry * w))
    }

    /// A shape `pw` by `ph` centred on (x, y).
    func cut<S: Shape>(_ shape: S, _ x: CGFloat, _ y: CGFloat, _ pw: CGFloat, _ ph: CGFloat) -> Path {
        shape.path(in: CGRect(x: (x - pw / 2) * w, y: (y - ph / 2) * w, width: pw * w, height: ph * w))
    }

    /// A tapered band through a spine: an arm, a leg, a feather, a curl of acanthus.
    func limb(_ spine: [(CGFloat, CGFloat)], _ widths: [CGFloat]) -> Path {
        Ribbon(spine: spine.map { CGPoint(x: $0.0, y: $0.1 / 1.5) }, widths: widths)
            .path(in: CGRect(x: 0, y: 0, width: w, height: w * 1.5))
    }

    /// An open curve through points.
    func curve(_ points: [(CGFloat, CGFloat)]) -> Path {
        Stroke(spine: points.map { CGPoint(x: $0.0, y: $0.1 / 1.5) })
            .path(in: CGRect(x: 0, y: 0, width: w, height: w * 1.5))
    }

    /// A closed outline rounded through its points, as a brush follows the pounce.
    func outline(_ points: [(CGFloat, CGFloat)]) -> Path {
        let corners = points.map { p($0.0, $0.1) }
        var path = Path()
        guard corners.count > 2 else { return path }
        func mid(_ a: CGPoint, _ b: CGPoint) -> CGPoint { CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2) }
        path.move(to: mid(corners[corners.count - 1], corners[0]))
        for index in corners.indices {
            path.addQuadCurve(to: mid(corners[index], corners[(index + 1) % corners.count]), control: corners[index])
        }
        path.closeSubpath()
        return path
    }

    /// A closed outline with straight sides.
    func polygon(_ points: [(CGFloat, CGFloat)]) -> Path {
        var path = Path()
        path.addLines(points.map { p($0.0, $0.1) })
        path.closeSubpath()
        return path
    }

    /// The other half of a figure, across the card's centre line.
    func mirrored(_ points: [(CGFloat, CGFloat)]) -> [(CGFloat, CGFloat)] { points.map { (1 - $0.0, $0.1) } }

    /// A rounded rect `inset` card widths in from the edge, concentric with the card's corner.
    func rounded(_ inset: CGFloat) -> Path {
        let box = CGRect(x: 0, y: 0, width: w, height: w * 1.5).insetBy(dx: inset * w, dy: inset * w)
        return RoundedRectangle(cornerRadius: w * max(0.02, 0.12 - inset)).path(in: box)
    }
}
