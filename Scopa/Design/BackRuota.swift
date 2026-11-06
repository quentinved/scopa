import SwiftUI

extension BackPattern {
    /// A Sicilian cart's painted wheels, all line work: a double rim, eight spokes and a hub,
    /// packed close in staggered rows with a small boss in each gap between three wheels. A
    /// wheel sits square behind the card's medallion, so the rows are centred on it.
    func ruota(in rect: CGRect) -> Path {
        var path = Path()
        let pitch = step * 2, rise = pitch * 0.866, radius = step * 0.88
        let rows = Int(ceil(rect.height / 2 / rise)) + 1
        let columns = Int(ceil(rect.width / 2 / pitch)) + 1
        for row in -rows...rows {
            let y = rect.midY + CGFloat(row) * rise
            let shift = row.isMultiple(of: 2) ? 0 : pitch / 2
            for column in -columns...columns {
                let centre = CGPoint(x: rect.midX + CGFloat(column) * pitch + shift, y: y)
                guard rect.insetBy(dx: -pitch, dy: -pitch).contains(centre) else { continue }
                wheel(&path, at: centre, radius: radius)
                for gap in [CGPoint(x: centre.x + pitch / 2, y: y + rise / 3), CGPoint(x: centre.x, y: y + rise * 2 / 3)] {
                    path.addEllipse(in: CGRect(x: gap.x - step * 0.11, y: gap.y - step * 0.11,
                                               width: step * 0.22, height: step * 0.22))
                }
            }
        }
        return path
    }

    /// One wheel: the iron tyre and the felloe inside it, the hub, and the spokes between.
    private func wheel(_ path: inout Path, at c: CGPoint, radius r: CGFloat) {
        for ring in [1, 0.76, 0.24] as [CGFloat] {
            path.addEllipse(in: CGRect(x: c.x - r * ring, y: c.y - r * ring, width: 2 * r * ring, height: 2 * r * ring))
        }
        for k in 0..<8 {
            let angle = CGFloat(k) * .pi / 4 + .pi / 8
            path.move(to: CGPoint(x: c.x + cos(angle) * r * 0.24, y: c.y + sin(angle) * r * 0.24))
            path.addLine(to: CGPoint(x: c.x + cos(angle) * r * 0.76, y: c.y + sin(angle) * r * 0.76))
        }
    }
}
