import AppKit

/// Scene: the 5-hour limit as a boss. A blocky meter monster climbs out of
/// the right edge of the stage (where the real 5-hour bar sits), as tall as
/// your real usage, and Clawd takes it on. A 30 s script:
///   0–2 s    "Boss: 5-hour · 86%" caption on an empty stage
///   2–5 s    rumble; the boss slides out of the bar, HP bar on top
///   5–7 s    "You've used 86% of me." (under 50%: "Only 6%? I'm warming up.")
///   7–9 s    Clawd walks in from the left
///   9–11 s   "One more prompt. Just one."
///   11–13 s  Clawd charges…
///   13–15 s  …"429". Knocked flat.
///   15–20 s  up again; a sip of coffee: "Cache hit."
///   22–25 s  three hits, each lighting the real 5-hour bar; freeze on the last
///   25–27 s  the boss shrinks (now and then it gets a last word)
///   27–30 s  it's a clock: "Back at 14:05" (the real reset), and Clawd naps by it
/// Reduce motion: Clawd squaring up to the full-height boss and its HP bar.
final class LimitBossView: SceneView {
    override class var caption: String { "Limit boss" }
    override class var posterTick: Int { 165 }
    override class var showcaseSeed: UInt64 { 6 }
    override class var endings: [String] { ["Reset clock", "Last word"] }
    override var liveCaption: String { "Boss: 5-hour · \(percent)%" }

    private static let clawd = NSColor(srgbRed: 215 / 255, green: 119 / 255, blue: 87 / 255, alpha: 1)
    private static let mug = NSColor(white: 0.92, alpha: 1)
    private static let colors: [Character: NSColor] = ["C": clawd, "K": Palette.ink, "M": mug]

    private var lastWord = false
    private var percent: Int { min(100, max(0, context.fivePercent ?? 86)) }

    // Script marks (ticks)
    private let hits = [330, 345, 360]

    override func reset() {
        lastWord = pickEnding(weights: [7, 1]) == 1
        let reset = context.fiveResetsAt.map { "Back at " + LimitBarView.resetTime($0) } ?? "Back in 2h 14m"
        let w = max(60, Int(bounds.width / u)), home = w - 15
        let bossH = max(5, min(10, 8 + (percent - 80) * 3 / 20))
        cards = [
            (75, 104, .say(percent >= 50 ? "You've used \(percent)% of me." : "Only \(percent)%? I'm warming up.",
                           x: home + 1, y: bossH, Palette.amber)),
            (140, 169, .say("One more prompt. Just one.", x: 22, y: 8)),
            (195, 219, .impact("429", Palette.red)),
            (300, 324, .say("Cache hit.", x: 16, y: 8, Palette.green)),
            (400, 424, .say(reset, x: home + 4, y: 8, Palette.amber)),
        ]
        if lastWord {
            cards.append((372, 396, .say("I respawn… in 5 hours.", x: home + 2, y: max(3, bossH / 2), Palette.amber)))
        }
    }

    override func beat(at t: Int) -> SceneBeat? {
        switch t {
        case 30: return .gasp
        case 36, 330, 345, 360: return .pulseLimit
        case 195, 220: return .impact
        case 400: return .cheer
        default: return nil
        }
    }

    override func sound(at t: Int) -> Sounds.Cue? {
        switch t {
        case 30: return .buzz                       // it climbs out of the bar
        case 170: return .whoosh                    // the charge
        case 195: return .buzz                      // 429
        case 220: return .hit
        case 270: return .sparkle                   // coffee
        case 330, 345, 360: return .hit
        case 368: return .ko
        default: return nil
        }
    }

    override func camera(at t: Int) -> (shake: Int, dim: CGFloat) {
        let rumble = (t / 2) % 2 == 0 ? 1 : -1
        switch t {
        case 30..<75: return (rumble, 0.35)                          // the entrance
        case 220..<232, 330..<334, 345..<349: return (rumble, 0)     // knocked back, hits
        case 360..<368: return (rumble, 0)                           // freeze on the last hit
        default: return (0, 0)
        }
    }

    // MARK: Art

    /// Clawd facing right, 15 × 8 (row 0 is empty headroom, as in the duel).
    private static func body(walk: Int, shut: Bool, armsUp: Bool = false) -> [String] {
        let e: Character = shut ? "C" : "K"
        let legs: [String] = walk == 1
            ? ["..C.C.....C.C..", "..C.C.....C.C.."]
            : [".C.C.......C.C.", ".C.C.......C.C."]
        return [
            armsUp ? "C.............C" : "...............",
            armsUp ? "CCCCCCCCCCCCCCC" : ".CCCCCCCCCCCCC.",
            ".CCCCC\(e)CCCC\(e)CC.",
            armsUp ? ".CCCCCKCCCCKCC." : "CCCCCCKCCCCKCCC",
            ".CCCCCCCCCCCCC.",
            ".CCCCCCCCCCCCC.",
        ] + legs
    }

    /// Flat on his back, legs in the air, eyes shut: 15 × 4.
    private static let knockedOut = [
        "..C.C....C.C...",
        ".CCCCCCCCCCCCC.",
        "CCCKCCCCCCKCCCC",
        ".CCCCCCCCCCCCC.",
    ]

    private func drawBoss(x: Int, height h: Int, hp: Int, t: Int, still: Bool) {
        guard h > 0 else { return }
        let w = 14
        let base = hp >= 90 ? Palette.red : (hp >= 75 ? Palette.amber : Palette.coral)
        let seam = base.blended(withFraction: 0.55, of: .black) ?? base
        for c in 0..<w {
            for r in 0..<h {
                let edge = c == 0 || c == w - 1
                if edge && r == h - 1 { continue }               // rounded shoulders
                px(x + c, 1 + r, c % 4 == 3 ? seam : base)        // bar-fill blocks
            }
        }
        // Eyes, glinting now and then; a grim mouth.
        let ey = 1 + h - 3
        let glint = !still && (t / 5) % 6 == 0
        for ex in [3, 9] {
            px(x + ex, ey, Palette.ink); px(x + ex + 1, ey, glint ? .white : Palette.ink)
        }
        if h >= 6 { for mx in 4...9 { px(x + mx, ey - 2, Palette.ink) } }
        // Feet.
        px(x + 2, 0, seam); px(x + 3, 0, seam); px(x + 10, 0, seam); px(x + 11, 0, seam)
        // HP bar on the top row: dim track, bright fill (the real %).
        let fill = Int((Double(w) * Double(hp) / 100).rounded())
        for c in 0..<w { px(x + c, 11, c < fill ? base : NSColor(white: 0.32, alpha: 1)) }
    }

    private func drawClock(x: Int, t: Int, still: Bool) {
        let face = NSColor(white: 0.85, alpha: 1)
        let rows = [
            "..FFF..",
            ".F...F.",
            "F..A..F",
            "F..AA.F",
            "F.....F",
            ".F...F.",
            "..FFF..",
        ]
        blit(rows, x: x, y: 1, ["F": face, "A": Palette.amber])
        if !still, (t / 8) % 2 == 0 { px(x + 3, 8, Palette.amber) }   // a tick mark blinking on top
    }

    private func drawZees(x: Int, t: Int, still: Bool) {
        let p = still ? 0 : (t / 8) % 3
        let z = ["ZZ", ".Z", "ZZ"]
        blit(z, x: x, y: 6 + p, ["Z": Palette.secondary])
        if p > 0 { px(x + 3, 9 + p - 1, Palette.secondary) }
    }

    // MARK: Script

    override func drawScene(t: Int, stageW: Int, still: Bool) {
        for x in 0..<stageW { px(x, 0, NSColor(white: 1, alpha: 0.18)) }   // floor

        let home = stageW - 15                     // the boss's left edge
        let fullH = max(5, min(10, 8 + (percent - 80) * 3 / 20))
        let contact = home - 15                    // Clawd's x when touching the boss

        // The boss: slides out of the right edge, then takes hits and shrinks.
        var bossX = home, bossH = fullH, hp = percent
        switch t {
        case ..<30: bossX = stageW + 2
        case 30..<60: bossX = stageW - Int(Double(15) * Double(t - 30) / 30)
        default: break
        }
        let landed = hits.filter { t >= $0 }.count
        hp = percent - percent * landed / 4
        bossH = fullH - (fullH * landed) / 5
        if t >= 368 {
            let p = min(1, Double(t - 368) / 30)
            bossH = Int(Double(bossH) * (1 - p))
        }
        let clockTime = t >= 398 && !still
        if clockTime { drawClock(x: home + 4, t: t, still: still) }
        else { drawBoss(x: bossX, height: bossH, hp: hp, t: t, still: still) }

        // Clawd.
        var cx = -16, walk = 0, shut = false, flat = false, armsUp = false, mug = false, steam = false
        switch t {
        case ..<105: break
        case 105..<140:
            cx = -16 + Int(Double(26) * Double(t - 105) / 35); walk = (t / 3) % 2
        case 140..<170: cx = 10
        case 170..<195:
            cx = 10 + Int(Double(contact - 10) * Double(t - 170) / 25); walk = (t / 2) % 2
        case 195..<220: cx = contact
        case 220..<235:
            cx = contact - Int(Double(contact - 4) * Double(t - 220) / 15); flat = t >= 226
        case 235..<255: cx = 4; flat = true
        case 255..<270: cx = 4
        case 270..<300: cx = 4; mug = true; steam = true; shut = t >= 285
        case 300..<326:
            cx = 4 + Int(Double(contact - 6 - 4) * Double(t - 300) / 26); walk = (t / 3) % 2
        case 326..<368:
            let k = hits.lastIndex { t >= $0 - 4 } ?? 0
            let p = t - (hits[k] - 4)                  // 0…4 dash, then back
            cx = p <= 4 ? contact - 6 + p * 6 / 4 : max(contact - 6, contact - (p - 4))
            if t >= 360 { cx = contact }               // freeze on the last hit
        case 368..<398: cx = contact - 6; armsUp = (t / 6) % 2 == 0
        default: cx = contact - 6; shut = true         // naps by the clock
        }
        if still { cx = 14 }

        if flat {
            blit(Self.knockedOut, x: cx, y: 1, Self.colors)
            if !still, (t / 4) % 2 == 0 { px(cx + 7, 6, Palette.amber); px(cx + 9, 7, Palette.amber) }   // seeing stars
        } else {
            blit(Self.body(walk: walk, shut: shut, armsUp: armsUp), x: cx, y: 1 + (t >= 398 && !still ? -1 : 0), Self.colors)
        }
        if mug {
            blit(["MM.", "MMM", "MM."], x: cx + 15, y: 3 + (t >= 285 ? 1 : 0), Self.colors)
            if steam, !still { px(cx + 15 + (t / 4) % 2, 7 + (t / 3) % 2, NSColor(white: 1, alpha: 0.5)) }
        }
        // Sparks where Clawd lands each hit, and on the 429 counter.
        let sparkAt = hits.contains { (($0)..<($0 + 4)).contains(t) } || (360..<368).contains(t) || (195..<199).contains(t)
        if sparkAt, !still {
            let sx = contact + 15
            for (dx, dy) in [(0, 6 + t % 3), (1, 8), (-1, 4 + t % 2), (0, 10)] {
                px(sx + dx, dy, t % 2 == 0 ? .white : Palette.amber)
            }
        }
        if t >= 425, !still { drawZees(x: cx + 15, t: t, still: still) }
    }
}
