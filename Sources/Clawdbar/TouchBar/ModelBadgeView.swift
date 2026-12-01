import AppKit

/// "Opus / plan": the default model on top, the session's permission mode or
/// effort underneath. Fixed 52 pt. Tap for the full line in the status text.
/// Hooks don't report the model, so this is Claude Code's default model.
final class ModelBadgeView: NSView {
    var model: String? { didSet { needsDisplay = true } }
    var note: String? { didSet { needsDisplay = true } }
    var onTap: (() -> Void)?

    override init(frame: NSRect) {
        super.init(frame: frame)
        allowedTouchTypes = [.direct]
    }
    required init?(coder: NSCoder) { fatalError() }

    override var intrinsicContentSize: NSSize { NSSize(width: 52, height: 30) }
    override func touchesBegan(with event: NSEvent) { onTap?() }
    override func mouseDown(with event: NSEvent) { onTap?() }

    override func draw(_ dirtyRect: NSRect) {
        NSBezierPath.clip(bounds)
        Palette.track.setStroke()
        let box = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 2.5), xRadius: 6, yRadius: 6)
        box.lineWidth = 1; box.stroke()
        let top = NSAttributedString(string: model ?? "Model", attributes: [
            .font: NSFont.systemFont(ofSize: 12, weight: .semibold), .foregroundColor: Palette.primary])
        guard let note = note, !note.isEmpty else {
            top.draw(at: NSPoint(x: (bounds.width - top.size().width) / 2, y: bounds.midY - top.size().height / 2))
            return
        }
        let low = NSAttributedString(string: note, attributes: [
            .font: NSFont.systemFont(ofSize: 9, weight: .medium), .foregroundColor: Palette.secondary])
        top.draw(at: NSPoint(x: (bounds.width - top.size().width) / 2, y: bounds.midY - 1))
        low.draw(at: NSPoint(x: (bounds.width - low.size().width) / 2, y: bounds.midY - low.size().height))
    }
}
