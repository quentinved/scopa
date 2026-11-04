import SwiftUI

/// A stamp: a printed field on white paper with its perforations torn, the word along the
/// top and the value in the corner, line-engraved the way stamps used to be.
struct PostcardStamp<Motif: View>: View {
    let ground: Color
    /// The face value: the score the game was won on.
    let value: String
    var width: CGFloat = 78
    @ViewBuilder let motif: Motif

    private var height: CGFloat { width * 1.2 }

    var body: some View {
        ZStack {
            Perforated(hole: width * 0.028)
                .fill(Color(red: 0.985, green: 0.975, blue: 0.950), style: FillStyle(eoFill: true))
                .clipped()
            field.padding(width * 0.085)
        }
        .frame(width: width, height: height)
        .compositingGroup()
        .shadow(color: PostcardInk.press.opacity(0.28), radius: 0.8, x: 0.4, y: 0.8)
    }

    /// The word over the picture and the value under it, each on the printed ground.
    private var field: some View {
        ZStack {
            ground
            EngravedHatch(tint: .white.opacity(0.13), step: width * 0.02)
            VStack(spacing: width * 0.02) {
                Text(verbatim: Brand.title)
                    .font(.system(size: width * 0.11, weight: .bold, design: .serif))
                    .tracking(width * 0.03)
                motif
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                Text(verbatim: value)
                    .font(.system(size: width * 0.15, weight: .heavy, design: .serif))
                    .monospacedDigit()
            }
            .foregroundStyle(Palette.cream)
            .padding(.horizontal, width * 0.07)
            .padding(.vertical, width * 0.05)
            EngravedFrame(tint: Palette.cream.opacity(0.85), gap: width * 0.03)
                .padding(width * 0.025)
        }
        .clipped()
    }
}

/// The paper of a stamp: a rectangle with a hole punched every few points along its edges,
/// half of each torn away with the next stamp on the sheet. Filled even-odd and clipped to
/// the rectangle, the holes come out as bites.
struct Perforated: Shape {
    let hole: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        let pitch = hole * 3.3
        let across = max(Int((rect.width / pitch).rounded()), 2)
        let down = max(Int((rect.height / pitch).rounded()), 2)
        for index in 0...across {
            let x = rect.minX + rect.width * CGFloat(index) / CGFloat(across)
            punch(&path, at: CGPoint(x: x, y: rect.minY))
            punch(&path, at: CGPoint(x: x, y: rect.maxY))
        }
        for index in 1..<down {
            let y = rect.minY + rect.height * CGFloat(index) / CGFloat(down)
            punch(&path, at: CGPoint(x: rect.minX, y: y))
            punch(&path, at: CGPoint(x: rect.maxX, y: y))
        }
        return path
    }

    private func punch(_ path: inout Path, at centre: CGPoint) {
        path.addEllipse(in: CGRect(x: centre.x - hole, y: centre.y - hole, width: hole * 2, height: hole * 2))
    }
}

/// The post office's mark: two rings with the town round the top and the date across the
/// middle, the month in Roman numerals as Italian offices strike it, and the wavy lines
/// that cancel the stamp running off to the left.
struct Postmark: View {
    let town: String
    let date: Date
    var size: CGFloat = 70

    var body: some View {
        ZStack {
            Circle().strokeBorder(lineWidth: size * 0.022)
            Circle().strokeBorder(lineWidth: size * 0.011).padding(size * 0.2)
            ArcLettering(text: town.uppercased(), radius: size * 0.39, size: size * 0.115)
            ArcLettering(text: Brand.title, radius: size * 0.39, size: size * 0.115, below: true)
            Text(verbatim: Self.struck(date))
                .font(.system(size: size * 0.135, weight: .bold, design: .serif))
                .monospacedDigit()
            CancelWaves()
                .stroke(lineWidth: size * 0.022)
                .frame(width: size * 1.3, height: size * 0.5)
                .offset(x: -size * 1.02)
        }
        .frame(width: size, height: size)
        .foregroundStyle(PostcardInk.cancel.opacity(0.66))
        .rotationEffect(.degrees(-9))
    }

    /// "4·XI·26".
    static func struck(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.day, .month, .year], from: date)
        let months = ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]
        let month = months[safe: (parts.month ?? 1) - 1] ?? "I"
        return "\(parts.day ?? 1)·\(month)·\(String(format: "%02d", (parts.year ?? 0) % 100))"
    }
}

/// Capitals set round a circle: over the top reading left to right, or under the bottom
/// the right way up.
struct ArcLettering: View {
    let text: String
    let radius: CGFloat
    let size: CGFloat
    var below = false

    var body: some View {
        let letters = Array(text)
        // Each capital takes about two thirds of its size round the ring.
        let step = Double(size * 0.78 / radius)
        ForEach(letters.indices, id: \.self) { index in
            let offset = (Double(index) - Double(letters.count - 1) / 2) * step
            let angle = below ? .pi / 2 - offset : -.pi / 2 + offset
            Text(verbatim: String(letters[index]))
                .font(.system(size: size, weight: .bold, design: .serif))
                .rotationEffect(.radians(below ? angle - .pi / 2 : angle + .pi / 2))
                .offset(x: cos(angle) * radius, y: sin(angle) * radius)
        }
    }
}

/// Four wavy lines, the cancellation struck across a stamp.
struct CancelWaves: Shape {
    var lines = 4

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for line in 0..<lines {
            let y = rect.minY + rect.height * (CGFloat(line) + 0.5) / CGFloat(lines)
            path.move(to: CGPoint(x: rect.minX, y: y))
            for x in stride(from: rect.minX, through: rect.maxX, by: 2) {
                let phase = Double((x - rect.minX) / rect.height * 1.6) * .pi
                path.addLine(to: CGPoint(x: x, y: y + sin(phase) * rect.height * 0.07))
            }
        }
        return path
    }
}
