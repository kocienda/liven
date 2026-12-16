import Foundation
import simd

/// Rays cast against a set of triangles, bare or grown: the farthest place a ray leaves them, and how near a point
/// stands to them.
///
/// Grown by a depth `d`, a triangle is a rounded triangle, the set of points within `d` of it: the triangle moved `+d`
/// and `-d` along its face normal, a cylinder of radius `d` on each edge and a ball of radius `d` on each vertex,
/// each edge and vertex shared by its triangles listed once. That union is exactly the triangle offset square to its
/// surface, so the farthest exit from it is the true offset of the triangulated surface, with nothing sampled.
///
/// Every element is listed in each cell of a uniform grid its box overlaps. A ray is walked through the grid from its
/// far end inward, and the first cell, from that end, holding an exit inside its own stretch of the ray gives the
/// answer, so a ray from inside a closed surface tests little beyond the cells near where it leaves.
package final class MeshRays: Sendable {
    enum Kind: UInt8, Sendable {
        /// A triangle `a`, `b`, `c`, met from either side.
        case triangle
        /// A cylinder of `radius` from `a` to `b`, with no caps: the balls at its ends cover them.
        case capsule
        /// A ball of `radius` about `a`.
        case ball
        /// A source triangle kept only for `nearestDistance`, never for an exit.
        case bare
    }

    struct Element: Sendable {
        var kind: Kind
        var a: SIMD3<Double>
        var b: SIMD3<Double>
        var c: SIMD3<Double>
        var radius: Double
        /// Whether `nearestDistance` reads this element as a source triangle.
        var nearest: Bool
        /// The triangle this element was made for, its place in the list the caster was given: for an edge or a
        /// vertex several triangles share, the first of them.
        var owner: Int32 = 0

        var box: (lo: SIMD3<Double>, hi: SIMD3<Double>) {
            switch kind {
            case .triangle, .bare:
                return (simd_min(a, simd_min(b, c)), simd_max(a, simd_max(b, c)))
            case .capsule:
                let r = SIMD3(repeating: radius)
                return (simd_min(a, b) - r, simd_max(a, b) + r)
            case .ball:
                let r = SIMD3(repeating: radius)
                return (a - r, a + r)
            }
        }
    }

    /// The most cells along one side of the grid.
    static let cellsMost = 256

    let elements: [Element]
    /// The grid's least corner, the side of one cell and the cells along each axis.
    let lo: SIMD3<Double>
    let cell: Double
    let counts: SIMD3<Int>
    /// Cell `i`'s elements are `items[starts[i] ..< starts[i + 1]]`, indices into `elements`.
    let starts: [Int32]
    let items: [Int32]

    /// How many elements the caster holds; 0 for no triangles.
    package var elementCount: Int { elements.count }

    /// The triangles bare, or each grown by `grown` px.
    package convenience init(triangles: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)], grown: Double = 0) {
        self.init(triangles: triangles, depths: Array(repeating: grown, count: triangles.count))
    }

    /// Each triangle grown by its own depth, `depths[i]` px for `triangles[i]`; a depth of 0 keeps it bare.
    package init(triangles: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)], depths: [Double]) {
        precondition(depths.count == triangles.count, "one depth a triangle")
        let elements = MeshRays.elements(triangles: triangles, depths: depths)
        self.elements = elements
        (lo, cell, counts, starts, items) = MeshRays.grid(elements)
    }

    // MARK: Building

    /// The elements of the triangles grown by their depths: a bare triangle as itself, a grown one as its two moved
    /// copies, the edges and vertices it shares with triangles of the same depth listed once, and the bare triangle
    /// again for `nearestDistance`.
    static func elements(triangles: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)], depths: [Double]) -> [Element] {
        var out: [Element] = []
        out.reserveCapacity(triangles.count * 2)
        var edges = Set<EdgeKey>(), vertices = Set<VertexKey>()
        for (i, (a, b, c)) in triangles.enumerated() {
            let d = depths[i]
            guard d > 0 else {
                out.append(Element(kind: .triangle, a: a, b: b, c: c, radius: 0, nearest: true, owner: Int32(i)))
                continue
            }
            out.append(Element(kind: .bare, a: a, b: b, c: c, radius: 0, nearest: true, owner: Int32(i)))
            let face = simd_cross(b - a, c - a)
            let area = simd_length(face)
            if area > 0 {
                let n = face / area * d
                out.append(Element(kind: .triangle, a: a + n, b: b + n, c: c + n, radius: 0, nearest: false, owner: Int32(i)))
                out.append(Element(kind: .triangle, a: a - n, b: b - n, c: c - n, radius: 0, nearest: false, owner: Int32(i)))
            }
            for (p, q) in [(a, b), (b, c), (c, a)] where p != q {
                if edges.insert(EdgeKey(p, q, d)).inserted {
                    out.append(Element(kind: .capsule, a: p, b: q, c: .zero, radius: d, nearest: false, owner: Int32(i)))
                }
            }
            for p in [a, b, c] where vertices.insert(VertexKey(p, d)).inserted {
                out.append(Element(kind: .ball, a: p, b: .zero, c: .zero, radius: d, nearest: false, owner: Int32(i)))
            }
        }
        return out
    }

    /// A point's bits, so an edge or a vertex shared by two triangles is found again exactly.
    struct VertexKey: Hashable {
        var x: UInt64, y: UInt64, z: UInt64, depth: UInt64
        init(_ p: SIMD3<Double>, _ depth: Double) {
            // +0 and -0 are one place.
            x = (p.x + 0).bitPattern
            y = (p.y + 0).bitPattern
            z = (p.z + 0).bitPattern
            self.depth = depth.bitPattern
        }
        func precedes(_ other: VertexKey) -> Bool { (x, y, z) < (other.x, other.y, other.z) }
    }

    /// An edge's two ends' bits in one order, whichever way a triangle runs it.
    struct EdgeKey: Hashable {
        var first: VertexKey, second: VertexKey
        init(_ p: SIMD3<Double>, _ q: SIMD3<Double>, _ depth: Double) {
            let a = VertexKey(p, depth), b = VertexKey(q, depth)
            (first, second) = a.precedes(b) ? (a, b) : (b, a)
        }
    }

    /// The grid over the elements: cells about twice the side of a cube holding one element's share of the box,
    /// at most `cellsMost` along a side, each listing every element whose box overlaps it.
    static func grid(_ elements: [Element]) -> (SIMD3<Double>, Double, SIMD3<Int>, [Int32], [Int32]) {
        guard !elements.isEmpty else { return (.zero, 1, SIMD3(1, 1, 1), [0, 0], []) }
        var lo = SIMD3(repeating: Double.infinity), hi = -lo
        for e in elements {
            let box = e.box
            lo = simd_min(lo, box.lo)
            hi = simd_max(hi, box.hi)
        }
        let widest = max((hi - lo).max(), 1e-9)
        // A pad so nothing lies on the grid's far faces, and a floor under a flat box's thin side.
        let pad = SIMD3(repeating: widest * 1e-6 + 1e-9)
        lo -= pad
        hi += pad
        let extent = simd_max(hi - lo, SIMD3(repeating: widest / Double(cellsMost)))
        let volume = extent.x * extent.y * extent.z
        // No smaller than the largest grown radius, so a ball or a capsule is listed in a few cells, not hundreds.
        let grown = elements.reduce(0) { max($0, $1.radius) }
        let cell = max(cbrt(volume / Double(elements.count)) * 2, grown, widest / Double(cellsMost - 1))
        let counts = SIMD3<Int>(Int((extent.x / cell).rounded(.up)), Int((extent.y / cell).rounded(.up)),
                                Int((extent.z / cell).rounded(.up)))
        let clamped = simd_clamp(counts, SIMD3(repeating: 1), SIMD3(repeating: cellsMost))
        let total = clamped.x * clamped.y * clamped.z

        func range(_ box: (lo: SIMD3<Double>, hi: SIMD3<Double>)) -> (SIMD3<Int>, SIMD3<Int>) {
            let a = SIMD3<Int>(floor((box.lo - lo) / cell))
            let b = SIMD3<Int>(floor((box.hi - lo) / cell))
            let top = clamped &- 1
            return (simd_clamp(a, .zero, top), simd_clamp(b, .zero, top))
        }
        var tally = [Int32](repeating: 0, count: total + 1)
        for e in elements {
            let (a, b) = range(e.box)
            for z in a.z ... b.z { for y in a.y ... b.y { for x in a.x ... b.x {
                tally[x + clamped.x * (y + clamped.y * z) + 1] += 1
            } } }
        }
        for i in 0 ..< total { tally[i + 1] += tally[i] }
        var fill = tally
        var items = [Int32](repeating: 0, count: Int(tally[total]))
        for (n, e) in elements.enumerated() {
            let (a, b) = range(e.box)
            for z in a.z ... b.z { for y in a.y ... b.y { for x in a.x ... b.x {
                let i = x + clamped.x * (y + clamped.y * z)
                items[Int(fill[i])] = Int32(n)
                fill[i] += 1
            } } }
        }
        return (lo, cell, clamped, tally, items)
    }

    // MARK: Casting

    /// How far along `ray` it last leaves the elements, no farther than `within`: the largest distance at which it
    /// crosses a triangle or leaves a ball or a capsule's wall. Nil where it meets nothing ahead of its origin.
    package func farthest(_ ray: Ray, within: Double = .infinity) -> Double? {
        farthestHit(ray, within: within)?.distance
    }

    /// `farthest`'s distance with the triangle the element left there was made for, its place in the caster's list.
    package func farthestHit(_ ray: Ray, within: Double = .infinity) -> (distance: Double, triangle: Int)? {
        guard !elements.isEmpty else { return nil }
        let top = lo + SIMD3<Double>(counts) * cell
        guard let span = ray.span(in: Box3(Point3(lo), Point3(top))) else { return nil }
        let enter = span.lowerBound, leave = min(span.upperBound, within)
        guard leave >= enter, leave > 0 else { return nil }
        let o = ray.origin.vector, d = ray.direction.vector
        let slack = cell * 1e-7

        // The cell holding the far end of the stretch, and for each axis the distance back along the ray to the
        // boundary walking backward crosses next.
        let far = o + d * leave
        var index = simd_clamp(SIMD3<Int>(floor((far - lo) / cell)), .zero, counts &- 1)
        var next = SIMD3<Double>(repeating: -.infinity)
        var stride = SIMD3<Double>(repeating: .infinity)
        var step = SIMD3<Int>.zero
        for k in 0 ..< 3 where d[k] != 0 {
            let boundary = lo[k] + Double(d[k] > 0 ? index[k] : index[k] + 1) * cell
            next[k] = (boundary - o[k]) / d[k]
            stride[k] = cell / abs(d[k])
            step[k] = d[k] > 0 ? -1 : 1
        }
        var hi = leave
        while true {
            let cellLo = max(enter, next.max())
            let i = index.x + counts.x * (index.y + counts.y * index.z)
            var best: Double?, owner: Int32 = 0
            for n in Int(starts[i]) ..< Int(starts[i + 1]) {
                let e = elements[Int(items[n])]
                guard let t = exit(e, o, d), t <= within,
                      t >= cellLo - slack, t <= hi + slack else { continue }
                if best.map({ t > $0 }) ?? true { best = t; owner = e.owner }
            }
            if let best { return (best, Int(owner)) }
            guard cellLo > enter else { return nil }
            // Step back across the boundary met last walking forward, the largest of the three.
            var k = 0
            if next.y > next[k] { k = 1 }
            if next.z > next[k] { k = 2 }
            index[k] += step[k]
            guard index[k] >= 0, index[k] < counts[k] else { return nil }
            next[k] -= stride[k]
            hi = cellLo
        }
    }

    /// Whether `ray` meets an element ahead of its origin, past `from` and no farther than `within`: the any-hit
    /// query an occlusion cast asks, which walks the grid forward from the origin and stops at the first cell that
    /// holds a crossing in its stretch.
    package func blocked(_ ray: Ray, from: Double = 0, within: Double) -> Bool {
        guard !elements.isEmpty, within > from else { return false }
        let top = lo + SIMD3<Double>(counts) * cell
        guard let span = ray.span(in: Box3(Point3(lo), Point3(top))) else { return false }
        let enter = max(span.lowerBound, from, 0), leave = min(span.upperBound, within)
        guard leave >= enter else { return false }
        let o = ray.origin.vector, d = ray.direction.vector
        let slack = cell * 1e-7

        // The cell holding the near end of the stretch, and for each axis the distance along the ray to the boundary
        // walking forward crosses next.
        let near = o + d * enter
        var index = simd_clamp(SIMD3<Int>(floor((near - lo) / cell)), .zero, counts &- 1)
        var next = SIMD3<Double>(repeating: .infinity)
        var stride = SIMD3<Double>(repeating: .infinity)
        var step = SIMD3<Int>.zero
        for k in 0 ..< 3 where d[k] != 0 {
            let boundary = lo[k] + Double(d[k] > 0 ? index[k] + 1 : index[k]) * cell
            next[k] = (boundary - o[k]) / d[k]
            stride[k] = cell / abs(d[k])
            step[k] = d[k] > 0 ? 1 : -1
        }
        var low = enter
        while true {
            let cellHi = min(leave, next.min())
            let i = index.x + counts.x * (index.y + counts.y * index.z)
            for n in Int(starts[i]) ..< Int(starts[i + 1]) {
                let e = elements[Int(items[n])]
                guard let t = crossing(e, o, d) else { continue }
                if t > from, t <= within, t >= low - slack, t <= cellHi + slack { return true }
            }
            guard cellHi < leave else { return false }
            var k = 0
            if next.y < next[k] { k = 1 }
            if next.z < next[k] { k = 2 }
            index[k] += step[k]
            guard index[k] >= 0, index[k] < counts[k] else { return false }
            next[k] += stride[k]
            low = cellHi
        }
    }

    /// The triangles a ray crosses ahead of its origin, up to about `within` (a crossing in the last cell walked may lie past it), each crossing once, as the place in the list the
    /// caster was given of each triangle crossed and the distance along the ray it is crossed at. Only bare triangles
    /// are read (a grown element is no surface to cross), so this asks a caster built with no depth. A crossing is kept
    /// in the one cell whose stretch of the ray holds it, so a triangle listed in several cells is counted once; a ray
    /// through an edge two triangles share crosses both, at one distance.
    package func crossings(_ ray: Ray, within: Double = .infinity) -> [(owner: Int32, at: Double)] {
        guard !elements.isEmpty else { return [] }
        let top = lo + SIMD3<Double>(counts) * cell
        guard let span = ray.span(in: Box3(Point3(lo), Point3(top))) else { return [] }
        let enter = max(span.lowerBound, 0), leave = min(span.upperBound, within)
        guard leave >= enter else { return [] }
        let o = ray.origin.vector, d = ray.direction.vector
        let near = o + d * enter
        var index = simd_clamp(SIMD3<Int>(floor((near - lo) / cell)), .zero, counts &- 1)
        var next = SIMD3<Double>(repeating: .infinity)
        var stride = SIMD3<Double>(repeating: .infinity)
        var step = SIMD3<Int>.zero
        for k in 0 ..< 3 where d[k] != 0 {
            let boundary = lo[k] + Double(d[k] > 0 ? index[k] + 1 : index[k]) * cell
            next[k] = (boundary - o[k]) / d[k]
            stride[k] = cell / abs(d[k])
            step[k] = d[k] > 0 ? 1 : -1
        }
        var out: [(owner: Int32, at: Double)] = []
        var low = enter, first = true
        while true {
            let cellHi = min(leave, next.min())
            let last = cellHi >= leave
            let i = index.x + counts.x * (index.y + counts.y * index.z)
            for n in Int(starts[i]) ..< Int(starts[i + 1]) {
                let e = elements[Int(items[n])]
                guard e.kind == .triangle, let t = MeshRays.triangle(e.a, e.b, e.c, o, d) else { continue }
                // Half open, [low, cellHi), but closed at the ray's two ends so nothing at either is lost.
                if (t >= low || first), t < cellHi || last { out.append((e.owner, t)) }
            }
            guard !last else { return out }
            var k = 0
            if next.y < next[k] { k = 1 }
            if next.z < next[k] { k = 2 }
            index[k] += step[k]
            guard index[k] >= 0, index[k] < counts[k] else { return out }
            next[k] += stride[k]
            low = cellHi
            first = false
        }
    }

    /// A distance ahead of the origin at which a ray crosses one element, nil where it does not: a triangle where it
    /// is met, and a grown element where the ray leaves it, which is all an any-hit query needs of it.
    func crossing(_ e: Element, _ o: SIMD3<Double>, _ d: SIMD3<Double>) -> Double? {
        switch e.kind {
        case .bare: return nil
        case .triangle: return MeshRays.triangle(e.a, e.b, e.c, o, d)
        case .ball, .capsule: return exit(e, o, d)
        }
    }

    /// The farthest distance ahead of the origin at which a ray leaves one element; nil where it does not.
    func exit(_ e: Element, _ o: SIMD3<Double>, _ d: SIMD3<Double>) -> Double? {
        switch e.kind {
        case .bare: return nil
        case .triangle: return MeshRays.triangle(e.a, e.b, e.c, o, d)
        case .ball: return MeshRays.ball(e.a, e.radius, o, d)
        case .capsule: return MeshRays.cylinder(e.a, e.b, e.radius, o, d)
        }
    }

    /// Möller–Trumbore, met from either side, an edge or a corner counted as inside.
    static func triangle(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>,
                         _ o: SIMD3<Double>, _ d: SIMD3<Double>) -> Double? {
        let e1 = b - a, e2 = c - a
        let p = simd_cross(d, e2)
        let det = simd_dot(e1, p)
        guard abs(det) > 1e-14 * simd_length_squared(e1) * simd_length(e2) else { return nil }
        let inverse = 1 / det
        let s = o - a
        let u = simd_dot(s, p) * inverse
        let edge = 1e-12
        guard u >= -edge, u <= 1 + edge else { return nil }
        let q = simd_cross(s, e1)
        let v = simd_dot(d, q) * inverse
        guard v >= -edge, u + v <= 1 + edge else { return nil }
        let t = simd_dot(e2, q) * inverse
        return t > 1e-9 ? t : nil
    }

    /// Where a ray of unit direction leaves a ball.
    static func ball(_ center: SIMD3<Double>, _ radius: Double, _ o: SIMD3<Double>, _ d: SIMD3<Double>) -> Double? {
        let w = o - center
        let b = simd_dot(w, d)
        let disc = b * b - (simd_length_squared(w) - radius * radius)
        guard disc >= 0 else { return nil }
        let t = -b + disc.squareRoot()
        return t > 1e-9 ? t : nil
    }

    /// Where a ray of unit direction leaves the cylinder of `radius` about the line through `p` and `q`, counted
    /// only between them: past either end the ball there holds the ray longer.
    static func cylinder(_ p: SIMD3<Double>, _ q: SIMD3<Double>, _ radius: Double,
                         _ o: SIMD3<Double>, _ d: SIMD3<Double>) -> Double? {
        let u = q - p
        let length = simd_length(u)
        guard length > 0 else { return nil }
        let axis = u / length
        let w = o - p
        let dAcross = d - axis * simd_dot(d, axis)
        let wAcross = w - axis * simd_dot(w, axis)
        let a = simd_length_squared(dAcross)
        guard a > 1e-14 else { return nil }
        let b = 2 * simd_dot(wAcross, dAcross)
        let c = simd_length_squared(wAcross) - radius * radius
        let disc = b * b - 4 * a * c
        guard disc >= 0 else { return nil }
        let t = (-b + disc.squareRoot()) / (2 * a)
        guard t > 1e-9 else { return nil }
        let h = simd_dot(w + d * t, axis)
        return h >= 0 && h <= length ? t : nil
    }

    // MARK: Nearness

    /// The least distance from `p` to a source triangle, bare, among those within `r` of it; nil where none is.
    package func nearestDistance(to p: SIMD3<Double>, within r: Double) -> Double? {
        guard !elements.isEmpty else { return nil }
        var best = Double.infinity
        func consider(_ e: Element) {
            guard e.nearest else { return }
            best = min(best, simd_distance(p, MeshRays.closest(to: p, e.a, e.b, e.c)))
        }
        if r.isFinite {
            let top = counts &- 1
            let a = simd_clamp(SIMD3<Int>(floor((p - SIMD3(repeating: r) - lo) / cell)), .zero, top)
            let b = simd_clamp(SIMD3<Int>(floor((p + SIMD3(repeating: r) - lo) / cell)), .zero, top)
            for z in a.z ... b.z { for y in a.y ... b.y { for x in a.x ... b.x {
                let i = x + counts.x * (y + counts.y * z)
                for n in Int(starts[i]) ..< Int(starts[i + 1]) { consider(elements[Int(items[n])]) }
            } } }
        } else {
            for e in elements { consider(e) }
        }
        return best <= r ? best : nil
    }

    /// The point of the source triangles, bare, nearest `p`, with its triangle's place in the list the caster was
    /// given and its distance; nil for a caster with no triangles. A caster made with depths answers over the same
    /// triangles ungrown. Of two triangles equally near, the earlier in the list answers.
    ///
    /// The grid is searched outward from the cell holding `p`, a shell of cells at a time, and the search ends once
    /// the nearest found is no farther than anything outside the cells searched can be. Given `within`, it ends too
    /// once nothing outside the cells searched can stand within it, and answers nil where nothing found does.
    package func nearest(to p: SIMD3<Double>, within: Double = .infinity) -> (point: SIMD3<Double>, triangle: Int, distance: Double)? {
        guard !elements.isEmpty else { return nil }
        let top = counts &- 1
        let home = simd_clamp(SIMD3<Int>(floor((p - lo) / cell)), .zero, top)
        var best = Double.infinity, point = SIMD3<Double>.zero, owner = Int32.max
        func consider(_ i: Int) {
            for n in Int(starts[i]) ..< Int(starts[i + 1]) {
                let e = elements[Int(items[n])]
                guard e.nearest else { continue }
                let q = MeshRays.closest(to: p, e.a, e.b, e.c)
                let d = simd_distance(p, q)
                if d < best || (d == best && e.owner < owner) { best = d; point = q; owner = e.owner }
            }
        }
        var r = 0
        while true {
            let a = simd_clamp(home &- r, .zero, top), b = simd_clamp(home &+ r, .zero, top)
            for z in a.z ... b.z {
                for y in a.y ... b.y {
                    if abs(z - home.z) == r || abs(y - home.y) == r {
                        for x in a.x ... b.x { consider(x + counts.x * (y + counts.y * z)) }
                    } else {
                        if home.x - r >= 0 { consider(home.x - r + counts.x * (y + counts.y * z)) }
                        if r > 0, home.x + r <= top.x { consider(home.x + r + counts.x * (y + counts.y * z)) }
                    }
                }
            }
            // How near anything outside the cells searched can stand: the nearest face of their box that is not
            // the grid's own, past which there is nothing.
            var bound = Double.infinity
            for k in 0 ..< 3 {
                if a[k] > 0 { bound = min(bound, p[k] - (lo[k] + Double(a[k]) * cell)) }
                if b[k] < top[k] { bound = min(bound, lo[k] + Double(b[k] + 1) * cell - p[k]) }
            }
            if best <= bound || bound > within { break }
            r += 1
        }
        return owner == .max || best > within ? nil : (point, Int(owner), best)
    }

    /// The point of triangle `a`, `b`, `c` nearest `p` (Ericson, Real-Time Collision Detection, 5.1.5).
    static func closest(to p: SIMD3<Double>, _ a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>) -> SIMD3<Double> {
        let ab = b - a, ac = c - a, ap = p - a
        let d1 = simd_dot(ab, ap), d2 = simd_dot(ac, ap)
        if d1 <= 0 && d2 <= 0 { return a }
        let bp = p - b
        let d3 = simd_dot(ab, bp), d4 = simd_dot(ac, bp)
        if d3 >= 0 && d4 <= d3 { return b }
        let vc = d1 * d4 - d3 * d2
        if vc <= 0 && d1 >= 0 && d3 <= 0 {
            let v = d1 / (d1 - d3)
            return a + ab * v
        }
        let cp = p - c
        let d5 = simd_dot(ab, cp), d6 = simd_dot(ac, cp)
        if d6 >= 0 && d5 <= d6 { return c }
        let vb = d5 * d2 - d1 * d6
        if vb <= 0 && d2 >= 0 && d6 <= 0 {
            let w = d2 / (d2 - d6)
            return a + ac * w
        }
        let va = d3 * d6 - d5 * d4
        if va <= 0 && (d4 - d3) >= 0 && (d5 - d6) >= 0 {
            let w = (d4 - d3) / ((d4 - d3) + (d5 - d6))
            return b + (c - b) * w
        }
        let denominator = 1 / (va + vb + vc)
        let v = vb * denominator, w = vc * denominator
        return a + ab * v + ac * w
    }
}
