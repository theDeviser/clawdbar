import AppKit

/// Winter idle scene: four reindeer pull a sledge along a snowy path with a
/// small Clawd in a Santa hat riding it, while the bar's snow keeps falling
/// behind. A 30 s script that loops:
///   0–2 s   "Sleigh ride" caption; the team is still off stage
///   2–10 s  the team gallops in from the left
///   10–14 s it stops mid-stage and Clawd waves
///   14–18 s a present pops out of the sledge, sparkling
///   18–24 s off again, faster; the lead reindeer's nose glints now and then
///   24–30 s the team lifts off in an arc, top right, leaving sparkles
/// Reduce motion: the team stands mid-stage, Clawd waving, present out.
/// A touch (or any Claude event) ends it, as for the parade.
final class SleighView: NSView {
    var onTouch: (() -> Void)?
    /// Script clock (15 per second). Settable for preview renders.
    var tick = 0
    static let length = 450               // ticks at 15 fps = 30 s
    private let u: CGFloat = 2.5          // one sprite pixel, as Clawd's
    private var sparkles: [(x: Int, y: Int, born: Int)] = []

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        allowedTouchTypes = [.direct]
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("Sleigh ride scene. Tap to end.")
        AnimationClock.shared.add(self) { [weak self] in
            guard let self = self, !self.isHidden else { return }
            self.tick += 1
            self.needsDisplay = true
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Back to the start of the script (called each time the scene begins).
    func restart() { tick = 0; sparkles = [] }

    override func touchesBegan(with event: NSEvent) { onTouch?() }
    override func mouseDown(with event: NSEvent) { onTouch?() }

    // MARK: Art (rows top to bottom; '.' is empty)

    private static let deerBody = NSColor(srgbRed: 0.66, green: 0.44, blue: 0.24, alpha: 1)   // #A86F3C ≈5:1
    private static let antler = NSColor(srgbRed: 0.91, green: 0.83, blue: 0.66, alpha: 1)     // #E8D3A9
    private static let nose = NSColor(srgbRed: 0.42, green: 0.27, blue: 0.15, alpha: 1)       // #6B4426
    private static let reins = NSColor(srgbRed: 0.62, green: 0.17, blue: 0.13, alpha: 1)
    private static let clawd = NSColor(srgbRed: 215 / 255, green: 119 / 255, blue: 87 / 255, alpha: 1)

    private static let colors: [Character: NSColor] = [
        "B": deerBody, "A": antler, "T": antler, "N": nose, "K": Palette.ink,
        "R": Palette.santaRed, "G": Palette.amber, "W": .white, "C": clawd,
        "P": Palette.green, "Y": Palette.amber,
    ]

    /// Reindeer facing right, 10 × 7. Two gallop frames, plus standing.
    private static let deerTop = [
        ".......A.A",
        "........A.",
        ".......BBB",
        ".BBBBBBBKN",
        "TBBBBBBB..",
    ]
    private static let legsStand = [".B.B..B.B.", ".B.B..B.B."]
    private static let legsGallop = [".B.B..B.B.", "B...BB...B"]
    private static let legsGallop2 = ["..BB..BB..", "..BB..BB.."]

    /// Sledge, 14 × 5, front curl on the right.
    private static let sledge = [
        "RR............",
        "RRRRRRRRRRR...",
        "RRRRRRRRRRRR.G",
        ".G..G....G..GG",
        "GGGGGGGGGGGGGG",
    ]

    /// Small Clawd in a Santa hat, 10 × 7 (his wide body, tall eyes and side
    /// arms); the bottom rows sit inside the sledge.
    private static func miniClawd(wave: Bool, sleepy: Bool) -> [String] {
        let eye: Character = sleepy ? "C" : "K"
        return [
            "......RRW.",
            ".....RRR..",
            "...WWWWWW.",
            ".C\(eye)CCCC\(eye)C" + (wave ? "C" : "."),
            "CCKCCCCKC" + (wave ? "." : "C"),   // sleepy: only this eye row stays, so the eyes look half shut
            ".CCCCCCCC.",
            ".CCCCCCCC.",
        ]
    }

    private static let present = ["PYP", "PYP"]

    // MARK: Drawing

    private func blit(_ rows: [String], x: Int, y: Int, recolor: [Character: NSColor] = [:]) {
        let top = y + rows.count - 1
        for (r, row) in rows.enumerated() {
            for (c, ch) in row.enumerated() where ch != "." {
                guard let col = recolor[ch] ?? Self.colors[ch] else { continue }
                col.setFill()
                NSRect(x: CGFloat(x + c) * u, y: CGFloat(top - r) * u, width: u, height: u).fill()
            }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSBezierPath.clip(bounds)
        let still = Palette.reduceMotion
        let t = still ? 240 : tick % Self.length
        let stageW = Int(bounds.width / u)
        let teamW = 60
        let centre = max(0, (stageW - teamW) / 2)
        let hour = Calendar.current.component(.hour, from: Date())
        let sleepy = hour >= 22 || hour < 6

        // The snowy path: a white line with a few drifts.
        NSColor.white.withAlphaComponent(0.8).setFill()
        NSRect(x: 0, y: 0, width: bounds.width, height: u).fill()
        NSColor.white.withAlphaComponent(0.45).setFill()
        for d in stride(from: 7, to: stageW, by: 23) { NSRect(x: CGFloat(d) * u, y: u, width: 3 * u, height: u).fill() }

        // Caption while the stage is empty.
        if t < 30 && !still {
            let a = min(1, Double(30 - t) / 8)
            let s = NSAttributedString(string: "Sleigh ride", attributes: [
                .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
                .foregroundColor: Palette.secondary.withAlphaComponent(a),
            ])
            s.draw(at: NSPoint(x: 0, y: (bounds.height - s.size().height) / 2 + 1))
        }

        // Where the team is (x of the sledge's left edge, in sprite pixels).
        func ease(_ p: Double) -> Double { 1 - (1 - p) * (1 - p) }
        var x = Double(-teamW - 2), moving = false, speedy = false
        switch t {
        case ..<30: x = Double(-teamW - 2)
        case 30..<150: x = Double(-teamW - 2) + Double(centre + teamW + 2) * ease(Double(t - 30) / 120); moving = true
        case 150..<270: x = Double(centre)
        default:
            let p = Double(t - 270) / 180
            x = Double(centre) + p * p * Double(stageW - centre + 10); moving = true; speedy = true
        }
        let tx = Int(x.rounded())
        let liftFrom = Double(stageW) * 0.62
        func lift(_ px: Int) -> Int {   // the arc: whatever passes liftFrom rises
            guard t >= 360 else { return 0 }
            return Int(max(0, Double(px) - liftFrom).squareRoot() * 1.6)
        }
        let step = speedy ? 2 : 3
        let gait = moving ? (t / step) % 2 : -1

        // Sparkle trail once airborne.
        if t >= 360, !still, t % 2 == 0 {
            sparkles.append((x: tx + 1, y: 1 + lift(tx) + Int.random(in: 0...2), born: t))
        }
        sparkles.removeAll { t - $0.born > 14 || $0.born > t }
        for s in sparkles {
            ((t - s.born) % 4 < 2 ? NSColor.white : Palette.amber).withAlphaComponent(0.8).setFill()
            NSRect(x: CGFloat(s.x - (t - s.born) / 3) * u, y: CGFloat(s.y) * u, width: u, height: u).fill()
        }

        // Reins: a line at harness height from the sledge to the lead deer, with bells.
        let sledgeLift = lift(tx + 7)
        Self.reins.setFill()
        for px in (tx + 13)...(tx + 59) {
            let y = 4 + lift(px)
            NSRect(x: CGFloat(px) * u, y: CGFloat(y) * u, width: u, height: u).fill()
        }
        Palette.amber.setFill()
        for px in [tx + 16, tx + 27, tx + 38, tx + 49] where (t / 4 + px) % 3 != 0 || !moving {
            NSRect(x: CGFloat(px) * u, y: CGFloat(4 + lift(px)) * u, width: u, height: u).fill()
        }

        // Four reindeer, lead on the right.
        for i in 0..<4 {
            let dx = tx + 17 + i * 11
            let bob = moving && (gait + i) % 2 == 1 ? 1 : 0
            let dy = 1 + bob + lift(dx + 5)
            let legs = gait < 0 ? Self.legsStand : ((gait + i) % 2 == 0 ? Self.legsGallop : Self.legsGallop2)
            var recolor: [Character: NSColor] = [:]
            if i == 3, t >= 270, !still, (t / 18) % 2 == 0, t % 18 < 4 { recolor["N"] = Palette.amber }
            blit(Self.deerTop + legs, x: dx, y: dy, recolor: recolor)
        }

        // Clawd rides (drawn before the sledge so its front wall hides his legs).
        let sy = 1 + sledgeLift
        let waving = (t >= 150 && t < 210 && (t / 4) % 2 == 0) || still
        blit(Self.miniClawd(wave: waving, sleepy: sleepy && !waving), x: tx + 3, y: sy + 2)
        // The present pops out of the back at 14 s and stays.
        if t >= 210 {
            let rise = min(3, (t - 210) / 4)
            blit(Self.present, x: tx, y: sy + 3 + rise)
            if t < 270, !still, t % 6 < 3 {
                Palette.amber.setFill()
                for (sx, sy2) in [(0, 6), (4, 7), (2, 9)] {
                    NSRect(x: CGFloat(tx + sx) * u, y: CGFloat(sy + sy2) * u, width: u, height: u).fill()
                }
            }
        }
        blit(Self.sledge, x: tx, y: sy)
    }
}
