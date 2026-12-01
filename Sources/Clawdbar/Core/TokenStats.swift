import Foundation

/// Opt-in token counts (Settings → Advanced). Claude Code records each
/// project's last-session totals as plain numbers in ~/.claude.json
/// (`lastTotalInputTokens`, `…OutputTokens`, `…CacheReadInputTokens`,
/// `…CacheCreationInputTokens`, `lastStartTime`), written when a session
/// ends. Only those numbers are read: no transcripts, no prompt text.
enum TokenStats {
    struct Totals {
        var input = 0, output = 0, cacheRead = 0, cacheWrite = 0
        var startedAt: Date?
        var total: Int { input + output + cacheRead + cacheWrite }
    }

    private static var file: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude.json") }

    private static func projects() -> [String: [String: Any]] {
        guard let data = try? Data(contentsOf: file),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        return root["projects"] as? [String: [String: Any]] ?? [:]
    }

    private static func totals(_ p: [String: Any]) -> Totals? {
        func n(_ k: String) -> Int { (p[k] as? NSNumber)?.intValue ?? 0 }
        var t = Totals(input: n("lastTotalInputTokens"), output: n("lastTotalOutputTokens"),
                       cacheRead: n("lastTotalCacheReadInputTokens"), cacheWrite: n("lastTotalCacheCreationInputTokens"))
        if let ms = p["lastStartTime"] as? NSNumber { t.startedAt = Date(timeIntervalSince1970: ms.doubleValue / 1000) }
        return t.total > 0 ? t : nil
    }

    /// The last finished session in a project, matched by folder name (the
    /// relay only ever sends the name, never the path).
    static func lastSession(project: String) -> Totals? {
        projects().filter { ($0.key as NSString).lastPathComponent == project }
            .compactMap { totals($0.value) }
            .max { ($0.startedAt ?? .distantPast) < ($1.startedAt ?? .distantPast) }
    }

    /// Sessions started today, one (the last) per project.
    static func today() -> (tokens: Int, projects: Int) {
        let list = projects().values.compactMap(totals).filter { $0.startedAt.map(Calendar.current.isDateInToday) ?? false }
        return (list.reduce(0) { $0 + $1.total }, list.count)
    }

    /// 1_240_000 → "1.24M", 820_400 → "820k".
    static func short(_ n: Int) -> String {
        if n >= 1_000_000 { return String(format: n >= 10_000_000 ? "%.0fM" : "%.2fM", Double(n) / 1_000_000) }
        if n >= 1_000 { return "\(n / 1_000)k" }
        return "\(n)"
    }
}
