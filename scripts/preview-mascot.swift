// Renders mascot sprite files without a Touch Bar, from the app's own drawing
// code (CustomSprite), for the mascot-request issues and for local checks:
//   <out>/<name>.png   every mood, frame by frame, plus the Reduce motion still
//   <out>/<name>.gif   all eight moods in turn, 2 s each, at 15 fps
// One sprite pixel = 2.5 pt on the 30 pt bar, drawn at 4× on black.
// Built and run by `make mascot-preview SPRITE=path/to/sprite.json`.
//   usage: preview-mascot <out-dir> <sprite.json>...
import AppKit
import ImageIO
import UniformTypeIdentifiers

@main
struct PreviewMascot {
    static let slot = NSSize(width: 70, height: 30)   // the sprite plus room for its mood marks
    static let scale: CGFloat = 4
    static let moods: [Mood] = [.idle, .thinking, .working, .building, .alert, .happy, .listening, .resting]

    static func main() throws {
        let args = CommandLine.arguments
        guard args.count >= 3 else {
            FileHandle.standardError.write("usage: preview-mascot <out-dir> <sprite.json>...\n".data(using: .utf8)!)
            exit(2)
        }
        let out = URL(fileURLWithPath: args[1], isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        var failed = false
        for path in args.dropFirst(2) {
            let url = URL(fileURLWithPath: path)
            guard let data = try? Data(contentsOf: url), let sprite = CustomSprite.decode(data) else {
                FileHandle.standardError.write("\(path): not a readable sprite.json\n".data(using: .utf8)!)
                failed = true
                continue
            }
            // variants/v2.json → v2; mascots/dino/sprite.json → dino
            let base = url.deletingPathExtension().lastPathComponent
            let name = base == "sprite" ? url.deletingLastPathComponent().lastPathComponent : base
            try sheet(sprite).write(to: out.appendingPathComponent("\(name).png"))
            try gif(sprite, to: out.appendingPathComponent("\(name).gif"))
            print("\(sprite.name): wrote \(name).png and \(name).gif")
        }
        exit(failed ? 1 : 0)
    }

    static func frame(_ s: CustomSprite, mood: Mood, tick: Int, still: Bool = false) -> NSBitmapImageRep {
        let w = Int(slot.width * scale), h = Int(slot.height * scale)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let tr = NSAffineTransform(); tr.scale(by: scale); tr.concat()
        NSColor.black.setFill(); NSRect(origin: .zero, size: slot).fill()
        let t = still ? 0 : tick
        s.draw(Frame(mood: mood, tick: t, moodTick: t, trick: nil, trickTick: 0, hat: .none, still: still),
               in: NSRect(x: 6, y: 0, width: slot.width - 12, height: slot.height))
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }

    /// One row per mood: four moments a second apart, then the Reduce motion still.
    static func sheet(_ s: CustomSprite) throws -> Data {
        let ticks = [0, 4, 8, 12]
        let label: CGFloat = 110, cellW = slot.width * scale, cellH = slot.height * scale
        let gap: CGFloat = 8, rowH = cellH + gap, head: CGFloat = 28
        let W = Int(label + CGFloat(ticks.count + 1) * (cellW + gap) + gap)
        let H = Int(head + CGFloat(moods.count) * rowH + gap)
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        let text: [NSAttributedString.Key: Any] = [.foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 13, weight: .medium)]
        let dim: [NSAttributedString.Key: Any] = [.foregroundColor: NSColor(white: 0.7, alpha: 1), .font: NSFont.systemFont(ofSize: 11)]
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor(white: 0.14, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
        NSString(string: s.name).draw(at: NSPoint(x: 8, y: CGFloat(H) - head + 6), withAttributes: text)
        for (i, title) in (ticks.map { String(format: "%.1f s", Double($0) / 15) } + ["Reduce motion"]).enumerated() {
            NSString(string: title).draw(at: NSPoint(x: label + gap + CGFloat(i) * (cellW + gap), y: CGFloat(H) - head + 7), withAttributes: dim)
        }
        for (r, mood) in moods.enumerated() {
            let y = CGFloat(H) - head - CGFloat(r + 1) * rowH
            NSString(string: "\(mood)").draw(at: NSPoint(x: 8, y: y + cellH / 2 - 8), withAttributes: text)
            let cells = ticks.map { frame(s, mood: mood, tick: $0) } + [frame(s, mood: mood, tick: 0, still: true)]
            for (i, img) in cells.enumerated() {
                img.draw(in: NSRect(x: label + gap + CGFloat(i) * (cellW + gap), y: y, width: cellW, height: cellH))
            }
        }
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])!
    }

    /// Every mood for 2 s, with its name above, looping.
    static func gif(_ s: CustomSprite, to url: URL) throws {
        let per = 30, length = per * moods.count, band: CGFloat = 22
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, length, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
        let props = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1.0 / 15,
                                                      kCGImagePropertyGIFUnclampedDelayTime: 1.0 / 15]] as CFDictionary
        let W = Int(slot.width * scale), H = Int(slot.height * scale + band)
        let attrs: [NSAttributedString.Key: Any] = [.foregroundColor: NSColor(white: 0.8, alpha: 1), .font: NSFont.systemFont(ofSize: 12, weight: .medium)]
        for t in 0..<length {
            let mood = moods[t / per]
            let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: W, pixelsHigh: H, bitsPerSample: 8,
                                       samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                       bytesPerRow: 0, bitsPerPixel: 0)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            NSColor(white: 0.14, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
            frame(s, mood: mood, tick: t % per).draw(in: NSRect(x: 0, y: 0, width: CGFloat(W), height: slot.height * scale))
            NSString(string: "\(mood)").draw(at: NSPoint(x: 8, y: slot.height * scale + 4), withAttributes: attrs)
            NSGraphicsContext.restoreGraphicsState()
            if let img = rep.cgImage { CGImageDestinationAddImage(dest, img, props) }
        }
        guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
    }
}
