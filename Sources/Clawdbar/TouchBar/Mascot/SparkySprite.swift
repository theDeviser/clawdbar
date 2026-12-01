import AppKit

/// Sparky — an alternative character: a round critter with a spark on its
/// antenna whose colour carries the mood. Grid 20×15, 1 px = 2 pt.
struct SparkySprite: Sprite {
    let size = NSSize(width: 40, height: 30)

    func draw(_ f: Frame, in bounds: NSRect) {
        let t = f.tick, since = f.moodTick, pulse = (t / 3) % 2 == 0
        var dy = 0
        if !f.still {
            switch f.mood {
            case .idle: dy = (t / 12) % 2
            case .thinking: dy = (t / 9) % 2
            case .working, .building: dy = (t / 3) % 2
            case .listening: dy = (t / 5) % 2
            case .happy: let k = since % 24; dy = k < 6 ? [0, 1, 2, 2, 1, 0][k] : 0
            case .alert: let k = since % 18; dy = k < 5 ? [0, 1, 2, 1, 0][k] : 0
            case .resting: dy = 0
            }
            if f.trick != nil, f.trickTick < 6 { dy = [1, 2, 2, 2, 1, 0][f.trickTick] }
        }
        var c = PixelCanvas(unit: 2, origin: CGPoint(x: 0, y: (bounds.height - 30) / 2))
        c.dy = dy

        let coral = Palette.coral, shade = Palette.coralShade, ink = Palette.ink
        let stepping = (f.mood == .working || f.mood == .building) && !f.still
        c.fill(5, stepping && pulse ? 1 : 0, 2, 1, shade)
        c.fill(10, stepping && !pulse ? 1 : 0, 2, 1, shade)
        c.fill(4, 1, 9, 1, coral); c.fill(3, 2, 11, 5, coral); c.fill(4, 7, 9, 1, coral)
        c.fill(4, 6, 1, 1, Palette.coralLight)

        switch f.mood {
        case .working, .building:
            let a = f.still ? 0 : (t / 3) % 2
            c.fill(2, 3 + a, 1, 2, coral); c.fill(14, 4 - a, 1, 2, coral)
        case .alert, .happy:
            c.fill(2, 5, 1, 2, coral); c.fill(14, 5, 1, 2, coral)
        default:
            c.fill(2, 3, 1, 2, coral); c.fill(14, 3, 1, 2, coral)
        }

        switch f.mood {
        case .happy:
            for x in [4, 9] { c.fill(x, 4, 1, 1, ink); c.fill(x + 1, 5, 2, 1, ink); c.fill(x + 3, 4, 1, 1, ink) }
        case .thinking:
            c.fill(6, 5, 2, 2, ink); c.fill(11, 5, 2, 2, ink)
        case .resting:
            c.fill(5, 4, 2, 1, ink); c.fill(10, 4, 2, 1, ink)
        default:
            if !f.still && t % 48 < 2 { c.fill(5, 4, 2, 1, ink); c.fill(10, 4, 2, 1, ink) }
            else { c.fill(5, 4, 2, 2, ink); c.fill(10, 4, 2, 2, ink) }
        }
        if f.mood == .listening { c.fill(8, 2, 1, 2, ink) }

        c.fill(8, 8, 1, 2, shade)
        let spark: NSColor = {
            if f.hat == .santa { return Palette.primary }
            switch f.mood {
            case .idle: return Palette.coralLight
            case .thinking: return f.still || pulse ? Palette.amber : Palette.primary
            case .working, .building: return f.still || pulse ? coral : Palette.primary
            case .alert: return f.still || pulse ? Palette.amber : shade
            case .happy: return Palette.green
            case .listening: return f.still || pulse ? Palette.red : Palette.primary
            case .resting: return shade
            }
        }()
        c.fill(8, 10, 1, 3, spark); c.fill(7, 11, 3, 1, spark)

        c.dy = 0
        switch f.mood {
        case .alert: c.fill(18, 5, 1, 4, Palette.amber); c.fill(18, 3, 1, 1, Palette.amber)
        case .listening: c.fill(16, 4, 1, 3, Palette.red); if f.still || pulse { c.fill(18, 3, 1, 5, Palette.red) }
        case .thinking:
            let n = f.still ? 3 : (t / 5) % 4
            for (i, (x, y)) in [(14, 9), (16, 10), (18, 11)].enumerated() where i < n { c.fill(x, y, 1, 1, Palette.secondary) }
        default: break
        }
    }
}
