import AppKit

/// Winter idle scene: four reindeer pull a sledge along a snowy path towards a
/// Christmas tree, with a small Clawd in a Santa hat riding it, while the
/// bar's snow keeps falling behind. A 30 s script that loops:
///   0–2 s    "Sleigh ride" caption; the stage is empty but for the tree
///   2–10 s   the team gallops in from the left, Clawd facing ahead
///   10–11 s  it stops; Clawd turns to look at you
///   11–14 s  he waves
///   14–16 s  he lifts a present out of the sledge…
///   16–18 s  …and tosses it onto the path, where it stays, sparkling
///   18–24 s  off again, faster; the lead reindeer's nose glints now and then
///   24–30 s  the team lifts off in an arc over the tree, leaving sparkles
/// Snowy pines fill whatever width the stage has, and a snowman by the path
/// waves back when Clawd waves. Sleigh bells as they arrive and leave.
/// Late at night Clawd looks drowsy. Reduce motion: the team stands
/// mid-stage, Clawd facing you and waving, the present on the path.
final class SleighView: SceneView {
    override class var caption: String { "Sleigh ride" }
    override class var posterTick: Int { 250 }
    private var sparkles: [(x: Int, y: Int, born: Int)] = []
    override func reset() { sparkles = [] }

    // MARK: Art (rows top to bottom; '.' is empty)

    private static let deerBody = NSColor(srgbRed: 0.66, green: 0.44, blue: 0.24, alpha: 1)   // #A86F3C ≈5:1
    private static let antler = NSColor(srgbRed: 0.91, green: 0.83, blue: 0.66, alpha: 1)     // #E8D3A9
    private static let nose = NSColor(srgbRed: 0.42, green: 0.27, blue: 0.15, alpha: 1)       // #6B4426
    private static let reins = NSColor(srgbRed: 0.62, green: 0.17, blue: 0.13, alpha: 1)
    private static let clawd = NSColor(srgbRed: 215 / 255, green: 119 / 255, blue: 87 / 255, alpha: 1)
    private static let pine = NSColor(srgbRed: 0.12, green: 0.62, blue: 0.31, alpha: 1)       // #1E9E4F
    private static let trunk = NSColor(srgbRed: 0.45, green: 0.29, blue: 0.16, alpha: 1)
    private static let baubles = [Palette.santaRed, Palette.amber, Palette.beanieBlue, NSColor.white]

    private static let colors: [Character: NSColor] = [
        "B": deerBody, "A": antler, "T": antler, "N": nose, "K": Palette.ink,
        "R": Palette.santaRed, "G": Palette.amber, "W": .white, "C": clawd,
        "P": Palette.green, "Y": Palette.amber, "S": Palette.amber, "E": pine, "U": trunk, "L": Palette.beanieBlue,
    ]

    /// Reindeer facing right, 10 × 7: body and head, then two rows of legs.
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

    /// Small Clawd in a Santa hat, 10 × 7 (his wide body, tall eyes, side
    /// arms); the bottom rows sit inside the sledge. Facing ahead (right) his
    /// eyes sit forward; facing you they're centred.
    private static func miniClawd(facingYou: Bool, wave: Bool, sleepy: Bool) -> [String] {
        let top = facingYou ? ".CKCCCCKC" : ".CCCKCCCK"
        let low = facingYou ? "CCKCCCCKC" : "CCCCKCCCK"
        return [
            "......RRW.",
            ".....RRR..",
            "...WWWWWW.",
            (sleepy ? top.replacingOccurrences(of: "K", with: "C") : top) + (wave ? "C" : "."),
            low + (wave ? "." : "C"),
            ".CCCCCCCC.",
            ".CCCCCCCC.",
        ]
    }

    private static let present = ["PYP", "PYP"]

    /// A small snowy pine for the background, 5 × 7.
    private static let smallPine = ["..W..", ".WEW.", ".EEE.", "WEEEW", "EEEEE", ".EEE.", "..U.."]

    /// Snowman, 7 × 8: blue hat, coal eyes, carrot nose, red scarf, twig arms.
    /// Waving, his right arm goes up.
    private static func snowman(wave: Bool) -> [String] {
        [wave ? "..LLL.U" : "..LLL..",
         wave ? ".LLLLLU" : ".LLLLL.",
         ".WKWKW.",
         ".WWYWW.",
         ".RRRRR.",
         wave ? "UWWKWW." : "UWWKWWU",
         ".WWKWW.",
         ".WWWWW."]
    }

    /// Christmas tree, 7 × 11, star on top; "O" marks the baubles.
    private static let tree = [
        "...S...",
        "..ESE..",
        "..EEE..",
        ".EOEEE.",
        "..EEO..",
        ".EEEEE.",
        "EOEEEOE",
        ".EEOEE.",
        "EEEEEEE",
        "...U...",
        "...U...",
    ]

    // MARK: Script

    override func sound(at t: Int) -> Sounds.Cue? {
        switch t {
        case 40, 280: return .bells       // arriving, and off again
        case 239: return .sparkle         // the present lands
        default: return nil
        }
    }

    override func drawScene(t: Int, stageW: Int, still: Bool) {
        let teamW = 60
        let treeX = stageW - 8
        let centre = max(0, (treeX - 2 - teamW) / 2)
        let hour = Calendar.current.component(.hour, from: Date())
        let sleepy = hour >= 22 || hour < 6

        // The snowy path: a white line with a few drifts.
        NSColor.white.withAlphaComponent(0.8).setFill()
        NSRect(x: 0, y: 0, width: bounds.width, height: u).fill()
        for d in stride(from: 7, to: treeX - 3, by: 23) {
            for i in 0..<3 { px(d + i, 1, NSColor.white.withAlphaComponent(0.45)) }
        }

        // Background pines wherever the team won't stop, and the snowman
        // just left of where the present lands.
        let snowX = max(1, centre - 16)
        var pineColors = Self.colors
        pineColors["E"] = Self.pine.withAlphaComponent(0.55)
        pineColors["W"] = NSColor.white.withAlphaComponent(0.7)
        let spots = stride(from: 2, to: treeX - 8, by: 14)
            .filter { !($0 + 5 > snowX - 1 && $0 < snowX + 8) && !($0 + 5 > centre - 6 && $0 < centre + teamW + 2) }
        // Leave the inner side of each group open (the one nearest the
        // action), keeping at least one pine a side.
        var left = spots.filter { $0 < centre }, right = spots.filter { $0 >= centre }
        if left.count > 1 { left.removeLast() }
        if right.count > 1 { right.removeFirst() }
        for p in left + right { blit(Self.smallPine, x: p, y: 1, pineColors) }
        blit(Self.snowman(wave: !still && t >= 170 && t < 210 && (t / 4) % 2 == 1), x: snowX, y: 1, Self.colors)

        // The tree, its baubles taking turns to light up.
        var ornament = 0
        for (r, row) in Self.tree.enumerated() {
            for (c, ch) in row.enumerated() where ch != "." {
                let y = 1 + Self.tree.count - 1 - r
                if ch == "O" {
                    let k = still ? ornament : ornament + t / 8
                    px(treeX + c, y, Self.baubles[k % Self.baubles.count]); ornament += 1
                } else if ch == "S" {
                    px(treeX + c, y, still || (t / 6) % 4 != 0 ? Palette.amber : .white)
                } else if let col = Self.colors[ch] {
                    px(treeX + c, y, col)
                }
            }
        }

        // Where the team is: x of the sledge's left edge, in sprite pixels.
        func ease(_ p: Double) -> Double { 1 - (1 - p) * (1 - p) }
        var x = Double(-teamW - 2), moving = false, speedy = false
        switch t {
        case ..<30: break
        case 30..<150: x = Double(-teamW - 2) + Double(centre + teamW + 2) * ease(Double(t - 30) / 120); moving = true
        case 150..<270: x = Double(centre)
        default:
            let p = Double(t - 270) / 180
            x = Double(centre) + p * p * Double(stageW - centre + 12); moving = true; speedy = true
        }
        let tx = Int(x.rounded())
        let liftFrom = Double(stageW) * 0.5
        func lift(_ col: Int) -> Int {   // the arc: whatever passes liftFrom rises
            guard t >= 330 else { return 0 }
            return Int((max(0, Double(col) - liftFrom).squareRoot() * 1.9).rounded())
        }
        let gait = moving ? (t / (speedy ? 2 : 3)) % 2 : -1

        // Sparkle trail once airborne.
        if t >= 330, !still, t % 2 == 0 {
            sparkles.append((x: tx + 1, y: 1 + lift(tx) + Int.random(in: 0...2), born: t))
        }
        sparkles.removeAll { t - $0.born > 14 || $0.born > t }
        for s in sparkles {
            px(s.x - (t - s.born) / 3, s.y, ((t - s.born) % 4 < 2 ? NSColor.white : Palette.amber).withAlphaComponent(0.8))
        }

        // The present: lifted out (205–221), tossed back onto the path (221–239), then it stays.
        let landX = centre - 5
        if still || t >= 239 {
            blit(Self.present, x: landX, y: 1, Self.colors)
            if !still, t < 280, t % 6 < 3 {
                for (dx, dy) in [(-1, 3), (3, 2), (1, 4)] { px(landX + dx, 1 + dy, Palette.amber) }
            }
        } else if t >= 221 {
            let p = Double(t - 221) / 18
            let px0 = Double(tx), py0 = Double(1 + 7)
            let gx = px0 + (Double(landX) - px0) * p
            let gy = py0 + (1 - py0) * p * p + 6 * p * (1 - p)   // up a little, then down
            blit(Self.present, x: Int(gx.rounded()), y: max(1, Int(gy.rounded())), Self.colors)
        }

        // Reins at harness height from the sledge to the lead deer, with bells.
        for col in (tx + 13)...(tx + 59) { px(col, 4 + lift(col), Self.reins) }
        for col in [tx + 16, tx + 27, tx + 38, tx + 49] where !moving || (t / 4 + col) % 3 != 0 {
            px(col, 4 + lift(col), Palette.amber)
        }

        // Four reindeer, lead on the right; the lead's nose glints once they're off again.
        for i in 0..<4 {
            let dx = tx + 17 + i * 11
            let bob = moving && (gait + i) % 2 == 1 ? 1 : 0
            let legs = gait < 0 ? Self.legsStand : ((gait + i) % 2 == 0 ? Self.legsGallop : Self.legsGallop2)
            var colors = Self.colors
            if i == 3, t >= 270, !still, (t / 18) % 2 == 0, t % 18 < 4 { colors["N"] = Palette.amber }
            blit(Self.deerTop + legs, x: dx, y: 1 + bob + lift(dx + 5), colors)
        }

        // Clawd rides (before the sledge, so its front wall hides his legs).
        let sy = 1 + lift(tx + 7)
        let facingYou = still || (t >= 150 && t < 262)
        let waving = still || (t >= 165 && t < 205 && (t / 4) % 2 == 0)
        blit(Self.miniClawd(facingYou: facingYou, wave: waving, sleepy: sleepy && !facingYou),
             x: tx + 3, y: sy + 2, Self.colors)
        if t >= 205 && t < 221 && !still {   // the present rising out of the back
            blit(Self.present, x: tx, y: sy + 3 + min(4, (t - 205) / 3), Self.colors)
        }
        blit(Self.sledge, x: tx, y: sy, Self.colors)
    }
}
