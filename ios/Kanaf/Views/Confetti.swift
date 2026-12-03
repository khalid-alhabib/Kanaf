import SwiftUI

/// A short, silent burst of confetti in Kanaf's colours. Fire it by changing `trigger`.
struct Confetti: View {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pieces: [Piece] = []

    struct Piece: Identifiable {
        let id = UUID()
        let color: Color
        let end: CGSize
        let spin: Double
        let size: CGFloat
    }

    var body: some View {
        ZStack {
            ForEach(pieces) { piece in PieceView(piece: piece) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) { _, _ in burst() }
    }

    private func burst() {
        if reduceMotion { return }   // Settings → Accessibility → Motion → Reduce Motion
        let colors: [Color] = [Colorway.of(index: 0).base, Colorway.of(index: 1).base, Colorway.of(index: 0).lid,
                               Colorway.of(index: 1).lid, AyahGreen.green, .yellow]
        pieces = (0..<36).map { _ in
            Piece(color: colors.randomElement()!,
                  end: CGSize(width: .random(in: -180...180), height: .random(in: -420 ... -120)),
                  spin: .random(in: -540...540), size: .random(in: 7...12))
        }
        Task { try? await Task.sleep(for: .seconds(1.8)); pieces = [] }
    }

    private struct PieceView: View {
        let piece: Piece
        @State private var flying = false

        var body: some View {
            RoundedRectangle(cornerRadius: 2)
                .fill(piece.color)
                .frame(width: piece.size, height: piece.size * 1.6)
                .rotationEffect(.degrees(flying ? piece.spin : 0))
                .offset(flying ? CGSize(width: piece.end.width, height: piece.end.height + 520) : .zero)
                .opacity(flying ? 0 : 1)
                .onAppear {
                    withAnimation(.timingCurve(0.2, 0.8, 0.4, 1, duration: 1.6)) { flying = true }
                }
        }
    }
}
