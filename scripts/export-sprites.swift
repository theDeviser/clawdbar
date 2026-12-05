// Exports every mascot frame the app can draw into docs/sprites.js, so the
// website plays exactly what the Touch Bar shows (no second copy of the art).
// Each frame is rendered by the app's own sprite code at 1 bitmap pixel per
// sprite pixel, then stored as rows of palette letters with a duration.
//   make site
import AppKit

@main
enum ExportSprites {
    struct Out: Encodable {
        var name: String
        var width: Int
        var height: Int
        var palette: [String: String] = [:]
        var moods: [String: [Run]] = [:]
        var tricks: [String: [Run]] = [:]
        var author: String? = nil
        var github: String? = nil
        var description: String? = nil
        var role: String? = nil
        var catchphrase: String? = nil
        var story: String? = nil
    }
    /// One frame and how many 1/15 s ticks it lasts.
    struct Run: Encodable { let rows: [String]; let ticks: Int }

    static let letters = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")

    static func export(name: String, sprite: Sprite, unit: CGFloat, hat: Hat) -> Out {
        let w = Int((sprite.size.width / unit).rounded()), h = Int((30 / unit).rounded())
        var out = Out(name: name, width: w, height: h)
        var codes: [String: Character] = [:]

        func grab(_ f: Frame) -> [String] {
            let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                                       samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                       bytesPerRow: 0, bitsPerPixel: 0)!
            let ctx = NSGraphicsContext(bitmapImageRep: rep)!
            ctx.shouldAntialias = false
            NSGraphicsContext.current = ctx
            let t = NSAffineTransform(); t.scale(by: 1 / unit); t.concat()
            sprite.draw(f, in: NSRect(x: 0, y: 0, width: sprite.size.width, height: 30))
            NSGraphicsContext.current = nil
            return (0..<h).map { y in
                String((0..<w).map { x -> Character in
                    guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), c.alphaComponent > 0.5 else { return "." }
                    let hex = String(format: "#%02X%02X%02X", Int(c.redComponent * 255), Int(c.greenComponent * 255), Int(c.blueComponent * 255))
                    if let ch = codes[hex] { return ch }
                    let ch = letters[codes.count]
                    codes[hex] = ch
                    out.palette[String(ch)] = hex
                    return ch
                })
            }
        }

        /// Samples `ticks` frames and merges repeats into runs.
        func runs(_ ticks: Int, _ make: (Int) -> Frame) -> [Run] {
            var list: [Run] = []
            for t in 0..<ticks {
                let rows = grab(make(t))
                if let last = list.last, last.rows == rows { list[list.count - 1] = Run(rows: rows, ticks: last.ticks + 1) }
                else { list.append(Run(rows: rows, ticks: 1)) }
            }
            return list
        }

        for mood in Mood.allCases {
            out.moods[mood.title] = runs(mood == .idle ? 80 : 24) {
                Frame(mood: mood, tick: $0, moodTick: $0, trick: nil, trickTick: 0, hat: hat, still: false)
            }
        }
        for trick in Trick.allCases {
            out.tricks["\(trick)"] = runs(Trick.length) {
                Frame(mood: .idle, tick: 2, moodTick: 0, trick: trick, trickTick: $0, hat: hat, still: false)
            }
        }
        return out
    }

    static func main() throws {
        let args = CommandLine.arguments
        let dest = URL(fileURLWithPath: args[1])
        var all: [Out] = [
            export(name: "Clawd", sprite: ClawdSprite(), unit: 2.5, hat: .none),
            export(name: "Clawd · Santa", sprite: ClawdSprite(), unit: 2.5, hat: .santa),
            export(name: "Clawd · Propeller", sprite: ClawdSprite(), unit: 2.5, hat: .propeller),
            export(name: "Clawd · Headphones", sprite: ClawdSprite(), unit: 2.5, hat: .headphones),
            export(name: "Clawd · Chef", sprite: ClawdSprite(), unit: 2.5, hat: .chef),
            export(name: "Sparky", sprite: SparkySprite(), unit: 2, hat: .none),
        ]
        // Community mascots: already pixel files; convert to the same shape.
        for path in args.dropFirst(2) {
            guard let data = FileManager.default.contents(atPath: path),
                  let j = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let frames = j["frames"] as? [String: [[String]]],
                  let palette = j["palette"] as? [String: String] else { continue }
            let ticks = max(1, Int((15 / ((j["fps"] as? Double) ?? 4)).rounded()))
            let width = frames.values.flatMap { $0 }.flatMap { $0 }.map(\.count).max() ?? 0
            var o = Out(name: j["name"] as? String ?? "Mascot", width: width, height: 12, palette: palette)
            o.author = j["author"] as? String; o.github = j["github"] as? String; o.description = j["description"] as? String
            o.role = j["role"] as? String; o.catchphrase = j["catchphrase"] as? String; o.story = j["story"] as? String
            let names = ["idle": "Idle", "thinking": "Thinking", "working": "Working", "building": "Building", "alert": "Needs you",
                         "happy": "Done", "listening": "Listening", "resting": "Resting"]
            for (k, v) in frames { o.moods[names[k] ?? k] = v.map { Run(rows: $0, ticks: ticks) } }
            all.append(o)
        }
        let enc = JSONEncoder()
        enc.outputFormatting = [.sortedKeys]
        let json = String(data: try enc.encode(all), encoding: .utf8)!
        try ("// Generated by scripts/export-sprites.swift (make site). Do not edit.\nwindow.CLAWDBAR_SPRITES = " + json + ";\n")
            .write(to: dest, atomically: true, encoding: .utf8)
        print("wrote \(dest.path) (\(json.utf8.count / 1024) KB, \(all.count) mascots)")
        let dir = dest.deletingLastPathComponent().appendingPathComponent("scenes")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for entry in SceneCatalog.all {
            // Each ending gets its own sheet and cards; the plain <id>.png is
            // the showcase roll. Both at the stage width of the bar with limit
            // bars; the showcase roll also at the wider stages the rings leave.
            var endings: [Ending] = []
            for (i, name) in entry.type.endings.enumerated() {
                let v = entry.type.init(frame: .zero)
                let slug = Self.slug(name)
                try exportScene(v, ending: i, width: stageWidth, to: dir.appendingPathComponent("\(entry.id)-\(slug).png"))
                endings.append(Ending(name: name, slug: slug, length: v.playLength, cards: cards(v), sounds: sounds(v), frames: "\(entry.id)-\(slug).png"))
            }
            var wider: [Cut] = []
            // The side project plays in the gap between the status and the
            // timer, so it gets the narrower stages that leaves too.
            for w in widerStages + (entry.whileWorking ? workingStages : []) {
                let v = entry.type.init(frame: .zero)
                let file = "\(entry.id)-w\(w).png"
                try exportScene(v, ending: nil, width: w, to: dir.appendingPathComponent(file))
                wider.append(Cut(width: w, length: v.playLength, cards: cards(v), frames: file))
            }
            let view = entry.type.init(frame: .zero)
            try exportScene(view, ending: nil, width: stageWidth, to: dir.appendingPathComponent(entry.id + ".png"))
            try exportCards(view, title: entry.title, endings: endings, wider: wider, to: dir.appendingPathComponent(entry.id + ".json"))
        }
    }

    /// The scene's speech bubbles, narration boxes and impact words as tick
    /// ranges, its poster frame and credits, so the page can lay the text over
    /// the frames like the bar does. Uses the same roll as the sheet
    /// (exportScene ran restart() already). Speech x, y are sprite pixels on
    /// the sheet's stage (`width` × 12).
    /// Stage widths in sprite pixels (2.5 pt each, 12 to the 30 pt bar): the
    /// status area of the 624 pt bar with two limit bars (115), with the rings
    /// dial (175) and with the dial and its legend (163).
    static let stageWidth = 115
    static let widerStages = [163, 175]
    /// The gap the side project gets on the website's bar (status 150 pt,
    /// timer 44 pt): with limit bars, the rings, and the rings and legend.
    static let workingStages = [44, 70, 96]
    /// The showcase roll at another stage width, for a bar with rings.
    struct Cut: Encodable { let width: Int, length: Int, cards: [Card], frames: String }
    struct Card: Encodable { let from: Int, to: Int, text: String, kind: String, x: Int?, y: Int?, color: String }
    /// One ending: its name, file-name slug, length in ticks, cards, sounds and sheet.
    struct Ending: Encodable { let name: String, slug: String, length: Int, cards: [Card], sounds: [Sound], frames: String }
    /// A sound cue at a tick; the page plays docs/sounds/<cue>.wav.
    struct Sound: Encodable { let t: Int, cue: String }

    static func sounds(_ view: SceneView) -> [Sound] {
        (0..<view.playLength).compactMap { t in view.sound(at: t).map { Sound(t: t, cue: $0.rawValue) } }
    }

    /// "Blue K.O." → "blue-k-o", "Clawd Max" → "clawd-max".
    static func slug(_ name: String) -> String {
        name.lowercased().map { $0.isLetter || $0.isNumber ? String($0) : "-" }.joined()
            .split(separator: "-").joined(separator: "-")
    }

    static func cards(_ view: SceneView) -> [Card] {
        view.cards.map { c -> Card in
            let rgb = c.card.color.usingColorSpace(.sRGB) ?? .white
            let hex = String(format: "#%02X%02X%02X", Int(rgb.redComponent * 255), Int(rgb.greenComponent * 255), Int(rgb.blueComponent * 255))
            switch c.card.kind {
            case .speech(let x, let y): return Card(from: c.from, to: c.to, text: c.card.text, kind: "speech", x: x, y: y, color: hex)
            case .narration: return Card(from: c.from, to: c.to, text: c.card.text, kind: "narration", x: nil, y: nil, color: hex)
            case .impact: return Card(from: c.from, to: c.to, text: c.card.text, kind: "impact", x: nil, y: nil, color: hex)
            }
        }
    }

    static func exportCards(_ view: SceneView, title: String, endings: [Ending], wider: [Cut], to url: URL) throws {
        struct Person: Encodable { let name: String, github: String }
        struct File: Encodable { let title: String, caption: String, width: Int, poster: Int, length: Int, credit: Person, idea: Person?, cards: [Card], sounds: [Sound], endings: [Ending], wider: [Cut] }
        let kind = type(of: view)
        let cards = Self.cards(view)
        let cr = kind.credit
        let idea = cr.ideaGithub.map { Person(name: cr.ideaName ?? $0, github: $0) }
        let file = File(title: title, caption: view.liveCaption, width: stageWidth, poster: kind.posterTick, length: view.playLength,
                        credit: Person(name: cr.name, github: cr.github), idea: idea, cards: cards, sounds: Self.sounds(view), endings: endings, wider: wider)
        let enc = JSONEncoder(); enc.outputFormatting = [.sortedKeys]
        try enc.encode(file).write(to: url)
        print("wrote \(url.path) (\(cards.count) cards)")
    }

    /// Scenes as frame sheets for the website: every tick
    /// of the 30 s script on a `width` × 12 stage, one sprite pixel per image
    /// pixel, transparent, 15 frames to a row. The page draws them over its
    /// own black glass (and snow), so the bar and the site share one script.
    static func exportScene(_ view: SceneView, ending: Int?, width w: Int, to url: URL) throws {
        let h = 12, cols = 15
        view.u = 1; view.showsCaption = false
        view.frame = NSRect(x: 0, y: 0, width: w, height: h)
        // The website's fixed cut: the showcase roll, and a sample 5-hour bar.
        view.seed = type(of: view).showcaseSeed
        view.context = SceneContext(fivePercent: 86, fiveResetsAt: nil)
        view.forcedEnding = ending
        view.restart()
        let n = view.playLength
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w * cols, pixelsHigh: h * ((n + cols - 1) / cols),
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.shouldAntialias = false
        let rows = (n + cols - 1) / cols
        for t in 0..<n {
            view.tick = t
            NSGraphicsContext.current?.saveGraphicsState()
            let tr = NSAffineTransform()
            tr.translateX(by: CGFloat((t % cols) * w), yBy: CGFloat((rows - 1 - t / cols) * h)); tr.concat()
            view.draw(NSRect(x: 0, y: 0, width: w, height: h))
            NSGraphicsContext.current?.restoreGraphicsState()
        }
        NSGraphicsContext.restoreGraphicsState()
        try rep.representation(using: .png, properties: [:])!.write(to: url)
        print("wrote \(url.path)")
    }
}
