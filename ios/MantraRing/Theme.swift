import SwiftUI

/// Colour styles, chosen in Settings. All dark and quiet; they differ in the bead colour
/// and a slight warm tint of the black.
enum Palette: String, CaseIterable, Identifiable {
    case current, saffron, maroon, robe

    static let key = "palette"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .current: "White"
        case .saffron: "Saffron"
        case .maroon: "Maroon"
        case .robe: "Robe & gold"
        }
    }

    /// background, filled beads and accents, unfilled beads, numbers, secondary text, outlines
    fileprivate var colors: (bg: Color, accent: Color, rest: Color, ink: Color, dim: Color, faint: Color) {
        switch self {
        case .current:
            (.black, .white, Color(white: 0.18), .white, Color(white: 0.45), Color(white: 0.18))
        case .saffron:
            (hex(0x0D0B08), hex(0xD9A441), hex(0x2B241A), hex(0xF2E6CF), hex(0x9A8A6C), hex(0x3A3125))
        case .maroon:
            (hex(0x0E0909), hex(0xB0473F), hex(0x2C1918), hex(0xF0DFDA), hex(0x9A7A74), hex(0x3C2422))
        case .robe:
            (hex(0x130B0A), hex(0xD9A441), hex(0x3A1D1B), hex(0xF3E5CC), hex(0xA7857A), hex(0x4A2724))
        }
    }

    /// The matching home-screen icon (nil = the default white one).
    var appIconName: String? {
        switch self {
        case .current: nil
        case .saffron: "AppIcon-Saffron"
        case .maroon: "AppIcon-Maroon"
        case .robe: "AppIcon-Robe"
        }
    }

    /// Bead colour, for the swatch in Settings.
    var swatch: Color { colors.accent }

    static var selected: Palette {
        UserDefaults.standard.string(forKey: key).flatMap(Palette.init(rawValue:)) ?? .current
    }
}

private func hex(_ value: UInt32) -> Color {
    Color(red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255,
          blue: Double(value & 0xFF) / 255)
}

/// Quiet and dark, Apple's serif (New York) in light weights. Colours follow the chosen palette;
/// the app rebuilds its views when the palette changes.
enum Theme {
    static var background: Color { Palette.selected.colors.bg }
    static var accent: Color { Palette.selected.colors.accent }
    static var rest: Color { Palette.selected.colors.rest }
    static var ink: Color { Palette.selected.colors.ink }
    static var dim: Color { Palette.selected.colors.dim }
    static var faint: Color { Palette.selected.colors.faint }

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

/// The prostration silhouette (white PNG, drawn in the current text colour).
struct ProstrationIcon: View {
    var height: CGFloat

    var body: some View {
        if let image = UIImage(named: "prostration") {
            Image(uiImage: image)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(height: height)
                .accessibilityLabel("prostrations")
        }
    }
}

/// A small mala: a ring of beads, the guru bead at the bottom and a short tassel.
struct MalaIcon: View {
    var size: CGFloat
    private let beads = 14

    var body: some View {
        Canvas { context, canvas in
            let width = Double(canvas.width)
            let radius = width * 0.36
            let centerX = width / 2
            let centerY = width * 0.42
            let bead = width * 0.075
            for i in 1..<beads {   // bead 0 would sit where the guru bead goes
                let angle = Double(i) / Double(beads) * 2 * Double.pi + Double.pi / 2
                let x = centerX + cos(angle) * radius
                let y = centerY + sin(angle) * radius
                context.fill(circle(x: x, y: y, r: bead), with: .foreground)
            }
            let guruY = centerY + radius
            context.fill(circle(x: centerX, y: guruY, r: bead * 1.5), with: .foreground)
            var tassel = Path()
            tassel.move(to: CGPoint(x: centerX, y: guruY + bead))
            tassel.addLine(to: CGPoint(x: centerX - bead * 1.6, y: Double(canvas.height)))
            tassel.move(to: CGPoint(x: centerX, y: guruY + bead))
            tassel.addLine(to: CGPoint(x: centerX + bead * 1.6, y: Double(canvas.height)))
            context.stroke(tassel, with: .foreground, lineWidth: max(1, bead * 0.6))
        }
        .frame(width: size, height: size * 1.15)
        .accessibilityLabel("mantras")
    }

    private func circle(x: Double, y: Double, r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }
}
