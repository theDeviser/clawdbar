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
/// Moods the file doesn't draw are acted out with the idle look plus a built-in
/// effect (thought puffs, a bob, sparks, a hop with "!", confetti, sound
/// waves, a dimmed nap with "z"). Tap = a small hop. Reduce motion shows each
/// mood's first frame, without movement.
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
              let data = try? Data(contentsOf: url) else { return nil }
        return decode(data)
    }

    /// A sprite from sprite.json data (also used to preview a fresh one).
    static func decode(_ data: Data) -> CustomSprite? {
        guard data.count < 256 * 1024, let file = try? JSONDecoder().decode(File.self, from: data) else { return nil }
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
        let own = frames["\(f.mood)"] ?? (f.mood == .building ? frames["working"] : nil)
        guard let list = own ?? frames["idle"] ?? frames.values.first else { return }
        let rows = list[f.still ? 0 : (f.tick / ticksPerFrame) % list.count]
        let w = rows.map(\.count).max() ?? 0, h = rows.count
        // Moods the artist didn't draw are acted out with the idle look.
        let acted = own == nil && f.mood != .idle
        let t = f.still ? 0 : f.tick
        var dy = 0, dim = false
        if acted {
            switch f.mood {
            case .working: dy = (t / 4) % 2
            case .building: dy = (t / 2) % 2
            case .alert: let k = f.moodTick % 18; dy = k < 6 ? [1, 2, 3, 3, 2, 1][k] : 0
            case .happy: let k = f.moodTick % 24; dy = k < 6 ? [1, 2, 3, 3, 2, 1][k] : 0
            case .listening: dy = (t / 6) % 2
            case .resting: dim = true
            default: break
            }
            if f.still { dy = 0 }
        }
        if f.trick != nil && !f.still { dy = [0, 1, 2, 3, 3, 2, 1, 0][min(f.trickTick, 7)] }
        let c = PixelCanvas(unit: Self.unit, origin: CGPoint(x: 0, y: (bounds.height - CGFloat(Self.maxHeight) * Self.unit) / 2), dx: 0, dy: dy)
        for (i, row) in rows.enumerated() {
            let y = h - 1 - i
            for (x, ch) in row.enumerated() {
                if let color = palette[ch] { c.fill(x, y, 1, 1, dim ? color.blended(withFraction: 0.35, of: .black) ?? color : color) }
            }
        }
        guard acted else { return }
        // Marks, in the top corners where a sprite is usually empty.
        let m = PixelCanvas(unit: Self.unit, origin: c.origin)
        let top = min(Self.maxHeight - 1, h + 1), right = max(0, w - 1)
        switch f.mood {
        case .thinking:
            let p = (t / 4) % 4
            if p > 0 { m.fill(right, top - 2, 1, 1, Palette.secondary) }
            if p > 1 { m.fill(right + 1, top - 1, 1, 1, Palette.secondary) }
            if p > 2 { m.fill(right + 2, top, 1, 1, Palette.secondary) }
        case .building:
            if (t / 2) % 3 == 0 { m.fill(right + 1, 2, 1, 1, Palette.amber); m.fill(right + 2, 4, 1, 1, Palette.primary) }
        case .alert:
            m.fill(right + 1, 4, 1, 4, Palette.amber); m.fill(right + 1, 2, 1, 1, Palette.amber)
        case .happy where f.moodTick < 30 && !f.still:
            let colours = [Palette.amber, Palette.green, Palette.primary, Palette.coralLight, Palette.red]
            for (i, x) in [-2, right + 2, 1, right, -1, right + 1].enumerated() {
                let y = Self.maxHeight - 1 - ((f.moodTick / 2 + i * 3) % Self.maxHeight)
                m.fill(x, y, 1, 1, colours[i % colours.count])
            }
        case .listening:
            let on = f.still || (t / 3) % 2 == 0
            m.fill(right + 1, h / 2, 1, 2, Palette.red)
            if on { m.fill(right + 2, h / 2 - 1, 1, 4, Palette.red) }
        case .resting:
            let p = f.still ? 0 : (t / 8) % 3
            let x = 0, y = min(Self.maxHeight - 4, h - 1 + p)
            m.fill(x, y + 3, 3, 1, Palette.secondary); m.fill(x + 2, y + 2, 1, 1, Palette.secondary)
            m.fill(x + 1, y + 1, 1, 1, Palette.secondary); m.fill(x, y, 3, 1, Palette.secondary)
        default: break
        }
    }

    private static func color(_ hex: String) -> NSColor? {
        let s = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        return NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255,
                       blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}
