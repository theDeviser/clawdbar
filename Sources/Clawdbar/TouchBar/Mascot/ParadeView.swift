import AppKit

/// Idle parade: after a while with nothing happening, a few mascots wander
/// across the empty status area, resting and turning now and then. A touch
/// (or any Claude event) ends it. Pixel confetti drifts down behind them.
/// Reduce motion: everyone stands still and the confetti stays put.
final class ParadeView: NSView {
    private struct Walker {
        let sprite: Sprite
        let hat: Hat
        var x: CGFloat, dir: CGFloat, speed: CGFloat, rest: Int
    }
    private var walkers: [Walker] = []
    private struct Bit { var x: CGFloat, y: CGFloat; let speed: CGFloat; let color: NSColor }
    private var confetti: [Bit] = []
    private var tick = 0
    private var timer: Timer?
    var onTouch: (() -> Void)?

    init(lineup: [(Sprite, Hat)]) {
        super.init(frame: .zero)
        allowedTouchTypes = [.direct]
        walkers = lineup.enumerated().map { i, s in
            Walker(sprite: s.0, hat: s.1, x: CGFloat(i) * 70, dir: i % 2 == 0 ? 1 : -1,
                   speed: [0.9, 1.3, 0.7, 1.1][i % 4], rest: i * 12)
        }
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
        let maxX = max(0, bounds.width - 55)
        for i in walkers.indices {
            if walkers[i].rest > 0 { walkers[i].rest -= 1; continue }
            walkers[i].x += walkers[i].dir * walkers[i].speed
            if walkers[i].x <= 0 || walkers[i].x >= maxX {
                walkers[i].x = min(max(walkers[i].x, 0), maxX)
                walkers[i].dir *= -1
                walkers[i].rest = 20 + Int.random(in: 0...30)
            } else if Int.random(in: 0..<200) == 0 {
                walkers[i].rest = 25 + Int.random(in: 0...40)      // stop for a look around
            }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSBezierPath.clip(bounds)
        let still = Palette.reduceMotion
        // confetti behind the walkers, dim enough not to compete
        for b in confetti {
            b.color.withAlphaComponent(0.55).setFill()
            let wobble = still ? 0 : sin(CGFloat(tick) / 6 + b.x * 12) * 2
            NSRect(x: (b.x * bounds.width + wobble).rounded(), y: (b.y * bounds.height).rounded(), width: 2.5, height: 2.5).fill()
        }
        for (i, w) in walkers.enumerated() {
            let x = still ? CGFloat(i) * min(70, bounds.width / CGFloat(max(1, walkers.count))) : w.x
            let walking = w.rest == 0 && !still
            let f = Frame(mood: walking ? .working : .idle, tick: still ? 0 : tick + i * 7, moodTick: 0,
                          trick: nil, trickTick: 0, hat: w.hat, still: still)
            NSGraphicsContext.current?.saveGraphicsState()
            let t = NSAffineTransform(); t.translateX(by: x.rounded() + (55 - w.sprite.size.width) / 2, yBy: 0); t.concat()
            w.sprite.draw(f, in: NSRect(x: 0, y: 0, width: w.sprite.size.width, height: 30))
            NSGraphicsContext.current?.restoreGraphicsState()
        }
    }
}
