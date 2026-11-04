import SwiftUI
import ScopaCore

/// The answer once the round is over and the cloth is bare: each move that was asked, as
/// its card and what it took, and after a miss the move you tried, so the lesson stays on
/// the table after the replay has gone.
struct PuzzleAnswer: View {
    let puzzle: DailyPuzzle
    let tried: Move?

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 10) {
                Caption(text: puzzle.moves == 1 ? "The answer" : "The answer, move by move")
                // A row a move, numbered once there are several: three side by side would not fit.
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(puzzle.asked.enumerated()), id: \.element) { step, ply in
                        HStack(spacing: 10) {
                            if puzzle.moves > 1 {
                                Text(verbatim: "\(step + 1)")
                                    .font(.display(18))
                                    .foregroundStyle(Palette.goldLight)
                                    .frame(width: 14)
                            }
                            MoveChip(move: puzzle.line[ply], gilt: true)
                        }
                    }
                }
            }
            if let tried {
                VStack(spacing: 10) {
                    Caption(text: "Your try")
                    MoveChip(move: tried, gilt: false)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
        .transition(.opacity)
    }
}

/// One move, small: the card played, then the cards it took, or a word that it was laid.
private struct MoveChip: View {
    let move: Move
    let gilt: Bool

    var body: some View {
        HStack(spacing: 8) {
            CardView(card: move.card, width: 52)
                .overlay {
                    if gilt { RoundedRectangle(cornerRadius: 52 * 0.12).strokeBorder(Palette.goldLight, lineWidth: 2) }
                }
            Image(systemName: move.captures.isEmpty ? "arrow.down" : "arrow.right")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(Palette.onTableSoft)
            if move.captures.isEmpty {
                Text("Laid")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Palette.onTableSoft)
            } else {
                // Tucked over each other, the way a take is gathered.
                HStack(spacing: -24) {
                    ForEach(move.captures, id: \.self) { CardView(card: $0, width: 44) }
                }
            }
        }
    }
}
