import CoreGraphics
import CoreText
import Foundation

/// Where a pen would go to write one glyph: its strokes, each a line down the middle of the letter with the letter's
/// half-width at every point, in the order and the direction a hand writes them, and each with its share of the
/// draw's time. A glyph whose middle line cannot be read is marked for the wipe, revealed left to right across its
/// box instead. Everything is in the glyph's own units, y up, as the font draws it, so it scales with the size.
public struct PenPath: Equatable {
    public struct Stroke: Equatable {
        /// The pen's line, from where it touches down to where it lifts.
        public var points: [CGPoint]
        /// Half the letter's width at each point.
        public var radii: [Double]
        /// The share of the draw's time the stroke starts and ends at.
        public var start: Double
        public var end: Double
        /// Whether the pen is lifted before it; false where it starts where the stroke before it ended.
        public var lifted: Bool

        /// Its length along the line.
        public var length: Double {
            zip(points, points.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) }
        }
    }

    public var strokes: [Stroke]
    /// True for a glyph the rules cannot read: it is wiped on left to right instead of written.
    public var wipe: Bool
    /// The glyph's outline's bounds.
    public var bounds: CGRect

    /// The pen path in another space: each point moved, each radius scaled by the transform's scale.
    public func applying(_ t: CGAffineTransform) -> PenPath {
        let k = sqrt(abs(t.a * t.d - t.b * t.c))
        var out = self
        out.strokes = strokes.map { s in
            var s = s
            s.points = s.points.map { $0.applying(t) }
            s.radii = s.radii.map { $0 * k }
            return s
        }
        out.bounds = bounds.isNull ? bounds : bounds.applying(t)
        return out
    }

    /// The lines the pen has drawn by a share of the draw's time: each stroke begun, the last cut where the pen
    /// is, with the radii beside its points.
    public func reached(_ share: Double) -> [(points: [CGPoint], radii: [Double])] {
        var out: [(points: [CGPoint], radii: [Double])] = []
        for s in strokes where share > s.start || (share >= 1 && s.end >= 1) {
            let f = s.end > s.start ? min(1, (share - s.start) / (s.end - s.start)) : 1
            if f >= 1 || s.points.count < 2 {
                out.append((s.points, s.radii))
                continue
            }
            let goal = f * s.length
            var pts = [s.points[0]], radii = [s.radii[0]], gone = 0.0
            for i in 1..<s.points.count {
                let a = s.points[i - 1], b = s.points[i]
                let d = hypot(b.x - a.x, b.y - a.y)
                if gone + d >= goal {
                    let u = d > 0 ? (goal - gone) / d : 0
                    pts.append(CGPoint(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u))
                    radii.append(s.radii[i - 1] + (s.radii[i] - s.radii[i - 1]) * u)
                    break
                }
                gone += d
                pts.append(b)
                radii.append(s.radii[i])
            }
            out.append((pts, radii))
        }
        return out
    }

    /// The ground the pen has covered by a share of the draw's time: each line drawn so far, `reach` times as wide
    /// as the letter is at each point, as one outline to clip to. Every piece is wound the same way, a disc at each
    /// point and a band between each two, so the pieces add up under the winding rule wherever they overlap.
    public func covered(_ share: Double, reach: Double) -> CGPath {
        let out = CGMutablePath()
        for line in reached(share) {
            let r = line.radii.map { max($0 * reach, 0.5) }
            for (p, ri) in zip(line.points, r) {
                out.addArc(center: p, radius: ri, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
                out.closeSubpath()
            }
            for i in line.points.indices.dropFirst() {
                let a = line.points[i - 1], b = line.points[i]
                let dx = b.x - a.x, dy = b.y - a.y, d = hypot(dx, dy)
                guard d > 0 else { continue }
                // The left-hand normal, so a, b, b + n, a + n runs counter-clockwise, as the discs do.
                let nx = -dy / d, ny = dx / d
                let ra = r[i - 1], rb = r[i]
                out.move(to: CGPoint(x: a.x - nx * ra, y: a.y - ny * ra))
                out.addLine(to: CGPoint(x: b.x - nx * rb, y: b.y - ny * rb))
                out.addLine(to: CGPoint(x: b.x + nx * rb, y: b.y + ny * rb))
                out.addLine(to: CGPoint(x: a.x + nx * ra, y: a.y + ny * ra))
                out.closeSubpath()
            }
        }
        return out
    }
}

/// Works out a glyph's pen path, by rule rather than from any table of letters, so it serves any face:
///
/// 1. The glyph is filled into a small bitmap and thinned to a line one pixel wide (Zhang–Suen), each pixel keeping
///    its distance to the edge as half the stroke's width there.
/// 2. That line is cut into edges at its joins and ends; a spur shorter than the stroke is wide where it leaves is
///    pruned, and two edges that meet alone are one.
/// 3. At a join the two edges that run straightest through it are one stroke, so a crossing is passed through.
/// 4. Each stroke is given the direction a hand gives it: a vertical downward, a horizontal rightward, a loop
///    counter-clockwise from its top; and the strokes are ordered left to right and top to bottom, with dots and
///    crossbars after the rest. A stroke that starts where the last one ended is drawn with no lift.
/// 5. The draw's time is shared by length, with a short lift between strokes.
public enum Handwriting {
    /// The bitmap's longer side, in pixels.
    static let resolution = 96.0
    /// A spur is pruned when it is shorter than this many times the width where it leaves the stroke.
    static let spur = 1.2
    /// A spur is a serif, and pruned, when it is shorter than this many times the width where it leaves the stroke
    /// and thinner than `hairline` times it: the hairline serifs of a high-contrast face.
    static let serif = 4.0
    static let hairline = 0.45
    /// The deviation from straight, in degrees, beyond which two edges at a join are not one stroke.
    static let bend = 55.0
    /// A lift's share of time, as a length: this share of the glyph's longer side.
    static let lift = 0.12
    /// More strokes than this and the glyph is not read as writing: it is wiped on.
    static let most = 12

    private static var kept: [String: PenPath] = [:]
    private static let lock = NSLock()

    /// A font's glyph's pen path, in the font's units per em, worked out once and kept.
    public static func pen(_ font: CTFont, glyph: CGGlyph) -> PenPath {
        let name = CTFontCopyPostScriptName(font) as String
        let key = "\(name)#\(glyph)"
        lock.lock()
        if let found = kept[key] { lock.unlock(); return found }
        lock.unlock()
        let units = CTFontCreateCopyWithAttributes(font, CGFloat(CTFontGetUnitsPerEm(font)), nil, nil)
        let made = pen(CTFontCreatePathForGlyph(units, glyph, nil) ?? CGMutablePath())
        lock.lock()
        kept[key] = made
        lock.unlock()
        return made
    }

    /// The pen path of one glyph's outline, y up, in the outline's own units.
    public static func pen(_ outline: CGPath) -> PenPath {
        let b = outline.boundingBoxOfPath
        let none = PenPath(strokes: [], wipe: true, bounds: b)
        guard !outline.isEmpty, !b.isNull, b.width > 0, b.height > 0 else { return none }
        let raster = Raster(outline, b)
        guard let graph = Graph(raster) else { return none }
        var strokes = graph.strokes()
        guard !strokes.isEmpty, strokes.count <= most else { return none }
        strokes = order(strokes, raster)
        return PenPath(strokes: timed(strokes, size: max(b.width, b.height)), wipe: false, bounds: b)
    }

    // MARK: ordering and timing

    /// A stroke as it is found, with what ordering needs to know of it.
    struct Found {
        var points: [CGPoint]
        var radii: [Double]
        var closed: Bool
        /// Whether it passes through a join, and whether each end meets one.
        var through = false
        var startsAtJoin = false
        var endsAtJoin = false

        var length: Double { zip(points, points.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) } }
        var meanRadius: Double { radii.isEmpty ? 0 : radii.reduce(0, +) / Double(radii.count) }
        var extent: CGRect {
            points.reduce(CGRect.null) { $0.union(CGRect(origin: $1, size: .zero)) }
        }

        mutating func reverse() {
            points.reverse()
            radii.reverse()
            swap(&startsAtJoin, &endsAtJoin)
        }

        /// Thinning eats a stroke's ends back by about the stroke's half-width, so an end that meets no join is
        /// carried on that far along the way it was going, to reach the letter's end.
        mutating func extendFreeEnds() {
            guard points.count >= 2 else { return }
            func past(_ end: CGPoint, from inner: CGPoint, by r: Double) -> CGPoint? {
                let dx = end.x - inner.x, dy = end.y - inner.y, d = hypot(dx, dy)
                return d > 0 ? CGPoint(x: end.x + dx / d * r, y: end.y + dy / d * r) : nil
            }
            let back = min(2, points.count - 1)
            if !endsAtJoin, let p = past(points[points.count - 1], from: points[points.count - 1 - back], by: radii[radii.count - 1]) {
                points.append(p)
                radii.append(radii[radii.count - 1])
            }
            if !startsAtJoin, let p = past(points[0], from: points[back], by: radii[0]) {
                points.insert(p, at: 0)
                radii.insert(radii[0], at: 0)
            }
        }

        /// A dot: shorter than it is wide.
        var isDot: Bool { length <= 3 * max(meanRadius, 1e-9) }

        /// A bowl on a stem's left: open, both ends at joins and both near the stem's line, and lying to its left.
        func isBowl(leftOf stem: Found) -> Bool {
            guard !closed, !stem.closed, startsAtJoin, endsAtJoin, !isDot, !isCrossbar, let a = points.first, let b = points.last else { return false }
            let reach = 2.5 * max(stem.meanRadius, meanRadius)
            func near(_ p: CGPoint) -> Bool { stem.points.contains { hypot($0.x - p.x, $0.y - p.y) <= reach } }
            guard near(a), near(b) else { return false }
            let mid = { (ps: [CGPoint]) in ps.reduce(0) { $0 + $1.x } / Double(ps.count) }
            return mid(points) < mid(stem.points)
        }

        /// A crossbar: a straight horizontal through a join, or between two.
        var isCrossbar: Bool {
            guard !closed, points.count >= 2, let a = points.first, let b = points.last else { return false }
            let e = extent
            guard e.width > 2.5 * e.height else { return false }
            let chord = hypot(b.x - a.x, b.y - a.y)
            guard chord > 0 else { return false }
            let dx = Double(b.x - a.x), dy = Double(b.y - a.y)
            var off = 0.0
            for p in points {
                let cross: Double = Double(p.x - a.x) * dy - Double(p.y - a.y) * dx
                off = max(off, abs(cross) / chord)
            }
            return off < 0.15 * chord && (through || (startsAtJoin && endsAtJoin))
        }
    }

    /// Each stroke turned the way a hand draws it, then put in a hand's order.
    static func order(_ found: [Found], _ raster: Raster) -> [Found] {
        var strokes = found.map { s -> Found in
            var s = s
            if s.closed {
                // A loop starts at its top and runs counter-clockwise.
                var area = 0.0
                for (p, q) in zip(s.points, s.points.dropFirst() + [s.points[0]]) { area += p.x * q.y - q.x * p.y }
                if area < 0 { s.reverse() }
                if let top = s.points.indices.max(by: { s.points[$0].y < s.points[$1].y }), top > 0 {
                    var pts = Array(s.points.dropLast()), radii = Array(s.radii.dropLast())
                    let t = min(top, pts.count - 1)
                    pts = Array(pts[t...] + pts[..<t])
                    radii = Array(radii[t...] + radii[..<t])
                    s.points = pts + [pts[0]]
                    s.radii = radii + [radii[0]]
                }
            } else if let a = s.points.first, let b = s.points.last {
                // A vertical downward, a horizontal rightward.
                if abs(b.y - a.y) > abs(b.x - a.x) ? b.y > a.y : b.x < a.x { s.reverse() }
            }
            return s
        }
        let bucket = max(raster.bounds.width, raster.bounds.height) * 0.2
        func key(_ s: Found) -> (Int, Double, Double) {
            let e = s.extent
            return ((s.isDot || s.isCrossbar) ? 1 : 0, (e.minX / bucket).rounded(.down), -e.maxY)
        }
        strokes.sort { a, b in
            let x = key(a), y = key(b)
            if x.0 != y.0 { return x.0 < y.0 }
            if x.1 != y.1 { return x.1 < y.1 }
            if x.2 != y.2 { return x.2 < y.2 }
            return (a.points.first?.x ?? 0) < (b.points.first?.x ?? 0)
        }
        // A bowl closing on a stem from its left, as in `a`, `d`, `g` and `q`, is written before the stem.
        var i = 0
        while i < strokes.count {
            var moved = false
            for j in strokes.indices where j > i && strokes[j].isBowl(leftOf: strokes[i]) {
                strokes.insert(strokes.remove(at: j), at: i)
                moved = true
                break
            }
            if !moved { i += 1 }
        }
        return strokes
    }

    /// The strokes with their times: by length, a dot as long as it is wide, and a lift between two strokes that do
    /// not meet.
    static func timed(_ found: [Found], size: Double) -> [PenPath.Stroke] {
        var lifted: [Bool] = []
        for (i, s) in found.enumerated() {
            guard i > 0, let a = found[i - 1].points.last, let b = s.points.first else { lifted.append(i > 0); continue }
            let near = 1.5 * max(found[i - 1].radii.last ?? 0, s.radii.first ?? 0)
            lifted.append(hypot(b.x - a.x, b.y - a.y) > near)
        }
        let lengths = found.map { max($0.length, 2 * $0.meanRadius) }
        let gap = lift * size
        let total = lengths.reduce(0, +) + gap * Double(lifted.filter { $0 }.count)
        var at = 0.0
        var out: [PenPath.Stroke] = []
        for (i, s) in found.enumerated() {
            if lifted[i] { at += gap }
            let start = at / total
            at += lengths[i]
            out.append(PenPath.Stroke(points: s.points, radii: s.radii, start: start, end: i == found.count - 1 ? 1 : at / total, lifted: lifted[i]))
        }
        return out
    }

    // MARK: the bitmap

    /// The glyph filled into a bitmap, its distance to the edge, and its middle line.
    struct Raster {
        let w: Int, h: Int
        let bounds: CGRect
        let scale: Double
        let pad = 3
        /// The distance from each pixel to the nearest one outside the glyph, in pixels.
        var distance: [Double]
        /// The pixels of the middle line.
        var skeleton: [Bool]

        init(_ outline: CGPath, _ b: CGRect) {
            bounds = b
            scale = Handwriting.resolution / max(b.width, b.height)
            w = Int((b.width * scale).rounded(.up)) + 2 * pad
            h = Int((b.height * scale).rounded(.up)) + 2 * pad
            var bytes = [UInt8](repeating: 0, count: w * h)
            let ctx = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
            ctx.setFillColor(gray: 1, alpha: 1)
            ctx.translateBy(x: Double(pad) - b.minX * scale, y: Double(pad) - b.minY * scale)
            ctx.scaleBy(x: scale, y: scale)
            ctx.addPath(outline)
            ctx.fillPath(using: .winding)
            let w = w, h = h
            // Row 0 of the bytes is the top of the picture; index rows from the bottom, as the glyph's y runs.
            var inside = [Bool](repeating: false, count: w * h)
            for r in 0..<h { for c in 0..<w { inside[(h - 1 - r) * w + c] = bytes[r * w + c] > 127 } }

            // Two passes of a chamfer distance, near enough to the true one at this size.
            let far = Double(w + h)
            var d = inside.map { $0 ? far : 0 }
            let s2 = 2.0.squareRoot()
            for y in 0..<h { for x in 0..<w where d[y * w + x] > 0 {
                var v = d[y * w + x]
                if x > 0 { v = min(v, d[y * w + x - 1] + 1) }
                if y > 0 { v = min(v, d[(y - 1) * w + x] + 1) }
                if x > 0, y > 0 { v = min(v, d[(y - 1) * w + x - 1] + s2) }
                if x < w - 1, y > 0 { v = min(v, d[(y - 1) * w + x + 1] + s2) }
                d[y * w + x] = v
            } }
            for y in stride(from: h - 1, through: 0, by: -1) { for x in stride(from: w - 1, through: 0, by: -1) where d[y * w + x] > 0 {
                var v = d[y * w + x]
                if x < w - 1 { v = min(v, d[y * w + x + 1] + 1) }
                if y < h - 1 { v = min(v, d[(y + 1) * w + x] + 1) }
                if x < w - 1, y < h - 1 { v = min(v, d[(y + 1) * w + x + 1] + s2) }
                if x > 0, y < h - 1 { v = min(v, d[(y + 1) * w + x - 1] + s2) }
                d[y * w + x] = v
            } }
            distance = d
            skeleton = Raster.thinned(inside, w: w, h: h)
        }

        /// Zhang–Suen thinning: peel the edge pixels whose removal keeps the shape in one piece, two sub-passes at a
        /// time, until none is peeled.
        static func thinned(_ image: [Bool], w: Int, h: Int) -> [Bool] {
            var on = image
            func p(_ x: Int, _ y: Int) -> Int { x >= 0 && y >= 0 && x < w && y < h && on[y * w + x] ? 1 : 0 }
            var changed = true
            while changed {
                changed = false
                for pass in 0..<2 {
                    var off: [Int] = []
                    for y in 0..<h { for x in 0..<w where on[y * w + x] {
                        // P2..P9 clockwise from above; "above" is y + 1 here, which mirrors the rule and keeps it.
                        let n = [p(x, y + 1), p(x + 1, y + 1), p(x + 1, y), p(x + 1, y - 1), p(x, y - 1), p(x - 1, y - 1), p(x - 1, y), p(x - 1, y + 1)]
                        let count = n.reduce(0, +)
                        guard count >= 2, count <= 6 else { continue }
                        var turns = 0
                        for i in 0..<8 where n[i] == 0 && n[(i + 1) % 8] == 1 { turns += 1 }
                        guard turns == 1 else { continue }
                        if pass == 0 {
                            guard n[0] * n[2] * n[4] == 0, n[2] * n[4] * n[6] == 0 else { continue }
                        } else {
                            guard n[0] * n[2] * n[6] == 0, n[0] * n[4] * n[6] == 0 else { continue }
                        }
                        off.append(y * w + x)
                    } }
                    for i in off { on[i] = false }
                    if !off.isEmpty { changed = true }
                }
            }
            return on
        }

        /// A pixel's place in the glyph's units.
        func point(_ i: Int) -> CGPoint {
            let x = i % w, y = i / w
            return CGPoint(x: (Double(x) + 0.5 - Double(pad)) / scale + bounds.minX, y: (Double(y) + 0.5 - Double(pad)) / scale + bounds.minY)
        }

        /// A pixel's neighbours on the middle line: the four beside it, and a diagonal only where neither of the
        /// two pixels between is on the line, so a corner is not a join.
        func neighbours(_ i: Int) -> [Int] {
            let x = i % w, y = i / w
            func on(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < w && y < h && skeleton[y * w + x] }
            var out: [Int] = []
            for (dx, dy) in [(0, 1), (1, 0), (0, -1), (-1, 0)] where on(x + dx, y + dy) { out.append((y + dy) * w + x + dx) }
            for (dx, dy) in [(1, 1), (1, -1), (-1, -1), (-1, 1)] where on(x + dx, y + dy) && !on(x + dx, y) && !on(x, y + dy) {
                out.append((y + dy) * w + x + dx)
            }
            return out
        }
    }

    // MARK: the graph

    /// The middle line as edges between nodes: its ends, its joins, and lone dots.
    struct Graph {
        struct Edge {
            var a: Int, b: Int
            /// Its pixels from `a`'s end to `b`'s.
            var pixels: [Int]
            var alive = true
        }

        let raster: Raster
        var edges: [Edge] = []
        /// Each node's place, in pixels, and half the stroke's width there.
        var places: [Int: (x: Double, y: Double, r: Double)] = [:]
        /// Closed loops with no node on them.
        var loops: [[Int]] = []
        /// Lone pixels, each a dot.
        var dots: [Int] = []

        init?(_ raster: Raster) {
            self.raster = raster
            let on = raster.skeleton.indices.filter { raster.skeleton[$0] }
            guard !on.isEmpty else { return nil }
            var degree: [Int: Int] = [:]
            var near: [Int: [Int]] = [:]
            for i in on { near[i] = raster.neighbours(i); degree[i] = near[i]!.count }
            func isNode(_ i: Int) -> Bool { degree[i] != 2 }

            // Joins next to each other are one node.
            var node: [Int: Int] = [:]
            var next = 0
            for i in on where isNode(i) && node[i] == nil {
                if degree[i] == 0 { dots.append(i); continue }
                var stack = [i]
                node[i] = next
                var members: [Int] = []
                while let p = stack.popLast() {
                    members.append(p)
                    guard degree[p]! >= 3 else { continue }
                    for q in near[p]! where isNode(q) && degree[q]! >= 3 && node[q] == nil {
                        node[q] = next
                        stack.append(q)
                    }
                }
                let n = Double(members.count)
                let x = members.reduce(0.0) { $0 + Double($1 % raster.w) } / n
                let y = members.reduce(0.0) { $0 + Double($1 / raster.w) } / n
                let r = members.map { raster.distance[$0] }.max() ?? 1
                places[next] = (x, y, r)
                next += 1
            }

            // Walk from every node along each way out to the node it reaches.
            var walked = Set<[Int]>()
            func pair(_ p: Int, _ q: Int) -> [Int] { p < q ? [p, q] : [q, p] }
            for p in on where node[p] != nil {
                for q in near[p]! where !walked.contains(pair(p, q)) {
                    if let nq = node[q], nq == node[p] { continue }
                    var pixels = [p, q], prev = p, cur = q
                    walked.insert(pair(p, q))
                    while !isNode(cur) {
                        guard let step = near[cur]!.first(where: { $0 != prev && !walked.contains(pair(cur, $0)) }) ?? near[cur]!.first(where: { $0 != prev }) else { break }
                        walked.insert(pair(cur, step))
                        pixels.append(step)
                        prev = cur
                        cur = step
                    }
                    guard let a = node[p], let b = node[cur] else { continue }
                    edges.append(Edge(a: a, b: b, pixels: pixels))
                }
            }
            // What is left is loops with no node on them: an `o`.
            var seen = Set(edges.flatMap(\.pixels))
            for p in on where degree[p] == 2 && !seen.contains(p) {
                var loop = [p], prev = p, cur = near[p]![0]
                seen.insert(p)
                while cur != p, !seen.contains(cur) {
                    seen.insert(cur)
                    loop.append(cur)
                    guard let step = near[cur]!.first(where: { $0 != prev }) else { break }
                    prev = cur
                    cur = step
                }
                if loop.count > 2 { loops.append(loop + [p]) }
            }
            prune()
        }

        func degree(_ n: Int) -> Int {
            edges.reduce(0) { $0 + ($1.alive ? ($1.a == n ? 1 : 0) + ($1.b == n ? 1 : 0) : 0) }
        }

        func length(_ e: Edge) -> Double {
            zip(e.pixels, e.pixels.dropFirst()).reduce(0) { sum, pq in
                let (p, q) = pq
                return sum + hypot(Double(p % raster.w - q % raster.w), Double(p / raster.w - q / raster.w))
            }
        }

        /// An edge's half-width: the median of its pixels' distances to the edge of the glyph.
        func width(_ e: Edge) -> Double {
            let d = e.pixels.map { raster.distance[$0] }.sorted()
            return d.isEmpty ? 0 : d[d.count / 2]
        }

        /// Spurs off a stroke, shorter than the stroke is wide where they leave it, are thinning's noise.
        mutating func prune() {
            var changed = true
            while changed {
                changed = false
                for i in edges.indices where edges[i].alive {
                    let e = edges[i]
                    let (da, db) = (degree(e.a), degree(e.b))
                    let free = da == 1 ? e.a : db == 1 ? e.b : nil
                    let join = da >= 3 ? e.a : db >= 3 ? e.b : nil
                    guard let free, let join, free != join else { continue }
                    let short = Handwriting.spur * (places[join]?.r ?? 1) + 1
                    let r = places[join]?.r ?? 1
                    let serif = length(e) < Handwriting.serif * r + 1 && width(e) < Handwriting.hairline * r
                    if length(e) < short || serif, !continues(i, at: join, past: short) {
                        edges[i].alive = false
                        changed = true
                    }
                }
            }
        }

        /// Whether an edge runs straight on through a join into another that is not a hairline, the two together
        /// longer than a spur: an arm of a crossbar, as a `t`'s are, which is kept where a serif, met by nothing
        /// straight and long, is pruned. Against a heavy face's stem both arms of a `t` are spurs alone.
        func continues(_ i: Int, at join: Int, past short: Double) -> Bool {
            let e = edges[i]
            let u = leaving(e, atStart: e.a == join)
            let hair = Handwriting.hairline * (places[join]?.r ?? 1)
            for j in edges.indices where j != i && edges[j].alive && length(e) + length(edges[j]) >= short && width(edges[j]) >= hair {
                let f = edges[j]
                guard f.a == join || f.b == join else { continue }
                let v = leaving(f, atStart: f.a == join)
                let lu = hypot(u.0, u.1), lv = hypot(v.0, v.1)
                guard lu > 0, lv > 0 else { continue }
                let angle = acos(max(-1, min(1, (u.0 * v.0 + u.1 * v.1) / (lu * lv)))) * 180 / .pi
                if 180 - angle < Handwriting.bend / 2 { return true }
            }
            return false
        }

        /// The way an edge leaves a node, as a direction in pixels, read a little way along it.
        func leaving(_ e: Edge, atStart: Bool) -> (Double, Double) {
            let px = atStart ? e.pixels : e.pixels.reversed()
            let n = places[atStart ? e.a : e.b]!
            let k = min(px.count - 1, max(2, Int(min(Double(px.count) / 3, 3 * n.r + 3))))
            let p = px[k]
            return (Double(p % raster.w) - n.x, Double(p / raster.w) - n.y)
        }

        /// The strokes: edges joined through each node where they run straightest, a node met by two edges always
        /// passed through, then the loops and the dots.
        func strokes() -> [Found] {
            let alive = edges.indices.filter { edges[$0].alive }
            // At each node, its edges' ends paired by straightness.
            typealias End = (edge: Int, start: Bool)
            var partner: [String: End] = [:]
            func name(_ e: End) -> String { "\(e.edge)\(e.start ? "a" : "b")" }
            var passes = Set<Int>()
            for n in places.keys.sorted() {
                var ends: [End] = []
                for i in alive {
                    if edges[i].a == n { ends.append((i, true)) }
                    if edges[i].b == n { ends.append((i, false)) }
                }
                guard ends.count >= 2 else { continue }
                var pairs: [(Double, Int, Int)] = []
                for i in ends.indices { for j in ends.indices where j > i {
                    let u = leaving(edges[ends[i].edge], atStart: ends[i].start), v = leaving(edges[ends[j].edge], atStart: ends[j].start)
                    let lu = hypot(u.0, u.1), lv = hypot(v.0, v.1)
                    guard lu > 0, lv > 0 else { continue }
                    let angle = acos(max(-1, min(1, (u.0 * v.0 + u.1 * v.1) / (lu * lv)))) * 180 / .pi
                    let off = 180 - angle
                    if ends.count == 2 || off < Handwriting.bend { pairs.append((off, i, j)) }
                } }
                var used = Set<Int>()
                for (_, i, j) in pairs.sorted(by: { $0.0 < $1.0 }) where !used.contains(i) && !used.contains(j) {
                    used.formUnion([i, j])
                    partner[name(ends[i])] = ends[j]
                    partner[name(ends[j])] = ends[i]
                    if ends.count >= 3 { passes.insert(n) }
                }
            }

            var done = Set<Int>()
            var out: [Found] = []
            func px(_ e: Int, forward: Bool) -> [Int] { forward ? edges[e].pixels : edges[e].pixels.reversed() }
            for first in alive where !done.contains(first) {
                done.insert(first)
                var pixels = edges[first].pixels
                var through = false
                // Forward from its end, then backward from its start.
                var end: End = (first, false)
                while let p = partner[name(end)], !done.contains(p.edge) {
                    done.insert(p.edge)
                    if passes.contains(p.start ? edges[p.edge].a : edges[p.edge].b) { through = true }
                    pixels += px(p.edge, forward: p.start).dropFirst()
                    end = (p.edge, !p.start)
                }
                var start: End = (first, true)
                while let p = partner[name(start)], !done.contains(p.edge) {
                    done.insert(p.edge)
                    if passes.contains(p.start ? edges[p.edge].a : edges[p.edge].b) { through = true }
                    pixels = px(p.edge, forward: !p.start) + pixels.dropFirst()
                    start = (p.edge, !p.start)
                }
                let startNode = start.start ? edges[start.edge].a : edges[start.edge].b
                let endNode = end.start ? edges[end.edge].a : edges[end.edge].b
                var found = made(pixels, closed: pixels.first == pixels.last && pixels.count > 2)
                found.through = through
                found.startsAtJoin = degree(startNode) >= 3
                found.endsAtJoin = degree(endNode) >= 3
                if !found.closed { found.extendFreeEnds() }
                out.append(found)
            }
            for loop in loops { out.append(made(loop, closed: true)) }
            for dot in dots { out.append(made([dot], closed: false)) }
            return out
        }

        /// A stroke from its pixels: in the glyph's units, smoothed a little, every other pixel kept.
        func made(_ pixels: [Int], closed: Bool) -> Found {
            var pts = pixels.map { raster.point($0) }
            var radii = pixels.map { raster.distance[$0] / raster.scale }
            if pts.count > 4 {
                for _ in 0..<2 {
                    var p = pts, r = radii
                    for i in 1..<(pts.count - 1) {
                        p[i] = CGPoint(x: (pts[i - 1].x + 2 * pts[i].x + pts[i + 1].x) / 4, y: (pts[i - 1].y + 2 * pts[i].y + pts[i + 1].y) / 4)
                        r[i] = (radii[i - 1] + 2 * radii[i] + radii[i + 1]) / 4
                    }
                    pts = p
                    radii = r
                }
                let keep = pts.indices.filter { $0 % 2 == 0 || $0 == pts.count - 1 }
                pts = keep.map { pts[$0] }
                radii = keep.map { radii[$0] }
            }
            return Found(points: pts, radii: radii, closed: closed)
        }
    }
}
