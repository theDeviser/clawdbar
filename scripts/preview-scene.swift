// Renders a scene without a Touch Bar, from the app's own drawing code:
//   build/scene-preview/<id>.png   key frames (plus the Reduce motion poster)
//   build/scene-preview/<id>.gif   the whole 30 s, at 15 fps
// at the bar's scale (one sprite pixel = 2.5 pt) on a 240 × 30 pt stage,
// drawn at 2× for crispness. Built and run by `make scene-preview SCENE=<id>`.
//   usage: preview-scene <id> <out-dir> [seed]
import AppKit
import ImageIO
import UniformTypeIdentifiers

@main
struct PreviewScene {
    /// The stage on the bar: about 290 pt with limit bars, 450 pt with rings
    /// (WIDTH=… to try others).
    static let stage = NSSize(width: Double(ProcessInfo.processInfo.environment["WIDTH"] ?? "") ?? 300, height: 30)
    static let scale: CGFloat = 2

    static func main() throws {
        let args = CommandLine.arguments
        let ids = SceneCatalog.all.map(\.id).joined(separator: ", ")
        guard args.count >= 3, let entry = SceneCatalog.entry(args[1]) else {
            FileHandle.standardError.write("usage: make scene-preview SCENE=<id> [SEED=n]   (scenes: \(ids))\n".data(using: .utf8)!)
            exit(2)
        }
        let out = URL(fileURLWithPath: args[2], isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let type = entry.type
        let seed = args.count > 3 ? UInt64(args[3]) ?? type.showcaseSeed : type.showcaseSeed

        let v = type.init(frame: NSRect(origin: .zero, size: stage))
        var ctx = SceneContext()   // a sample bar: 86% of the 5-hour limit, resetting in 2 h 14 min
        ctx.fivePercent = 86
        ctx.fiveResetsAt = Date().addingTimeInterval(2 * 3600 + 14 * 60)
        v.context = ctx
        v.seed = seed
        // ENDING=2 or ENDING="Clawd Max" plays that ending instead of the roll.
        if let e = ProcessInfo.processInfo.environment["ENDING"], !e.isEmpty {
            v.forcedEnding = Int(e) ?? type.endings.firstIndex { $0.lowercased() == e.lowercased() }
        }
        v.restart()
        let length = v.playLength

        // Key frames: every ~2 s, plus the middle of each speech bubble or caption.
        var ticks = Array(stride(from: 10, to: length, by: 28))
        ticks += v.cards.map { ($0.from + $0.to) / 2 }
        ticks = Array(Set(ticks)).sorted()
        // TICKS=96,389 renders just those frames.
        if let list = ProcessInfo.processInfo.environment["TICKS"], !list.isEmpty {
            ticks = list.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        }
        try sheet(v, ticks: ticks, poster: type.posterTick).write(to: out.appendingPathComponent("\(entry.id).png"))
        try gif(v, length: length, to: out.appendingPathComponent("\(entry.id).gif"))
        let cards = v.cards.map { "  \($0.from)–\($0.to)  \($0.card.text)" }.joined(separator: "\n")
        // The GIF is silent: list the beats (what the bar does) and sounds by tick.
        let cues = (0..<length).compactMap { t -> String? in
            let b = v.beat(at: t).map { "beat \($0)" }, s = v.sound(at: t).map { "sound \($0.rawValue)" }
            let parts = [b, s].compactMap { $0 }
            return parts.isEmpty ? nil : "  \(t)  " + parts.joined(separator: ", ")
        }.joined(separator: "\n")
        print("""
        \(entry.title) (seed \(seed), poster tick \(type.posterTick), \(length) ticks\(type.endings.isEmpty ? "" : ", endings: " + type.endings.joined(separator: " · ")))
        Bubbles and captions:
        \(cards.isEmpty ? "  none" : cards)
        Beats and sounds:
        \(cues.isEmpty ? "  none" : cues)
        wrote \(out.path)/\(entry.id).png and .gif
        """)
    }

    /// One frame of the stage over black, at 2×.
    static func frame(_ v: SceneView, tick: Int, captions: Bool = true) -> NSBitmapImageRep {
        let w = Int(stage.width * scale), h = Int(stage.height * scale)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let tr = NSAffineTransform(); tr.scale(by: scale); tr.concat()
        NSColor.black.setFill(); NSRect(origin: .zero, size: stage).fill()
        v.showsCaption = captions
        v.tick = tick
        v.draw(v.bounds)
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    /// Key frames stacked with their tick, then the poster (no captions, as under Reduce motion).
    static func sheet(_ v: SceneView, ticks: [Int], poster: Int) throws -> Data {
        let rows = ticks.map { ("t=\($0)  \(String(format: "%.1f", Double($0) / 15)) s", frame(v, tick: $0)) }
            + [("poster (Reduce motion)", frame(v, tick: poster, captions: false))]
        let label: CGFloat = 150, rowH = stage.height * scale + 12
        let W = Int(label + stage.width * scale + 12), H = Int(CGFloat(rows.count) * rowH + 6)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor(white: 0.14, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
        for (i, (text, img)) in rows.enumerated() {
            let y = CGFloat(H) - CGFloat(i + 1) * rowH
            NSString(string: text).draw(at: NSPoint(x: 8, y: y + rowH / 2 - 8),
                                        withAttributes: [.foregroundColor: NSColor.white, .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)])
            img.draw(in: NSRect(x: label, y: y + 6, width: stage.width * scale, height: stage.height * scale))
        }
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])!
    }

    /// Every tick of the script, looping, at 15 fps.
    static func gif(_ v: SceneView, length: Int, to url: URL) throws {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, length, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        let props = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1.0 / 15,
                                                      kCGImagePropertyGIFUnclampedDelayTime: 1.0 / 15]] as CFDictionary
        for t in 0..<length {
            if let img = frame(v, tick: t).cgImage { CGImageDestinationAddImage(dest, img, props) }
        }
        guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
    }
}
