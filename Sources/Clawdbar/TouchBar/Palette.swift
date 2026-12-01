import AppKit

/// The Touch Bar is always black, so colours are fixed. Contrast ratios are
/// against #000000 unless noted.
enum Palette {
    static let primary = NSColor.white                                                     // 21:1
    static let secondary = NSColor(white: 0.72, alpha: 1)                                  // #B8B8B8 ≈10.5:1
    static let track = NSColor(white: 0.24, alpha: 1)                                      // bar background
    static let coral = NSColor(srgbRed: 0.851, green: 0.467, blue: 0.341, alpha: 1)        // #D97757 6.7:1
    static let amber = NSColor(srgbRed: 1.0, green: 0.761, blue: 0.2, alpha: 1)            // #FFC233 ≈13:1
    static let red = NSColor(srgbRed: 1.0, green: 0.271, blue: 0.227, alpha: 1)            // #FF453A
    static let green = NSColor(srgbRed: 0.188, green: 0.82, blue: 0.345, alpha: 1)         // #30D158 ≈10:1

    // Button fills chosen so white text on them stays ≥ 4.5:1.
    static let allowBezel = NSColor(srgbRed: 0.722, green: 0.333, blue: 0.227, alpha: 1)   // #B8553A 4.8:1
    static let rejectBezel = NSColor(srgbRed: 0.561, green: 0.169, blue: 0.129, alpha: 1)  // #8F2B21 8.3:1
    static let neutralBezel = NSColor(white: 0.23, alpha: 1)                               // #3B3B3B 11:1

    // Mascot
    static let coralShade = NSColor(srgbRed: 0.659, green: 0.333, blue: 0.243, alpha: 1)   // #A8553E
    static let coralLight = NSColor(srgbRed: 0.957, green: 0.725, blue: 0.639, alpha: 1)   // #F4B9A3
    static let ink = NSColor(srgbRed: 0.122, green: 0.102, blue: 0.09, alpha: 1)           // #1F1A17
    static let santaRed = NSColor(srgbRed: 0.851, green: 0.153, blue: 0.161, alpha: 1)     // #D92729 (decorative)
    // Propeller beanie: two-tone panels, red stem and blades (decorative)
    static let beanieBlue = NSColor(srgbRed: 0.11, green: 0.37, blue: 0.85, alpha: 1)     // #1C5ED9
    static let beanieYellow = NSColor(srgbRed: 1.0, green: 0.80, blue: 0.0, alpha: 1)     // #FFCC00
    static let hammerHandle = NSColor(srgbRed: 0.6, green: 0.4, blue: 0.24, alpha: 1)       // #996633 (decorative)
    static let hammerHead = NSColor(white: 0.75, alpha: 1)                                 // #BFBFBF (decorative)
    static let headphones = NSColor(white: 0.56, alpha: 1)                                 // #8E8E8E (decorative)
    static let candyPink = NSColor(srgbRed: 1.0, green: 0.42, blue: 0.71, alpha: 1)        // #FF6BB5

    static var reduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    /// Usage ramp: 0% green → 50% yellow → 75% orange → 90%+ red. Every stop
    /// stays ≥3:1 against the bar track; the number and the ⚠ at 90% carry
    /// the meaning too, so colour is never the only signal.
    static func severity(_ percent: Int) -> NSColor {
        let stops: [(Double, (Double, Double, Double))] = [
            (0, (0.188, 0.820, 0.345)),
            (50, (1.000, 0.839, 0.039)),
            (75, (1.000, 0.624, 0.039)),
            (90, (1.000, 0.271, 0.227)),
            (100, (1.000, 0.271, 0.227)),
        ]
        let p = Double(max(0, min(100, percent)))
        for i in 1..<stops.count where p <= stops[i].0 {
            let (p0, a) = stops[i - 1], (p1, b) = stops[i]
            let t = p1 == p0 ? 0 : (p - p0) / (p1 - p0)
            return NSColor(srgbRed: a.0 + (b.0 - a.0) * t, green: a.1 + (b.1 - a.1) * t,
                           blue: a.2 + (b.2 - a.2) * t, alpha: 1)
        }
        return red
    }
}
