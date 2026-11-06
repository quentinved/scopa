import ScopaCore
import SwiftUI

/// What goes round every card, as round a cart's side panel: a vermilion band dotted in
/// yellow, a cobalt fillet inside it, and the field. A numeral's field is the cart's yellow,
/// a court's a painted sky under a valance, the settebello's vermilion.
struct CarrettoFrame {
    let panel: CarrettoPanel
    let card: Card

    private var w: CGFloat { panel.w }

    /// The vermilion band's width, in card widths.
    static let band: CGFloat = 0.05
    /// Where the field starts, inside the band and the fillet.
    static let field: CGFloat = 0.066

    private var ground: Color {
        card.rank.isFace ? CarrettoPaint.cielo : card == .settebello ? CarrettoPaint.rosso : CarrettoPaint.giallo
    }

    func paint() {
        let context = panel.context
        context.fill(Path(CGRect(x: 0, y: 0, width: w, height: w * 1.5)), with: .color(CarrettoPaint.rosso))
        if panel.fine {
            panel.dotRow(panel.rounded(Self.band / 2 + 0.001), radius: w * 0.0078, pitch: w * 0.033, CarrettoPaint.giallo)
        }
        context.fill(panel.rounded(Self.band), with: .color(CarrettoPaint.blu))
        context.fill(panel.rounded(Self.field), with: .color(ground))
        for inset in [Self.band, Self.field] {
            context.stroke(panel.rounded(inset), with: .color(CarrettoPaint.nero), lineWidth: panel.line)
        }
    }

    // MARK: Numerals

    /// Acanthus and a rose in the two corners the index leaves free: green fronds and a red
    /// rose on the yellow, yellow fronds and a white rose on the settebello's vermilion.
    func curls(on pot: CarrettoPot = .verde) {
        let middle = panel.p(0.5, 0.75)
        let rose = pot.body == CarrettoPaint.verde ? CarrettoPaint.rosso : CarrettoPaint.bianco
        for turn in [0, CGFloat.pi] {
            panel.turned(turn, about: middle).corner(pot, rose: rose)
        }
    }

    // MARK: Courts

    /// The pupi's stage: a meadow underfoot and a scalloped valance overhead, fringed in
    /// yellow, on a panel already clipped to the field.
    func stage(_ stage: CarrettoPanel) {
        stage.meadow()
        stage.valance()
    }

    /// The plaques a court's index is lettered on, so the figure passes behind the number
    /// rather than through it.
    func plaques() {
        let size = Self.plaque(card.rank)
        let box = CGRect(x: Self.plaqueInset * w, y: Self.plaqueInset * w, width: size.width * w, height: size.height * w)
        let turned = CGRect(x: w - box.maxX, y: w * 1.5 - box.maxY, width: box.width, height: box.height)
        for rect in [box, turned] {
            panel.paint(RoundedRectangle(cornerRadius: w * 0.03).path(in: rect), CarrettoPaint.rosso)
            let inner = rect.insetBy(dx: w * 0.015, dy: w * 0.015)
            panel.paint(RoundedRectangle(cornerRadius: w * 0.018).path(in: inner), CarrettoPaint.giallo, line: 0.7)
        }
    }

    static let plaqueInset: CGFloat = 0.076

    /// A plaque's size in card widths: wider for the king's two figures, taller for the
    /// knight's rule.
    static func plaque(_ rank: Rank) -> CGSize {
        CGSize(width: rank == .king ? 0.30 : 0.21, height: rank == .knight ? 0.30 : 0.265)
    }
}

// MARK: The stage

extension CarrettoPanel {
    /// Green underfoot, rising a little to either side, sprigged with flowers.
    func meadow() {
        var hill = Path()
        hill.move(to: p(0, 1.5))
        hill.addLine(to: p(0, 1.335))
        hill.addQuadCurve(to: p(0.5, 1.315), control: p(0.24, 1.295))
        hill.addQuadCurve(to: p(1, 1.335), control: p(0.76, 1.295))
        hill.addLine(to: p(1, 1.5))
        hill.closeSubpath()
        paint(hill, CarrettoPaint.verde)
        guard fine else { return }
        let flowers: [(CGFloat, CGFloat, Color)] = [(0.13, 1.37, CarrettoPaint.bianco), (0.27, 1.42, CarrettoPaint.rosso),
                                                    (0.66, 1.415, CarrettoPaint.bianco), (0.38, 1.36, CarrettoPaint.giallo)]
        for (x, y, colour) in flowers { blossom(p(x, y), radius: w * 0.016, colour) }
    }

    /// A vermilion pelmet across the top, cut in scallops, bound in yellow and tasselled.
    func valance() {
        let count = 6, edge: CGFloat = 0.092, sag: CGFloat = 0.062
        var cloth = Path()
        cloth.move(to: p(0, 0))
        cloth.addLine(to: p(1, 0))
        cloth.addLine(to: p(1, edge))
        var hem = Path()
        hem.move(to: p(1, edge))
        for k in stride(from: count, to: 0, by: -1) {
            let right = CGFloat(k) / CGFloat(count), left = CGFloat(k - 1) / CGFloat(count)
            cloth.addQuadCurve(to: p(left, edge), control: p((left + right) / 2, edge + sag))
            hem.addQuadCurve(to: p(left, edge), control: p((left + right) / 2, edge + sag))
        }
        cloth.closeSubpath()
        paint(cloth, CarrettoPaint.rosso)
        guard fine else { return }
        stroke(hem.applying(CGAffineTransform(translationX: 0, y: -w * 0.013)), CarrettoPaint.giallo, 0.009)
        let cusps = (1..<count).map { p(CGFloat($0) / CGFloat(count), edge + 0.012) }
        dots(cusps, radius: w * 0.014, CarrettoPaint.nero)
        dots(cusps, radius: w * 0.0105, CarrettoPaint.giallo)
    }
}
