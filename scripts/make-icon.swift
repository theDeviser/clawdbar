// Renders Resources/AppIcon.icns: Clawd (drawn by the app's own ClawdSprite)
// standing on a little Touch Bar, on the standard macOS icon plate.
//   make icon
import AppKit

@main
enum MakeIcon {
    static func render(_ px: Int) -> Data {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let k = CGFloat(px) / 1024
        let t = NSAffineTransform(); t.scale(by: k); t.concat()

        // Plate: 824 pt rounded square on the 1024 grid, dark like the bar.
        let plate = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
        NSGradient(starting: NSColor(white: 0.20, alpha: 1), ending: NSColor(white: 0.05, alpha: 1))!.draw(in: plate, angle: -90)
        NSColor(white: 1, alpha: 0.08).setStroke(); plate.lineWidth = 4; plate.stroke()

        // Touch Bar strip with a limit bar.
        let strip = NSBezierPath(roundedRect: NSRect(x: 190, y: 232, width: 644, height: 92), xRadius: 22, yRadius: 22)
        NSColor.black.setFill(); strip.fill()
        NSColor(white: 1, alpha: 0.14).setStroke(); strip.lineWidth = 3; strip.stroke()
        Palette.track.setFill()
        NSBezierPath(roundedRect: NSRect(x: 250, y: 264, width: 524, height: 28), xRadius: 14, yRadius: 14).fill()
        Palette.coral.setFill()
        NSBezierPath(roundedRect: NSRect(x: 250, y: 264, width: 330, height: 28), xRadius: 14, yRadius: 14).fill()

        // Clawd: his pixels span x 2…18, y 1…7 of the 22×12 grid (2.5 pt
        // each), so centre on (10.5, 4.5) px and scale to ~600 wide.
        let s: CGFloat = 14
        let c = NSAffineTransform(); c.translateX(by: 512 - 26.25 * s, yBy: 590 - 11.25 * s); c.scale(by: s); c.concat()
        let frame = Frame(mood: .idle, tick: 2, moodTick: 0, trick: nil, trickTick: 0, hat: .none, still: true)
        ClawdSprite().draw(frame, in: NSRect(x: 0, y: 0, width: 55, height: 30))

        NSGraphicsContext.current = nil
        return rep.representation(using: .png, properties: [:])!
    }

    static func main() throws {
        let out = URL(fileURLWithPath: CommandLine.arguments[1])
        try? FileManager.default.removeItem(at: out)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        for size in [16, 32, 128, 256, 512] {
            try render(size).write(to: out.appendingPathComponent("icon_\(size)x\(size).png"))
            try render(size * 2).write(to: out.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
        }
    }
}
