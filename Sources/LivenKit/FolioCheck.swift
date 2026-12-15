import AppKit

/// The check every folio is drawn with (`docs/folios.md`, "Drawing them"): the faults of layout a reader would see
/// at a glance, each named by where the folio writes it. A folio is a movie drawn on `notebooks/folio.liven`, and the
/// check knows its parts by the templates they are `like`: a `window`, a `leader`, the `title-block` and its words.
/// It reads the folio at rest, so it says nothing of what moves.
///
/// - The words of the column, a caption or a callout stand above the title block.
/// - Each of the title block's words stays in its cell, clear of the rule to its right.
/// - No two texts overlap, and two side by side stand `apart` clear of each other.
/// - No two leaders cross.
/// - A drawing that reaches into a window stays inside it.
public enum FolioCheck {
    /// How far one box may pass another, in px, before it counts: antialiasing and a glyph's side bearing.
    static let slack = 2.0
    /// How far apart two texts on the same line must stand, in px, so that they read as two.
    static let apart = 16.0

    /// The faults of the folio `drawing` reads from `url`, one line each; empty where it has none.
    public static func faults(_ drawing: Drawing, file url: URL) -> [String] {
        guard let scene = drawing as? Scene, let file = try? SceneFile(contentsOf: url) else { return [] }
        let entries = file.values["shape"] as? [[String: Any]] ?? []
        func like(_ a: Scene.Actor) -> String? {
            guard let first = a.address?.steps.first, case .key("shape") = first, a.address!.steps.count > 1,
                  case .index(let k) = a.address!.steps[1], k < entries.count else { return nil }
            return entries[k]["like"] as? String
        }
        func name(_ a: Scene.Actor) -> String {
            let at = a.address?.description ?? a.name
            if let word = a.shape as? Word { return "\(at) “\(word.text.prefix(32))\(word.text.count > 32 ? "…" : "")”" }
            return at
        }
        let layout = scene.layout(at: 0)
        // The title block's top: everything else of the folio stands above it.
        let block = layout.items.first { item in
            if case .castMember(_, let member) = item.kind { return member == "title-block" } else { return false }
        }?.outline.map { box($0).minY }
        var texts: [(actor: Scene.Actor, box: CGRect)] = []
        var leaders: [(actor: Scene.Actor, from: CGPoint, to: CGPoint)] = []
        var windows: [(name: String, box: CGRect)] = []
        for a in scene.actors where a.parent == nil && !a.hide {
            let kind = like(a)
            if let word = a.shape as? Word {
                let ink = word.outline(h: a.h, shown: nil).boundingBoxOfPath
                guard !ink.isNull, !ink.isEmpty else { continue }
                var b = ink.offsetBy(dx: a.x, dy: a.y)
                if let bullet = word.bullet, bullet.alpha > 0 { b = b.union(CGRect(x: a.x - word.hang * a.h, y: a.y, width: 1, height: 1)) }
                texts.append((a, b))
            } else if kind == "window" {
                windows.append((name(a) + (a.copy.map { " (copy \($0.index + 1))" } ?? ""), CGRect(x: a.x - a.w / 2, y: a.y - a.h / 2, width: a.w, height: a.h)))
            } else if kind == "leader", let line = a.shape as? LineShape {
                leaders.append((a, CGPoint(x: line.from[0], y: line.from[1]), CGPoint(x: line.to[0], y: line.to[1])))
            }
        }
        var out: [String] = []
        if let block {
            for t in texts where t.box.maxY > block + slack {
                out.append("\(name(t.actor)) runs \(Int((t.box.maxY - block).rounded())) px into the title block")
            }
        }
        for i in texts.indices {
            for j in texts.indices where j > i {
                let both = texts[i].box.insetBy(dx: slack, dy: slack).intersection(texts[j].box.insetBy(dx: slack, dy: slack))
                if !both.isNull, !both.isEmpty { out.append("\(name(texts[i].actor)) overlaps \(name(texts[j].actor))") }
                else {
                    let near = texts[i].box.insetBy(dx: -apart / 2, dy: slack).intersection(texts[j].box.insetBy(dx: -apart / 2, dy: slack))
                    if !near.isNull, !near.isEmpty { out.append("\(name(texts[i].actor)) runs into \(name(texts[j].actor)), less than \(Int(apart)) px apart") }
                }
            }
        }
        for i in leaders.indices {
            for j in leaders.indices where j > i {
                if crosses(leaders[i].from, leaders[i].to, leaders[j].from, leaders[j].to) {
                    out.append("the leader \(name(leaders[i].actor)) crosses \(name(leaders[j].actor))")
                }
            }
        }
        out += cells(scene, name: name)
        if let picture = try? scene.image(at: 0, scale: 1, ground: true) {
            out += spills(picture, scene: scene, windows: windows, clear: texts.map(\.box), leaders: leaders.map { ($0.from, $0.to) })
        }
        return out
    }

    /// Each word of the title block that runs past its cell: within half of `apart` of the next upright rule to its
    /// right, or over it. The block's rules and words are its member's shapes, found by the use that holds them.
    static func cells(_ scene: Scene, name: (Scene.Actor) -> String) -> [String] {
        var words: [(actor: Scene.Actor, box: CGRect)] = []
        var rules: [Double] = []
        for (n, a) in scene.actors.enumerated() where !a.hide {
            guard let p = a.parent, scene.groups[p].castMember == "title-block", let o = scene.frameOutline(n, 0) else { continue }
            let b = o.path.boundingBoxOfPath
            guard !b.isNull else { continue }
            if a.shape is Word, !b.isEmpty { words.append((a, b)) } else if a.shape is LineShape, b.width < 4, b.height > 20 { rules.append(b.midX) }
        }
        return words.compactMap { w in
            guard let edge = rules.filter({ $0 > w.box.minX + slack }).min(), w.box.maxX > edge - apart / 2 else { return nil }
            return "the title block's \(name(w.actor)) runs past its cell, \(Int((w.box.maxX - edge + apart / 2).rounded())) px too wide"
        }
    }

    /// How far outside a window's edge the picture is read for ink that spilled out of it, in px.
    static let band = 10.0

    /// The windows a drawing spills out of: ink on the paper `band` px outside a window's edge, read from the picture
    /// itself, since a drawing in depth has no box the layout can give. Ink where a text, a leader or another window
    /// stands is the folio's own, and is not counted. A side counts with three spilled samples, 6 px apart.
    static func spills(_ picture: CGImage, scene: Scene, windows: [(name: String, box: CGRect)], clear: [CGRect], leaders: [(CGPoint, CGPoint)]) -> [String] {
        let w = picture.width, h = picture.height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return [] }
        context.draw(picture, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = context.data?.assumingMemoryBound(to: UInt8.self) else { return [] }
        let k = Double(w) / Double(scene.env.width)
        func pixel(_ x: Double, _ y: Double) -> (Int, Int, Int)? {
            let px = Int(x * k), py = Int(y * k)
            guard px >= 0, py >= 0, px < w, py < h else { return nil }
            let i = py * w * 4 + px * 4
            return (Int(data[i]), Int(data[i + 1]), Int(data[i + 2]))
        }
        guard let paper = pixel(8, 8) else { return [] }
        func isInk(_ x: Double, _ y: Double) -> Bool {
            guard let p = pixel(x, y) else { return false }
            return abs(p.0 - paper.0) + abs(p.1 - paper.1) + abs(p.2 - paper.2) > 48
        }
        func cleared(_ p: CGPoint) -> Bool {
            if clear.contains(where: { $0.insetBy(dx: -8, dy: -8).contains(p) }) { return true }
            if windows.contains(where: { $0.box.insetBy(dx: -2, dy: -2).contains(p) }) { return true }
            return leaders.contains { distance(p, $0.0, $0.1) < 16 }
        }
        var out: [String] = []
        for win in windows {
            let b = win.box
            let sides: [(String, [CGPoint])] = [
                ("top", stride(from: b.minX, through: b.maxX, by: 6).map { CGPoint(x: $0, y: b.minY - band) }),
                ("bottom", stride(from: b.minX, through: b.maxX, by: 6).map { CGPoint(x: $0, y: b.maxY + band) }),
                ("left", stride(from: b.minY, through: b.maxY, by: 6).map { CGPoint(x: b.minX - band, y: $0) }),
                ("right", stride(from: b.minY, through: b.maxY, by: 6).map { CGPoint(x: b.maxX + band, y: $0) }),
            ]
            for (side, samples) in sides {
                let spilled = samples.filter { !cleared($0) && isInk(Double($0.x), Double($0.y)) }.count
                if spilled >= 3 { out.append("a drawing spills past the \(side) edge of the window \(win.name)") }
            }
        }
        return out
    }

    /// A point's distance from a segment.
    static func distance(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> Double {
        let dx = Double(b.x - a.x), dy = Double(b.y - a.y)
        let t = max(0, min(1, (Double(p.x - a.x) * dx + Double(p.y - a.y) * dy) / max(1e-9, dx * dx + dy * dy)))
        return hypot(Double(p.x - a.x) - t * dx, Double(p.y - a.y) - t * dy)
    }

    /// The box about an outline's corners, in the frame.
    static func box(_ o: SceneLayout.Outline) -> CGRect {
        let c = o.corners
        let xs = c.map(\.x), ys = c.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }

    /// Whether two segments cross at a point inside both; leaders that only touch at an end, or share one, do not.
    static func crosses(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> Bool {
        func side(_ p: CGPoint, _ q: CGPoint, _ r: CGPoint) -> Double {
            Double((q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x))
        }
        let d1 = side(c, d, a), d2 = side(c, d, b), d3 = side(a, b, c), d4 = side(a, b, d)
        return d1 * d2 < 0 && d3 * d4 < 0
    }
}
