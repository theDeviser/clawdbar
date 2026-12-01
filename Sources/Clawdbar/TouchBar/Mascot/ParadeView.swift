import AppKit

/// Idle parade: after a while with nothing happening, the mascots march
/// across the empty status area in single file, led by Tempo the drummer
/// when he's installed, with pixel confetti drifting down behind them. The
/// line leaves on the right and comes back in on the left, stopping now and
/// then to mark time. A touch (or any Claude event) ends it.
/// Reduce motion: everyone stands in line and the confetti stays put.
final class ParadeView: NSView {
    private struct Bit { var x: CGFloat, y: CGFloat; let speed: CGFloat; let color: NSColor }
    private let marchers: [(sprite: Sprite, hat: Hat)]
    private var confetti: [Bit] = []
    private var head: CGFloat = 40          // x of the leader's slot
    private var halt = 0                    // ticks left marking time in place
    private var tick = 0
    private var timer: Timer?
    private let spacing: CGFloat = 58, speed: CGFloat = 1.1
    var onTouch: (() -> Void)?

    /// `lineup[0]` leads.
    init(lineup: [(Sprite, Hat)]) {
        marchers = lineup.map { (sprite: $0.0, hat: $0.1) }
        super.init(frame: .zero)
        allowedTouchTypes = [.direct]
        let colors = [Palette.amber, Palette.green, Palette.coralLight, Palette.primary, Palette.red, Palette.beanieBlue]
        confetti = (0..<18).map { i in
            Bit(x: .random(in: 0...1), y: .random(in: 0...1), speed: .random(in: 0.012...0.03), color: colors[i % colors.count])
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 15, repeats: true) { [weak self] t in
            guard let self = self else { t.invalidate(); return }
            guard !self.isHidden else { return }
            self.step()
            self.needsDisplay = true
        }
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { timer?.invalidate() }

    override func touchesBegan(with event: NSEvent) { onTouch?() }
    override func mouseDown(with event: NSEvent) { onTouch?() }

    private func step() {
        tick += 1
        guard !Palette.reduceMotion else { return }
        for i in confetti.indices {
            confetti[i].y -= confetti[i].speed
            if confetti[i].y < -0.1 { confetti[i].y = 1.05; confetti[i].x = .random(in: 0...1) }
        }
        if halt > 0 { halt -= 1; return }
        head += speed
        // the whole line has left on the right: start again from the left
        let tail = head - CGFloat(marchers.count - 1) * spacing
        if tail > bounds.width { head = -55 }
        if Int.random(in: 0..<260) == 0 { halt = 30 + Int.random(in: 0...30) }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSBezierPath.clip(bounds)
        let still = Palette.reduceMotion
        for b in confetti {   // behind the marchers, dim enough not to compete
            b.color.withAlphaComponent(0.55).setFill()
            let wobble = still ? 0 : sin(CGFloat(tick) / 6 + b.x * 12) * 2
            NSRect(x: (b.x * bounds.width + wobble).rounded(), y: (b.y * bounds.height).rounded(), width: 2.5, height: 2.5).fill()
        }
        let marching = !still && halt == 0
        for (i, m) in marchers.enumerated() {
            let x = still ? bounds.width - 55 - CGFloat(i) * spacing : head - CGFloat(i) * spacing
            guard x > -60, x < bounds.width + 5 else { continue }
            // marching = the "working" walk; marking time = the leader drums, the rest idle
            let mood: Mood = marching ? .working : (i == 0 ? .building : .idle)
            let f = Frame(mood: mood, tick: still ? 0 : tick + i * 3, moodTick: 0,
                          trick: nil, trickTick: 0, hat: m.hat, still: still)
            NSGraphicsContext.current?.saveGraphicsState()
            let t = NSAffineTransform(); t.translateX(by: x.rounded() + (55 - m.sprite.size.width) / 2, yBy: 0); t.concat()
            m.sprite.draw(f, in: NSRect(x: 0, y: 0, width: m.sprite.size.width, height: 30))
            NSGraphicsContext.current?.restoreGraphicsState()
        }
    }
}
