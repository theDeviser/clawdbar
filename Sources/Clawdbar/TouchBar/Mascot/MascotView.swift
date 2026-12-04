import AppKit

/// What the mascot is acting out.
enum Mood: CaseIterable {
    case idle       // waiting for you
    case thinking   // Claude is thinking
    case working    // reading, searching: carries a file
    case building   // editing, writing, running commands: hammers away
    case alert      // needs your permission / input
    case happy      // turn finished
    case listening  // voice dictation is on
    case resting    // a plan limit is used up: asleep until it resets
}

/// One-off animations played on tap (Clawd-style).
enum Trick: CaseIterable {
    case jump, wink, spin, sneeze, waddle, peekaboo
    static let length = 18 // ticks
}

/// Headwear. The propeller beanie comes with a lollipop (Clawd only).
enum Hat { case none, santa, propeller, headphones, chef }

extension Config {
    /// What the mascot wears right now (outfits are Clawd-only).
    var hat: Hat {
        guard mascot == .clawd else { return season.isWinterNow && mascot == .sparky ? .santa : .none }
        switch outfit {
        case .propeller: return .propeller
        case .headphones: return .headphones
        case .chef: return .chef
        case .seasonal: return season.isWinterNow ? .santa : .none
        case .plain: return .none
        }
    }
}

extension Mood {
    var title: String {
        switch self {
        case .idle: return "Idle"
        case .thinking: return "Thinking"
        case .working: return "Working"
        case .building: return "Building"
        case .alert: return "Needs you"
        case .happy: return "Done"
        case .listening: return "Listening"
        case .resting: return "Resting"
        }
    }
}

/// Everything a sprite needs to draw one frame.
struct Frame {
    let mood: Mood
    let tick: Int          // animation clock, 15/s (0 when motion is reduced)
    let moodTick: Int      // ticks since the mood changed
    let trick: Trick?
    let trickTick: Int
    let hat: Hat
    let still: Bool        // macOS "Reduce motion"
    var night = false      // 23:00–05:00: idle gets drowsy
    var morning = false    // 05:00–10:00: idle comes with coffee
    var watching = false   // a scene is playing to its right: eyes on the stage
}

/// A grid of square "pixels" drawn with fills — crisp at any scale.
struct PixelCanvas {
    let unit: CGFloat
    let origin: CGPoint
    var dx = 0, dy = 0     // whole-sprite offset in pixels

    func fill(_ x: Int, _ y: Int, _ w: Int = 1, _ h: Int = 1, _ color: NSColor) {
        color.setFill()
        NSRect(x: origin.x + CGFloat(x + dx) * unit, y: origin.y + CGFloat(y + dy) * unit,
               width: CGFloat(w) * unit, height: CGFloat(h) * unit).fill()
    }
}

protocol Sprite {
    var size: NSSize { get }
    func draw(_ frame: Frame, in bounds: NSRect)
}

/// Hosts a sprite on the Touch Bar: runs the clock, maps touches.
///   tap       → plays a random trick
///   hold 0.6s → `onLongPress` (opens Settings)
final class MascotView: NSView {
    var mood: Mood = .idle {
        didSet { if mood != oldValue { moodStart = tick; needsDisplay = true } }
    }
    var hat = Hat.none { didSet { needsDisplay = true } }
    /// A scene is playing beside the mascot: it turns to watch.
    var watching = false { didSet { needsDisplay = true } }
    var onLongPress: (() -> Void)?
    /// Horizontal swipe: +1 = swiped left (next), −1 = swiped right (previous).
    var onSwipe: ((Int) -> Void)?
    private var touchX: CGFloat?

    /// Animation clock (15 per second). Settable for preview renders.
    var tick = 0
    private(set) var trick: Trick?
    private var trickStart = 0
    private var moodStart = 0
    private var touchStart: Date?
    private var sprite: Sprite
    /// Swipe transition: the old sprite slides out, the new one slides in.
    private var slide: (old: Sprite, dir: Int, start: Int)?
    /// Tap (not a swipe or long press). Return true if handled; otherwise a random trick plays.
    var onTap: (() -> Bool)?

    init(character: MascotCharacter) {
        sprite = Self.sprite(for: character)
        super.init(frame: NSRect(origin: .zero, size: Self.slot))
        allowedTouchTypes = [.direct]
        AnimationClock.shared.add(self) { [weak self] in
            guard let self = self else { return }
            self.tick += 1
            if self.trick != nil, self.tick - self.trickStart >= Trick.length { self.trick = nil }
            self.needsDisplay = true
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    /// Fixed slot (Clawd's width), so switching character never moves the
    /// rest of the bar; narrower characters sit centred in it.
    static let slot = NSSize(width: 55, height: 30)
    override var intrinsicContentSize: NSSize { Self.slot }

    private func drawCentred(_ s: Sprite, _ frame: Frame) {
        let t = NSAffineTransform(); t.translateX(by: ((bounds.width - s.size.width) / 2).rounded(), yBy: 0); t.concat()
        s.draw(frame, in: NSRect(origin: .zero, size: NSSize(width: s.size.width, height: bounds.height)))
    }

    private static func sprite(for character: MascotCharacter) -> Sprite {
        switch character {
        case .clawd: return ClawdSprite()
        case .sparky: return SparkySprite()
        case .custom(let id): return CustomSprite.load(id) ?? ClawdSprite()
        }
    }

    /// Changes character without rebuilding the bar: a short slide in the
    /// swipe's direction (instant under Reduce motion).
    func switchTo(_ character: MascotCharacter, direction: Int) {
        let old = sprite
        sprite = Self.sprite(for: character)
        slide = Palette.reduceMotion ? nil : (old, direction, tick)
        needsDisplay = true
    }

    func play(_ t: Trick) {
        trick = t
        trickStart = tick
    }

    override func touchesBegan(with event: NSEvent) {
        touchStart = Date()
        touchX = event.touches(matching: .began, in: self).first?.location(in: self).x
    }
    override func mouseDown(with event: NSEvent) {   // Settings preview
        play(Trick.allCases.randomElement() ?? .jump)
        Sounds.preview(.tap)
    }

    override func touchesEnded(with event: NSEvent) {
        defer { touchStart = nil; touchX = nil }
        // A sideways flick switches mascot, like a carousel: left = next.
        if let a = touchX, let b = event.touches(matching: .ended, in: self).first?.location(in: self).x,
           abs(b - a) >= 14, let swipe = onSwipe {
            swipe(b < a ? 1 : -1)
            return
        }
        if let s = touchStart, Date().timeIntervalSince(s) >= 0.6 {
            onLongPress?()
        } else {
            Sounds.play(.tap)
            if onTap?() != true { play(Trick.allCases.randomElement() ?? .jump) }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let still = Palette.reduceMotion
        let hour = Calendar.current.component(.hour, from: Date())
        let frame = Frame(mood: mood, tick: still ? 0 : tick, moodTick: still ? 0 : tick - moodStart,
                          trick: still ? nil : trick, trickTick: tick - trickStart, hat: hat, still: still,
                          night: hour >= 23 || hour < 5, morning: (5..<10).contains(hour), watching: watching)
        // Swipe: old character slides out, new one slides in (3 + 3 ticks).
        if let s = slide {
            let k = tick - s.start, w = bounds.width
            if k >= 6 { slide = nil; drawCentred(sprite, frame); return }
            NSBezierPath.clip(bounds)
            let ctx = NSGraphicsContext.current
            ctx?.saveGraphicsState()
            let t = NSAffineTransform()
            if k < 3 { t.translateX(by: -CGFloat(s.dir) * w * CGFloat(k + 1) / 3, yBy: 0); t.concat(); drawCentred(s.old, frame) }
            else { t.translateX(by: CGFloat(s.dir) * w * CGFloat(5 - k) / 3, yBy: 0); t.concat(); drawCentred(sprite, frame) }
            ctx?.restoreGraphicsState()
            return
        }
        NSGraphicsContext.current?.saveGraphicsState()
        drawCentred(sprite, frame)
        NSGraphicsContext.current?.restoreGraphicsState()
    }
}
