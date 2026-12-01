import AppKit

/// Turns a picture into a Clawdbar sprite on this Mac, so a new mascot works
/// the moment it's saved: finds the subject (transparent pixels, or the plain
/// background colour seen in the corners), crops to it, scales it to the bar's
/// grid (up to 20 × 12 pixels) and reduces it to 7 colours that read on black.
/// It makes the idle look; CustomSprite animates every other mood. Claude
/// (`/clawdbar-mascot`) can then hand-draw real frames from the same brief.
enum MascotPixelator {
    static let maxWidth = 20, maxHeight = 12, maxColours = 7
    private static let side = 160                     // working resolution

    struct RGB: Equatable { var r, g, b: Double }

    /// The sprite.json dictionary, or nil if the picture has no usable subject.
    static func sprite(from image: NSImage, name: String, author: String? = nil) -> [String: Any]? {
        guard let px = pixels(image) else { return nil }
        let fg = close(foreground(px), radius: 3)   // bridge thin lines and specks
        guard let box = bounds(fg) else { return nil }

        // Fit the subject into 20 × 12 cells, keeping its shape.
        let bw = Double(box.maxX - box.minX + 1), bh = Double(box.maxY - box.minY + 1)
        let scale = min(Double(maxWidth) / bw, Double(maxHeight) / bh)
        let tw = max(4, min(maxWidth, Int((bw * scale).rounded()))), th = max(4, min(maxHeight, Int((bh * scale).rounded())))

        // Each cell: solid if enough of it is subject; colour = the subject's average there.
        var cells = [[RGB?]](repeating: [RGB?](repeating: nil, count: tw), count: th)
        for cy in 0..<th {
            for cx in 0..<tw {
                let x0 = box.minX + Int(Double(cx) / Double(tw) * bw), x1 = box.minX + Int(Double(cx + 1) / Double(tw) * bw)
                let y0 = box.minY + Int(Double(cy) / Double(th) * bh), y1 = box.minY + Int(Double(cy + 1) / Double(th) * bh)
                var sum = RGB(r: 0, g: 0, b: 0), n = 0, all = 0
                for y in y0..<max(y0 + 1, y1) { for x in x0..<max(x0 + 1, x1) {
                    all += 1
                    if fg[y * side + x] { let c = px[y * side + x]; sum.r += c.r; sum.g += c.g; sum.b += c.b; n += 1 }
                } }
                if all > 0, Double(n) / Double(all) >= 0.45 { cells[cy][cx] = RGB(r: sum.r / Double(n), g: sum.g / Double(n), b: sum.b / Double(n)) }
            }
        }
        fillPinholes(&cells)
        let used = cells.flatMap { $0 }.compactMap { $0 }
        guard used.count >= 6 else { return nil }

        // Reduce to a small palette, then make sure it reads on the black bar.
        var palette = kmeans(used, k: min(maxColours, Set(used.map { "\(Int($0.r))\(Int($0.g))\(Int($0.b))" }).count))
        palette = palette.map(liftIfInvisible)
        let letters = Array("abcdefg")
        let rows: [String] = cells.map { row in
            String(row.map { c -> Character in
                guard let c = c else { return "." }
                return letters[nearest(c, in: palette)]
            })
        }
        var pal: [String: String] = [:]
        for (i, c) in palette.enumerated() {
            pal[String(letters[i])] = String(format: "#%02X%02X%02X", Int(c.r.rounded()), Int(c.g.rounded()), Int(c.b.rounded()))
        }
        var out: [String: Any] = [
            "name": name, "fps": 4, "palette": pal,
            "description": "Pixelated by Clawdbar from your picture.",
            "frames": ["idle": [rows]],
        ]
        if let a = author { out["author"] = a }
        return out
    }

    // MARK: Steps

    private static func pixels(_ image: NSImage) -> [RGBA]? {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        var data = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(data: &data, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
        // A bitmap context's first row is the top of the picture. Un-premultiply.
        var out: [RGBA] = []
        out.reserveCapacity(side * side)
        for y in 0..<side {
            for x in 0..<side {
                let i = (y * side + x) * 4, a = Double(data[i + 3])
                let k = a > 0 ? 255 / a : 0
                out.append(RGBA(r: Double(data[i]) * k, g: Double(data[i + 1]) * k, b: Double(data[i + 2]) * k, a: a))
            }
        }
        return out
    }

    struct RGBA { var r, g, b, a: Double }

    /// Subject = opaque pixels; on an opaque picture, everything that isn't
    /// the background colour found along the edges.
    private static func foreground(_ px: [RGBA]) -> [Bool] {
        if px.contains(where: { $0.a < 128 }) { return px.map { $0.a >= 128 } }
        var edge: [RGBA] = []
        for i in 0..<side { edge += [px[i], px[(side - 1) * side + i], px[i * side], px[i * side + side - 1]] }
        let bg = RGBA(r: median(edge.map(\.r)), g: median(edge.map(\.g)), b: median(edge.map(\.b)), a: 255)
        return px.map { dist(RGB(r: $0.r, g: $0.g, b: $0.b), RGB(r: bg.r, g: bg.g, b: bg.b)) > 48 }
    }

    /// Morphological closing (grow, then shrink): joins a subject that thin
    /// background lines would otherwise break into crumbs.
    private static func close(_ m: [Bool], radius r: Int) -> [Bool] {
        func pass(_ src: [Bool], _ grow: Bool) -> [Bool] {
            var out = src
            for y in 0..<side { for x in 0..<side {
                var hit = !grow
                outer: for dy in -r...r { for dx in -r...r {
                    let yy = y + dy, xx = x + dx
                    let v = (yy >= 0 && yy < side && xx >= 0 && xx < side) ? src[yy * side + xx] : false
                    if grow && v { hit = true; break outer }
                    if !grow && !v { hit = false; break outer }
                } }
                out[y * side + x] = hit
            } }
            return out
        }
        return pass(pass(m, true), false)
    }

    /// An empty cell with solid cells on three or four sides becomes solid.
    private static func fillPinholes(_ cells: inout [[RGB?]]) {
        let h = cells.count, w = cells.first?.count ?? 0
        let src = cells
        for y in 0..<h { for x in 0..<w where src[y][x] == nil {
            let n = [(0, -1), (0, 1), (-1, 0), (1, 0)].compactMap { d -> RGB? in
                let yy = y + d.1, xx = x + d.0
                return yy >= 0 && yy < h && xx >= 0 && xx < w ? src[yy][xx] : nil
            }
            if n.count >= 3 {
                cells[y][x] = RGB(r: n.map(\.r).reduce(0, +) / Double(n.count), g: n.map(\.g).reduce(0, +) / Double(n.count), b: n.map(\.b).reduce(0, +) / Double(n.count))
            }
        } }
    }

    private static func bounds(_ fg: [Bool]) -> (minX: Int, minY: Int, maxX: Int, maxY: Int)? {
        var minX = side, minY = side, maxX = -1, maxY = -1
        for y in 0..<side { for x in 0..<side where fg[y * side + x] {
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        } }
        return maxX < 0 ? nil : (minX, minY, maxX, maxY)
    }

    private static func kmeans(_ pts: [RGB], k: Int) -> [RGB] {
        guard k > 0 else { return [] }
        // spread the starting centres through the colours, brightest to darkest
        let sorted = pts.sorted { lum($0) > lum($1) }
        var centres = (0..<k).map { sorted[$0 * (sorted.count - 1) / max(1, k - 1)] }
        for _ in 0..<10 {
            var sums = [RGB](repeating: RGB(r: 0, g: 0, b: 0), count: k), counts = [Int](repeating: 0, count: k)
            for p in pts { let i = nearest(p, in: centres); sums[i].r += p.r; sums[i].g += p.g; sums[i].b += p.b; counts[i] += 1 }
            for i in 0..<k where counts[i] > 0 {
                centres[i] = RGB(r: sums[i].r / Double(counts[i]), g: sums[i].g / Double(counts[i]), b: sums[i].b / Double(counts[i]))
            }
        }
        // merge near-duplicates
        var unique: [RGB] = []
        for c in centres where !unique.contains(where: { dist($0, c) < 34 }) { unique.append(c) }
        return unique
    }

    /// Colours too dark to see on the black bar are lifted to a readable dark grey-tone.
    private static func liftIfInvisible(_ c: RGB) -> RGB {
        guard lum(c) < 28 else { return c }
        let k = 60 / max(1, max(c.r, c.g, c.b))
        return max(c.r, c.g, c.b) < 8 ? RGB(r: 58, g: 58, b: 62) : RGB(r: min(255, c.r * k), g: min(255, c.g * k), b: min(255, c.b * k))
    }

    private static func nearest(_ c: RGB, in pal: [RGB]) -> Int {
        var best = 0, bd = Double.infinity
        for (i, p) in pal.enumerated() { let d = dist(c, p); if d < bd { bd = d; best = i } }
        return best
    }
    private static func dist(_ a: RGB, _ b: RGB) -> Double { ((a.r - b.r) * (a.r - b.r) + (a.g - b.g) * (a.g - b.g) + (a.b - b.b) * (a.b - b.b)).squareRoot() }
    private static func lum(_ c: RGB) -> Double { 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b }
    private static func median(_ v: [Double]) -> Double { let s = v.sorted(); return s[s.count / 2] }
}
