import AppKit

/// "3h ▓▓▓░ 42%" — the label says when the window resets, in the style
/// chosen in Settings: time left ("3h", "52m", "2d"), reset time ("4:30",
/// "Fri") or just the window ("5h", "7d"). With no reset known it shows the
/// window name. Tap it and the status text explains the window
/// ("5h resets in 4h 12m · 4:30 PM") while this bar stays lit, so the
/// answer has room and nothing overlaps. If the status widget is switched
/// off, the bar swaps itself for the countdown instead. Width is fixed per
/// label style (about 88 pt for time left, 100 pt for reset times): the
/// label slot fits that style's longest text ("23h", "12:30", "Today") and
/// sits right against the bar, the value slot fits "100%", the selected
/// state only adds a background, and drawing is clipped.
final class LimitBarView: NSView {
    let label: String
    let weekly: Bool
    let style: LimitLabel
    private var clock: Timer?
    private(set) var usage: PlanUsage.Window?
    /// Numbers that nothing has refreshed for a while are shown dimmed.
    var stale = false { didSet { if stale != oldValue { needsDisplay = true } } }
    /// Lit while the status text is explaining this bar.
    var highlighted = false { didSet { if highlighted != oldValue { needsDisplay = true } } }
    /// Set by the controller when the status text can show the details.
    var onTap: ((LimitBarView) -> Void)?

    private var showingReset = false
    private var revertTimer: Timer?

    private let pad: CGFloat = 3, barWidth: CGFloat = 26, gap: CGFloat = 4
    private let labelWidth: CGFloat, valueWidth: CGFloat
    private static let labelFont = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
    private static let valueFont = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
    private static func width(_ texts: [String], _ font: NSFont) -> CGFloat {
        ceil(texts.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0)
    }

    init(weekly: Bool, style: LimitLabel) {
        self.weekly = weekly
        self.style = style
        self.label = weekly ? "7d" : "5h"
        // The longest label this style can show (weekday names are localised).
        var longest = ["5h", "7d"]
        switch style {
        case .countdown: longest += ["23h", "59m", "6d"]
        case .clock:
            let f = DateFormatter(); f.locale = .current
            longest += ["12:59", "23:59", "Today"] + (f.shortWeekdaySymbols ?? [])
        case .window: break
        }
        labelWidth = Self.width(longest, Self.labelFont)
        valueWidth = Self.width(["100%", "—"], Self.valueFont)
        super.init(frame: .zero)
        allowedTouchTypes = [.direct]
        if style != .window {   // keep "3h" / "Today" current
            clock = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in self?.needsDisplay = true }
        }
    }

    required init?(coder: NSCoder) { fatalError() }
    deinit { revertTimer?.invalidate(); clock?.invalidate() }

    override var intrinsicContentSize: NSSize {
        NSSize(width: pad + labelWidth + gap + barWidth + gap + valueWidth + pad, height: 30)
    }

    func update(_ window: PlanUsage.Window?) {
        guard window != usage else { return }
        usage = window
        needsDisplay = true
    }

    override func touchesBegan(with event: NSEvent) { tapped() }
    override func mouseDown(with event: NSEvent) { tapped() }   // Settings preview

    private func tapped() {
        if let onTap = onTap { onTap(self); return }
        guard usage?.resetsAt != nil else { return }
        showingReset = true
        needsDisplay = true
        revertTimer?.invalidate()
        revertTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: false) { [weak self] _ in
            self?.showingReset = false
            self?.needsDisplay = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSBezierPath.clip(bounds)
        // Selected = a background only; text and bar never move or resize.
        if highlighted {
            Palette.neutralBezel.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 0, dy: 1), xRadius: 6, yRadius: 6).fill()
        }
        let midY = bounds.midY
        let l = NSAttributedString(string: style == .window ? label : (usage?.resetsAt.map(shortReset) ?? label), attributes: [
            .font: Self.labelFont, .foregroundColor: highlighted ? Palette.primary : Palette.secondary,
        ])
        // Right-aligned, so a short label sits next to its bar.
        l.draw(at: NSPoint(x: pad + labelWidth - l.size().width, y: midY - l.size().height / 2))
        let barX = pad + labelWidth + gap

        // Fallback (no status text): countdown replaces bar + value.
        if showingReset, let r = usage?.resetsAt {
            let t = NSAttributedString(string: "↻ " + Self.countdown(to: r), attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium), .foregroundColor: Palette.primary,
            ])
            t.draw(at: NSPoint(x: barX, y: midY - t.size().height / 2))
            return
        }

        let track = NSRect(x: barX, y: midY - 3.5, width: barWidth, height: 7)
        // On the selected background the usual track would vanish; go darker.
        (highlighted ? NSColor(white: 0.08, alpha: 1) : Palette.track).setFill()
        NSBezierPath(roundedRect: track, xRadius: 3.5, yRadius: 3.5).fill()
        if let p = usage?.percent, p > 0 {
            let fill = NSRect(x: barX, y: track.minY, width: max(7, barWidth * CGFloat(min(p, 100)) / 100), height: 7)
            let shape = NSBezierPath(roundedRect: fill, xRadius: 3.5, yRadius: 3.5)
            Palette.severity(p).setFill()
            shape.fill()
            // ≥ 90%: diagonal stripes, so "almost out" doesn't rely on colour.
            if p >= 90 {
                NSGraphicsContext.saveGraphicsState()
                shape.addClip()
                NSColor.black.withAlphaComponent(0.45).setStroke()
                var x = fill.minX - 7
                while x < fill.maxX {
                    let line = NSBezierPath()
                    line.move(to: NSPoint(x: x, y: fill.minY)); line.line(to: NSPoint(x: x + 7, y: fill.maxY))
                    line.lineWidth = 1.5; line.stroke()
                    x += 4
                }
                NSGraphicsContext.restoreGraphicsState()
            }
        }

        var color = Palette.primary
        let text: String
        if let p = usage?.percent {
            text = "\(p)%"
            if p >= 75 { color = Palette.severity(p) }
            if stale { color = Palette.secondary }
        } else {
            text = "—"
            color = Palette.secondary
        }
        let v = NSAttributedString(string: text, attributes: [
            .font: Self.valueFont, .foregroundColor: color,
        ])
        v.draw(at: NSPoint(x: barX + barWidth + gap, y: midY - v.size().height / 2))
    }

    /// The on-bar label: "4:30" / "16:30" (5-hour), "Fri" / "Today" (weekly).
    private func shortReset(_ date: Date) -> String {
        if style == .countdown {
            // Nearest unit, so "2d 23h" reads "3d", not "2d".
            let s = max(0, date.timeIntervalSinceNow)
            if weekly && s >= 86_400 { return "\(Int((s / 86_400).rounded()))d" }
            if s >= 3600 { return "\(Int((s / 3600).rounded()))h" }
            return "\(max(1, Int(s / 60)))m"
        }
        let f = DateFormatter()
        f.locale = .current
        if weekly {
            if Calendar.current.isDateInToday(date) { return "Today" }
            f.setLocalizedDateFormatFromTemplate("EEE")
        } else {
            // Locale's hour-minute pattern without the AM/PM marker: within a
            // 5-hour window the next occurrence is unambiguous.
            f.setLocalizedDateFormatFromTemplate("jmm")
            f.dateFormat = f.dateFormat.replacingOccurrences(of: "a", with: "").trimmingCharacters(in: .whitespaces)
        }
        return f.string(from: date)
    }

    /// "4h 12m", "2d 5h", "18m".
    static func countdown(to date: Date) -> String {
        let s = max(0, Int(date.timeIntervalSinceNow))
        if s >= 86_400 { return "\(s / 86_400)d \((s % 86_400) / 3600)h" }
        if s >= 3600 { return "\(s / 3600)h \((s % 3600) / 60)m" }
        return "\(max(1, s / 60))m"
    }

    /// Wall-clock reset: "4:30 PM" today, "Fri 4:30 PM" later.
    static func resetTime(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = .current
        f.setLocalizedDateFormatFromTemplate(Calendar.current.isDateInToday(date) ? "jmm" : "EEEjmm")
        return f.string(from: date)
    }
}
