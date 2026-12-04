import AppKit

/// Clawd, drawn the way Claude Code draws him: a 13-px-wide body, 1×2 eyes,
/// arms out at the sides, four little legs under the corners. Grid 22×12,
/// 1 px = 2.5 pt (5 device pixels — crisp on the Touch Bar).
///
/// Mirrors Claude Code's behaviour: an idle loop (ahead → right → left, with
/// blinks), arms-up / look / closed / wink poses, puff marks ("·" "~"), a
/// shadow when airborne, and tap tricks (jump, wink, spin, sneeze, waddle,
/// peekaboo). Working = Clawd carrying a file, as in Claude Code.
/// Outfits: Santa hat (winter) or a propeller beanie with a swirl lollipop.
struct ClawdSprite: Sprite {
    let size = NSSize(width: 55, height: 30)
    private let unit: CGFloat = 2.5

    private enum Eyes { case ahead, left, right, closed, wink, none }
    private enum Arms { case out, up, holding, hammerUp, hammerDown }

    private static let body = NSColor(srgbRed: 215 / 255, green: 119 / 255, blue: 87 / 255, alpha: 1) // #D77757

    func draw(_ f: Frame, in bounds: NSRect) {
        var c = PixelCanvas(unit: unit, origin: CGPoint(x: 0, y: (bounds.height - 12 * unit) / 2))
        var eyes = Eyes.ahead, arms = Arms.out
        var lift = 0          // 0 none, 1 left feet, 2 right feet
        var dy = 0, dx = 0
        var marks: [(Int, Int, Bool)] = []   // puff marks: x, y, isTilde
        var markColor = Palette.secondary
        var zees: [(Int, Int)] = []           // sleep marks: x, y (bottom-left)
        var sparks = false

        // Mood loops
        switch f.mood {
        case .idle:
            let k = f.tick % 40
            eyes = k < 24 ? .ahead : (k < 32 ? .right : .left)
            if f.tick % 53 < 2 { eyes = .closed }
            // Late at night: long drowsy blinks and the odd "z".
            if f.night && !f.still && f.tick % 90 > 50 {
                eyes = .closed
                if f.tick % 90 > 70 { zees.append((17, 7)) }
            }
        case .resting:
            eyes = .closed
            let p = f.still ? 0 : (f.tick / 8) % 3
            zees.append((17, 5 + p))
            if p > 0 { zees.append((19, 6 + p)) }   // top row 8+p ≤ 11 stays on the bar
        case .thinking:
            eyes = (f.tick / 12) % 2 == 0 ? .left : .right
            let p = (f.tick / 4) % 6
            if p > 0 { marks.append((17, 8 + min(p, 3), false)) }
            if p > 2 { marks.append((19, 9 + min(p - 2, 2), true)) }
        case .working:
            arms = .holding
            dx = f.still ? 0 : ((f.tick / 4) % 2 == 0 ? 0 : 1)
            lift = f.still ? 0 : ((f.tick / 4) % 2 == 0 ? 1 : 2)
        case .building:
            // wind up, hang, strike with a little lean, sparks, rebound
            eyes = .right
            let k = f.still ? 0 : f.tick % 12
            arms = k < 7 ? .hammerUp : .hammerDown
            dx = (k == 7 || k == 8) ? 1 : 0
            if (7...9).contains(k) { sparks = true }
        case .alert:
            arms = .up
            let k = f.moodTick % 18
            dy = k < 6 ? [1, 2, 2, 2, 1, 0][k] : 0
        case .happy:
            arms = .up
            eyes = .closed
            let k = f.moodTick % 24
            dy = k < 6 ? [1, 2, 2, 2, 1, 0][k] : 0
        case .listening:
            eyes = .ahead
            dy = (f.tick / 6) % 2
            markColor = Palette.red
            let p = (f.tick / 3) % 3
            marks.append((18, 5, true))
            if p > 0 { marks.append((19, 7, true)) }
        }

        // Tap tricks override the loop
        if let t = f.trick {
            let k = f.trickTick
            arms = .out; lift = 0; dx = 0; dy = 0
            switch t {
            case .jump:
                dy = [0, 1, 2, 3, 3, 3, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0][min(k, 17)]
                arms = dy > 1 ? .up : .out
            case .wink:
                eyes = (3...12).contains(k) ? .wink : .ahead
            case .spin:
                eyes = [Eyes.ahead, .right, .right, .none, .none, .left, .left, .ahead][min(k / 2, 7)]
            case .sneeze:
                eyes = k < 6 ? .closed : .ahead
                if (6...9).contains(k) { dx = -1; marks += [(18, 6, false), (20, 5, true)] }
            case .waddle:
                dx = (k / 3) % 2
                lift = (k / 3) % 2 == 0 ? 1 : 2
            case .peekaboo:
                dy = [0, -2, -4, -6, -8, -8, -8, -8, -8, -6, -4, -1, 0, 1, 0, 0, 0, 0][min(k, 17)]
                eyes = k > 10 ? .ahead : .closed
            }
        }
        if f.still { dy = 0; dx = 0; lift = 0 }

        // Shadow while airborne
        if dy > 0 { c.fill(8, 0, 5, 1, Palette.track) }

        c.dx = dx; c.dy = dy
        let b = Self.body

        // Legs under the corners (row 1)
        for (x, side) in [(4, 1), (6, 1), (14, 2), (16, 2)] where lift != side { c.fill(x, 1, 1, 1, b) }

        // Body rows 2…7 (13 wide, x 4…16)
        c.fill(4, 2, 13, 6, b)

        // Arms (row 3)
        switch arms {
        case .out:
            c.fill(2, 3, 2, 1, b); c.fill(17, 3, 2, 1, b)
        case .up:
            c.fill(3, 4, 1, 1, b); c.fill(2, 5, 1, 2, b)
            c.fill(17, 4, 1, 1, b); c.fill(18, 5, 1, 2, b)
        case .hammerUp:
            // left arm out; right arm raised, hammer held high behind
            c.fill(2, 3, 2, 1, b); c.fill(17, 4, 1, 1, b); c.fill(18, 5, 1, 1, b)
            c.fill(18, 6, 1, 3, Palette.hammerHandle)
            c.fill(17, 9, 3, 2, Palette.hammerHead)
        case .hammerDown:
            // right arm out, hammer struck down in front
            c.fill(2, 3, 2, 1, b); c.fill(17, 3, 2, 1, b)
            c.fill(19, 3, 2, 1, Palette.hammerHandle)
            c.fill(21, 1, 1, 4, Palette.hammerHead)
        case .holding:
            c.fill(2, 3, 2, 1, b); c.fill(17, 3, 2, 1, b)
            // the file Clawd carries
            c.fill(19, 2, 3, 4, Palette.primary)
            c.fill(20, 4, 1, 1, Palette.track); c.fill(20, 3, 1, 1, Palette.track)
        }

        // Watching a scene: eyes on the stage to the right (blinks still show).
        if f.watching, f.trick == nil, eyes == .ahead || eyes == .left { eyes = .right }

        // Eyes (rows 4–5, 1×2)
        let ink = Palette.ink
        func eye(_ x: Int) { c.fill(x, 4, 1, 2, ink) }
        switch eyes {
        case .ahead: eye(7); eye(13)
        case .left: eye(6); eye(12)
        case .right: eye(8); eye(14)
        case .closed: c.fill(7, 4, 1, 1, ink); c.fill(13, 4, 1, 1, ink)
        case .wink: c.fill(7, 4, 1, 1, ink); eye(13)
        case .none: break
        }

        // Headwear (rows 8–11)
        switch f.hat {
        case .santa:
            // white brim, red cone leaning right, drooping pompom
            c.fill(5, 8, 11, 1, Palette.primary)
            c.fill(6, 9, 9, 1, Palette.santaRed)
            c.fill(8, 10, 7, 1, Palette.santaRed)
            c.fill(11, 11, 5, 1, Palette.santaRed)
            c.fill(16, 9, 2, 2, Palette.primary)
            c.fill(15, 10, 1, 1, Palette.santaRed)
        case .propeller:
            // two-tone panels narrowing to a red stem; blades go wide →
            // narrow → edge-on so they read as spinning (faster when busy)
            let (b, y) = (Palette.beanieBlue, Palette.beanieYellow)
            for (i, c2) in [b, b, y, y, b, b, b, y, y, b, b].enumerated() { c.fill(5 + i, 8, 1, 1, c2) }
            for (i, c2) in [b, y, y, b, y, y, b].enumerated() { c.fill(7 + i, 9, 1, 1, c2) }
            c.fill(10, 10, 1, 1, Palette.santaRed)
            let every: Int = {
                switch f.mood {
                case .idle: return 5
                case .thinking, .listening: return 3
                case .working, .building, .alert, .happy: return 1
                case .resting: return 0   // propeller stops while he sleeps
                }
            }()
            let half = f.still || every == 0 ? 3 : [3, 2, 0, 2][(f.tick / every) % 4]
            c.fill(10 - half, 11, half, 1, Palette.santaRed)
            c.fill(11, 11, half, 1, Palette.santaRed)
            c.fill(10, 11, 1, 1, Palette.primary)
        case .headphones:
            // grey band over the top, cups on both sides of the head
            let g = Palette.headphones
            c.fill(6, 9, 9, 1, g); c.fill(5, 8, 1, 1, g); c.fill(15, 8, 1, 1, g)
            c.fill(3, 4, 1, 4, g); c.fill(17, 4, 1, 4, g)
            c.fill(3, 5, 1, 2, Palette.coralLight); c.fill(17, 5, 1, 2, Palette.coralLight)
        case .chef:
            // white band and a puffy top with three bumps
            let w = Palette.primary
            c.fill(6, 8, 9, 1, Palette.secondary)
            c.fill(5, 9, 11, 2, w)
            c.fill(6, 11, 2, 1, w); c.fill(9, 11, 3, 1, w); c.fill(13, 11, 2, 1, w)
        case .none:
            break
        }

        // Mornings: a steaming mug in the right hand while idle.
        if f.morning && f.mood == .idle && f.trick == nil && f.hat != .propeller && arms == .out {
            c.fill(19, 2, 3, 3, Palette.primary); c.fill(22 - 1, 3, 1, 1, Palette.track)
            c.fill(19, 4, 3, 1, Palette.coral)
            if !f.still && (f.tick / 6) % 2 == 0 { c.fill(20, 6, 1, 1, Palette.secondary); c.fill(19, 7, 1, 1, Palette.secondary) }
            else { c.fill(20, 6, 1, 1, Palette.secondary); c.fill(21, 7, 1, 1, Palette.secondary) }
        }

        // Swirl lollipop in the right hand, raised with the arms. While
        // working his hands hold the file instead.
        let lolly = f.hat == .propeller && arms != .holding && arms != .hammerUp && arms != .hammerDown
        if lolly {
            let up = arms == .up
            let top = up ? 8 : 6                     // candy rows top…top+3
            c.fill(19, up ? 6 : 3, 1, up ? 2 : 3, Palette.primary)   // stick
            let ring = [(19, 0), (20, 0), (21, 1), (21, 2), (20, 3), (19, 3), (18, 2), (18, 1)]
            for (i, (x, y)) in ring.enumerated() { c.fill(x, top + y, 1, 1, i % 2 == 0 ? Palette.candyPink : Palette.primary) }
            c.fill(19, top + 1, 1, 1, Palette.primary); c.fill(20, top + 1, 1, 1, Palette.candyPink)
            c.fill(19, top + 2, 1, 1, Palette.candyPink); c.fill(20, top + 2, 1, 1, Palette.primary)
        }

        // Puff marks: "·" is one pixel, "~" is a 3-px wave
        c.dx = 0; c.dy = 0
        for (x0, y, tilde) in marks {
            // with a lollipop in the right hand, puffs float on the left
            let x = lolly ? 21 - x0 - (tilde ? 2 : 0) : x0
            if tilde { c.fill(x, y, 1, 1, markColor); c.fill(x + 1, y + 1, 1, 1, markColor); c.fill(x + 2, y, 1, 1, markColor) }
            else { c.fill(x, y, 1, 1, markColor) }
        }

        // Hammer sparks at the point of impact
        if sparks && !f.still {
            c.dx = 0; c.dy = 0
            let s = f.tick % 12
            c.fill(20, s == 8 ? 6 : 5, 1, 1, Palette.amber); c.fill(19, 0, 1, 1, Palette.amber)
            if s != 7 { c.fill(20, 0, 1, 1, Palette.primary) }
        }

        // Sleep "z"s (3×4 with a real diagonal), on the left when the right
        // hand holds a lollipop
        for (x0, y) in zees {
            let x = lolly ? 21 - x0 - 2 : x0
            let z = Palette.secondary
            c.fill(x, y + 3, 3, 1, z); c.fill(x + 2, y + 2, 1, 1, z); c.fill(x + 1, y + 1, 1, 1, z); c.fill(x, y, 3, 1, z)
        }

        // Mood extras
        switch f.mood {
        case .alert where f.trick == nil:
            let x = lolly ? 0 : 20
            c.fill(x, 6, 1, 4, Palette.amber); c.fill(x, 4, 1, 1, Palette.amber)
        case .happy where f.trick == nil && !f.still:
            // confetti for the first two seconds of "done"
            if f.moodTick < 30 {
                let colors = [Palette.amber, Palette.green, Palette.primary, Palette.coralLight, Palette.red]
                for (i, x) in [0, 20, 6, 1, 14, 21, 10].enumerated() {
                    let y = 11 - ((f.moodTick / 2 + i * 3) % 12)
                    if (3...17).contains(x) && y <= 8 { continue }   // never on his body
                    c.fill(x, y, 1, 1, colors[i % colors.count])
                }
            }
            let s = (f.tick / 3) % 2 == 0
            c.fill(s ? 1 : 0, s ? 9 : 8, 1, 1, Palette.amber)
            if lolly { c.fill(s ? 3 : 2, s ? 11 : 10, 1, 1, Palette.green) }
            else { c.fill(s ? 19 : 20, s ? 8 : 10, 1, 1, Palette.green) }
        default: break
        }
    }
}
