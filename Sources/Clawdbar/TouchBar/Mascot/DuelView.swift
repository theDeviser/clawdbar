import AppKit

/// Idle scene: two Clawds settle things with energy blades, then make up.
/// The blue side wears a hooded traveller's cloak, the red side a dark visor
/// and a short cape; they differ in shape as well as blade colour. A 30 s
/// script that loops:
///   0–2 s    "Duel" caption on an empty stage
///   2–5 s    they walk in from either side and face off
///   5–6 s    blades switch on, one pixel at a time
///   6–16 s   three exchanges: lunge, clash with sparks, step back
///   16–20 s  blades lock in the middle, fizzing; both strain
///   20–23 s  the red blade is knocked up, then both switch off
///   23–27 s  a hop, then a bow to each other
///   27–30 s  a heart floats up; they walk off together. Nobody loses.
/// Reduce motion: the blades crossed mid-stage with a spark.
final class DuelView: SceneView {
    override class var caption: String { "Duel" }
    override class var posterTick: Int { 262 }

    private static let clawd = NSColor(srgbRed: 215 / 255, green: 119 / 255, blue: 87 / 255, alpha: 1)
    private static let cloak = NSColor(srgbRed: 0.48, green: 0.33, blue: 0.2, alpha: 1)       // #7A5434
    private static let visor = NSColor(srgbRed: 0.24, green: 0.25, blue: 0.28, alpha: 1)      // #3D4047
    private static let cape = NSColor(srgbRed: 0.36, green: 0.37, blue: 0.41, alpha: 1)       // #5C5E68
    private static let glint = NSColor(srgbRed: 1.0, green: 0.55, blue: 0.5, alpha: 1)
    private static let hilt = NSColor(white: 0.7, alpha: 1)
    static let blueBlade = NSColor(srgbRed: 0.3, green: 0.64, blue: 1.0, alpha: 1)            // #4DA3FF ≈7:1
    static let redBlade = NSColor(srgbRed: 1.0, green: 0.33, blue: 0.29, alpha: 1)            // #FF544A ≈5.6:1

    private static let colors: [Character: NSColor] = [
        "C": clawd, "K": Palette.ink, "H": cloak, "V": visor, "X": cape, "E": glint,
    ]

    /// A Clawd facing right, 15 wide: 13-px body, 1×2 eyes looking ahead,
    /// arms out, four legs. Index 0 is the hat/hood row.
    private static func body(walk: Int, eyesShut: Bool) -> [String] {
        let k: Character = eyesShut ? "C" : "K"
        let legs: [String] = walk == 1
            ? ["..C.C.....C.C..", "..C.C.....C.C.."]
            : [".C.C.......C.C.", ".C.C.......C.C."]
        return [
            "...............",
            ".CCCCCCCCCCCCC.",
            ".CCCCC\(k)CCCC\(k)CC.",
            "CCCCCCKCCCCKCCC",
            ".CCCCCCCCCCCCC.",
            ".CCCCCCCCCCCCC.",
        ] + legs
    }

    /// Cloak (blue side) or visor and cape (red side), laid over a right-facing body.
    private static func dressed(_ rows: [String], cloaked: Bool) -> [String] {
        var g = rows.map(Array.init)
        func set(_ r: Int, _ c: Int, _ ch: Character) { g[r][c] = ch }
        if cloaked {
            for c in 1...12 { set(0, c, "H") }                 // hood, peaked at the front
            for c in 1...4 { set(1, c, "H") }
            set(2, 1, "H"); set(2, 2, "H")
            for r in 3...6 { set(r, 0, "H"); set(r, 1, "H") }  // cloak down the back
            set(5, 2, "H"); set(6, 2, "H")
        } else {
            for c in 3...13 { set(2, c, g[2][c] == "K" ? "E" : "V") }   // visor band, eyes glinting
            set(0, 4, "V"); set(0, 5, "V"); set(0, 6, "V")         // a little crest
            for r in 1...6 { set(r, 0, "X") }                      // short cape down the back
            set(1, 1, "X"); set(6, 1, "X")
        }
        return g.map { String($0) }
    }

    private enum Blade { case off, up, forward, diagonal, knocked }

    /// Draws a blade from the hand at (hx, 5), pointing `dir` (+1 right).
    private func blade(_ pose: Blade, hx: Int, dir: Int, length: Int, color: NSColor) {
        func beam(_ pts: [(Int, Int)]) {
            for (x, y) in pts { px(x - 1, y, color.withAlphaComponent(0.28)); px(x + 1, y, color.withAlphaComponent(0.28)) }
            for (x, y) in pts { px(x, y, color) }
        }
        switch pose {
        case .off:
            px(hx + dir, 5, Self.hilt)
        case .up:
            px(hx + dir, 6, Self.hilt)
            beam((0..<length).map { (hx + dir, 7 + $0) })
        case .knocked:
            px(hx + dir, 7, Self.hilt)
            beam((0..<min(length, 4)).map { (hx + dir * (1 - $0 / 3), 8 + $0) })
        case .forward:
            px(hx + dir, 5, Self.hilt)
            beam((0..<length).map { (hx + dir * (2 + $0), 5) })
        case .diagonal:
            px(hx + dir, 6, Self.hilt)
            beam((0..<length).map { (hx + dir * (2 + $0), 7 + $0) })
        }
    }

    override func drawScene(t: Int, stageW: Int, still: Bool) {
        let mid = stageW / 2
        // Floor: a dim line so they stand on something.
        for x in 0..<stageW { px(x, 0, NSColor(white: 1, alpha: 0.18)) }

        let homeB = mid - 15 - 6, homeR = mid + 6        // left edges of each body
        var bx = homeB, rx = homeR
        var bPose = Blade.up, rPose = Blade.up
        var len = 5, walk = 0, bDy = 0, rDy = 0
        var faceR = -1                                   // the red side faces left until the end
        var shut = false, sparks = false, heart: Int? = nil

        switch t {
        case ..<30:
            bx = -20; rx = stageW + 5
        case 30..<75:
            let p = Double(t - 30) / 45
            bx = Int(Double(-16) + Double(homeB + 16) * p)
            rx = Int(Double(stageW) - Double(stageW - homeR) * p)
            walk = (t / 3) % 2; len = 0; bPose = .off; rPose = .off
        case 75..<90:
            len = min(5, (t - 75) / 3)
        case 90..<240:
            let k = (t - 90) % 50, blueAttacks = ((t - 90) / 50) % 2 == 0
            let step = k < 10 ? k / 3 : (k < 18 ? 3 : (k < 30 ? max(0, 3 - (k - 18) / 4) : 0))
            if k < 30 {
                if blueAttacks { bx += step; bPose = .forward; rPose = .diagonal }
                else { rx -= step; rPose = .forward; bPose = .diagonal }
                sparks = (10..<18).contains(k)
            }
        case 240..<300:
            bx += 2; rx -= 2; bPose = .diagonal; rPose = .diagonal; sparks = t % 3 != 0
            if !still, (t / 2) % 2 == 0 { bx += 1; rx += 1 }
        case 300..<330:
            rx += min(2, (t - 300) / 4); rPose = .knocked; sparks = t < 304
        case 330..<345:
            len = max(0, 5 - (t - 330) / 3)
            if len == 0 { bPose = .off; rPose = .off }
        case 345..<405:
            bPose = .off; rPose = .off
            let k = t - 345
            if k < 15 { bDy = (4...10).contains(k) ? 1 : 0; rDy = bDy }   // a hop
            else if k < 50 { shut = true; bDy = -1; rDy = -1 }              // the bow
        default:
            bPose = .off; rPose = .off; faceR = 1
            heart = t - 405
            if t >= 415 { let s = (t - 415) / 2; bx += s; rx += s; walk = (t / 3) % 2 }
        }

        // Bodies (the red side is mirrored to face left until they leave together).
        let blue = Self.dressed(Self.body(walk: walk, eyesShut: shut), cloaked: true)
        var red = Self.dressed(Self.body(walk: walk, eyesShut: shut), cloaked: false)
        if faceR < 0 { red = Self.mirrored(red) }
        blit(blue, x: bx, y: 1 + bDy, Self.colors)
        blit(red, x: rx, y: 1 + rDy, Self.colors)

        // Blades: blue in the right hand, red in its left (facing us, the front one).
        if t >= 75 || still {
            blade(bPose, hx: bx + 14, dir: 1, length: len, color: Self.blueBlade)
            blade(rPose, hx: faceR < 0 ? rx : rx + 14, dir: faceR, length: len, color: Self.redBlade)
        }
        if sparks {
            let cx = (bx + 14 + rx) / 2
            let pts = still ? [(0, 9), (1, 10), (-1, 8)] : [(0, 8 + t % 3), (1 - t % 3, 9), (-1, 10 - t % 2)]
            for (dx, dy) in pts { px(cx + dx, dy, t % 2 == 0 ? .white : Palette.amber) }
        }
        if let h = heart, !still {
            let y = 9 + min(1, h / 18)
            let cx = mid
            for (dx, dy) in [(-1, 1), (1, 1), (-1, 0), (0, 0), (1, 0), (0, -1)] {
                px(cx + dx, y + dy, Palette.candyPink.withAlphaComponent(h > 36 ? 0.5 : 1))
            }
        }
    }
}
