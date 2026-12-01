import AppKit

/// Gentle snowfall behind the whole bar (winter theme). Sparse and dim so
/// text on top keeps its contrast; frozen in place under "Reduce motion".
final class SnowView: NSView {
    private struct Flake { var x: CGFloat; var y: CGFloat; let speed: CGFloat; let size: CGFloat; let alpha: CGFloat; let phase: CGFloat }
    private var flakes: [Flake] = []
    private var timer: Timer?
    private var t: CGFloat = 0

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        var rng = SystemRandomNumberGenerator()
        flakes = (0..<26).map { _ in
            Flake(x: .random(in: 0...1, using: &rng), y: .random(in: 0...1, using: &rng),
                  speed: .random(in: 0.010...0.025, using: &rng), size: [1.5, 2, 2.5].randomElement(using: &rng)!,
                  alpha: .random(in: 0.22...0.45, using: &rng), phase: .random(in: 0...6.28, using: &rng))
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 15, repeats: true) { [weak self] tm in
            guard let self = self else { tm.invalidate(); return }
            guard !Palette.reduceMotion else { return }
            self.t += 1
            for i in self.flakes.indices {
                self.flakes[i].y -= self.flakes[i].speed
                if self.flakes[i].y < -0.05 { self.flakes[i].y = 1.05; self.flakes[i].x = .random(in: 0...1) }
            }
            self.needsDisplay = true
        }
    }

    required init?(coder: NSCoder) { fatalError() }
    deinit { timer?.invalidate() }

    override func hitTest(_ point: NSPoint) -> NSView? { nil } // never steals touches

    override func draw(_ dirtyRect: NSRect) {
        for f in flakes {
            let x = f.x * bounds.width + sin(t / 12 + f.phase) * 3
            NSColor.white.withAlphaComponent(f.alpha).setFill()
            NSBezierPath(ovalIn: NSRect(x: x, y: f.y * bounds.height, width: f.size, height: f.size)).fill()
        }
    }
}
