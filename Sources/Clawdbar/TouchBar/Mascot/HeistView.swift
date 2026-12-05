import AppKit

/// Idle scene, "The Cookie Job": Clawd in an eye mask creeps past a laser
/// grid and a patrolling guard robot to lift one cookie from a jar. A 30 s
/// script that loops:
///   0–2 s    "The heist" caption (late at night: "Midnight heist"); the set:
///            moon, two laser beams, the jar on its pedestal, the guard on patrol
///   2–4 s    card: "The plan: one cookie. No alarms."
///   4–7 s    Clawd tiptoes in, puffing
///   7–10 s   the guard's torch sweeps out and nearly finds him: he freezes, "!"
///   10–13 s  he crouches and shuffles under the lasers to the pedestal
///   13–15 s  reaches up, lifts the cookie (sparkle); card "Got it."
///   17–30 s  one of three endings, picked per play:
///            getaway (55%): the guard dozes, Clawd runs off the right edge
///              (behind the limit bars), "Clean getaway.", crumbs, a puzzled guard
///            caught (35%): he stands into a beam, the alarm trips, the torch
///              lands on him; "Halt." / "…half each?"; they share it, a heart
///            fortune (10%): the cookie cracks open: "Fortune: 'Write tests.'",
///              a shrug, and he slips away
/// Reduce motion: Clawd crouched under the lasers, the torch cone just short of him.
final class HeistView: SceneView {
    override class var caption: String { "The heist" }
    override var liveCaption: String { context.night ? "Midnight heist" : Self.caption }
    override class var posterTick: Int { 180 }
    override class var showcaseSeed: UInt64 { 3 }
    override class var endings: [String] { ["Getaway", "Caught", "Fortune"] }

    enum Ending { case getaway, caught, fortune }
    private(set) var ending = Ending.getaway
    /// The stage width the script last drew at, so beats can follow the run.
    private var stageW = 96

    override func reset() {
        ending = [Ending.getaway, .caught, .fortune][pickEnding(weights: [55, 35, 10])]
        let coral = Self.clawd
        let off = max(0, (max(60, Int(bounds.width / u)) - 96) / 2)
        cards = [
            (30, 58, .narrate("The plan: one cookie. No alarms.")),
            (225, 249, .say("Got it.", x: 51 + off, y: 7, coral)),
        ]
        switch ending {
        case .getaway:
            cards.append((318, 346, .narrate("Clean getaway.")))
        case .caught:
            cards.append((285, 313, .say("Halt.", x: 58 + off, y: 9, Palette.amber)))
            cards.append((318, 348, .say("…half each?", x: 48 + off, y: 7, coral)))
        case .fortune:
            cards.append((280, 312, .narrate("Fortune: “Write tests.”")))
        }
    }

    // MARK: Art

    private static let clawd = NSColor(srgbRed: 215 / 255, green: 119 / 255, blue: 87 / 255, alpha: 1)
    private static let mask = NSColor(white: 0.13, alpha: 1)
    private static let steel = NSColor(srgbRed: 0.56, green: 0.57, blue: 0.6, alpha: 1)      // #8F9199 ≈6.6:1
    private static let lens = NSColor(srgbRed: 0.35, green: 0.82, blue: 0.9, alpha: 1)       // #59D1E6
    private static let stone = NSColor(white: 0.45, alpha: 1)                                // #737373 ≈4.2:1
    private static let glass = NSColor(srgbRed: 0.66, green: 0.78, blue: 0.84, alpha: 1)     // #A8C7D6
    private static let cookie = NSColor(srgbRed: 0.8, green: 0.55, blue: 0.29, alpha: 1)     // #CC8C4A ≈7:1
    private static let chip = NSColor(srgbRed: 0.36, green: 0.22, blue: 0.12, alpha: 1)
    private static let moon = NSColor(srgbRed: 0.95, green: 0.9, blue: 0.7, alpha: 1)
    private static let laser = NSColor(srgbRed: 1.0, green: 0.33, blue: 0.29, alpha: 1)      // #FF544A ≈5.6:1

    private static let colors: [Character: NSColor] = [
        "C": clawd, "K": Palette.ink, "M": mask, "W": .white,
        "G": steel, "E": lens, "A": steel, "L": Palette.red, "S": Palette.ink,
    ]

    /// Clawd facing right, 15 wide, in an eye mask (white eyes in a dark band,
    /// tied at the back). Standing: two rows of legs; crouched: one, bent.
    private static func thief(walk: Int, crouch: Bool, arms: Bool = false) -> [String] {
        let legs: [String]
        if crouch {
            legs = [walk == 1 ? "..CC......CC..." : ".CC......CC...."]
        } else {
            legs = walk == 1
                ? ["..C.C.....C.C..", "..C.C.....C.C.."]
                : [".C.C.......C.C.", ".C.C.......C.C."]
        }
        return [
            arms ? "C.............C" : "...............",
            ".CCCCCCCCCCCCC.",
            "MMMMMMWMMMMWMMC",
            (arms ? "." : "C") + "CCCCCCCCCCCCC" + (arms ? "." : "C"),
            ".CCCCCCCCCCCCC.",
            ".CCCCCCCCCCCCC.",
        ] + legs
    }

    /// The guard robot facing left, 7 × 9: antenna light, one lens, legs.
    private static func guardBot(asleep: Bool, step: Int) -> [String] {
        [
            "...L...",
            "...A...",
            ".GGGGG.",
            asleep ? ".SSGGG." : ".EGGGG.",
            ".GGGGG.",
            "..GGG..",
            ".GGGGG.",
            step == 1 ? "..G.G.." : ".G...G.",
            step == 1 ? "..G.G.." : ".G...G.",
        ]
    }

    // MARK: Script

    private func ease(_ a: Double, _ b: Double, _ p: Double) -> Int {
        Int((a + (b - a) * min(1, max(0, p))).rounded())
    }

    /// Where Clawd is, how he stands and what he's doing at tick t.
    private func thiefPose(_ t: Int, off: Int) -> (x: Int, crouch: Bool, walk: Int, frozen: Bool) {
        let walk = (t / 4) % 2
        switch t {
        case ..<60: return (-20, false, 0, false)
        case 60..<112: return (ease(-16, 24, Double(t - 60) / 52) + off, false, walk, false)
        case 112..<145: return (24 + off, false, 0, true)
        case 145..<200: return (ease(24, 38, Double(t - 145) / 55) + off, true, walk, false)
        case 200..<252: return (38 + off, true, 0, false)
        default: break
        }
        switch ending {
        case .getaway:
            if t < 262 { return (ease(38, 46, Double(t - 252) / 10) + off, true, walk, false) }
            return (ease(46, Double(stageW + 4 - off), Double(t - 262) / 48) + off, false, (t / 2) % 2, false)
        case .caught:
            return (38 + off, t < 254, 0, false)
        case .fortune:
            if t < 345 { return (38 + off, true, 0, false) }
            if t < 360 { return (ease(38, 46, Double(t - 345) / 15) + off, true, walk, false) }
            return (ease(46, Double(stageW + 4 - off), Double(t - 360) / 60) + off, false, walk, false)
        }
    }

    /// Guard: x of its left edge, facing (-1 left, +1 right), torch length, asleep.
    private func guardPose(_ t: Int, off: Int, still: Bool) -> (x: Int, dir: Int, torch: Int, asleep: Bool, moving: Bool) {
        if still { return (64 + off, -1, 26, false, false) }
        switch t {
        case ..<60: return (ease(86, 64, Double(t) / 60) + off, -1, 10, false, true)
        case 60..<90: return (ease(64, 86, Double(t - 60) / 30) + off, 1, 10, false, true)
        case 90..<96: return (86 + off, -1, 8, false, false)
        case 96..<118: return (ease(86, 64, Double(t - 96) / 22) + off, -1, 12, false, true)
        case 118..<140:   // the sweep: out to 28 px, just short of Clawd, and back
            let k = t - 118
            return (64 + off, -1, 12 + min(16, k * 2, (22 - k) * 2), false, false)
        case 140..<170: return (ease(64, 82, Double(t - 140) / 30) + off, 1, 10, false, true)
        case 170..<250: return (82 + off, 1, 10, false, false)
        default: break
        }
        switch ending {
        case .getaway:
            return (82 + off, 1, 0, t < 360, false)
        case .fortune:
            return (82 + off, 1, 0, true, false)
        case .caught:
            if t < 258 { return (82 + off, 1, 10, false, false) }
            if t < 275 { return (ease(82, 58, Double(t - 258) / 17) + off, -1, 16, false, true) }
            return (58 + off, -1, t < 352 ? 16 : 0, false, false)
        }
    }

    private var getawayExitTick: Int {
        // The run from x 46 to the edge takes ticks 262–310; he's behind the bars at stageW - 8.
        let off = max(0, (stageW - 96) / 2)
        let p = Double(stageW - 8 - off - 46) / Double(stageW + 4 - off - 46)
        return 262 + Int((p * 48).rounded())
    }

    override func beat(at t: Int) -> SceneBeat? {
        if t == 124 { return .gasp }
        switch ending {
        case .getaway:
            if t == getawayExitTick { return .pulseLimit }
            if t == 318 { return .cheer }
        case .caught:
            if t == 255 { return .impact }
        case .fortune:
            if t == 270 { return .gasp }
        }
        return nil
    }

    override func sound(at t: Int) -> Sounds.Cue? {
        switch t {
        case 124: return .whoosh                      // the torch swings close
        case 210: return .sparkle                     // the cookie
        case 255 where ending == .caught: return .alarm
        case 300 where ending == .getaway: return .whoosh
        case 318 where ending == .getaway: return .sparkle
        case 262 where ending == .fortune: return .hit
        default: return nil
        }
    }

    override func camera(at t: Int) -> (shake: Int, dim: CGFloat) {
        if ending == .caught, (255..<263).contains(t) { return (t % 2 == 0 ? 1 : -1, 0.08) }
        return (0, 0.08)   // a touch of night
    }

    private func drawTorch(_ bot: (x: Int, dir: Int, torch: Int, asleep: Bool, moving: Bool)) {
        guard bot.torch > 0 else { return }
        let eyeX = bot.dir < 0 ? bot.x : bot.x + 6
        for d in 1...bot.torch {
            let mid = 6.0 - 5.0 * Double(d) / Double(bot.torch)
            let half = 0.5 + 2.5 * Double(d) / Double(bot.torch)
            for y in max(1, Int((mid - half).rounded()))...min(9, Int((mid + half).rounded())) {
                px(eyeX + bot.dir * d, y, Palette.amber.withAlphaComponent(0.27))
            }
        }
    }

    override func drawScene(t: Int, stageW: Int, still: Bool) {
        self.stageW = stageW
        let off = max(0, (stageW - 96) / 2)
        let l1 = 40 + off, l2 = 45 + off, ped = 54 + off

        // Night sky: a crescent moon and a few stars.
        for (x, y) in [(3, 11), (4, 11), (2, 10), (2, 9), (3, 8), (4, 8)] { px(x, y, Self.moon) }
        for (x, y) in [(12, 10), (27, 11), (33, 9)] where still || (t / 20 + x) % 5 != 0 {
            px(x + off / 2, y, NSColor.white.withAlphaComponent(0.6))
        }
        // Floor.
        for x in 0..<stageW { px(x, 0, NSColor(white: 1, alpha: 0.18)) }

        let thief = still ? (x: 34 + off, crouch: true, walk: 0, frozen: false) : thiefPose(t, off: off)
        let bot = guardPose(t, off: off, still: still)
        let grabbed = !still && t >= 205
        let caught = ending == .caught && !still
        let alarm = caught && (255..<352).contains(t)
        let lasersOn = !(caught && t >= 352)

        // The torch: a dim cone from the lens down to the floor (over Clawd
        // once it has found him).
        let spotlit = caught && t >= 275
        if !spotlit { drawTorch(bot) }

        // Pedestal and jar (the cookie inside until he lifts it).
        for y in 1...3 { for x in ped..<(ped + 3) { px(x, y, Self.stone) } }
        for x in (ped - 1)...(ped + 3) { px(x, 4, Self.glass) }
        for y in 5...6 { px(ped - 1, y, Self.glass); px(ped + 3, y, Self.glass) }
        for x in ped...(ped + 2) { px(x, 7, Self.glass) }
        func cookie(_ x: Int, _ y: Int) {
            px(x, y, Self.cookie); px(x + 1, y, Self.cookie); px(x, y + 1, Self.cookie); px(x + 1, y + 1, Self.chip)
        }
        if !grabbed { cookie(ped, 5) }

        // The guard (drawn before Clawd, so he passes in front of it).
        var rows = Self.guardBot(asleep: bot.asleep, step: bot.moving ? (t / 3) % 2 : 0)
        if bot.dir > 0 { rows = Self.mirrored(rows) }
        var gColors = Self.colors
        if !alarm, still || (t / 10) % 2 == 0 { gColors["L"] = Palette.red } else if !alarm { gColors["L"] = Self.steel }
        blit(rows, x: bot.x, y: 1, gColors)
        if bot.asleep, !still {   // dozing: little z's drift up
            let p = (t / 8) % 3
            px(bot.x + 6, 10 + min(1, p), Palette.secondary)
            if p > 0 { px(bot.x + 7, 11, Palette.secondary) }
        }
        if ending == .getaway, !still, (380..<440).contains(t) {   // "?" at the empty jar
            for (x, y) in [(0, 11), (1, 11), (2, 10), (1, 9), (1, 7)] { px(bot.x - 4 + x, y, Palette.amber) }
        }

        // Clawd.
        let reaching = !still && (200..<215).contains(t)
        let shrug = ending == .fortune && !still && (318..<345).contains(t) && (t / 6) % 2 == 0
        let sprite = Self.thief(walk: thief.walk, crouch: thief.crouch, arms: shrug)
        blit(sprite, x: thief.x, y: 1, Self.colors)
        let handY = thief.crouch ? 4 : 5
        if !still, t >= 60, !thief.crouch || thief.walk == 1, (t / 4) % 2 == 0, t < 200 || thief.x < stageW {   // tiptoe puffs
            px(thief.x - 1, 1, Palette.secondary.withAlphaComponent(0.7))
        }
        if thief.frozen, (118..<142).contains(t) {   // "!"
            for y in [11, 10] { px(thief.x + 7, y, Palette.amber) }
            px(thief.x + 7, 8, Palette.amber)
        }
        if caught, (256..<272).contains(t) {
            for y in [11, 10] { px(thief.x + 7, y, Palette.amber) }
            px(thief.x + 7, 8, Palette.amber)
        }
        if reaching {   // an arm up to the jar's mouth
            for (dx, dy) in [(15, 5), (16, 6), (17, 7)] { px(thief.x + dx, dy, Self.clawd) }
        }

        // The cookie on its way: out of the jar, into his hand.
        if !still, (205..<222).contains(t) {
            let k = t - 205
            let y = k < 8 ? 5 + min(3, k / 2) : max(handY, 8 - (k - 8) / 3)
            let x = k < 8 ? ped : ped - (k - 8) / 4
            cookie(x, y)
            if (215..<222).contains(t), (t / 4) % 2 == 0 {
                for (dx, dy) in [(-2, 1), (3, 2), (1, 3)] { px(x + dx, min(11, y + dy), Palette.amber) }
            }
        }
        let holding = !still && t >= 222 && thief.x < stageW
        if still {
            // (Poster: the cookie's still in the jar.)
        } else if holding {
            switch ending {
            case .getaway:
                cookie(thief.x + 15, handY)
            case .caught:
                if t < 352 { cookie(thief.x + 15, handY) }
                else {   // half each
                    px(thief.x + 15, handY, Self.cookie); px(thief.x + 15, handY + 1, Self.chip)
                    px(bot.x - 1, 5, Self.cookie); px(bot.x - 1, 6, Self.cookie)
                }
            case .fortune:
                if t < 262 { cookie(thief.x + 15, handY) }
                else if t < 345 {   // cracked open, the slip of paper out
                    px(thief.x + 15, handY, Self.cookie); px(thief.x + 15, handY + 1, Self.chip)
                    px(thief.x + 18, handY, Self.cookie); px(thief.x + 18, handY + 1, Self.cookie)
                    px(thief.x + 16, handY + 1, .white); px(thief.x + 17, handY + 1, .white)
                }
            }
        }

        // Crumbs on the getaway path.
        if ending == .getaway, !still, t >= 270 {
            for x in stride(from: ped + 6, to: min(stageW, thief.x + 2), by: 7) { px(x, 1, Self.cookie.withAlphaComponent(0.8)) }
        }

        if spotlit { drawTorch(bot) }

        // Lasers last, from emitters on the ceiling down to row 7: low enough
        // that standing trips them, high enough to crouch under.
        if lasersOn {
            for lx in [l1, l2] {
                px(lx, 11, Self.steel)
                for y in 7...10 {
                    let bright = still || (y + t / 10) % 2 == 0
                    px(lx, y, Self.laser.withAlphaComponent(bright ? 1 : 0.6))
                }
                if caught, (254..<262).contains(t), lx >= thief.x, lx <= thief.x + 14 { px(lx, 7, .white) }
            }
        }

        // The alarm: an amber lamp over the jar, on and off about once a second.
        if alarm, (t / 8) % 2 == 0 {
            for x in (ped)...(ped + 2) { px(x, 11, Palette.amber) }
            px(ped + 1, 10, Palette.amber)
        }

        // Shared at last: a heart floats up between them.
        if caught, t >= 360 {
            let y = 8 + min(2, (t - 360) / 20)
            let cx = (thief.x + 15 + bot.x) / 2
            for (dx, dy) in [(-1, 1), (1, 1), (-1, 0), (0, 0), (1, 0), (0, -1)] {
                px(cx + dx, y + dy, Palette.candyPink.withAlphaComponent(t > 420 ? 0.5 : 1))
            }
        }
    }
}
