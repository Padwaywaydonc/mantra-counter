import SwiftUI

/// 108 beads in a circle, starting at the top (guru bead), filling clockwise.
struct MalaView: View {
    let filled: Int

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let bead = size * 0.022
            let radius = size / 2 - bead * 2
            ZStack {
                ForEach(0..<Mala.beads, id: \.self) { index in
                    Circle()
                        .fill(index < filled ? Theme.accent : Theme.rest)
                        .frame(width: bead, height: bead)
                        .offset(y: -radius)
                        .rotationEffect(.degrees(Double(index) / Double(Mala.beads) * 360))
                }
                // Guru bead marks where a round starts and ends.
                Circle()
                    .stroke(Theme.dim, lineWidth: 1)
                    .frame(width: bead * 2.4, height: bead * 2.4)
                    .offset(y: -radius - bead * 2.2)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .animation(.easeOut(duration: 0.25), value: filled)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
