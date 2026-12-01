import AppKit

/// A mascot drawn from a small pixel-art file, so anyone (or Claude, with the
/// `clawdbar-mascot` skill) can make one without touching code:
///
///     ~/.clawdbar/mascots/<id>/sprite.json
///     {
///       "name": "Sunny",
///       "palette": { "o": "#D77757", "k": "#1F1A17", "w": "#FFFFFF" },
///       "fps": 4,
///       "frames": {
///         "idle":     [["..oooo..", ".okook..", ...], [...]],
///         "thinking": [...], "working": [...], "alert": [...],
///         "happy": [...], "listening": [...]
///       }
///     }
///
/// Rows run top to bottom, one character per pixel; "." or any character not
/// in the palette is clear. At most 22 × 12 pixels (2.5 pt each, like Clawd).
/// Missing moods fall back to "idle". Tap = a small hop. Reduce motion shows
/// each mood's first frame.
struct CustomSprite: Sprite {
    static let maxWidth = 22, maxHeight = 12
    private static let unit: CGFloat = 2.5

    let name: String
    let size: NSSize
    private let palette: [Character: NSColor]
    private let frames: [String: [[String]]]
    private let ticksPerFrame: Int

    private struct File: Decodable {
        let name: String
        let palette: [String: String]
        let fps: Double?
        let frames: [String: [[String]]]
    }

    /// Your own mascots.
    static var directory: URL { Config.directory.appendingPathComponent("mascots", isDirectory: true) }
    /// Community mascots shipped with the app (the repo's mascots/ folder).
    static var bundled: URL? { Bundle.main.resourceURL?.appendingPathComponent("Mascots", isDirectory: true) }

    private static var folders: [URL] { [directory] + [bundled].compactMap { $0 } }

    /// Mascots that have a sprite (drafts waiting for Claude are skipped).
    /// Yours come first; a community mascot with the same id is hidden.
    static func ids() -> [String] {
        var seen = Set<String>(), out: [String] = []
        for dir in folders {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
            for n in names.sorted() where !seen.contains(n)
                && FileManager.default.fileExists(atPath: dir.appendingPathComponent("\(n)/sprite.json").path) {
                seen.insert(n)
                out.append(n)
            }
        }
        return out
    }

    static func load(_ id: String) -> CustomSprite? {
        guard !id.contains("/"), !id.hasPrefix(".") else { return nil }
        let candidates = folders.map { $0.appendingPathComponent(id).appendingPathComponent("sprite.json") }
        guard let url = candidates.first(where: { FileManager.default.fileExists(atPath: $0.path) }),
              let data = try? Data(contentsOf: url), data.count < 256 * 1024,
              let file = try? JSONDecoder().decode(File.self, from: data) else { return nil }
        return CustomSprite(file)
    }

    private init?(_ file: File) {
        var palette: [Character: NSColor] = [:]
        for (key, hex) in file.palette {
            guard let ch = key.first, key.count == 1, ch != ".", let color = Self.color(hex) else { continue }
            palette[ch] = color
        }
        let frames = file.frames.mapValues { $0.map { Array($0.prefix(Self.maxHeight)).map { String($0.prefix(Self.maxWidth)) } } }
            .filter { !$0.value.isEmpty }
        guard !palette.isEmpty, !frames.isEmpty else { return nil }
        let widest = frames.values.flatMap { $0 }.flatMap { $0 }.map(\.count).max() ?? 1
        name = String(file.name.prefix(24))
        size = NSSize(width: CGFloat(max(widest, 4)) * Self.unit, height: 30)
        self.palette = palette
        self.frames = frames
        ticksPerFrame = max(1, Int((15 / max(0.5, min(file.fps ?? 4, 15))).rounded()))
    }

    func draw(_ f: Frame, in bounds: NSRect) {
        let fallback = f.mood == .building ? frames["working"] : nil
        guard let list = frames["\(f.mood)"] ?? fallback ?? frames["idle"] ?? frames.values.first else { return }
        let rows = list[f.still ? 0 : (f.tick / ticksPerFrame) % list.count]
        let hop = (f.trick == nil || f.still) ? 0 : [0, 1, 2, 3, 3, 2, 1, 0][min(f.trickTick, 7)]
        let c = PixelCanvas(unit: Self.unit, origin: CGPoint(x: 0, y: (bounds.height - CGFloat(Self.maxHeight) * Self.unit) / 2), dx: 0, dy: hop)
        for (i, row) in rows.enumerated() {
            let y = rows.count - 1 - i
            for (x, ch) in row.enumerated() {
                if let color = palette[ch] { c.fill(x, y, 1, 1, color) }
            }
        }
    }

    private static func color(_ hex: String) -> NSColor? {
        let s = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        return NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                       blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}
