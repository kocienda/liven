import Foundation
import simd

/// Where a place on a surface's chart lies on the surface: the triangle of `SurfaceMesh` whose vertices' chart places
/// (`lay`) hold it, found through a uniform grid over the chart, and the place's three shares of that triangle's
/// corners. Made once a mesh (`SurfaceMesh.chartLocator`), so art laid on a cage by its chart finds each of its points in
/// a few triangles.
package final class ChartLocator {
    unowned let mesh: SurfaceMesh
    let lay: [SIMD2<Double>]
    let low: SIMD2<Double>
    let cell: Double
    let across: Int, down: Int
    /// Each cell's triangles, by `starts` into `items`.
    let starts: [Int32]
    let items: [Int32]

    /// How far outside a triangle a place may stand and still be read as in it, as a share of its corners' weights:
    /// a place on an edge two triangles share reads as in either.
    static let slack = 1e-5

    /// Nil for a mesh that has no chart.
    init?(_ mesh: SurfaceMesh) {
        guard let laid = mesh.lay, !mesh.indices.isEmpty else { return nil }
        self.mesh = mesh
        lay = laid.map { SIMD2<Double>($0) }
        var lo = SIMD2<Double>(repeating: .infinity), hi = SIMD2<Double>(repeating: -.infinity)
        for p in lay {
            lo = simd_min(lo, p)
            hi = simd_max(hi, p)
        }
        let triangles = mesh.indices.count / 3
        let size = simd_max(hi - lo, SIMD2(repeating: 1e-6))
        // About one triangle a cell.
        cell = max((size.x * size.y / Double(max(triangles, 1))).squareRoot(), 1e-6)
        low = lo
        across = max(1, Int((size.x / cell).rounded(.up)))
        down = max(1, Int((size.y / cell).rounded(.up)))
        var counts = [Int32](repeating: 0, count: across * down + 1)
        var spans: [(i0: Int, i1: Int, j0: Int, j1: Int)] = []
        spans.reserveCapacity(triangles)
        for t in 0 ..< triangles {
            let a = lay[Int(mesh.indices[3 * t])], b = lay[Int(mesh.indices[3 * t + 1])], c = lay[Int(mesh.indices[3 * t + 2])]
            let tl = simd_min(a, simd_min(b, c)), th = simd_max(a, simd_max(b, c))
            let i0 = max(0, min(across - 1, Int(((tl.x - lo.x) / cell).rounded(.down)))), i1 = max(0, min(across - 1, Int(((th.x - lo.x) / cell).rounded(.down))))
            let j0 = max(0, min(down - 1, Int(((tl.y - lo.y) / cell).rounded(.down)))), j1 = max(0, min(down - 1, Int(((th.y - lo.y) / cell).rounded(.down))))
            spans.append((i0, i1, j0, j1))
            for j in j0 ... j1 { for i in i0 ... i1 { counts[j * across + i + 1] += 1 } }
        }
        for k in 1 ..< counts.count { counts[k] += counts[k - 1] }
        var fill = counts
        var items = [Int32](repeating: 0, count: Int(counts.last!))
        for (t, s) in spans.enumerated() {
            for j in s.j0 ... s.j1 {
                for i in s.i0 ... s.i1 {
                    let k = j * across + i
                    items[Int(fill[k])] = Int32(t)
                    fill[k] += 1
                }
            }
        }
        starts = counts
        self.items = items
    }

    /// The triangle that holds `q` on the chart and its shares of the triangle's three corners, each at least 0 and
    /// summing to 1; nil where no triangle holds it, off the chart.
    package func locate(_ q: SIMD2<Double>) -> (triangle: Int, weights: SIMD3<Double>)? {
        let i = Int(((q.x - low.x) / cell).rounded(.down)), j = Int(((q.y - low.y) / cell).rounded(.down))
        guard i >= -1, j >= -1, i <= across, j <= down else { return nil }
        let ci = max(0, min(across - 1, i)), cj = max(0, min(down - 1, j))
        let k = cj * across + ci
        var best: (triangle: Int, weights: SIMD3<Double>, least: Double)?
        for slot in Int(starts[k]) ..< Int(starts[k + 1]) {
            let t = Int(items[slot])
            let a = lay[Int(mesh.indices[3 * t])], b = lay[Int(mesh.indices[3 * t + 1])], c = lay[Int(mesh.indices[3 * t + 2])]
            let area = Self.cross(b - a, c - a)
            guard abs(area) > 1e-12 else { continue }
            let wa = Self.cross(b - q, c - q) / area, wb = Self.cross(c - q, a - q) / area
            let w = SIMD3(wa, wb, 1 - wa - wb)
            let least = w.min()
            guard least >= -Self.slack else { continue }
            if least >= 0 { return (t, w) }
            if best == nil || least > best!.least { best = (t, w, least) }
        }
        guard let best else { return nil }
        let held = simd_max(best.weights, .zero)
        return (best.triangle, held / (held.x + held.y + held.z))
    }

    /// Where `q` lies on the surface, a place in the surface's space and the normal painted there; nil off the chart.
    package func point(at q: SIMD2<Double>) -> (point: SIMD3<Double>, normal: SIMD3<Double>, triangle: Int, weights: SIMD3<Double>)? {
        guard let (t, w) = locate(q) else { return nil }
        let i = (0 ..< 3).map { Int(mesh.indices[3 * t + $0]) }
        let p = SIMD3<Double>(mesh.positions[i[0]]) * w.x + SIMD3<Double>(mesh.positions[i[1]]) * w.y + SIMD3<Double>(mesh.positions[i[2]]) * w.z
        let n = SIMD3<Double>(mesh.normals[i[0]]) * w.x + SIMD3<Double>(mesh.normals[i[1]]) * w.y + SIMD3<Double>(mesh.normals[i[2]]) * w.z
        let length = simd_length(n)
        return (p, length > 0 ? n / length : n, t, w)
    }

    /// The frame a lock grows from at `q` on the chart: its origin where `q` lies on the surface, z the normal painted
    /// there, x the chart's x as it runs on the surface there, made square to z, and y = z × x, the chart's y as it
    /// runs on the surface since a cage's faces turn counter-clockwise on its chart seen from outside (`CageChart`). The
    /// frame a loft gives at an address, x around and y along (`Loft.frame(at:)`), is the same shape. Nil off the chart,
    /// and where the triangle under `q` lies flat on the chart or the surface.
    package func frame(at q: SIMD2<Double>) -> (frame: Transform3, triangle: Int, weights: SIMD3<Double>)? {
        guard let found = point(at: q) else { return nil }
        let i = (0 ..< 3).map { Int(mesh.indices[3 * found.triangle + $0]) }
        let p = i.map { SIMD3<Double>(mesh.positions[$0]) }
        let c = i.map { lay[$0] }
        // The surface's change of place per px of the chart across the triangle: [e1 e2] = [Pu Pv]·[d1 d2].
        let d1 = c[1] - c[0], d2 = c[2] - c[0]
        let det = Self.cross(d1, d2)
        guard abs(det) > 1e-12 else { return nil }
        let e1 = p[1] - p[0], e2 = p[2] - p[0]
        let pu = (e1 * d2.y - e2 * d1.y) / det
        let z = found.normal
        var x = pu - simd_dot(pu, z) * z
        guard simd_length(x) > 1e-12, simd_length(z) > 0.5 else { return nil }
        x = simd_normalize(x)
        let y = simd_cross(z, x)
        let frame = Transform3(simd_double4x4(columns: (SIMD4(x, 0), SIMD4(y, 0), SIMD4(z, 0), SIMD4(found.point, 1))))
        return (frame, found.triangle, found.weights)
    }

    /// The carried shares at `q` in triangle `t` by `w`: its corners' shares blended, the four largest kept and scaled
    /// back to the whole they held.
    package func carried(triangle t: Int, weights w: SIMD3<Double>) -> CarriedShare? {
        guard let shares = mesh.carried else { return nil }
        var by: [UInt8: Double] = [:]
        for k in 0 ..< 3 {
            let s = shares[Int(mesh.indices[3 * t + k])]
            for c in 0 ..< CarriedShare.most where s.share[c] > 0 { by[s.index[c], default: 0] += Double(s.share[c]) * w[k] }
        }
        let total = by.values.reduce(0, +)
        let kept = by.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(CarriedShare.most)
        let held = kept.reduce(0) { $0 + $1.value }
        var out = CarriedShare.none
        for (c, entry) in kept.enumerated() {
            out.share[c] = Float(held > 0 ? entry.value * total / held : 0)
            out.index[c] = entry.key
        }
        return out
    }

    static func cross(_ a: SIMD2<Double>, _ b: SIMD2<Double>) -> Double { a.x * b.y - a.y * b.x }
}

extension SurfaceArt {
    /// `triangles`, three points each in the art's px with y down, laid about `place` on the chart of the surface
    /// `locator` reads and lifted onto it: each corner `q` stands at the chart place `place.x + q.x`, `place.y - q.y`,
    /// the chart's y running up as a cage's faces turn counter-clockwise seen from outside (`CageChart`), so art reads
    /// as written seen from the surface's outside. It stands where the drawn surface's triangle holding that place has
    /// it, `lift` off it along the normal painted there, painted with that normal and carried by that place's shares.
    ///
    /// The art is cut as art on a loft is (`lift(triangles:loft:…)`): an edge halved where the straight line between
    /// its lifted ends strays from the surface by more than `judgedShare` of `tolerance` at a quarter, a half or three
    /// quarters of its way, or is longer than `longestPiece` tolerances, each edge judged once from its lesser end. An
    /// edge with one end on the chart and the other off it, where the art runs off its island's edge or across a seam,
    /// is halved down to `shortestPiece` tolerances, and a piece with any corner off the chart is left out: art past
    /// the chart's edge is not drawn.
    package static func lift(triangles: [SIMD2<Float>], chart locator: ChartLocator, at place: SIMD2<Double>, lift: Double = SurfaceArt.lift,
                             tolerance: Double) -> SurfaceMesh {
        let longest = tolerance * longestPiece, shortest = tolerance * shortestPiece, judged = tolerance * judgedShare
        func chartPlace(_ q: SIMD2<Float>) -> SIMD2<Double> { SIMD2(place.x + Double(q.x), place.y - Double(q.y)) }
        typealias Found = (point: SIMD3<Double>, normal: SIMD3<Double>, triangle: Int, weights: SIMD3<Double>)
        var found: [UInt64: Found?] = [:]
        func at(_ q: SIMD2<Float>) -> Found? {
            let key = bits(q)
            if let known = found[key] { return known }
            let f = locator.point(at: chartPlace(q)).map { (point: $0.point + $0.normal * lift, normal: $0.normal, triangle: $0.triangle, weights: $0.weights) }
            found[key] = f
            return f
        }
        struct Edge: Hashable { let from: UInt64, to: UInt64 }
        var halvings: [Edge: Bool] = [:]
        func ordered(_ p: SIMD2<Float>, _ q: SIMD2<Float>) -> (SIMD2<Float>, SIMD2<Float>) { bits(p) < bits(q) ? (p, q) : (q, p) }
        func halved(_ p: SIMD2<Float>, _ q: SIMD2<Float>) -> Bool {
            let (a, b) = ordered(p, q)
            let key = Edge(from: bits(a), to: bits(b))
            if let known = halvings[key] { return known }
            let length = Double(simd_distance(a, b))
            var cut = length > longest
            if !cut, length > shortest {
                let fa = at(a), fb = at(b)
                for t in [Float(0.25), 0.5, 0.75] {
                    let fm = at(a + (b - a) * t)
                    if (fa == nil) != (fm == nil) || (fb == nil) != (fm == nil) {
                        cut = true
                        break
                    }
                    if let fa, let fb, let fm, simd_distance(fm.point, fa.point + (fb.point - fa.point) * Double(t)) > judged {
                        cut = true
                        break
                    }
                }
            }
            halvings[key] = cut
            return cut
        }
        func middle(_ p: SIMD2<Float>, _ q: SIMD2<Float>) -> SIMD2<Float> {
            let (a, b) = ordered(p, q)
            return a + (b - a) * 0.5
        }
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], lays: [SIMD2<Float>] = [], carried: [CarriedShare] = []
        let carries = locator.mesh.carried != nil
        var indices: [UInt32] = []
        var made: [UInt64: UInt32] = [:]
        func corner(_ q: SIMD2<Float>, _ f: Found) -> UInt32 {
            let key = bits(q)
            if let known = made[key] { return known }
            positions.append(SIMD3<Float>(f.point))
            normals.append(SIMD3<Float>(f.normal))
            lays.append(SIMD2<Float>(chartPlace(q)))
            if carries { carried.append(locator.carried(triangle: f.triangle, weights: f.weights) ?? .none) }
            let i = UInt32(positions.count - 1)
            made[key] = i
            return i
        }
        func laid(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>) {
            guard let fa = at(a), let fb = at(b), let fc = at(c) else { return }
            indices.append(corner(a, fa))
            indices.append(corner(b, fb))
            indices.append(corner(c, fc))
        }
        func cut(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>, _ depth: Int) {
            guard depth < mostHalvings else { return laid(a, b, c) }
            let ab = halved(a, b), bc = halved(b, c), ca = halved(c, a)
            switch (ab, bc, ca) {
            case (false, false, false):
                let m = (a + b + c) / 3
                let wide = Double(max(simd_distance(a, b), simd_distance(b, c), simd_distance(c, a))) > shortest
                if wide, let fa = at(a), let fb = at(b), let fc = at(c), let fm = at(m),
                   simd_distance(fm.point, (fa.point + fb.point + fc.point) / 3) > judged {
                    cut(a, b, m, depth + 1)
                    cut(b, c, m, depth + 1)
                    cut(c, a, m, depth + 1)
                } else {
                    laid(a, b, c)
                }
            case (true, false, false): halve(a, b, c, depth)
            case (false, true, false): halve(b, c, a, depth)
            case (false, false, true): halve(c, a, b, depth)
            case (true, true, false): halveTwo(a, b, c, depth)
            case (false, true, true): halveTwo(b, c, a, depth)
            case (true, false, true): halveTwo(c, a, b, depth)
            case (true, true, true):
                let mab = middle(a, b), mbc = middle(b, c), mca = middle(c, a)
                cut(a, mab, mca, depth + 1)
                cut(mab, b, mbc, depth + 1)
                cut(mca, mbc, c, depth + 1)
                cut(mab, mbc, mca, depth + 1)
            }
        }
        func halve(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>, _ depth: Int) {
            let m = middle(a, b)
            cut(a, m, c, depth + 1)
            cut(m, b, c, depth + 1)
        }
        func halveTwo(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>, _ depth: Int) {
            let mab = middle(a, b), mbc = middle(b, c)
            cut(mab, b, mbc, depth + 1)
            if simd_distance(a, mbc) <= simd_distance(mab, c) {
                cut(a, mab, mbc, depth + 1)
                cut(a, mbc, c, depth + 1)
            } else {
                cut(a, mab, c, depth + 1)
                cut(mab, mbc, c, depth + 1)
            }
        }
        var k = 0
        while k + 2 < triangles.count {
            cut(triangles[k], triangles[k + 1], triangles[k + 2], 0)
            k += 3
        }
        return SurfaceMesh(positions: positions, normals: normals, indices: indices, carried: carries ? carried : nil, lay: lays)
    }
}
