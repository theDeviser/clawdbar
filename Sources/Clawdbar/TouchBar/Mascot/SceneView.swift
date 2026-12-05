import AppKit

/// What a scene may know about the bar it plays on. Numbers only.
struct SceneContext {
    var fivePercent: Int?          // the 5-hour limit, 0…100
    var fiveResetsAt: Date?
    var blueWins = 0, redWins = 0  // the duel's running score
    var rematch = false            // two sessions finished together
    var night: Bool { let h = Calendar.current.component(.hour, from: Date()); return h >= 22 || h < 6 }
}

/// Moments a scene shares with the rest of the bar: the mascot in its slot
/// watches the stage and reacts, and the 5-hour bar can light up.
enum SceneBeat { case impact, cheer, gasp, pulseLimit }

/// Comic-style text on the stage, sized to the pixel art (on the bar a
/// sprite pixel is 2.5 pt, so speech is 9 pt):
///   speech     a white rounded bubble with a tail pointing at the speaker's
///              head (`x`, `y` in sprite pixels); its outline is the
///              speaker's colour, so who's talking reads from shape and colour
///   narration  a small amber caption box in the top-left corner
///   impact     one heavy word ("K.O.", "429") with a dark outline, tilted
struct SceneCard {
    enum Kind: Equatable { case speech(x: Int, y: Int), narration, impact }
    var text: String
    var kind: Kind = .narration
    var color: NSColor = .white
    /// Impact words only: where across the stage (0 left … 1 right) to land,
    /// so the word can sit in the empty half instead of on a fighter.
    var at: CGFloat = 0.5

    static func say(_ text: String, x: Int, y: Int, _ color: NSColor = .white) -> SceneCard {
        SceneCard(text: text, kind: .speech(x: x, y: y), color: color)
    }
    static func narrate(_ text: String) -> SceneCard { SceneCard(text: text, kind: .narration) }
    static func impact(_ text: String, _ color: NSColor = Palette.amber, at: CGFloat = 0.5) -> SceneCard {
        SceneCard(text: text, kind: .impact, color: color, at: at)
    }
}

struct SceneCredit {
    var name: String, github: String
    var ideaName: String? = nil, ideaGithub: String? = nil
}

/// Base for scripted idle scenes: a looping script on the shared
/// AnimationClock, a short caption while the stage is still empty, a touch to
/// end, pixel drawing at Clawd's scale, and a little cinema: a seeded roll per
/// play for alternative endings, camera shake, dimming and title cards.
/// Subclasses draw one moment of their script in `drawScene`.
/// Reduce motion: the scene shows its `posterTick` frame, standing still.
class SceneView: NSView {
    var onTouch: (() -> Void)?
    var onBeat: ((SceneBeat) -> Void)?
    /// Sound effects (the bar decides whether to play them).
    var onSound: ((Sounds.Cue) -> Void)?
    var context = SceneContext()
    /// Script clock (15 per second). Settable for previews and the website export.
    var tick = 0
    /// One sprite pixel: 2.5 pt on the bar (Clawd's scale); 1 for the export.
    var u: CGFloat = 2.5
    /// The website draws its own captions and cards, so the export turns them off.
    var showsCaption = true
    /// Fixed for the website export, so the page always shows the same cut.
    var seed: UInt64?
    var rng = SplitMix(seed: 1)

    class var length: Int { 450 }          // 30 s at 15 fps
    /// This showing's length: an ending can run longer than the default.
    var playLength: Int { Self.length }
    /// The scene's alternative endings, by name (Settings can play each one).
    class var endings: [String] { [] }
    /// Play this ending (an index into `endings`) instead of rolling one.
    var forcedEnding: Int?
    /// The ending for this showing: the forced one, or a roll by weight.
    func pickEnding(weights: [Int]) -> Int {
        if let f = forcedEnding, f >= 0, f < weights.count { return f }
        var r = rng.int(weights.reduce(0, +))
        for (i, w) in weights.enumerated() { if r < w { return i }; r -= w }
        return 0
    }
    class var caption: String { "" }
    class var posterTick: Int { 0 }
    /// The roll the website shows (pick one that lands the best ending).
    class var showcaseSeed: UInt64 { 1 }
    /// Who built the scene, and who pitched the idea (if someone else), for
    /// the website's badges and the release notes.
    class var credit: SceneCredit { SceneCredit(name: "Vedansh Tripathi", github: "theDeviser") }
    /// The caption on the bar: subclasses can add the score or the stakes.
    var liveCaption: String { Self.caption }

    required override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        allowedTouchTypes = [.direct]
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("\(Self.caption) cutscene. Tap to skip.")
        AnimationClock.shared.add(self) { [weak self] in
            guard let self = self, !self.isHidden else { return }
            self.tick += 1
            let t = self.tick % self.playLength
            if !Palette.reduceMotion, let b = self.beat(at: t) { self.onBeat?(b) }
            if !Palette.reduceMotion, let c = self.sound(at: t) { self.onSound?(c) }
            self.needsDisplay = true
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Back to the start of the script (called each time the scene begins):
    /// a fresh roll, so the next showing can end differently.
    func restart() {
        tick = 0
        rng = SplitMix(seed: seed ?? UInt64.random(in: 1...UInt64.max))
        reset()
    }
    /// Pick variants from `rng` here.
    func reset() {}

    override func touchesBegan(with event: NSEvent) { onTouch?() }
    override func mouseDown(with event: NSEvent) { onTouch?() }

    // MARK: Script hooks

    func drawScene(t: Int, stageW: Int, still: Bool) {}
    /// A beat to send to the bar at this tick, if any.
    func beat(at t: Int) -> SceneBeat? { nil }
    /// A sound effect to start at this tick, if any.
    func sound(at t: Int) -> Sounds.Cue? { nil }
    /// Camera: sideways shake in sprite pixels, and how much to dim (0…1).
    func camera(at t: Int) -> (shake: Int, dim: CGFloat) { (0, 0) }
    /// Speech, narration and impact words for this play, as tick ranges (set
    /// them in `reset`). Only an impact word dims the stage a little.
    var cards: [(from: Int, to: Int, card: SceneCard)] = []
    func card(at t: Int) -> SceneCard? { cards.first { ($0.from...$0.to).contains(t) }?.card }
    private func cardStart(at t: Int) -> Int { cards.first { ($0.from...$0.to).contains(t) }?.from ?? t }

    override func draw(_ dirtyRect: NSRect) {
        NSBezierPath.clip(bounds)
        let still = Palette.reduceMotion
        let t = still ? Self.posterTick : tick % playLength
        let cam = still ? (shake: 0, dim: CGFloat(0)) : camera(at: t)
        NSGraphicsContext.current?.saveGraphicsState()
        if cam.shake != 0 {
            let tr = NSAffineTransform(); tr.translateX(by: CGFloat(cam.shake) * u, yBy: 0); tr.concat()
        }
        occupied = []
        drawScene(t: t, stageW: Int(bounds.width / u), still: still)
        NSGraphicsContext.current?.restoreGraphicsState()
        let impact = !still && showsCaption && card(at: t)?.kind == .impact
        let dim = max(cam.dim, impact ? 0.35 : 0)
        if dim > 0 {
            NSColor.black.withAlphaComponent(min(1, dim)).setFill()
            bounds.fill()
        }
        guard showsCaption else { return }
        if !still, let c = card(at: t) {
            drawCard(c, alpha: min(1, CGFloat(t - cardStart(at: t) + 1) / 3))
        } else if !still, t < 30 {
            drawCard(.narrate(liveCaption), alpha: min(1, CGFloat(30 - t) / 8))
        }
    }

    private func drawCard(_ c: SceneCard, alpha: CGFloat) {
        switch c.kind {
        case .speech(let x, let y): drawBubble(c.text, at: NSPoint(x: CGFloat(x) * u, y: CGFloat(y) * u), edge: c.color, alpha: alpha)
        case .narration: drawCaptionBox(c.text, alpha: alpha)
        case .impact: drawImpact(c.text, color: c.color, at: c.at, alpha: alpha)
        }
    }

    /// A speech bubble beside the speaker, tail to its head; wraps to two lines.
    private func drawBubble(_ text: String, at head: NSPoint, edge: NSColor, alpha: CGFloat) {
        let font = NSFont.systemFont(ofSize: 3.6 * u, weight: .semibold)
        let para = NSMutableParagraphStyle(); para.alignment = .center; para.lineSpacing = -0.6 * u
        let s = NSAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: Palette.ink.withAlphaComponent(alpha), .paragraphStyle: para])
        let maxW = min(bounds.width * 0.62, 50 * u)
        let size = s.boundingRect(with: NSSize(width: maxW, height: 100 * u), options: [.usesLineFragmentOrigin]).size
        let padX = 1.6 * u, padY = 0.5 * u, gapX = 2 * u
        let w = ceil(size.width) + padX * 2, h = min(bounds.height - 1, ceil(size.height) + padY * 2)
        let onLeft = head.x < bounds.width / 2          // speaker on the left: bubble to its right
        let by = max(1, min(bounds.height - h - 1, head.y + 1 * u - h / 2 + 2 * u))
        let bx = bubbleX(width: w, bottom: by, head: head.x, preferRight: onLeft, gap: gapX)
        // Whole points, and the outline drawn just inside the edge, so it is
        // equally thin all round (a stroke on a fractional edge blurs heavier
        // on one side).
        let rect = NSRect(x: bx.rounded(), y: by.rounded(), width: w.rounded(), height: h.rounded())
        let line = 0.3 * u
        let radius = min(rect.height / 2, 2.4 * u)
        let bubble = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        let outline = NSBezierPath(roundedRect: rect.insetBy(dx: line / 2, dy: line / 2), xRadius: radius - line / 2, yRadius: radius - line / 2)
        // The tail: from the bubble's lower inner corner towards the head.
        let baseX = onLeft ? rect.minX + 1.2 * u : rect.maxX - 1.2 * u
        let tail = NSBezierPath()
        tail.move(to: NSPoint(x: baseX, y: rect.minY + 1.6 * u))
        tail.line(to: NSPoint(x: onLeft ? max(head.x + 0.4 * u, rect.minX - 1.6 * u) : min(head.x - 0.4 * u, rect.maxX + 1.6 * u),
                              y: max(1, min(rect.minY + 0.4 * u, head.y + 0.5 * u))))
        tail.line(to: NSPoint(x: baseX + (onLeft ? 1.6 : -1.6) * u, y: rect.minY + 0.2 * u))
        tail.close()
        NSColor.white.withAlphaComponent(alpha).setFill()
        bubble.fill(); tail.fill()
        edge.withAlphaComponent(alpha).setStroke()
        outline.lineWidth = line; outline.stroke()
        NSColor.white.withAlphaComponent(alpha).setFill()
        tail.fill()   // covers the outline where the tail joins
        s.draw(with: rect.insetBy(dx: padX, dy: padY).offsetBy(dx: 0, dy: -0.2 * u), options: [.usesLineFragmentOrigin])
    }

    /// Where a bubble of width `w` goes: beside the speaker (the character
    /// nearest the head), on the preferred side if it fits there without
    /// covering anyone, else the other side, sliding past characters in the
    /// way. If nothing is free, the old spot beside the head.
    private func bubbleX(width w: CGFloat, bottom: CGFloat, head: CGFloat, preferRight: Bool, gap: CGFloat) -> CGFloat {
        let lo: CGFloat = 1, hi = bounds.width - 1
        let fallback = max(lo, min(hi - w, preferRight ? head + gap : head - gap - w))
        // Characters as tall as the bubble's bottom, merged into blocks (a
        // one-line bubble may float over someone lying down, but never over
        // the speaker: short lines and long ones sit in the same place).
        var spans: [ClosedRange<CGFloat>] = []
        func distance(_ r: ClosedRange<CGFloat>) -> CGFloat { r.contains(head) ? 0 : min(abs(r.lowerBound - head), abs(r.upperBound - head)) }
        let own = occupied.map(\.x).min { distance($0) < distance($1) }
        let tall = occupied.filter { $0.top > bottom + 0.5 || $0.x == own }.map(\.x)
        for r in tall.sorted(by: { $0.lowerBound < $1.lowerBound }) where r.upperBound > lo && r.lowerBound < hi {
            if let last = spans.last, r.lowerBound <= last.upperBound + 0.5 { spans[spans.count - 1] = last.lowerBound...max(last.upperBound, r.upperBound) }
            else { spans.append(r) }
        }
        guard !spans.isEmpty else { return fallback }
        let speaker = spans.min { a, b in
            func d(_ r: ClosedRange<CGFloat>) -> CGFloat { r.contains(head) ? 0 : min(abs(r.lowerBound - head), abs(r.upperBound - head)) }
            return d(a) < d(b)
        }!
        func free(_ x: CGFloat) -> Bool {
            x >= lo && x + w <= hi && spans.allSatisfy { $0.upperBound <= x || $0.lowerBound >= x + w }
        }
        func slide(right: Bool) -> CGFloat? {
            var x = right ? max(speaker.upperBound, head) + gap : min(speaker.lowerBound, head) - gap - w
            for _ in 0..<spans.count + 1 {
                if free(x) { return x }
                guard x >= lo, x + w <= hi,
                      let block = spans.first(where: { $0.upperBound > x && $0.lowerBound < x + w }) else { return nil }
                x = right ? block.upperBound + gap : block.lowerBound - gap - w
            }
            return nil
        }
        // Both sides free? The nearer one to the speaker's head (the preferred
        // side wins unless the other is clearly closer).
        func reach(_ x: CGFloat) -> CGFloat { x >= head ? x - head : head - (x + w) }
        switch (slide(right: preferRight), slide(right: !preferRight)) {
        case let (a?, b?): return reach(b) + 4 * u < reach(a) ? b : a
        case let (a?, nil): return a
        case let (nil, b?): return b
        default: break
        }
        // No clear gap: the spot that covers the least of anyone (a short
        // sprite, like someone lying down, counts less than a standing one),
        // nearest the speaker on ties.
        let tops = occupied.filter { $0.top > bottom + 0.5 }
        var spots = [lo, hi - w, fallback]
        for r in tops { spots += [r.x.lowerBound - gap - w, r.x.upperBound + gap, r.x.lowerBound - w, r.x.upperBound] }
        func cost(_ x: CGFloat) -> CGFloat {
            tops.reduce(0) { $0 + max(0, min(x + w, $1.x.upperBound) - max(x, $1.x.lowerBound)) * ($1.top - bottom) }
                + abs(x + w / 2 - head) * 0.01
        }
        return spots.map { max(lo, min(hi - w, $0)) }.min { cost($0) < cost($1) } ?? fallback
    }

    /// A comic narration box, top-left: amber with dark text.
    private func drawCaptionBox(_ text: String, alpha: CGFloat) {
        let s = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: 3.4 * u, weight: .bold),
            .foregroundColor: Palette.ink.withAlphaComponent(alpha)])
        let size = s.size()
        let rect = NSRect(x: 1, y: bounds.height - size.height - 1.2 * u, width: min(bounds.width - 2, size.width + 2.4 * u), height: size.height + 0.6 * u)
        Palette.amber.withAlphaComponent(alpha).setFill()
        rect.fill()
        s.draw(with: rect.insetBy(dx: 1.2 * u, dy: 0.3 * u).offsetBy(dx: 0, dy: -0.1 * u), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }

    /// One heavy word in the middle, outlined and tilted like a comic sound.
    private func drawImpact(_ text: String, color: NSColor, at: CGFloat, alpha: CGFloat) {
        let font = NSFont.systemFont(ofSize: 6.4 * u, weight: .heavy)
        let fill = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color.withAlphaComponent(alpha)])
        let outline = NSAttributedString(string: text, attributes: [
            .font: font, .strokeColor: NSColor.black.withAlphaComponent(alpha), .strokeWidth: 9])
        let size = fill.size()
        let cx = min(max(bounds.width * at, size.width / 2 + 2 * u), bounds.width - size.width / 2 - 2 * u)
        NSGraphicsContext.current?.saveGraphicsState()
        let tr = NSAffineTransform()
        tr.translateX(by: cx, yBy: bounds.midY); tr.rotate(byDegrees: 5); tr.concat()
        let at = NSPoint(x: -size.width / 2, y: -size.height / 2)
        outline.draw(at: at); fill.draw(at: at)
        NSGraphicsContext.current?.restoreGraphicsState()
    }

    /// Small text placed in sprite pixels (x, y = its left and baseline area),
    /// for floating numbers, signs and readouts inside a scene.
    func label(_ text: String, x: CGFloat, y: CGFloat, color: NSColor, size: CGFloat = 2.6, weight: NSFont.Weight = .heavy) {
        let s = NSAttributedString(string: text, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: size * u, weight: weight), .foregroundColor: color])
        s.draw(at: NSPoint(x: x * u, y: y * u))
    }

    // MARK: Pixels (y counts up from the bottom row, 0…11)

    func px(_ x: Int, _ y: Int, _ color: NSColor) {
        color.setFill()
        NSRect(x: CGFloat(x) * u, y: CGFloat(y) * u, width: u, height: u).fill()
    }

    /// Rows top to bottom, '.' empty; `y` is the bottom row's height.
    /// Where characters stand this frame, as x ranges in points: speech
    /// bubbles slide into the free space beside the speaker instead of
    /// covering anyone. Every `blit` counts, unless drawn as scenery.
    private(set) var occupied: [(x: ClosedRange<CGFloat>, top: CGFloat)] = []
    /// Set false while drawing scenery (trees, props) that bubbles may cover.
    var recordsActors = true
    /// Mark sprite columns x0...x1, up to row `top`, as taken by a character
    /// drawn without `blit`.
    func occupy(_ x0: Int, _ x1: Int, top: Int = 12) {
        guard recordsActors, x1 >= x0 else { return }
        occupied.append((CGFloat(x0) * u...CGFloat(x1 + 1) * u, CGFloat(top) * u))
    }

    func blit(_ rows: [String], x: Int, y: Int, _ colors: [Character: NSColor]) {
        let cols = rows.flatMap { $0.enumerated().filter { $0.element != "." }.map(\.offset) }
        if let lo = cols.min(), let hi = cols.max() { occupy(x + lo, x + hi, top: y + rows.count) }
        let top = y + rows.count - 1
        for (r, row) in rows.enumerated() {
            for (c, ch) in row.enumerated() where ch != "." {
                if let col = colors[ch] { px(x + c, top - r, col) }
            }
        }
    }

    static func mirrored(_ rows: [String]) -> [String] { rows.map { String($0.reversed()) } }

    /// Casts a mascot from mascots/<id>/sprite.json (community art) or Clawd
    /// ("clawd") into the scene: its left edge at `x` sprite pixels, standing
    /// on row `y`, acting out `mood`. Faces right unless `facingLeft`.
    func cast(_ id: String, mood: Mood = .idle, x: Int, y: Int = 0, tick: Int, facingLeft: Bool = false) {
        if Self.castCache[id] == nil {
            Self.castCache[id] = id == "clawd" ? ClawdSprite() : (CustomSprite.load(id) ?? ClawdSprite())
        }
        guard let sprite = Self.castCache[id] else { return }
        let f = Frame(mood: mood, tick: tick, moodTick: tick, trick: nil, trickTick: 0, hat: .none, still: Palette.reduceMotion)
        let k = u / 2.5                      // sprites are drawn at the bar's scale
        NSGraphicsContext.current?.saveGraphicsState()
        let tr = NSAffineTransform()
        tr.translateX(by: CGFloat(x) * u + (facingLeft ? sprite.size.width * k : 0), yBy: CGFloat(y) * u)
        tr.scaleX(by: facingLeft ? -k : k, yBy: k)
        tr.concat()
        sprite.draw(f, in: NSRect(x: 0, y: 0, width: sprite.size.width, height: 30))
        NSGraphicsContext.current?.restoreGraphicsState()
    }
    private static var castCache: [String: Sprite] = [:]
}

/// Small, fast, seedable random numbers (so a scene's roll can be replayed).
struct SplitMix {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    /// 0..<n
    mutating func int(_ n: Int) -> Int { Int(next() % UInt64(max(1, n))) }
    /// True with probability p.
    mutating func chance(_ p: Double) -> Bool { Double(next() % 10_000) < p * 10_000 }
}
