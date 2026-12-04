import AppKit

/// Both plan limits in one small dial, for a roomier bar (Settings → Limits
/// style). The inner ring is the 5-hour window and the outer ring the week;
/// each fills clockwise from 12 o'clock, coloured like the bars.
///
/// Colour is never the only signal: at 90% or more a ring turns dashed, and
/// "Rings + numbers" adds a two-line legend ("5h 42%" / "7d 12%"). Tap it
/// and the status text reads out both windows and their resets.
/// Fixed width: 34 pt (rings), 84 pt (rings + numbers).
final class LimitRingsView: NSView {
    let numbers: Bool
    let showsFive: Bool, showsWeek: Bool
    private(set) var five: PlanUsage.Window?
    private(set) var week: PlanUsage.Window?
    var stale = false { didSet { if stale != oldValue { needsDisplay = true } } }
    var highlighted = false { didSet { if highlighted != oldValue { needsDisplay = true } } }
    var onTap: (() -> Void)?

    static let dial: CGFloat = 26
    private let pad: CGFloat = 4, gap: CGFloat = 5, legend: CGFloat = 41

    init(five: Bool, week: Bool, numbers: Bool) {
        showsFive = five; showsWeek = week
        self.numbers = numbers
        super.init(frame: .zero)
        allowedTouchTypes = [.direct]
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }
    required init?(coder: NSCoder) { fatalError() }

    override var intrinsicContentSize: NSSize {
        NSSize(width: pad + Self.dial + (numbers ? gap + legend : 0) + pad, height: 30)
    }

    func update(five: PlanUsage.Window?, week: PlanUsage.Window?) {
        guard five != self.five || week != self.week else { return }
        self.five = five; self.week = week
        setAccessibilityLabel([showsFive ? "5-hour limit \(five.map { "\($0.percent)%" } ?? "unknown")" : nil,
                               showsWeek ? "weekly limit \(week.map { "\($0.percent)%" } ?? "unknown")" : nil]
            .compactMap { $0 }.joined(separator: ", "))
        needsDisplay = true
    }

    override func touchesBegan(with event: NSEvent) { onTap?() }
    override func mouseDown(with event: NSEvent) { onTap?() }   // Settings preview

    override func draw(_ dirtyRect: NSRect) {
        NSBezierPath.clip(bounds)
        if highlighted {
            Palette.neutralBezel.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 0, dy: 1), xRadius: 6, yRadius: 6).fill()
        }
        let c = NSPoint(x: pad + Self.dial / 2, y: bounds.midY)
        let line: CGFloat = 3.5
        // One ring alone gets the outer size; both: week outside, 5-hour inside.
        if showsWeek { ring(week, center: c, radius: Self.dial / 2 - line / 2, line: line) }
        if showsFive { ring(five, center: c, radius: showsWeek ? Self.dial / 2 - line * 1.5 - 2 : Self.dial / 2 - line / 2, line: line) }

        guard numbers else { return }
        let x = pad + Self.dial + gap
        let rows = [showsFive ? ("5h", five) : nil, showsWeek ? ("7d", week) : nil].compactMap { $0 }
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
        let rowH: CGFloat = 13
        var y = bounds.midY + CGFloat(rows.count) * rowH / 2 - rowH
        for (name, w) in rows {
            let s = NSMutableAttributedString(string: name + " ", attributes: [.font: font, .foregroundColor: Palette.secondary])
            var color = Palette.primary
            if let p = w?.percent, p >= 75 { color = Palette.severity(p) }
            if stale || w == nil { color = Palette.secondary }
            s.append(NSAttributedString(string: w.map { "\($0.percent)%" } ?? "—", attributes: [.font: font, .foregroundColor: color]))
            s.draw(at: NSPoint(x: x, y: y + (rowH - s.size().height) / 2))
            y -= rowH
        }
    }

    private func ring(_ w: PlanUsage.Window?, center: NSPoint, radius: CGFloat, line: CGFloat) {
        let track = NSBezierPath()
        track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
        track.lineWidth = line
        (highlighted ? NSColor(white: 0.08, alpha: 1) : Palette.track).setStroke()
        track.stroke()
        guard let p = w?.percent, p > 0 else { return }
        let arc = NSBezierPath()
        // Clockwise from 12 o'clock; at least a dot so 1% still shows.
        let sweep = max(8, 360 * CGFloat(min(p, 100)) / 100)
        arc.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: 90 - sweep, clockwise: true)
        arc.lineWidth = line
        arc.lineCapStyle = p >= 100 ? .butt : .round
        // ≥ 90%: dashed, so "almost out" doesn't rely on colour.
        if p >= 90 { arc.setLineDash([2.2, 1.4], count: 2, phase: 0); arc.lineCapStyle = .butt }
        Palette.severity(p).withAlphaComponent(stale ? 0.5 : 1).setStroke()
        arc.stroke()
    }
}
