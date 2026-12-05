import AppKit

/// Idle scene: two Clawds settle things with energy blades, filmed like a
/// showdown and told in comic speech bubbles. The blue side wears a hooded
/// traveller's cloak, the red side a dark visor and a short cape; they differ
/// in shape as well as blade colour. The bar's own mascot is the referee: it
/// speaks first (its bubble points out of the stage towards it), then
/// watches from its slot and reacts. A 30 s script:
///   0–2 s     caption ("Duel", or "Rematch · Blue 3 – Red 2")
///   2–3.6 s   the referee, to an empty stage: "Clean fight. No force-push."
///   3.6–5.5 s they walk in and stop at either end of the stage
///   5.5–7 s   close-up on the eyes: hood and narrowed eyes, visor and glint,
///             split by a lightning seam and a "VS" with its own sting
///   7–10 s    the taunt and the reply, each in its own bubble
///   10–11.7 s they close in, blades switching on as they walk
///   11.7–16.5 s two exchanges: lunge, clash with sparks, step back
///   16.5–19 s blades lock in the middle, fizzing; the camera shakes
///   19–30 s   one of five endings, rolled per showing: a draw (blades off,
///             a bow, a heart), a K.O. either way (a freeze-frame, "K.O.",
///             the winner's line, the loser gets up, a bow), or the rare
///             Clawd Max (54 s in all): blue is knocked down, red walks
///             off, blue shakes and can't get up, then the monologue; tokens
///             start floating up around him, he slams a usage-reset button
///             (the real 5-hour bar pulses), the counter hits a billion, he
///             rises gold as CLAWD MAX, chants "CON… TEXT… CAN… NON!" and
///             a beam throws red off the stage. Clawd Max: Special edition is
///             the same fight with two licensed voice clips: red's "Nani?!"
///             as the tokens start rising around blue, and "Omae wa mou
///             shindeiru" over the charge, ending as the beam fires
///             (Resources/Sounds/CREDITS.md).
/// Sounds (when on): the VS sting, ignite, clashes, the hit, the K.O. bell, and for Clawd
/// Max the counter blips, the button, the power-up, the charge and the beam.
/// Reduce motion: the blades crossed mid-stage with a spark.
final class DuelView: SceneView {
    override class var caption: String { "Duel" }
    override class var posterTick: Int { 262 }
    override class var showcaseSeed: UInt64 { 6 }

    enum Ending: Int { case draw, blueKO, redKO, golden, special }
    override class var endings: [String] { ["Draw", "Blue K.O.", "Red K.O.", "Clawd Max", "Clawd Max: Special edition"] }
    private(set) var ending = Ending.draw
    /// Clawd Max, in either cut (the special edition only changes the voices).
    private var isMax: Bool { ending == .golden || ending == .special }
    override var playLength: Int { isMax ? 850 : Self.length }
    /// Who won this showing (nil for a draw), for the running score.
    var winner: Int? {   // 0 blue, 1 red
        switch ending { case .draw: return nil; case .blueKO, .golden, .special: return 0; case .redKO: return 1 }
    }

    override var liveCaption: String {
        let b = context.blueWins, r = context.redWins
        if context.rematch { return b + r > 0 ? "Rematch · Blue \(b) – Red \(r)" : "Rematch" }
        return b + r > 0 ? "Duel · Blue \(b) – Red \(r)" : "Duel"
    }

    private static let clawd = NSColor(srgbRed: 215 / 255, green: 119 / 255, blue: 87 / 255, alpha: 1)
    private static let gold = NSColor(srgbRed: 1.0, green: 0.82, blue: 0.29, alpha: 1)       // #FFD24A
    private static let cloak = NSColor(srgbRed: 0.48, green: 0.33, blue: 0.2, alpha: 1)       // #7A5434
    private static let visor = NSColor(srgbRed: 0.24, green: 0.25, blue: 0.28, alpha: 1)      // #3D4047
    private static let cape = NSColor(srgbRed: 0.36, green: 0.37, blue: 0.41, alpha: 1)       // #5C5E68
    private static let glint = NSColor(srgbRed: 1.0, green: 0.55, blue: 0.5, alpha: 1)
    private static let hilt = NSColor(white: 0.7, alpha: 1)
    static let blueBlade = NSColor(srgbRed: 0.3, green: 0.64, blue: 1.0, alpha: 1)            // #4DA3FF ≈7:1
    static let redBlade = NSColor(srgbRed: 1.0, green: 0.33, blue: 0.29, alpha: 1)            // #FF544A ≈5.6:1

    private static let colors: [Character: NSColor] = [
        "C": clawd, "K": Palette.ink, "H": cloak, "V": visor, "X": cape, "E": glint, "G": gold, "Y": Palette.amber,
    ]

    // MARK: Lines (original; the referee is the bar's mascot)

    private static let refLines = ["Clean fight. No force-push.", "Best of one. Go.", "Keep it under the limit."]
    private static let taunts: [(red: String, blue: String)] = [
        ("You will know merge conflicts.", "I resolve them in my sleep."),
        ("Join me. We deploy on Fridays.", "Never."),
        ("Tabs. Forever.", "Spaces. Always."),
        ("Your tests can't save you.", "They're all green."),
        ("Prepare to be deprecated.", "I'm long-term support."),
        ("Any last commits?", "I have no enemies. Only reviewers."),
        ("I force-push to main.", "Then this ends now."),
    ]
    private static let blueWins = ["Reviewed. Approved. Merged.", "Tests pass. You don't."]
    private static let redWins = ["Reverted.", "Rebased you into history."]
    private static let draws = ["Same team, really.", "Pair programming, then?"]

    /// Where everyone stands: the stand-off at either end, and home (blades' reach).
    private var stageW = 96
    private var rising = false     // Clawd Max: blue halfway up, struggling
    private var hop = 0            // Clawd Max: the victory dance's bounce
    private var flipB = false      // …and its turn to face the other way
    private var standB: Int { 2 }
    private var standR: Int { stageW - 17 }
    private var homeB: Int { stageW / 2 - 21 }
    private var homeR: Int { stageW / 2 + 6 }
    /// Where blue lands and powers up in Clawd Max (thrown back from home).
    private var maxB: Int { max(2, homeB - 12) }

    /// Clawd Max: the token numbers that float up around blue, as
    /// (spawn tick, text). A slow start, then faster and bigger.
    private static let tokenPops: [(Int, String)] = {
        let early = ["+1M", "+3M", "+8M", "+21M", "+55M"].enumerated().map { (440 + $0.offset * 12, $0.element) }
        let late = ["+233M", "+987M", "+4B", "+13B", "+34B", "+89B"].enumerated().map { (512 + $0.offset * 9, $0.element) }
        return early + late
    }()

    override func reset() {
        stageW = max(60, Int(bounds.width / u))
        ending = Ending(rawValue: pickEnding(weights: [30, 25, 25, 10, 10])) ?? .draw
        let ref = context.rematch && context.blueWins + context.redWins > 0
            ? "Rematch. It's \(context.blueWins)–\(context.redWins)."
            : Self.refLines[rng.int(Self.refLines.count)]
        let pair = Self.taunts[rng.int(Self.taunts.count)]
        let blueHead = (x: standB + 12, y: 8), redHead = (x: standR + 2, y: 8)
        cards = [
            (30, 53, .say(ref, x: 0, y: 6)),                                       // the referee, off-stage left
            (86, 106, .impact("VS", Self.gold)),                                   // the breaker between the eyes
            (108, 131, .say(pair.red, x: redHead.x, y: redHead.y, Self.redBlade)),
            (132, 155, .say(pair.blue, x: blueHead.x, y: blueHead.y, Self.blueBlade)),
        ]
        switch ending {
        case .draw:
            cards.append((345, 374, .say(Self.draws[rng.int(2)], x: homeB + 12, y: 8, Self.blueBlade)))
        case .blueKO, .redKO:
            let blue = ending == .blueKO
            cards.append((316, 345, .impact("K.O.", at: blue ? 0.8 : 0.2)))   // over the empty side, not the fighters
            cards.append((346, 375, blue
                ? .say(Self.blueWins[rng.int(2)], x: homeB + 16, y: 8, Self.blueBlade)
                : .say(Self.redWins[rng.int(2)], x: homeR - 2, y: 8, Self.redBlade)))
        case .golden, .special:
            let down = (x: maxB + 8, y: 4), up = (x: maxB + 12, y: 8), red = (x: standR + 2, y: 8)
            cards += [
                (316, 339, .say("Stay down.", x: homeR - 6, y: 8, Self.redBlade)),
                (352, 378, .impact("NOT. DONE. YET.", Self.gold, at: 0.6)),   // red's back is turned
            ]
            cards += [
                (384, 410, .say("My limits can't end like this.", x: down.x, y: down.y, Self.blueBlade)),
                (414, 440, .say("Every dev waiting on a reset is counting on me.", x: down.x, y: down.y, Self.blueBlade)),
                ending == .special
                    ? (444, 470, .say("NANI?!", x: red.x, y: red.y, Self.redBlade))   // the tokens start rising
                    : (446, 474, .say("What's happening? He should be out of tokens!", x: red.x, y: red.y, Self.redBlade)),
            ]
            cards += [
                (530, 556, .say("His tokens… they're still rising!", x: red.x, y: red.y, Self.redBlade)),
                (562, 586, .impact("100,000,000,000 TOKENS", Self.gold, at: 0.68)),
                (588, 612, .say("A HUNDRED BILLION?!", x: red.x, y: red.y, Self.redBlade)),
                (616, 646, .impact("CLAWD MAX", Self.gold, at: 0.62)),
            ]
            // The charge: the classic cut chants the beam's name; the special
            // edition's voice clip (656–699) ends just as the beam fires.
            cards += ending == .special ? [
                (656, 700, .say("You're already out of context.", x: up.x, y: up.y + 2, Self.gold)),
            ] : [
                (652, 663, .say("CON…", x: up.x, y: up.y + 2, Self.gold)),
                (664, 675, .say("TEXT…", x: up.x, y: up.y + 2, Self.gold)),
                (676, 687, .say("CAN…", x: up.x, y: up.y + 2, Self.gold)),
                (688, 700, .say("NON!", x: up.x, y: up.y + 2, Self.gold)),
            ]
            cards += [
                (736, 762, .impact("DEPRECATED.", at: 0.75)),   // red's own threat, returned
                (768, 800, .say("Context cleared.", x: maxB + 12, y: 8, Self.blueBlade)),
            ]
        }
    }

    override func beat(at t: Int) -> SceneBeat? {
        switch t {
        case 82: return .gasp                                         // the close-up
        case 184, 220: return .impact                                 // the clashes
        case 248: return .gasp                                        // the lock
        case 296 where ending != .draw: return .impact                // the knock-out blow
        case 300 where ending == .draw: return .impact                // the blade knocked up
        case 316 where ending == .blueKO || ending == .redKO: return .cheer
        case 345 where ending == .draw: return .cheer
        case 352 where isMax: return .gasp                          // not done yet
        case 380 where isMax: return .gasp                          // he tries to rise
        case 444 where ending == .special: return .gasp            // NANI?!
        case 482 where isMax: return .pulseLimit                    // the reset: the real 5-hour bar lights up
        case 562 where isMax: return .gasp                          // a billion
        case 616 where isMax: return .impact                        // CLAWD MAX
        case 700 where isMax: return .impact                        // the beam
        case 736 where isMax: return .cheer
        default: return nil
        }
    }

    override func sound(at t: Int) -> Sounds.Cue? {
        switch t {
        case 54: return .whoosh
        case 82: return .versus                                   // the close-up and its VS
        case 156: return .ignite
        case 184, 220, 248: return .clash
        case 296 where ending != .draw: return .hit
        case 300 where ending == .draw: return .clash
        case 316 where ending == .blueKO || ending == .redKO: return .ko
        case 344 where isMax: return .heartbeat                     // a pulse while red walks away
        case 352 where isMax: return .gong                          // NOT. DONE. YET.
        case 444 where ending == .special: return .nani           // the tokens start rising
        case 650 where ending == .special: return nil              // the voice is the charge
        case 656 where ending == .special: return .omae           // 2.9 s: it ends as the beam fires
        case 482 where isMax: return .click
        case 500 where isMax, 616 where isMax: return .powerup
        case 650 where isMax: return .charge
        case 700 where isMax: return .beam
        case 712 where isMax: return .hit
        case 736 where isMax: return .ko
        case 768 where isMax: return .sparkle
        case 800 where isMax: return .bells                         // the victory dance
        case _ where isMax && Self.tokenPops.contains { $0.0 == t }: return .blip
        case 345 where ending == .draw: return .sparkle
        default: return nil
        }
    }

    override func camera(at t: Int) -> (shake: Int, dim: CGFloat) {
        var shake = 0
        if (248..<284).contains(t), (t / 2) % 2 == 0 { shake = 1 }                       // the lock
        if ending != .draw, (296..<304).contains(t) { shake = (t / 2) % 2 == 0 ? 2 : -2 }  // the blow
        var dim: CGFloat = 0
        if isMax {
            if (344..<380).contains(t) { dim = 0.35 }                                    // the world holds its breath
            if (616..<646).contains(t), (t / 2) % 2 == 0 { shake = 1 }                    // the transformation
            if (650..<700).contains(t), (t / 3) % 2 == 0 { shake = 1 }                    // charging
            if (700..<726).contains(t) { shake = (t / 2) % 2 == 0 ? 2 : -2; dim = 0.2 }   // the beam
        }
        return (shake, dim)
    }

    // MARK: Art

    /// A Clawd facing right, 15 wide: 13-px body, 1×2 eyes looking ahead,
    /// arms out, four legs. Index 0 is the hat/hood row.
    private static func body(walk: Int, eyesShut: Bool, skin: Character = "C") -> [String] {
        let k: Character = eyesShut ? skin : "K"
        let legs: [String] = walk == 1
            ? ["..C.C.....C.C..", "..C.C.....C.C.."]
            : [".C.C.......C.C.", ".C.C.......C.C."]
        let rows = [
            "...............",
            ".CCCCCCCCCCCCC.",
            ".CCCCC\(k)CCCC\(k)CC.",
            "CCCCCCKCCCCKCCC",
            ".CCCCCCCCCCCCC.",
            ".CCCCCCCCCCCCC.",
        ] + legs
        return skin == "C" ? rows : rows.map { String($0.map { $0 == "C" ? skin : $0 }) }
    }

    /// Knocked flat on its back, legs in the air, eyes shut; 13 × 4.
    private static func lying(cloaked: Bool) -> [String] {
        let trim: Character = cloaked ? "H" : "X"
        return [
            ".C.C.....C.C.",
            "CCCCCCCCCCCCC",
            "CCCCCCCCKCCKC",
            String(repeating: String(trim), count: 13),
        ]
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

    /// Golden mode: the hood is blown back, the body glows gold and the hair
    /// stands up in spikes (two rows above the head).
    private static func golden(walk: Int) -> [String] {
        ["..Y..Y..Y..Y...", ".YGY.YGY.YGYG..", ".GGGGGGGGGGGG.."].map { $0 } + Array(body(walk: walk, eyesShut: false, skin: "G").dropFirst(2))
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

    /// The close-up: each side's eyes fill half the stage, like the shot
    /// before a western showdown. Pushes in by a pixel halfway through.
    private func closeUp(t: Int, stageW: Int) {
        let mid = stageW / 2, k = t - 82, push = k > 12 ? 1 : 0
        let C = Self.clawd
        // Blue: hood across the top, narrowed eyes (3 × 2), calm.
        for x in 0..<(mid - 1) { for y in 0..<12 { px(x, y, y >= 9 - push ? Self.cloak : C) } }
        for x in 0..<(mid - 1) where (x + 2) % 9 == 0 { px(x, 8 - push, Self.cloak) }   // the hood's edge
        let be = [mid / 2 - 9, mid / 2 + 6]
        for ex in be { for dx in 0..<(3 + push) { px(ex + dx, 4, Palette.ink); px(ex + dx, 5, Palette.ink) } }
        // Red: the visor band across the eyes, the glints flaring once.
        for x in (mid + 1)..<stageW { for y in 0..<12 { px(x, y, (3 - push...7 + push).contains(y) ? Self.visor : C) } }
        let flare = (14..<18).contains(k)
        for ex in [mid + mid / 2 - 8, mid + mid / 2 + 6] {
            for dx in 0..<(3 + push) { px(ex + dx, 5, flare ? .white : Self.glint) }
        }
        if flare { px(be[1] + 12, 9, .white) }   // a sparkle off the visor
        // The breaker: a jagged lightning seam between the two halves (the
        // "VS" card sits on it).
        for y in 0..<12 {
            let dx = [0, 1, 1, 0, -1, -1][y % 6]
            px(mid - 1 + dx, y, .white)
            px(mid + dx, y, Self.gold)
        }
    }

    // MARK: Script

    override func drawScene(t: Int, stageW: Int, still: Bool) {
        if !still, (82..<108).contains(t) { closeUp(t: t, stageW: stageW); return }
        self.stageW = stageW
        let mid = stageW / 2
        // Floor: a dim line so they stand on something.
        for x in 0..<stageW { px(x, 0, NSColor(white: 1, alpha: 0.18)) }

        var bx = homeB, rx = homeR
        var bPose = Blade.up, rPose = Blade.up
        var len = 5, walk = 0, bDy = 0, rDy = 0
        var faceR = -1                                   // the red side faces left until the end
        var shut = false, sparks = false, heart: Int? = nil
        var bDown = false, rDown = false, gold = false, aura = false
        rising = false; hop = 0; flipB = false

        switch t {
        case ..<30:
            bx = -20; rx = stageW + 5
        case 30..<54:                                    // the referee speaks to an empty stage
            bx = -20; rx = stageW + 5
        case 54..<82:                                    // walk in to the stand-off
            let p = Double(t - 54) / 28
            bx = Int(Double(-16) + Double(standB + 16) * p)
            rx = Int(Double(stageW) - Double(stageW - standR) * p)
            walk = (t / 3) % 2; len = 0; bPose = .off; rPose = .off
        case 82..<156:                                   // the stand-off: words first
            bx = standB; rx = standR
            len = 0; bPose = .off; rPose = .off
        case 156..<176:                                  // close in, blades switching on
            let p = Double(t - 156) / 20
            bx = Int(Double(standB) + Double(homeB - standB) * p)
            rx = Int(Double(standR) + Double(homeR - standR) * p)
            walk = (t / 2) % 2
            len = min(5, (t - 156) / 3)
        case 176..<248:
            let k = (t - 176) % 36, blueAttacks = (t - 176) / 36 == 0
            let step = k < 8 ? k / 3 : (k < 14 ? 3 : (k < 22 ? max(0, 3 - (k - 14) / 3) : 0))
            if k < 22 {
                if blueAttacks { bx += step; bPose = .forward; rPose = .diagonal }
                else { rx -= step; rPose = .forward; bPose = .diagonal }
                sparks = (8..<14).contains(k)
            }
        case 248..<284:
            bx += 2; rx -= 2; bPose = .diagonal; rPose = .diagonal; sparks = t % 3 != 0
        default:
            switch ending {
            case .draw: drawEnding(t, &bx, &rx, &bPose, &rPose, &len, &walk, &bDy, &rDy, &faceR, &shut, &sparks, &heart)
            case .golden where t >= 340, .special where t >= 340:
                maxEnding(t, stageW, still, &bx, &rx, &bPose, &rPose, &len, &walk, &shut, &bDown, &rDown, &gold, &aura)
            case .blueKO, .redKO, .golden, .special:
                koEnding(t, stageW, &bx, &rx, &bPose, &rPose, &len, &walk, &shut, &heart, &bDown, &rDown, &gold, &aura, &sparks)
            }
        }

        // Golden aura behind blue: a soft ring that breathes (2 per second, well under the flash limit).
        if aura && !still {
            let a: CGFloat = (t / 4) % 2 == 0 ? 0.55 : 0.3
            for (dx, dy) in [(-1, 2), (-1, 5), (-2, 8), (15, 2), (15, 5), (16, 8), (3, 12), (7, 12), (11, 12), (0, 10), (14, 10)] {
                px(bx + dx, dy + bDy, Self.gold.withAlphaComponent(a))
            }
            for x in (bx - 2)...(bx + 16) where (x + t / 2) % 3 == 0 { px(x, 1, Self.gold.withAlphaComponent(0.4)) }
        }

        // Bodies (the red side is mirrored to face left until they leave together).
        if bDown { blit(Self.lying(cloaked: true), x: bx, y: 1, Self.colors) }
        else if rising { blit(Self.dressed(Self.body(walk: 0, eyesShut: true), cloaked: true), x: bx, y: -2, Self.colors) }
        else if gold { blit(Self.golden(walk: walk), x: bx, y: 1 + bDy, Self.colors) }
        else {
            var b = Self.dressed(Self.body(walk: walk, eyesShut: shut), cloaked: true)
            if flipB { b = Self.mirrored(b) }
            blit(b, x: bx, y: 1 + bDy + hop, Self.colors)
        }
        if rDown {
            blit(Self.mirrored(Self.lying(cloaked: false)), x: rx + 2, y: 1, Self.colors)
        } else {
            var red = Self.dressed(Self.body(walk: walk, eyesShut: shut), cloaked: false)
            if faceR < 0 { red = Self.mirrored(red) }
            blit(red, x: rx, y: 1 + rDy, Self.colors)
        }

        // Blades: blue in the right hand, red in its left (facing us, the front one).
        if (t >= 156 && len > 0) || t >= 176 || still {
            if !bDown && !rising { blade(bPose, hx: bx + 14, dir: 1, length: len, color: gold ? Self.gold : Self.blueBlade) }
            if !rDown { blade(rPose, hx: faceR < 0 ? rx : rx + 14, dir: faceR, length: len, color: Self.redBlade) }
        }
        if sparks {
            let cx = (bx + 14 + rx) / 2
            let pts = still ? [(0, 9), (1, 10), (-1, 8)] : [(0, 8 + t % 3), (1 - t % 3, 9), (-1, 10 - t % 2)]
            for (dx, dy) in pts { px(cx + dx, dy, t % 2 == 0 ? .white : Palette.amber) }
        }
        if isMax, t >= 340, !still { maxEffects(t, bx: bx, rx: rx, stageW: stageW) }
        if let h = heart, !still {
            let y = 9 + min(1, h / 18)
            for (dx, dy) in [(-1, 1), (1, 1), (-1, 0), (0, 0), (1, 0), (0, -1)] {
                px(mid + dx, y + dy, Palette.candyPink.withAlphaComponent(h > 36 ? 0.5 : 1))
            }
        }
    }

    /// The friendly ending: red's blade knocked up, both switch off, a hop,
    /// a bow, the card, a heart, and they walk off together.
    private func drawEnding(_ t: Int, _ bx: inout Int, _ rx: inout Int, _ bPose: inout Blade, _ rPose: inout Blade,
                            _ len: inout Int, _ walk: inout Int, _ bDy: inout Int, _ rDy: inout Int, _ faceR: inout Int,
                            _ shut: inout Bool, _ sparks: inout Bool, _ heart: inout Int?) {
        switch t {
        case ..<300: rx += min(2, (t - 284) / 4); rPose = .knocked; sparks = t < 288
        case 300..<315: len = max(0, 5 - (t - 300) / 3); if len == 0 { bPose = .off; rPose = .off }
        case 315..<375:
            bPose = .off; rPose = .off
            let k = t - 315
            if k < 15 { bDy = (4...10).contains(k) ? 1 : 0; rDy = bDy }   // a hop
            else if k < 40 { shut = true; bDy = -1; rDy = -1 }              // the bow
        default:
            bPose = .off; rPose = .off; faceR = 1
            heart = t - 375
            if t >= 385 { let s = (t - 385) / 2; bx += s; rx += s; walk = (t / 3) % 2 }
        }
    }

    /// The K.O. endings. Blue K.O. and red K.O. mirror each other; Golden
    /// mode starts as a red K.O. and turns around.
    private func koEnding(_ t: Int, _ stageW: Int, _ bx: inout Int, _ rx: inout Int, _ bPose: inout Blade, _ rPose: inout Blade,
                          _ len: inout Int, _ walk: inout Int, _ shut: inout Bool, _ heart: inout Int?,
                          _ bDown: inout Bool, _ rDown: inout Bool, _ gold: inout Bool, _ aura: inout Bool, _ sparks: inout Bool) {
        let blueStrikes = ending == .blueKO
        // The blow: a wind-up (step back), then a lunge at 296 and a frozen moment.
        let f = (306..<316).contains(t) ? 306 : t            // freeze-frame on the impact
        if f < 296 {
            if blueStrikes { bx -= (f - 284) / 4 } else { rx += (f - 284) / 4 }
            if blueStrikes { bPose = .diagonal } else { rPose = .diagonal }
            return
        } else if !isMax || f < 340 {
            let fly = min(8, (f - 296))                      // the loser is thrown back…
            if blueStrikes { bx += 4; bPose = .forward; rx += fly; rDown = f >= 300 }
            else { rx -= 4; rPose = .forward; bx -= fly; bDown = f >= 300 }
            sparks = f < 300
            if !isMax, f >= 390 {                 // …gets up, and they make peace
                if blueStrikes { rDown = false } else { bDown = false }
                len = max(0, 5 - (f - 390) / 2)
                if len == 0 { bPose = .off; rPose = .off }
                if f >= 406 { shut = f < 430; heart = f - 406 }
            }
            return
        }
    }

    /// Clawd Max, from 340: red walks off, blue struggles, the monologue,
    /// the reset, the billion, the transformation, the chant and the beam.
    private func maxEnding(_ t: Int, _ stageW: Int, _ still: Bool, _ bx: inout Int, _ rx: inout Int,
                           _ bPose: inout Blade, _ rPose: inout Blade, _ len: inout Int, _ walk: inout Int,
                           _ shut: inout Bool, _ bDown: inout Bool, _ rDown: inout Bool, _ gold: inout Bool, _ aura: inout Bool) {
        bx = maxB; rPose = .off; bPose = .up
        // Red strolls back to its end, blade off, still facing him.
        let from = homeR - 4
        if t < 380 { rx = from + (standR - from) * (t - 340) / 40; walk = (t / 3) % 2 } else { rx = standR }
        if t >= 562 && t < 612 { rx = standR + ((t / 3) % 2) }            // a billion: red flinches
        if t < 500 {
            // Down, trembling; one failed try to get up (380–400), then the words.
            bDown = true
            if !still, t % 4 < 2, t >= 360 { bx += 1 }
            if (380..<400).contains(t) { bDown = false; rising = true; if t % 6 < 3 { bx += 1 } }
            len = 0
            return
        }
        // 500: up again. 616: CLAWD MAX (gold, spiky hair, aura).
        aura = t >= 500
        gold = t >= 616 && t < 760
        shut = t >= 760 && t < 770
        bPose = t >= 650 && t < 726 ? .off : .up                           // hands free for the charge
        len = t < 760 ? 5 : max(0, 5 - (t - 760) / 2)
        if len == 0 { bPose = .off }
        if t >= 712 { rDown = true; rx = standR + min(stageW, (t - 712) * 3) }   // thrown clean off the stage
        // 800: back to normal, a short victory dance: hop, shuffle, turn.
        if t >= 800, !still {
            let k = t - 800
            hop = (k / 4) % 2; walk = (k / 2) % 2; flipB = (k / 12) % 2 == 1
            bx += [0, 1, 2, 1][(k / 6) % 4]
            aura = false
        }
    }

    /// A small amber badge with dark text, centred on `centerX` (sprite pixels).
    private func badge(_ text: String, centerX: CGFloat, y: CGFloat) {
        let font = NSFont.systemFont(ofSize: 2.3 * u, weight: .heavy)
        let s = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: Palette.ink])
        let size = s.size()
        let r = NSRect(x: (centerX * u - size.width / 2 - 0.6 * u).rounded(), y: (y * u).rounded(),
                       width: (size.width + 1.2 * u).rounded(), height: (size.height + 0.2 * u).rounded())
        Palette.amber.setFill()
        NSBezierPath(roundedRect: r, xRadius: 0.8 * u, yRadius: 0.8 * u).fill()
        s.draw(at: NSPoint(x: r.midX - size.width / 2, y: r.minY + 0.1 * u))
    }

    /// Clawd Max effects drawn over the stage: floating token counts, the
    /// reset button, the charge between his hands and the beam.
    private func maxEffects(_ t: Int, bx: Int, rx: Int, stageW: Int) {
        // Token numbers drift up beside him and fade (each lives 22 ticks),
        // taking turns left and right so two never sit on top of each other;
        // the right side steps past the reset button while it's out.
        for (i, (start, text)) in Self.tokenPops.enumerated() where (start..<start + 22).contains(t) {
            let k = t - start
            let right = bx + ((468..<530).contains(t) ? 30 : 18)
            let x = CGFloat(i % 2 == 0 ? bx - 15 : right), y = CGFloat(1 + k / 4)
            label(text, x: x, y: y, color: Self.gold.withAlphaComponent(k > 15 ? 0.5 : 1), size: i >= 5 ? 3.0 : 2.6)
        }
        // The usage-reset button, beside him: a grey base, a red dome and an
        // amber "LIMIT RESET" badge over it; a green ↻ once pressed.
        if (468..<530).contains(t) {
            let x = bx + 17, pressed = t >= 482 && t < 492
            for dx in 0..<5 { px(x + dx, 1, Palette.secondary) }
            for dx in 1..<4 { px(x + dx, 2, Palette.red); if !pressed { px(x + dx, 3, Palette.red) } }
            badge("LIMIT RESET", centerX: CGFloat(x) + 2.5, y: 5)
            if t >= 482 && t < 500 { label("↻", x: CGFloat(x) + 1.2, y: 8.6, color: Palette.green, size: 3.2) }
        }
        // The dance: a note bobbing over his head.
        if t >= 800, (t / 6) % 2 == 0 { label("♪", x: CGFloat(bx + 6 + ((t / 12) % 2) * 3), y: 9.5, color: Self.blueBlade, size: 3.4) }
        // The charge: a ball of light growing in his hands, breathing slowly.
        if (650..<700).contains(t) {
            let r = 1 + (t - 650) / 18, cx = bx + 16, cy = 5
            for dx in -r...r { for dy in -r...r where dx * dx + dy * dy <= r * r {
                px(cx + dx, cy + dy, dx == 0 && dy == 0 ? .white : Self.gold.withAlphaComponent((t / 5) % 2 == 0 ? 0.95 : 0.75))
            } }
        }
        // The beam: thick gold with a white core, from his hands to the edge.
        if (700..<730).contains(t) {
            let grow = min(stageW, (t - 700) * 12), x0 = bx + 15
            for x in x0..<min(stageW, x0 + grow) {
                for y in 3...7 { px(x, y, y == 5 ? .white : Self.gold.withAlphaComponent(y == 3 || y == 7 ? 0.6 : 1)) }
            }
        }
    }
}
