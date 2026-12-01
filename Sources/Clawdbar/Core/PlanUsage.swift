import Foundation

/// Claude.ai plan usage (5-hour and weekly windows), read from the cache
/// Claude Code itself keeps in ~/.claude.json ("cachedUsageUtilization").
/// Local file only: no network, no credentials, no transcripts.
final class PlanUsage {
    struct Window: Equatable {
        var percent: Int
        var resetsAt: Date?
    }

    private(set) var fiveHour: Window?
    private(set) var sevenDay: Window?
    /// When Claude Code last fetched these numbers (it refreshes on its own
    /// schedule; Clawdbar never fetches).
    private(set) var fetchedAt: Date?
    var onUpdate: (() -> Void)?

    private let file: URL
    private var lastModified: Date?
    private var timer: Timer?

    init(file: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude.json")) {
        self.file = file
        _ = refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            guard let self = self, self.refresh() else { return }
            self.onUpdate?()
        }
    }

    /// A used-up window (weekly wins, since it lasts longer).
    var exhausted: (resetsAt: Date, weekly: Bool)? {
        if let w = sevenDay, w.percent >= 100, let r = w.resetsAt { return (r, true) }
        if let w = fiveHour, w.percent >= 100, let r = w.resetsAt { return (r, false) }
        return nil
    }

    /// Older than 30 minutes: nothing has refreshed it (no active session).
    var isStale: Bool { fetchedAt.map { Date().timeIntervalSince($0) > 30 * 60 } ?? false }

    /// "updated 12m ago" (nil if unknown).
    var ageText: String? {
        guard let f = fetchedAt else { return nil }
        let s = max(0, Int(Date().timeIntervalSince(f)))
        if s < 60 { return "updated just now" }
        if s < 3600 { return "updated \(s / 60)m ago" }
        if s < 86_400 { return "updated \(s / 3600)h ago" }
        return "updated \(s / 86_400)d ago"
    }

    /// Returns true when something visible changed.
    private func refresh() -> Bool {
        var changed = expire()
        guard let modified = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date,
              modified != lastModified else { return changed }
        lastModified = modified

        guard let data = try? Data(contentsOf: file),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let cache = root["cachedUsageUtilization"] as? [String: Any],
              let util = cache["utilization"] as? [String: Any]
        else { return changed }
        let fetched = (cache["fetchedAtMs"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue / 1000) }
        if fetched != fetchedAt { fetchedAt = fetched; changed = true }

        let five = Self.window(util["five_hour"]), seven = Self.window(util["seven_day"])
        if five != fiveHour || seven != sevenDay {
            fiveHour = five
            sevenDay = seven
            changed = true
        }
        _ = expire()
        return changed
    }

    /// A window whose reset time has passed shows 0%, not a stale number.
    private func expire() -> Bool {
        let now = Date()
        var changed = false
        if let r = fiveHour?.resetsAt, r < now { fiveHour = Window(percent: 0, resetsAt: nil); changed = true }
        if let r = sevenDay?.resetsAt, r < now { sevenDay = Window(percent: 0, resetsAt: nil); changed = true }
        return changed
    }

    private static func window(_ any: Any?) -> Window? {
        guard let w = any as? [String: Any],
              let value = (w["utilization"] as? NSNumber)?.doubleValue else { return nil }
        return Window(percent: Int(value.rounded()), resetsAt: (w["resets_at"] as? String).flatMap(parseDate))
    }

    private static func parseDate(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }
}
