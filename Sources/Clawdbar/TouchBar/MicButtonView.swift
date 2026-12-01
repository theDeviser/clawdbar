import AppKit

/// The Talk button. Custom-drawn so it sees touch-down and touch-up
/// separately (a plain NSButton only reports the release).
final class MicButtonView: NSView {
    private let voice: VoiceController
    private var pressed = false
    private var tick: Timer?

    init(voice: VoiceController) {
        self.voice = voice
        super.init(frame: NSRect(x: 0, y: 0, width: 70, height: 30))
        allowedTouchTypes = [.direct]
    }

    required init?(coder: NSCoder) { fatalError() }
    deinit { tick?.invalidate() }

    override var intrinsicContentSize: NSSize { NSSize(width: 70, height: 30) }

    func refresh() {
        if voice.isListening, tick == nil {
            tick = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.needsDisplay = true }
        } else if !voice.isListening {
            tick?.invalidate()
            tick = nil
        }
        needsDisplay = true
    }

    override func touchesBegan(with event: NSEvent) { pressed = true; voice.touchDown(); refresh() }
    override func touchesEnded(with event: NSEvent) { pressed = false; voice.touchUp(); refresh() }
    override func touchesCancelled(with event: NSEvent) { touchesEnded(with: event) }

    override func draw(_ dirtyRect: NSRect) {
        let listening = voice.isListening
        // Listening: recording red, white content 8.3:1. Idle: grey, 11:1.
        var fill = listening ? Palette.rejectBezel : Palette.neutralBezel
        if pressed { fill = fill.blended(withFraction: 0.25, of: .white) ?? fill }
        fill.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6).fill()

        let x: CGFloat = 10
        if listening {
            let on = Palette.reduceMotion || Int(Date().timeIntervalSinceReferenceDate * 2) % 2 == 0
            Palette.primary.withAlphaComponent(on ? 1 : 0.45).setFill()
            NSBezierPath(ovalIn: NSRect(x: x + 1, y: bounds.midY - 5, width: 10, height: 10)).fill()
        } else if let img = NSImage(systemSymbolName: "mic.fill", accessibilityDescription: "Talk")?
                    .withSymbolConfiguration(.init(pointSize: 14, weight: .semibold)) {
            let tinted = NSImage(size: img.size, flipped: false) { r in
                img.draw(in: r)
                Palette.primary.set()
                r.fill(using: .sourceAtop)
                return true
            }
            tinted.draw(at: NSPoint(x: x, y: bounds.midY - img.size.height / 2), from: .zero, operation: .sourceOver, fraction: 1)
        }

        var label = "Talk"
        if listening, let s = voice.startedAt {
            let t = Int(Date().timeIntervalSince(s))
            label = String(format: "%d:%02d", t / 60, t % 60)
        }
        let str = NSAttributedString(string: label, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 14, weight: .medium), .foregroundColor: Palette.primary,
        ])
        str.draw(at: NSPoint(x: x + 20, y: bounds.midY - str.size().height / 2))
    }
}
