import SwiftUI

/// Monochrome, quiet: white on black, Apple's serif (New York) in light weights.
enum Theme {
    static let ink = Color.white
    static let dim = Color(white: 0.45)
    static let faint = Color(white: 0.18)

    static let prostrationIcon = "figure.cooldown"
    static let meditationIcon = "figure.mind.and.body"

    static func zen(_ size: CGFloat, weight: Font.Weight = .ultraLight) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

/// A traditional mala has 108 beads; the count fills one round at a time.
enum Mala {
    static let beads = 108

    /// Beads filled in the current round (0–107).
    static func filled(for count: Int) -> Int { count % beads }

    /// Completed rounds.
    static func rounds(for count: Int) -> Int { count / beads }
}
