import CoreGraphics
import Foundation

/// Turns a path into triangles: what a painter that draws triangles fills and strokes with. A fill is flattened,
/// its crossings and its fill rule resolved by Core Graphics' own geometry (`CGPath.normalized(using:)`, which
/// rasterizes nothing), and the result cut into trapezoids by horizontal slabs, so no polygon is ever triangulated
/// directly and the triangles of one result never overlap: a fill at any opacity is drawn once.
package enum Tessellator {
    package typealias Point = SIMD2<Float>

    /// The most a transform lengthens anything: the larger of its two singular values.
    package static func stretch(_ m: CGAffineTransform) -> Double {
        let a = Double(m.a), b = Double(m.b), c = Double(m.c), d = Double(m.d)
        let s = a * a + b * b + c * c + d * d, det = a * d - b * c
        return ((s + (max(0, s * s - 4 * det * det)).squareRoot()) / 2).squareRoot()
    }

    private static let lock = NSLock()
    private static var odd = 0

    /// How many slabs, since the process began or the count was last set, held an odd number of edges, which
    /// leaves one unpaired: 0 wherever the normalized outline is sound.
    package static var oddSlabs: Int {
        get { lock.lock(); defer { lock.unlock() }; return odd }
        set { lock.lock(); odd = newValue; lock.unlock() }
    }

    /// The most pieces one curve is cut into.
    package static let piecesCap = 1024

    // MARK: The tolerance

    /// How far a flattened curve may stand from the curve, in the path's own space, for a path drawn through `m`
    /// at `deviceScale` samples a unit: a tenth of a sample, in buckets of a power of two of the stretch, so it
    /// depends on the transform alone and two painters at one transform choose one mesh.
    package static func tolerance(for m: CGAffineTransform, deviceScale: Double) -> Double {
        tolerance(stretch: stretch(m), deviceScale: deviceScale)
    }

    /// The same, for a path whose most stretched unit is drawn `stretch` units long: the bucketing alone, which a
    /// path seen through a camera reads from its stretch at its box's corners.
    package static func tolerance(stretch: Double, deviceScale: Double) -> Double {
        let s = stretch * deviceScale
        let exponent = s > 0 && s.isFinite ? min(8, max(-4, log2(s).rounded(.up))) : -4
        return 0.1 / pow(2, exponent)
    }

    // MARK: Fills

    /// Triangles, three points each, that cover exactly `path`'s fill by `rule` and never overlap one another.
    /// `fast` false sweeps even an outline the convex fan would serve.
    package static func fill(_ path: CGPath, rule: CGPathFillRule, tolerance: Double, fast: Bool = true) -> [Point] {
        let lines = flatten(path, tolerance: tolerance)
        guard !lines.isEmpty else { return [] }
        if fast, lines.count == 1, isConvex(lines[0]) { return fan(lines[0]) }
        let whole = CGMutablePath()
        for line in lines {
            whole.addLines(between: line)
            whole.closeSubpath()
        }
        // Core Graphics may answer with curves; the walk flattens whatever it holds.
        return sweep(flatten(whole.normalized(using: rule), tolerance: tolerance))
    }

    /// A solid's face and its edges: the triangles `fill` gives of `path` by `rule`, and the closed outlines that
    /// bound exactly what they cover, crossing neither themselves nor one another, so the fill is inside an odd
    /// number of them. A slab's faces are the triangles and its walls stand on the outlines.
    package static func solid(_ path: CGPath, rule: CGPathFillRule, tolerance: Double) -> (triangles: [Point], outlines: [[CGPoint]]) {
        let lines = flatten(path, tolerance: tolerance)
        guard !lines.isEmpty else { return ([], []) }
        if lines.count == 1, isConvex(lines[0]) { return (fan(lines[0]), lines) }
        let whole = CGMutablePath()
        for line in lines {
            whole.addLines(between: line)
            whole.closeSubpath()
        }
        let outlines = flatten(whole.normalized(using: rule), tolerance: tolerance)
        return (sweep(outlines), outlines)
    }

    /// Triangles that cover `path` stroked by `style`. With `lineSpace`, the line is measured in the space it takes
    /// the path back into (a stroke's `lineSpace`): the outline is stretched and its line is not. A width of 0 or less
    /// gives none.
    package static func stroke(_ path: CGPath, _ style: StrokeStyle, lineSpace: CGAffineTransform?, tolerance: Double) -> [Point] {
        guard style.width > 0 else { return [] }
        var line = path
        if let lineSpace {
            var back = lineSpace.inverted()
            guard let moved = path.copy(using: &back) else { return [] }
            line = moved
        }
        if !style.dash.isEmpty { line = line.copy(dashingWithPhase: 0, lengths: style.dash.map { CGFloat($0) }) }
        var outline = line.copy(strokingWithWidth: style.width, lineCap: style.cap, lineJoin: style.join, miterLimit: style.miterLimit)
        if var lineSpace {
            guard let moved = outline.copy(using: &lineSpace) else { return [] }
            outline = moved
        }
        return fill(outline, rule: .winding, tolerance: tolerance)
    }

    /// A stroke to be widened on the picture rather than in its plane: the triangles of `stroke`, each vertex in
    /// the shape's space, and beside each the `PaintLine` that says where on the middle line it was cut from, the
    /// line's direction there, and how far across and along it the vertex stands, in line units. The shader lays
    /// that offset out on the picture from the middle point it projects, so the line keeps its width however its
    /// plane is turned. Miter tips are placed by one of their two segments' directions. Each vertex finds its nearest
    /// segment through a `SegmentGrid`; `searchAll` asks every segment instead, the reference the grid is held to.
    package static func screenStroke(_ path: CGPath, _ style: StrokeStyle, lineSpace: CGAffineTransform?, tolerance: Double, searchAll: Bool = false) -> (points: [Point], lines: [PaintLine]) {
        guard style.width > 0 else { return ([], []) }
        var line = path
        if let lineSpace {
            var back = lineSpace.inverted()
            guard let moved = path.copy(using: &back) else { return ([], []) }
            line = moved
        }
        if !style.dash.isEmpty { line = line.copy(dashingWithPhase: 0, lengths: style.dash.map { CGFloat($0) }) }
        let outline = line.copy(strokingWithWidth: style.width, lineCap: style.cap, lineJoin: style.join, miterLimit: style.miterLimit)
        // The outline is cut in line units, finely enough for the line space's stretch to keep within `tolerance`.
        let inLine = lineSpace.map { tolerance / max(stretch($0), 1e-9) } ?? tolerance
        let triangles = fill(outline, rule: .winding, tolerance: inLine)
        guard !triangles.isEmpty else { return ([], []) }
        var segments: [(a: CGPoint, b: CGPoint)] = []
        for polyline in polylines(line, tolerance: inLine) {
            for k in 1 ..< polyline.count { segments.append((polyline[k - 1], polyline[k])) }
        }
        if segments.isEmpty {
            // A line of one point, a round cap's dot: its middle is the middle of what it covers.
            let box = outline.boundingBoxOfPath
            let mid = CGPoint(x: box.midX, y: box.midY)
            segments.append((mid, mid))
        }
        let m = lineSpace ?? .identity
        let flips = m.a * m.d - m.b * m.c < 0
        let grid = searchAll ? nil : SegmentGrid(segments)
        var points: [Point] = [], lines: [PaintLine] = []
        points.reserveCapacity(triangles.count)
        lines.reserveCapacity(triangles.count)
        for t in triangles {
            let v = CGPoint(x: CGFloat(t.x), y: CGFloat(t.y))
            // The nearest point of any segment, the first in the list on a tie, and the segment's direction.
            let k = grid?.nearest(v) ?? SegmentGrid.nearest(v, among: segments)
            let (c, _) = SegmentGrid.foot(v, segments[k])
            let (a, b) = segments[k]
            let ex = b.x - a.x, ey = b.y - a.y
            let run = (ex * ex + ey * ey).squareRoot()
            let d = run > 0 ? CGVector(dx: ex / run, dy: ey / run) : CGVector(dx: 1, dy: 0)
            let across = (v.x - c.x) * -d.dy + (v.y - c.y) * d.dx
            let along = (v.x - c.x) * d.dx + (v.y - c.y) * d.dy
            // Back to the shape's space: the direction through the line space's linear part, and the side turned
            // over where that part turns the plane over.
            let point = v.applying(m), middle = c.applying(m)
            var dx = m.a * d.dx + m.c * d.dy, dy = m.b * d.dx + m.d * d.dy
            let length = (dx * dx + dy * dy).squareRoot()
            if length > 0 { dx /= length; dy /= length } else { dx = 1; dy = 0 }
            points.append(Point(Float(point.x), Float(point.y)))
            lines.append(PaintLine(middle: SIMD2(Float(middle.x), Float(middle.y)), along: SIMD2(Float(dx), Float(dy)),
                                   offset: SIMD2(Float(flips ? -across : across), Float(along))))
        }
        return (points, lines)
    }

    // MARK: Flattening

    /// The path's subpaths as closed polylines, the closing point not repeated, each curve cut into chords within
    /// `tolerance` of it; a subpath of fewer than three distinct points, which fills nothing, is left out.
    package static func flatten(_ path: CGPath, tolerance: Double) -> [[CGPoint]] {
        walk(path, tolerance: tolerance, open: false)
    }

    /// The path's subpaths as polylines, each curve cut into chords within `tolerance` of it: an open subpath as
    /// it runs, a closed one with its first point again at its end, each of two distinct points or more.
    package static func polylines(_ path: CGPath, tolerance: Double) -> [[CGPoint]] {
        walk(path, tolerance: tolerance, open: true)
    }

    /// `flatten` and `polylines`: the same walk, finishing a subpath as a fill's outline or as a line.
    private static func walk(_ path: CGPath, tolerance: Double, open: Bool) -> [[CGPoint]] {
        let tolerance = max(tolerance, 1e-6)
        var out: [[CGPoint]] = []
        var now: [CGPoint] = []
        var start = CGPoint.zero, last = CGPoint.zero
        func add(_ p: CGPoint) {
            if now.last != p { now.append(p) }
            last = p
        }
        func finish(closed: Bool = false) {
            if open {
                if closed, now.count > 1, now.last != now.first { now.append(now[0]) }
                if now.count >= 2 { out.append(now) }
                now = []
                return
            }
            if now.count > 1, now.first == now.last { now.removeLast() }
            if now.count >= 3 { out.append(now) }
            now = []
        }
        path.applyWithBlock { e in
            let p = e.pointee.points
            switch e.pointee.type {
            case .moveToPoint:
                finish()
                start = p[0]
                add(p[0])
            case .addLineToPoint:
                if now.isEmpty { add(last) }
                add(p[0])
            case .addQuadCurveToPoint:
                if now.isEmpty { add(last) }
                let a = last, b = p[0], c = p[1]
                let bend = hypot(a.x - 2 * b.x + c.x, a.y - 2 * b.y + c.y)
                let n = pieces((bend / (4 * tolerance)).squareRoot())
                for i in 1..<n {
                    let t = CGFloat(i) / CGFloat(n), u = 1 - t
                    add(CGPoint(x: u * u * a.x + 2 * u * t * b.x + t * t * c.x, y: u * u * a.y + 2 * u * t * b.y + t * t * c.y))
                }
                add(c)
            case .addCurveToPoint:
                if now.isEmpty { add(last) }
                let a = last, b = p[0], c = p[1], d = p[2]
                let bend = max(hypot(a.x - 2 * b.x + c.x, a.y - 2 * b.y + c.y), hypot(b.x - 2 * c.x + d.x, b.y - 2 * c.y + d.y))
                let n = pieces((3 * bend / (4 * tolerance)).squareRoot())
                for i in 1..<n {
                    let t = CGFloat(i) / CGFloat(n), u = 1 - t
                    let x = u * u * u * a.x + 3 * u * u * t * b.x + 3 * u * t * t * c.x + t * t * t * d.x
                    let y = u * u * u * a.y + 3 * u * u * t * b.y + 3 * u * t * t * c.y + t * t * t * d.y
                    add(CGPoint(x: x, y: y))
                }
                add(d)
            case .closeSubpath:
                finish(closed: true)
                last = start
            @unknown default:
                break
            }
        }
        finish()
        return out
    }

    private static func pieces(_ wanted: CGFloat) -> Int {
        guard wanted.isFinite else { return piecesCap }
        return min(piecesCap, max(1, Int(wanted.rounded(.up))))
    }

    // MARK: The convex fan

    /// Whether a closed polyline is convex: it turns one way throughout and goes once round, its edges changing
    /// direction along each axis no more than twice, which a star drawn in one stroke, turning one way too, does not.
    package static func isConvex(_ line: [CGPoint]) -> Bool {
        let n = line.count
        guard n >= 3 else { return false }
        var turn = 0, flipsX = 0, flipsY = 0, lastX = 0, lastY = 0, firstX = 0, firstY = 0
        for i in 0..<n {
            let a = line[i], b = line[(i + 1) % n], c = line[(i + 2) % n]
            let dx = b.x - a.x, dy = b.y - a.y
            let cross = dx * (c.y - b.y) - dy * (c.x - b.x)
            if cross != 0 {
                let sign = cross > 0 ? 1 : -1
                if turn == 0 { turn = sign } else if turn != sign { return false }
            }
            if dx != 0 {
                let sign = dx > 0 ? 1 : -1
                if lastX == 0 { firstX = sign } else if lastX != sign { flipsX += 1 }
                lastX = sign
            }
            if dy != 0 {
                let sign = dy > 0 ? 1 : -1
                if lastY == 0 { firstY = sign } else if lastY != sign { flipsY += 1 }
                lastY = sign
            }
        }
        if lastX != firstX { flipsX += 1 }
        if lastY != firstY { flipsY += 1 }
        return turn != 0 && flipsX <= 2 && flipsY <= 2
    }

    private static func fan(_ line: [CGPoint]) -> [Point] {
        var out: [Point] = []
        out.reserveCapacity((line.count - 2) * 3)
        let a = line[0]
        for i in 1..<(line.count - 1) {
            let b = line[i], c = line[i + 1]
            guard (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) != 0 else { continue }
            out.append(point(a.x, a.y))
            out.append(point(b.x, b.y))
            out.append(point(c.x, c.y))
        }
        return out
    }

    private static func point(_ x: CGFloat, _ y: CGFloat) -> Point { Point(Float(x), Float(y)) }

    // MARK: The sweep

    private struct Edge {
        var top: CGPoint, bottom: CGPoint

        /// Where the edge stands at `y`: an end's own x at that end, so two slabs that share a corner agree to
        /// the bit.
        func x(at y: CGFloat) -> CGFloat {
            if y == top.y { return top.x }
            if y == bottom.y { return bottom.x }
            return top.x + (y - top.y) * (bottom.x - top.x) / (bottom.y - top.y)
        }
    }

    /// Outlines that cross neither themselves nor one another, filled by the even-odd rule, as trapezoids: between
    /// each two neighboring heights at which a point stands, the edges that span the slab are paired in order
    /// across it.
    private static func sweep(_ lines: [[CGPoint]]) -> [Point] {
        var edges: [Edge] = []
        var heights: [CGFloat] = []
        for line in lines {
            for i in 0..<line.count {
                let a = line[i], b = line[(i + 1) % line.count]
                heights.append(a.y)
                if a.y < b.y { edges.append(Edge(top: a, bottom: b)) } else if b.y < a.y { edges.append(Edge(top: b, bottom: a)) }
            }
        }
        guard !edges.isEmpty else { return [] }
        edges.sort { $0.top.y < $1.top.y }
        heights.sort()
        var out: [Point] = []
        var active: [Edge] = []
        var next = 0, unpaired = 0
        var y0 = heights[0]
        var crossing: [(x0: CGFloat, x1: CGFloat, mid: CGFloat)] = []
        for y1 in heights.dropFirst() where y1 > y0 {
            active.removeAll { $0.bottom.y <= y0 }
            while next < edges.count, edges[next].top.y <= y0 {
                if edges[next].bottom.y > y0 { active.append(edges[next]) }
                next += 1
            }
            crossing.removeAll(keepingCapacity: true)
            for e in active {
                let x0 = e.x(at: y0), x1 = e.x(at: y1)
                crossing.append((x0, x1, (x0 + x1) / 2))
            }
            crossing.sort { $0.mid < $1.mid }
            if crossing.count % 2 == 1 { unpaired += 1 }
            var i = 0
            while i + 1 < crossing.count {
                let l = crossing[i], r = crossing[i + 1]
                i += 2
                // Two triangles a trapezoid, and one where it comes to a point; none where it has no area.
                if r.x0 > l.x0 {
                    out.append(point(l.x0, y0))
                    out.append(point(r.x0, y0))
                    out.append(point(l.x1, y1))
                }
                if r.x1 > l.x1 {
                    out.append(point(r.x0, y0))
                    out.append(point(r.x1, y1))
                    out.append(point(l.x1, y1))
                }
            }
            y0 = y1
        }
        if unpaired > 0 {
            lock.lock()
            odd += unpaired
            lock.unlock()
        }
        return out
    }
}

/// Tessellations kept by content, for the whole process: the many uses of one cast member share their outlines,
/// and a movie loaded again after an edit holds nearly the shapes it held before. A key is a hash of the path's
/// elements, of how it is filled or stroked and of the tolerance; the least recently used go first past the cap.
package final class TessellationCache {
    package static let shared = TessellationCache()

    package struct Key: Hashable {
        package var a: UInt64, b: UInt64
    }

    private struct Entry {
        var triangles: [Tessellator.Point]
        /// A screen stroke's lines, one a vertex; empty for every other tessellation.
        var lines: [PaintLine]
        var used: UInt64

        var size: Int { triangles.count * MemoryLayout<Tessellator.Point>.stride + lines.count * MemoryLayout<PaintLine>.stride }
    }

    private let lock = NSLock()
    private let cap: Int
    private var entries: [Key: Entry] = [:]
    private var held = 0
    private var tick: UInt64 = 0
    private var made = 0

    /// A cache that holds at most `cap` bytes of triangles: a gigabyte for the process's own.
    package init(cap: Int = 1 << 30) {
        self.cap = max(0, cap)
    }

    /// The bytes of triangles held.
    package var bytes: Int { lock.lock(); defer { lock.unlock() }; return held }
    /// How many tessellations are held.
    package var count: Int { lock.lock(); defer { lock.unlock() }; return entries.count }
    /// How many times a path was tessellated because the cache did not hold it.
    package var tessellations: Int { lock.lock(); defer { lock.unlock() }; return made }

    /// What a picture asked of the cache: the tessellations cut because it held none, and those found there.
    package struct Asked: Equatable {
        package var cut = 0, found = 0
        package init() {}
        /// Every ask, cut or found.
        package var total: Int { cut + found }
    }

    package func fill(_ path: CGPath, rule: CGPathFillRule, tolerance: Double) -> [Tessellator.Point] {
        var asked = Asked()
        return fill(path, rule: rule, tolerance: tolerance, asked: &asked)
    }

    package func stroke(_ path: CGPath, _ style: StrokeStyle, lineSpace: CGAffineTransform?, tolerance: Double) -> [Tessellator.Point] {
        var asked = Asked()
        return stroke(path, style, lineSpace: lineSpace, tolerance: tolerance, asked: &asked)
    }

    /// The same, counting in `asked` whether it was cut or found.
    package func fill(_ path: CGPath, rule: CGPathFillRule, tolerance: Double, asked: inout Asked) -> [Tessellator.Point] {
        var hash = Hash()
        hash.mix(1)
        hash.mix(rule == .evenOdd ? 1 : 0)
        hash.add(tolerance)
        hash.add(path)
        return kept(hash.key, &asked) { Tessellator.fill(path, rule: rule, tolerance: tolerance) }
    }

    /// The same, counting in `asked` whether it was cut or found.
    package func stroke(_ path: CGPath, _ style: StrokeStyle, lineSpace: CGAffineTransform?, tolerance: Double, asked: inout Asked) -> [Tessellator.Point] {
        var hash = Hash()
        hash.mix(2)
        hash.add(style, lineSpace: lineSpace)
        hash.add(tolerance)
        hash.add(path)
        return kept(hash.key, &asked) { Tessellator.stroke(path, style, lineSpace: lineSpace, tolerance: tolerance) }
    }

    /// A stroke widened on the picture: its triangles and a `PaintLine` beside each vertex (`Tessellator.screenStroke`).
    package func screenStroke(_ path: CGPath, _ style: StrokeStyle, lineSpace: CGAffineTransform?, tolerance: Double) -> (points: [Tessellator.Point], lines: [PaintLine]) {
        var asked = Asked()
        return screenStroke(path, style, lineSpace: lineSpace, tolerance: tolerance, asked: &asked)
    }

    /// The same, counting in `asked` whether it was cut or found.
    package func screenStroke(_ path: CGPath, _ style: StrokeStyle, lineSpace: CGAffineTransform?, tolerance: Double, asked: inout Asked) -> (points: [Tessellator.Point], lines: [PaintLine]) {
        var hash = Hash()
        hash.mix(3)
        hash.add(style, lineSpace: lineSpace)
        hash.add(tolerance)
        hash.add(path)
        let made = keptWithLines(hash.key, &asked) { Tessellator.screenStroke(path, style, lineSpace: lineSpace, tolerance: tolerance) }
        return (made.triangles, made.lines)
    }

    /// Everything held is dropped; the count of tessellations stays.
    package func removeAll() {
        lock.lock()
        entries = [:]
        held = 0
        lock.unlock()
    }

    /// The triangles under `key`, made by `make` where the cache has none. They are made outside the lock: two
    /// threads that ask for one path at once both make it, and make the same thing.
    private func kept(_ key: Key, _ asked: inout Asked, _ make: () -> [Tessellator.Point]) -> [Tessellator.Point] {
        keptWithLines(key, &asked) { (make(), []) }.triangles
    }

    /// The same, for a tessellation that keeps lines beside its triangles.
    private func keptWithLines(_ key: Key, _ asked: inout Asked, _ make: () -> (points: [Tessellator.Point], lines: [PaintLine])) -> (triangles: [Tessellator.Point], lines: [PaintLine]) {
        lock.lock()
        tick += 1
        if entries[key] != nil {
            entries[key]!.used = tick
            let entry = entries[key]!
            lock.unlock()
            asked.found += 1
            return (entry.triangles, entry.lines)
        }
        lock.unlock()
        asked.cut += 1
        let (triangles, lines) = make()
        let entry = Entry(triangles: triangles, lines: lines, used: 0)
        lock.lock()
        defer { lock.unlock() }
        made += 1
        guard entry.size <= cap, entries[key] == nil else { return (triangles, lines) }
        tick += 1
        entries[key] = Entry(triangles: triangles, lines: lines, used: tick)
        held += entry.size
        if held > cap { evict(keeping: key) }
        return (triangles, lines)
    }

    /// Drops the least recently used until the cache is an eighth under its cap, so a full cache does not sort
    /// itself for every path that comes in.
    private func evict(keeping key: Key) {
        let floor = cap - cap / 8
        for (old, entry) in entries.sorted(by: { $0.value.used < $1.value.used }) where old != key {
            guard held > floor else { break }
            held -= entry.size
            entries[old] = nil
        }
    }

    /// Two 64-bit hashes run side by side over the same words, one key of 128 bits.
    private struct Hash {
        var a: UInt64 = 0xcbf2_9ce4_8422_2325
        var b: UInt64 = 0x9e37_79b9_7f4a_7c15

        var key: Key { Key(a: a, b: b) }

        mutating func mix(_ word: UInt64) {
            a = (a ^ word) &* 0x0000_0100_0000_01b3
            a ^= a >> 32
            b = (b &+ word) &* 0xff51_afd7_ed55_8ccd
            b ^= b >> 29
        }

        // -0 and 0 are one number and one path.
        mutating func add(_ value: Double) { mix((value == 0 ? 0 : value).bitPattern) }

        /// How a line is stroked, and the space it is measured in.
        mutating func add(_ style: StrokeStyle, lineSpace: CGAffineTransform?) {
            add(style.width)
            mix(UInt64(truncatingIfNeeded: Int(style.cap.rawValue)))
            mix(UInt64(truncatingIfNeeded: Int(style.join.rawValue)))
            add(style.miterLimit)
            mix(UInt64(style.dash.count))
            for d in style.dash { add(d) }
            mix(style.narrows ? 1 : 0)
            if let m = lineSpace {
                mix(1)
                for v in [m.a, m.b, m.c, m.d, m.tx, m.ty] { add(Double(v)) }
            } else {
                mix(0)
            }
        }

        mutating func add(_ path: CGPath) {
            path.applyWithBlock { e in
                let type = e.pointee.type
                mix(UInt64(truncatingIfNeeded: Int(type.rawValue)))
                let points: Int
                switch type {
                case .moveToPoint, .addLineToPoint: points = 1
                case .addQuadCurveToPoint: points = 2
                case .addCurveToPoint: points = 3
                default: points = 0
                }
                for i in 0..<points {
                    add(Double(e.pointee.points[i].x))
                    add(Double(e.pointee.points[i].y))
                }
            }
        }
    }
}
