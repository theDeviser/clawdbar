import AppKit

/// Base for scripted idle scenes (sleigh ride, duel): a looping script on the
/// shared AnimationClock, a short caption while the stage is still empty, a
/// touch to end, and pixel drawing at Clawd's scale. Subclasses draw one
/// moment of their script in `drawScene`.
/// Reduce motion: the scene shows its `posterTick` frame, standing still.
class SceneView: NSView {
    var onTouch: (() -> Void)?
    /// Script clock (15 per second). Settable for previews and the website export.
    var tick = 0
    /// One sprite pixel: 2.5 pt on the bar (Clawd's scale); 1 for the export.
    var u: CGFloat = 2.5
    /// The website shows its own label, so the export turns the caption off.
    var showsCaption = true

    class var length: Int { 450 }          // 30 s at 15 fps
    class var caption: String { "" }
    class var posterTick: Int { 0 }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        allowedTouchTypes = [.direct]
        setAccessibilityElement(true)
        setAccessibilityRole(.image)
        setAccessibilityLabel("\(Self.caption) scene. Tap to end.")
        AnimationClock.shared.add(self) { [weak self] in
            guard let self = self, !self.isHidden else { return }
            self.tick += 1
            self.needsDisplay = true
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    /// Back to the start of the script (called each time the scene begins).
    func restart() { tick = 0; reset() }
    func reset() {}

    override func touchesBegan(with event: NSEvent) { onTouch?() }
    override func mouseDown(with event: NSEvent) { onTouch?() }

    override func draw(_ dirtyRect: NSRect) {
        NSBezierPath.clip(bounds)
        let still = Palette.reduceMotion
        let t = still ? Self.posterTick : tick % Self.length
        drawScene(t: t, stageW: Int(bounds.width / u), still: still)
        if showsCaption, !still, t < 30 {
            let s = NSAttributedString(string: Self.caption, attributes: [
                .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
                .foregroundColor: Palette.secondary.withAlphaComponent(min(1, Double(30 - t) / 8)),
            ])
            s.draw(at: NSPoint(x: 0, y: (bounds.height - s.size().height) / 2 + 1))
        }
    }

    func drawScene(t: Int, stageW: Int, still: Bool) {}

    // MARK: Pixels (y counts up from the bottom row, 0…11)

    func px(_ x: Int, _ y: Int, _ color: NSColor) {
        color.setFill()
        NSRect(x: CGFloat(x) * u, y: CGFloat(y) * u, width: u, height: u).fill()
    }

    /// Rows top to bottom, '.' empty; `y` is the bottom row's height.
    func blit(_ rows: [String], x: Int, y: Int, _ colors: [Character: NSColor]) {
        let top = y + rows.count - 1
        for (r, row) in rows.enumerated() {
            for (c, ch) in row.enumerated() where ch != "." {
                if let col = colors[ch] { px(x + c, top - r, col) }
            }
        }
    }

    static func mirrored(_ rows: [String]) -> [String] { rows.map { String($0.reversed()) } }
}
