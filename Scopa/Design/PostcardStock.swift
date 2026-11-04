import SwiftUI

/// The colours a postcard is printed and written in: card stock, two inks off a press,
/// and the blue-black of a fountain pen.
enum PostcardInk {
    static let stock = Color(red: 0.953, green: 0.925, blue: 0.851)
    static let stockDeep = Color(red: 0.886, green: 0.835, blue: 0.722)
    static let fibre = Color(red: 0.471, green: 0.369, blue: 0.231)
    /// What the press prints the rules and the type in: warm black, never pure.
    static let press = Color(red: 0.200, green: 0.161, blue: 0.129)
    static let pen = Color(red: 0.137, green: 0.192, blue: 0.369)
    /// The post office's cancelling ink.
    static let cancel = Color(red: 0.118, green: 0.110, blue: 0.165)
}

/// Uncoated card: a warm ground with fibres and specks pressed into it, the edges
/// browned the way a card goes once it has been carried about. Seeded, so the same card
/// comes out of the renderer every time.
struct PostcardStock: View {
    var body: some View {
        ZStack {
            PostcardInk.stock
            RadialGradient(colors: [.clear, PostcardInk.stockDeep.opacity(0.55)],
                           center: .center, startRadius: 160, endRadius: 420)
            PostcardGrain()
        }
    }
}

/// The fibres and specks of the card on their own, so a picture printed on it can show
/// them through its ink.
struct PostcardGrain: View {
    var dark: Double = 0.22
    var pale: Double = 0.35

    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            if dark > 0 { Self.fibres(&context, size: size) }
            Self.specks(&context, size: size, dark: dark, pale: pale)
        }
        .allowsHitTesting(false)
    }

    /// Short curled hairs of pulp lying every which way.
    private static func fibres(_ context: inout GraphicsContext, size: CGSize) {
        var dice = SeededGenerator(seed: 0x05CA_C0DE)
        var hairs = Path()
        for _ in 0..<Int(size.width * size.height / 70) {
            let start = CGPoint(x: .random(in: 0..<size.width, using: &dice),
                                y: .random(in: 0..<size.height, using: &dice))
            let angle = Double.random(in: 0..<(.pi * 2), using: &dice)
            let length = CGFloat.random(in: 2...7, using: &dice)
            let end = CGPoint(x: start.x + cos(angle) * length, y: start.y + sin(angle) * length)
            let bend = CGPoint(x: (start.x + end.x) / 2 + .random(in: -1.5...1.5, using: &dice),
                               y: (start.y + end.y) / 2 + .random(in: -1.5...1.5, using: &dice))
            hairs.move(to: start)
            hairs.addQuadCurve(to: end, control: bend)
        }
        context.stroke(hairs, with: .color(PostcardInk.fibre.opacity(0.07)), lineWidth: 0.35)
    }

    /// Dark flecks of bark in the pulp, and paler ones where the card was pressed.
    private static func specks(_ context: inout GraphicsContext, size: CGSize, dark opacity: Double,
                               pale paleness: Double) {
        var dice = SeededGenerator(seed: 0x0F1E_C4A5)
        var dark = Path(), pale = Path()
        for index in 0..<Int(size.width * size.height / 260) {
            let side = CGFloat.random(in: 0.3...1.1, using: &dice)
            let rect = CGRect(x: .random(in: 0..<size.width, using: &dice),
                              y: .random(in: 0..<size.height, using: &dice),
                              width: side, height: side * .random(in: 0.6...1.4, using: &dice))
            if index % 3 == 0 { dark.addEllipse(in: rect) } else { pale.addEllipse(in: rect) }
        }
        context.fill(dark, with: .color(PostcardInk.fibre.opacity(opacity)))
        context.fill(pale, with: .color(.white.opacity(paleness)))
    }
}

/// Two rules a hair apart, the frame an engraver cuts round a picture or a stamp.
struct EngravedFrame: View {
    var tint: Color = PostcardInk.press
    var gap: CGFloat = 2.5

    var body: some View {
        ZStack {
            Rectangle().strokeBorder(tint, lineWidth: 1.1)
            Rectangle().strokeBorder(tint.opacity(0.8), lineWidth: 0.4).padding(gap)
        }
    }
}

/// Fine parallel lines laid over a field, the way a line engraving shades a flat colour.
struct EngravedHatch: View {
    var tint: Color
    var step: CGFloat = 1.6
    var angle: Angle = .zero

    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            let reach = hypot(size.width, size.height)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.rotate(by: angle)
            var lines = Path()
            var y = -reach / 2
            while y < reach / 2 {
                lines.move(to: CGPoint(x: -reach / 2, y: y))
                lines.addLine(to: CGPoint(x: reach / 2, y: y))
                y += step
            }
            context.stroke(lines, with: .color(tint), lineWidth: step * 0.3)
        }
    }
}
