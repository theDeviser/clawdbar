import AppKit

/// While Claude works: Clawd's side project. Claude works on yours; beside
/// it, a small Clawd builds a little town, one block for every real tool
/// call (stone walls, a door, a window, the roof row by row, a chimney, then
/// a tree, a lamp, a fence, the next cabin…). The town is kept between tasks
/// (one number on this Mac), so it grows as you work together.
///
/// Clawd mirrors what Claude is doing: a hammer while it edits files or runs
/// commands, a blueprint while it reads or searches, "…" while it thinks.
/// Now and then the finished cabins throw a party (windows glowing in turn,
/// music notes from the roofs) while Clawd keeps working: "In this town,
/// everyone parties…" "…and I lay bricks. Huss huss huss." (with the sound).
/// When Claude finishes, the windows light up, Clawd turns to you and waves,
/// "Your turn!", and the bar hands back to the status (and the done chime).
/// A permission request cuts straight to the buttons. Silent and calm: slow
/// clouds, smoke from finished chimneys, stars at night, nothing flashes.
///
/// On the bar it plays between the status text (cut to a fixed width) and
/// the task's timer, and runs as long as the task. Clawd walks in from the
/// right. Elsewhere (the website, previews, "Try a cutscene") it plays a
/// 30 s made-up task:
///   0–4 s    caption; Clawd walks in and reads the blueprint
///   4–10 s   building, a block every half second; the town parties
///   10–13 s  Claude thinks, and so does Clawd ("…")
///   13–24 s  building again, up to the roof and chimney
///   24–30 s  done: lights on, Clawd waves, "Your turn!"
/// Reduce motion: the town as it stands, Clawd facing you.
final class SideProjectView: SceneView {
    enum Job { case reading, building, thinking }

    override class var caption: String { "Clawd's side project" }
    override class var posterTick: Int { 250 }

    /// On the bar, driven by Claude; otherwise the 30 s demo.
    var live = false
    /// What Claude is doing (live).
    var job: Job = .thinking
    /// Claude finished: every block owed goes up, the lights come on, Clawd
    /// waves (live). The bar ends the scene `finaleLength` ticks later.
    func finish() {
        guard live, finaleAt == nil else { return }
        built += owed; Self.consumed += owed; lastPlaced = nil
        Self.saved = built
        finaleAt = tick
    }
    static let finaleLength = 45

    override var playLength: Int { live ? 1_000_000_000 : Self.length }

    // Live state. Every tool call earns a block (ActivityTracker counts
    // them); `consumed` is how many of those are in the town, shared by every
    // copy of this view, since the bar rebuilds its views when settings change.
    private var built = 0
    private static var consumed = 0
    private var owed: Int { live ? max(0, ActivityTracker.toolCalls - Self.consumed) : 0 }
    private var lastPlaced: Int?
    private var finaleAt: Int?
    private static var saved: Int {
        get { UserDefaults.standard.integer(forKey: "sideProjectBlocks") }
        set { UserDefaults.standard.set(newValue, forKey: "sideProjectBlocks") }
    }

    // The demo: a cabin, a tree and a lamp stand; the next cabin goes up.
    private static let demoStart = 30 + 4 + 2
    private static let demoFinale = 360
    private static let demoPlacements: [Int] =
        Array(stride(from: 70, through: 146, by: 7)) + Array(stride(from: 204, through: 312, by: 6))   // the cabin's 30

    override func reset() {
        cards = []
        guard live else {
            // The demo's speech, where Clawd stands: by the new cabin for the
            // party, on the next plot for the finale.
            stageWidth = max(40, Int(bounds.width / u))
            func at(_ b: Int) -> Int { let l = layout(built: b); return l.site - l.offset + 4 }
            let s = Self.demoParty, f = Self.demoFinale, end = Self.demoStart + Self.demoPlacements.count
            cards = Self.partyCards(s, x: at(Self.demoStart)) + [(f + 6, f + 84, .say("Your turn!", x: at(end), y: 6, Self.clawd))]
            return
        }
        built = Self.saved
        // Blocks earned while the scene was off go up at once, but for a few,
        // so you see it build.
        if owed > 3 { let n = owed - 3; built += n; Self.consumed += n; Self.saved = built }
        lastPlaced = nil; finaleAt = nil
    }

    /// Blocks standing at tick t, and when the last one was placed.
    private func progress(at t: Int) -> (built: Int, last: Int?) {
        if live { return (built, lastPlaced) }
        let done = Self.demoPlacements.filter { $0 <= t }
        return (Self.demoStart + done.count, done.last)
    }
    private func finale(at t: Int) -> Int? { live ? finaleAt : (t >= Self.demoFinale ? Self.demoFinale : nil) }
    private func job(at t: Int) -> Job {
        if live { return job }
        switch t {
        case ..<30: return .reading
        case 150..<200: return .thinking
        default: return .building
        }
    }
    /// The town's party: when it started, if one is on (7 s; live, once
    /// a minute of building, from the fifth second of each minute, once the
    /// first cabin stands).
    private func party(at t: Int, job: Job) -> Int? {
        guard finale(at: t) == nil, job == .building, progress(at: t).built >= Self.street[0].blocks.count else { return nil }
        let s = live ? (t / 900) * 900 + 75 : Self.demoParty
        return t >= s && t < s + Self.partyLength ? s : nil
    }
    private static let demoParty = 45, partyLength = 105
    /// The set-up, the punchline, then "HUSS HUSS" and "HUSS!" as two bubbles
    /// of their own, timed to the recorded clip (it starts at partyHuss; its
    /// last "HUSS" lands about 0.75 s, 11 ticks, in).
    static let partyLines = ["In this town, everyone parties…", "…and I lay bricks.", "HUSS HUSS", "HUSS!"]
    private static let partyHuss = 68
    private static func partyCards(_ s: Int, x: Int) -> [(from: Int, to: Int, card: SceneCard)] {
        [(s + 4, s + 38, .say(partyLines[0], x: x, y: 6, clawd)),
         (s + 40, s + partyHuss - 2, .say(partyLines[1], x: x, y: 6, clawd)),
         (s + partyHuss, s + partyHuss + 10, .say(partyLines[2], x: x, y: 6, clawd)),
         (s + partyHuss + 11, s + partyLength - 1, .say(partyLines[3], x: x, y: 6, clawd))]
    }

    /// Clawd walks in from the right edge to his plot, two pixels a tick or
    /// faster on a wide stage, so he's always there within about 28 ticks
    /// (before the demo's party starts talking).
    private func entering(at t: Int, site: Int) -> Int? {
        let step = max(2, (stageWidth + 1 - site + 27) / 28)
        let x = stageWidth + 1 - t * step
        return x > site ? x : nil
    }

    /// Live: place the next block owed, one at a time (faster when behind),
    /// never while Clawd walks to the next plot.
    private func advance(_ t: Int) {
        guard live, finaleAt == nil, owed > 0 else { return }
        if entering(at: t, site: layout(built: built).site - layout(built: built).offset) != nil { return }
        if let last = lastPlaced {
            if t - last < (owed > 6 ? 3 : 8) { return }
            if walk(at: t, built: built, last: last) != nil { return }
        }
        built += 1; Self.consumed += 1; lastPlaced = t
        Self.saved = built
    }

    /// "HUSS HUSS" "HUSS!", in their own bubbles after "…and I lay bricks.".
    override func sound(at t: Int) -> Sounds.Cue? {
        guard let s = party(at: t, job: job(at: t)), t == s + Self.partyHuss else { return nil }
        return .huss
    }

    override func beat(at t: Int) -> SceneBeat? {
        guard let f = finale(at: t), t == f + 2 else { return nil }
        return .cheer   // the mascot in its slot celebrates with Clawd
    }

    // MARK: Town

    private static let clawd = NSColor(srgbRed: 215 / 255, green: 119 / 255, blue: 87 / 255, alpha: 1)
    private static let stone = NSColor(srgbRed: 0.85, green: 0.77, blue: 0.61, alpha: 1)       // #D9C49B
    private static let stoneDark = NSColor(srgbRed: 0.72, green: 0.64, blue: 0.49, alpha: 1)   // #B8A37D
    private static let wood = Palette.hammerHandle
    private static let glass = NSColor(srgbRed: 0.2, green: 0.27, blue: 0.4, alpha: 1)
    private static let metal = NSColor(white: 0.56, alpha: 1)
    private static let pine = NSColor(srgbRed: 0.12, green: 0.62, blue: 0.31, alpha: 1)
    private static let trunk = NSColor(srgbRed: 0.42, green: 0.27, blue: 0.15, alpha: 1)
    private static let sweat = NSColor(srgbRed: 0.45, green: 0.75, blue: 1, alpha: 1)
    private static let roofs = [Palette.santaRed, Palette.beanieBlue, pine]

    /// One block: its pixels (x right, y up from the project's ground) and paint.
    private struct Block { var px: [(x: Int, y: Int)]; var paint: Character }
    private struct Project { var width: Int; var blocks: [Block]; var roof = 0; var cabin = false }

    /// A stone cabin, 17 wide: walls brick by brick (door and window left
    /// open), the door, the window, the roof row by row, the chimney.
    private static func cabin(roof: Int) -> Project {
        func hole(_ x: Int, _ y: Int) -> Bool { ((7...9).contains(x) && y <= 2) || ((11...13).contains(x) && (2...3).contains(y)) }
        var blocks: [Block] = []
        for y in 0...4 {
            for (i, x0) in [1, 4, 7, 10, 13].enumerated() {
                let px = (x0..<x0 + 3).filter { !hole($0, y) }.map { (x: $0, y: y) }
                if !px.isEmpty { blocks.append(Block(px: px, paint: (i + y) % 2 == 0 ? "S" : "s")) }
            }
        }
        blocks.append(Block(px: (7...9).flatMap { x in (0...2).map { (x: x, y: $0) } }, paint: "D"))
        blocks.append(Block(px: (11...13).flatMap { x in (2...3).map { (x: x, y: $0) } }, paint: "G"))
        for (y, xs) in [(5, 0...16), (6, 2...14), (7, 4...12), (8, 6...10), (9, 8...8)] {
            blocks.append(Block(px: xs.map { (x: $0, y: y) }, paint: "R"))
        }
        blocks.append(Block(px: [(12, 8), (13, 8), (12, 9), (13, 9)], paint: "M"))
        return Project(width: 17, blocks: blocks, roof: roof, cabin: true)
    }
    private static let tree = Project(width: 5, blocks: [
        Block(px: [(2, 0), (2, 1)], paint: "T"),
        Block(px: (0...4).flatMap { x in [(x: x, y: 2), (x: x, y: 3)] }, paint: "E"),
        Block(px: (1...3).flatMap { x in [(x: x, y: 4), (x: x, y: 5)] }, paint: "E"),
        Block(px: [(2, 6)], paint: "E"),
    ])
    private static let lamp = Project(width: 3, blocks: [
        Block(px: (0...3).map { (x: 1, y: $0) }, paint: "M"),
        Block(px: [(0, 5), (1, 5), (2, 5), (1, 4)], paint: "B"),
    ])
    private static let fence = Project(width: 7, blocks: [
        Block(px: [0, 3, 6].flatMap { x in (0...2).map { (x: x, y: $0) } }, paint: "D"),
        Block(px: (0...6).map { (x: $0, y: 1) }, paint: "D"),
        Block(px: (0...6).map { (x: $0, y: 2) }, paint: "D"),
    ])
    /// The street repeats: cabin, tree, lamp, cabin, fence, tree, cabin, lamp.
    private static let street: [Project] = [cabin(roof: 0), tree, lamp, cabin(roof: 1), fence, tree, cabin(roof: 2), lamp]
    private static let gap = 2
    private static let streetWidth = street.reduce(0) { $0 + $1.width + gap }
    private static let streetBlocks = street.reduce(0) { $0 + $1.blocks.count }

    private static func project(_ p: Int) -> Project { street[p % street.count] }
    /// The project's left edge along the street, and the blocks before it.
    private static func left(_ p: Int) -> Int {
        (p / street.count) * streetWidth + street.prefix(p % street.count).reduce(0) { $0 + $1.width + gap }
    }
    private static func blocksBefore(_ p: Int) -> Int {
        (p / street.count) * streetBlocks + street.prefix(p % street.count).reduce(0) { $0 + $1.blocks.count }
    }
    /// Which project block n belongs to, and its index there.
    private static func locate(_ n: Int) -> (project: Int, index: Int) {
        var n = max(0, n)
        var p = (n / streetBlocks) * street.count
        n %= streetBlocks
        for pr in street {
            if n < pr.blocks.count { return (p, n) }
            n -= pr.blocks.count; p += 1
        }
        return (p, 0)
    }

    // MARK: Where things are

    private var stageWidth = 115

    /// Clawd stands just right of the plot he's on (the project the next
    /// block belongs to), the brick stack behind him; the street scrolls so
    /// that fits.
    private func layout(built: Int) -> (site: Int, offset: Int) {
        let p = Self.locate(built).project
        let site = Self.left(p) + Self.project(p).width + 1
        return (site, max(0, site + 14 - stageWidth))
    }

    /// Walking to the next plot once the block that finished a project has
    /// landed: from the old spot to the new one, p 0…1. nil when not walking.
    private func walk(at t: Int, built: Int, last: Int?) -> (from: (site: Int, offset: Int), to: (site: Int, offset: Int), p: Double)? {
        guard let last = last, built > 0, Self.locate(built).index == 0 else { return nil }
        let from = layout(built: built - 1), to = layout(built: built)
        let start = last + 8, length = max(8, ((to.site - to.offset) - (from.site - from.offset)) * 2 + 8)
        if t < start { return (from, from, 0) }
        guard t < start + length else { return nil }
        return (from, to, Double(t - start) / Double(length))
    }

    // MARK: Drawing

    override func drawScene(t: Int, stageW: Int, still: Bool) {
        stageWidth = stageW
        if !still { advance(t) }
        let (b, last) = progress(at: t)
        let fin = still ? nil : finale(at: t)
        let job = job(at: t)
        let party = still ? nil : party(at: t, job: job)
        let lit = context.night || fin != nil
        // Live, the wave happens beside what he just finished, not on the next empty plot.
        let base = layout(built: live && fin != nil && b > 0 && Self.locate(b).index == 0 ? b - 1 : b)
        let walking = still ? nil : walk(at: t, built: b, last: last)
        var offset = base.offset, cx = base.site - base.offset
        if let w = walking {
            offset = Int((Double(w.from.offset) + Double(w.to.offset - w.from.offset) * w.p).rounded())
            let a = Double(w.from.site - w.from.offset), z = Double(w.to.site - w.to.offset)
            cx = Int((a + (z - a) * w.p).rounded())
        }
        let entry = still ? nil : entering(at: t, site: cx)
        if let x = entry { cx = x }

        // Sky: stars at night, else two slow clouds.
        recordsActors = false
        if context.night {
            for i in 0..<max(1, stageW / 10) {
                let x = (i * 37 + 11) % max(1, stageW), y = 9 + (i * 5) % 3
                px(x, y, NSColor.white.withAlphaComponent(still || (t / 20 + i) % 5 != 0 ? 0.55 : 0.2))
            }
        } else {
            for (i, y) in [10, 8].enumerated() {
                let span = stageW + 12
                let x = ((still ? 0 : t / (30 + i * 12)) + i * span / 2 + 9) % span - 6
                for (dx, dy) in [(1, 1), (2, 1), (0, 0), (1, 0), (2, 0), (3, 0), (4, 0)] {
                    px(x + dx, y + dy, NSColor.white.withAlphaComponent(0.16))
                }
            }
        }
        Self.pine.withAlphaComponent(0.5).setFill()      // the ground
        NSRect(x: 0, y: 0, width: bounds.width, height: u).fill()

        // The street: what's built and in view, the block in flight drawn
        // in the air instead. Finished cabins smoke, and party.
        let flying = !still && last.map { t - $0 < 8 } == true ? b - 1 : nil
        let current = Self.locate(b).project
        var partied = false
        for p in max(0, current - 24)...current {
            let x0 = Self.left(p) - offset, pr = Self.project(p)
            if x0 + pr.width < 0 { continue }
            if x0 > stageW { break }
            let start = Self.blocksBefore(p)
            let finished = start + pr.blocks.count <= b
            var colors = Self.colors(roof: pr.roof, lit: lit)
            if let s = party, finished, pr.cabin {
                partied = true
                colors["G"] = ((t - s) / 10 + p) % 2 == 0 ? Palette.amber : Palette.candyPink
            }
            for (i, block) in pr.blocks.enumerated() where start + i < b && start + i != flying {
                paint(block, x: x0, y: 1, colors)
            }
            guard pr.cabin, finished, !still else { continue }
            if let s = party {   // music notes rising from the roof
                for k in 0..<2 {
                    let age = (t - s + k * 9) % 18
                    let nx = x0 + 6 + k * 5 + age / 6, ny = 10 + age / 9
                    px(nx, ny, (k + p) % 2 == 0 ? Palette.amber : Palette.candyPink)
                    if ny + 1 <= 11 { px(nx + 1, ny + 1, (k + p) % 2 == 0 ? Palette.amber : Palette.candyPink) }
                }
            } else {             // chimney smoke, drifting up and away
                let k = (t / 7 + p * 3) % 6
                px(x0 + 13 + k / 3, 11 - (k % 3 == 2 ? 1 : 0), NSColor.white.withAlphaComponent(0.25 - CGFloat(k) * 0.03))
            }
        }
        recordsActors = true

        // The block in flight: from Clawd's raised hands to its place.
        if let n = flying, let last = last {
            let loc = Self.locate(n)
            let pr = Self.project(loc.project), block = pr.blocks[loc.index]
            let minX = block.px.map(\.x).min() ?? 0, minY = block.px.map(\.y).min() ?? 0
            let fromX = Double(cx - 1 - minX), fromY = 6.0 - Double(minY)
            let toX = Double(Self.left(loc.project) - offset), toY = 1.0
            let p = Double(t - last) / 8
            let x = fromX + (toX - fromX) * p, y = fromY + (toY - fromY) * p + 3 * sin(p * .pi)
            paint(block, x: Int(x.rounded()), y: Int(y.rounded()), Self.colors(roof: pr.roof, lit: lit))
        }

        // The brick stack behind Clawd.
        let colors = Self.colors(roof: 0, lit: lit)
        recordsActors = false
        if cx + 12 < stageW { blit(["Ss.", "sSs"], x: cx + 10, y: 1, colors) }
        recordsActors = true

        // Clawd.
        if let f = fin {
            let k = t - f
            blit(k < 4 ? Self.stand(facingYou: true) : (k / 4) % 2 == 0 ? Self.wave : Self.armsUp(facingYou: true), x: cx, y: 1, colors)
        } else if still {
            blit(Self.stand(facingYou: true), x: cx, y: 1, colors)
        } else if entry != nil || (walking.map { $0.p > 0 } ?? false) {
            blit(Self.mirrored(Self.stand(facingYou: false, step: (t / 3) % 2 == 1)), x: cx, y: 1, colors)
        } else if let l = last, t - l < 5 {
            blit(Self.mirrored(Self.armsUp(facingYou: false)), x: cx, y: 1, colors)
        } else {
            switch job {
            case .building:
                blit(Self.mirrored(Self.stand(facingYou: false)), x: cx, y: 1, colors)
                let down = (t / 4) % 2 == 0
                px(cx - 1, down ? 3 : 4, Self.wood)
                px(cx - 2, down ? 3 : 4, Palette.hammerHead); px(cx - 2, down ? 2 : 5, Palette.hammerHead)
                if down, (t / 8) % 3 == 0 { px(cx - 3, 3, Palette.amber) }
            case .reading:
                blit(Self.mirrored(Self.stand(facingYou: false)), x: cx, y: 1, colors)
                blit(["WWW", "WLW"], x: cx - 3, y: 3, colors)
            case .thinking:
                blit(Self.stand(facingYou: (t / 45) % 3 == 2), x: cx, y: 1, colors)
                for i in 0..<((t / 6) % 4) { px(cx + 3 + i * 2, 8, Palette.secondary) }
            }
            if partied, (t / 5) % 3 != 0 { px(cx + 8, 6 - (t / 5) % 3, Self.sweat) }   // huff, huff
        }

        // Live, speech follows Clawd wherever he stands (set before the bar draws it).
        guard live else { return }
        cards = []
        if let s = party, partied {
            cards = Self.partyCards(s, x: cx + 4)
        }
        if let f = fin { cards = [(f + 4, f + Self.finaleLength, .say("Your turn!", x: cx + 4, y: 6, Self.clawd))] }
    }

    private func paint(_ block: Block, x: Int, y: Int, _ colors: [Character: NSColor]) {
        guard let c = colors[block.paint] else { return }
        for p in block.px { px(x + p.x, y + p.y, c) }
    }

    private static func colors(roof: Int, lit: Bool) -> [Character: NSColor] {
        ["S": stone, "s": stoneDark, "D": wood, "G": lit ? Palette.amber : glass, "R": roofs[roof % roofs.count],
         "M": metal, "E": pine, "T": trunk, "B": lit ? Palette.amber : metal,
         "C": clawd, "K": Palette.ink, "W": .white, "L": Palette.beanieBlue]
    }

    // MARK: Clawd, small (9 wide), drawn facing right; mirrored to face the town

    private static func stand(facingYou: Bool, step: Bool = false) -> [String] {
        [".CCCCCCC.",
         facingYou ? ".CKCCCKC." : ".CCCKCCK.",
         "CCCCCCCCC",
         ".CCCCCCC.",
         step ? ".CC...CC." : ".C.C.C.C."]
    }
    private static func armsUp(facingYou: Bool) -> [String] {
        ["C.......C",
         "CCCCCCCCC",
         facingYou ? ".CKCCCKC." : ".CCCKCCK.",
         ".CCCCCCC.",
         ".CCCCCCC.",
         ".C.C.C.C."]
    }
    private static let wave = [
        "........C",
        ".CCCCCCCC",
        ".CKCCCKC.",
        "CCCCCCCC.",
        ".CCCCCCC.",
        ".C.C.C.C.",
    ]
}
