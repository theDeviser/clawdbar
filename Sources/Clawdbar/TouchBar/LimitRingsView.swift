import AppKit

/// Both plan limits in one small dial, for a roomier bar (Settings → Limits
/// style). The outer ring is the 5-hour window and the inner ring the week;
/// each fills clockwise from 12 o'clock, coloured like the bars.
///
/// Colour is never the only signal: at 90% or more a ring turns dashed, and
/// "Rings + legend" adds two rows, outer ring first (Settings → Ring legend):
/// time left ("3h" / "Sat", hours once the reset day comes), reset times
/// ("14:05" / "Sat 09:00") or time left with the percentage ("3h 42%" /
/// "Sat 12%"). Tap it and
/// the status text reads out both windows and their resets.
/// Fixed width: 34 pt (rings); with a legend, 34 pt plus the widest text that
/// legend can show (measured once).
final class LimitRingsView: NSView {
    let legend: RingLegend?
    let showsFive: Bool, showsWeek: Bool
    private(set) var five: PlanUsage.Window?
    private(set) var week: PlanUsage.Window?
    var stale = false { didSet { if stale != oldValue { needsDisplay = true } } }
    var highlighted = false { didSet { if highlighted != oldValue { needsDisplay = true } } }
    var onTap: (() -> Void)?

    static let dial: CGFloat = 26
    private let pad: CGFloat = 4, gap: CGFloat = 5
    private static let font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold)
    /// The legend column: as wide as the longest text its format can show.
    private let legendW: CGFloat

    init(five: Bool, week: Bool, legend: RingLegend?) {
        showsFive = five; showsWeek = week
        self.legend = legend
        legendW = legend.map(Self.legendWidth) ?? 0
        super.init(frame: .zero)
        allowedTouchTypes = [.direct]
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }
    required init?(coder: NSCoder) { fatalError() }

    override var intrinsicContentSize: NSSize {
        NSSize(width: pad + Self.dial + (legend != nil ? gap + legendW : 0) + pad, height: 30)
    }

    func update(five: PlanUsage.Window?, week: PlanUsage.Window?) {
        // Time-based legends count down, so they redraw even when nothing changed.
        guard five != self.five || week != self.week || legend != nil else { return }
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
        // One ring alone gets the outer size; both: 5-hour outside, week inside.
        if showsFive { ring(five, center: c, radius: Self.dial / 2 - line / 2, line: line) }
        if showsWeek { ring(week, center: c, radius: showsFive ? Self.dial / 2 - line * 1.5 - 2 : Self.dial / 2 - line / 2, line: line) }

        guard let legend = legend else { return }
        let x = pad + Self.dial + gap
        let rows = [showsFive ? (false, five) : nil, showsWeek ? (true, week) : nil].compactMap { $0 }
        let rowH: CGFloat = 13
        var y = bounds.midY + CGFloat(rows.count) * rowH / 2 - rowH
        for (weekly, w) in rows {
            var color = Palette.primary
            if let p = w?.percent, p >= 75 { color = Palette.severity(p) }
            if stale || w == nil { color = Palette.secondary }
            let s = NSMutableAttributedString()
            if legend == .percent, w?.resetsAt != nil {   // time left (once a window has started), then how much is used
                s.append(NSAttributedString(string: Self.text(.nearest, w, weekly: weekly) + " ", attributes: [.font: Self.font, .foregroundColor: Palette.secondary]))
            }
            s.append(NSAttributedString(string: Self.text(legend, w, weekly: weekly), attributes: [.font: Self.font, .foregroundColor: color]))
            s.draw(at: NSPoint(x: x, y: y + (rowH - s.size().height) / 2))
            y -= rowH
        }
    }

    /// One legend row: "3h", "45m", "Sat" · "14:05", "Sat 09:00" · "42%"
    /// (drawn after the time left).
    static func text(_ legend: RingLegend, _ w: PlanUsage.Window?, weekly: Bool, now: Date = Date()) -> String {
        guard let w = w else { return "—" }
        switch legend {
        case .percent: return "\(w.percent)%"
        case .clock: return w.resetsAt.map { clock($0, weekly: weekly) } ?? "—"
        case .nearest:
            guard let r = w.resetsAt else { return "—" }
            let s = max(0, r.timeIntervalSince(now))
            // The week shows its reset day until that day comes, then hours.
            if weekly, !Calendar.current.isDate(r, inSameDayAs: now) {
                // A week out lands on today's weekday: "Fri" on a Friday would read as today.
                let cal = Calendar.current
                if cal.component(.weekday, from: r) == cal.component(.weekday, from: now) { return "\(Int((s / 86_400).rounded()))d" }
                let f = DateFormatter(); f.locale = .current; f.setLocalizedDateFormatFromTemplate("EEE")
                return f.string(from: r)
            }
            return s < 3600 ? "\(max(1, Int(s / 60)))m" : "\(Int((s / 3600).rounded()))h"
        }
    }

    /// Compact reset times: "4:30" for the 5-hour window (always within five
    /// hours, so no AM/PM or day needed, as on the bars), "Mon 23:27" for the
    /// week (24-hour, so it stays short and unambiguous).
    static func clock(_ date: Date, weekly: Bool) -> String {
        let f = DateFormatter()
        f.locale = .current
        if weekly {
            f.setLocalizedDateFormatFromTemplate("EEEHHmm")
            f.dateFormat = f.dateFormat.replacingOccurrences(of: ",", with: "")
        } else {
            f.setLocalizedDateFormatFromTemplate("jmm")
            f.dateFormat = f.dateFormat.replacingOccurrences(of: "a", with: "").trimmingCharacters(in: .whitespaces)
        }
        return f.string(from: date)
    }

    /// The widest row a legend can show, so the dial keeps one fixed width.
    private static func legendWidth(_ legend: RingLegend) -> CGFloat {
        let samples: [String]
        switch legend {
        case .nearest, .percent:
            let f = DateFormatter(); f.locale = .current; f.setLocalizedDateFormatFromTemplate("EEE")
            samples = (["59m", "23h"] + f.shortWeekdaySymbols).map { legend == .percent ? $0 + " 100%" : $0 }
        case .clock:
            let day = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 23, minute: 58))!   // a Wednesday, late
            samples = (0..<7).map { clock(day.addingTimeInterval(Double($0) * 86_400), weekly: true) } + [clock(day, weekly: false)]
        }
        return ceil(samples.map { NSAttributedString(string: $0, attributes: [.font: font]).size().width }.max() ?? 40)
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
