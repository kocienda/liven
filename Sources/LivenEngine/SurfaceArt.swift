import Foundation
import simd

/// Flat art laid on a surface: its triangles, in its own px about an address, cut fine enough to bend with the
/// surface and each corner lifted onto it, so the art turns with the surface, narrows toward its edge and passes
/// behind it.
public enum SurfaceArt {
    /// How far a lifted corner stands off the surface along its normal, in the surface's px, so the art and the
    /// surface under it, cut differently, never round to one depth.
    public static let lift = 0.25
    /// The longest edge a piece of art is cut to, as a share of the surface's own grid step at the art's address.
    public static let edgeShare = 0.25
    /// The most pieces an art triangle's edge is cut into.
    static let mostCuts = 64
    /// The most points of the surface a lift works out exactly; a larger art works out each corner instead.
    static let mostLattice = 16_384
    /// The longest piece of the art's outline, as a share of the longest piece inside it.
    static let outlineShare = 0.25
    /// The lattice's step, as a share of the longest piece: the cubic blend over it holds to the surface as closely
    /// at twice the step as a straight one does at a quarter.
    static let latticeSteps = 2.0

    /// `triangles`, three points each in the art's px with y down, about `address` on `loft`: every edge cut into
    /// even pieces no longer than `maxEdge`, by its length alone and from its lesser end, so two triangles that share
    /// an edge cut it at the same points, and every triangle cut into an even grid as fine as its longest edge's, the
    /// grid's points on an edge moved onto that edge's own, so a small triangle beside a long one is cut no finer
    /// than it needs; each corner `q` then stands at the address `q.x` px around and `q.y` px down from `address`,
    /// read by the surface's own lengths per degree and per share there, and `lift` off it, with the normal the
    /// surface is painted with there, so art toned by the light steps where the surface does, and with its address
    /// there, so art on a surface that bends is carried by the same bones as the surface under it.
    ///
    /// The surface is worked out exactly on a lattice over the art's box at the cut's own step, each point stood
    /// `lift` off along the surface's own normal, and each corner placed by blending the four of its cell: over a
    /// step a quarter of the surface's grid the blend strays from the surface by about a hundredth of a px, against
    /// the quarter px the art stands off, and one corner is one place in every triangle that has it. A corner costs
    /// a blend where the surface costs three frames of its axis, and an art cut into thousands of corners covers a
    /// lattice of a few hundred points.
    package static func lift(triangles: [SIMD2<Float>], loft: Loft, at address: SurfaceAddress, lift: Double = SurfaceArt.lift, maxEdge: Double) -> SurfaceMesh {
        let ways = loft.tangents(at: address)
        let perDegree = max(ways.perDegree, 1e-9), perShare = max(ways.perShare, 1e-9)
        var k = 0
        /// The pieces an edge is cut into, each no longer than `longest`, by its length alone, which is the same from
        /// either end.
        func pieces(_ p: SIMD2<Float>, _ q: SIMD2<Float>, _ longest: Double) -> Int {
            longest > 0 ? min(mostCuts, max(1, Int((Double(simd_distance(p, q)) / longest).rounded(.up)))) : 1
        }
        /// The point a share `t` of the way from `p` to `q`, moved to the nearest of the edge's `n` even points and
        /// worked out from its lesser end, so either triangle that has the edge gets the same bits.
        func onEdge(_ p: SIMD2<Float>, _ q: SIMD2<Float>, _ t: Float, _ n: Int) -> SIMD2<Float> {
            let k = Int((t * Float(n)).rounded())
            let forward = p.x < q.x || (p.x == q.x && p.y <= q.y)
            let (from, to, step) = forward ? (p, q, k) : (q, p, n - k)
            if step <= 0 { return from }
            if step >= n { return to }
            return from + (to - from) * (Float(step) / Float(n))
        }
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], addresses: [SIMD2<Float>] = [], indices: [UInt32] = []
        func addressAt(_ q: SIMD2<Double>) -> SurfaceAddress {
            SurfaceAddress(min(max(address.along - q.y / perShare, 0), 1), address.around + q.x / perDegree)
        }
        func stood(_ q: SIMD2<Double>) -> SIMD3<Double> {
            let (point, normal) = loft.pointAndNormal(at: addressAt(q))
            return point + normal * lift
        }
        // The lattice: its first point, its step and its count of points across and down, one more beyond the art's
        // box on every side, so each cell has the four points its curve reads either way.
        var low = SIMD2<Double>(repeating: .infinity), high = SIMD2<Double>(repeating: -.infinity)
        for p in triangles {
            low = simd_min(low, SIMD2<Double>(p))
            high = simd_max(high, SIMD2<Double>(p))
        }
        let step = maxEdge > 0 ? maxEdge * latticeSteps : 0
        if step > 0 { low -= SIMD2(repeating: step) }
        let across = step > 0 ? Int(((high.x - low.x) / step).rounded(.up)) + 3 : 0
        let down = step > 0 ? Int(((high.y - low.y) / step).rounded(.up)) + 3 : 0
        let lattice: [SIMD3<Float>]
        if step > 0, across * down <= mostLattice, !triangles.isEmpty {
            var points: [SIMD3<Float>] = []
            points.reserveCapacity(across * down)
            for j in 0 ..< down {
                for i in 0 ..< across { points.append(SIMD3<Float>(stood(low + SIMD2(Double(i), Double(j)) * step))) }
            }
            lattice = points
        } else {
            lattice = []
        }
        func placed(_ q: SIMD2<Double>) -> SIMD3<Float> {
            guard !lattice.isEmpty else { return SIMD3<Float>(stood(q)) }
            let x = (q.x - low.x) / step, y = (q.y - low.y) / step
            let i = min(max(Int(x.rounded(.down)), 1), across - 3), j = min(max(Int(y.rounded(.down)), 1), down - 3)
            let u = Float(x - Double(i)), v = Float(y - Double(j))
            // A Catmull-Rom curve through four points of the lattice each way: it passes through every point it reads
            // and strays from the surface by the fourth power of the step, where a straight blend strays by the square.
            func weights(_ t: Float) -> SIMD4<Float> {
                let t2 = t * t, t3 = t2 * t
                return SIMD4((-t3 + 2 * t2 - t) / 2, (3 * t3 - 5 * t2 + 2) / 2, (-3 * t3 + 4 * t2 + t) / 2, (t3 - t2) / 2)
            }
            let wu = weights(u), wv = weights(v)
            var out = SIMD3<Float>.zero
            for r in 0 ..< 4 {
                let row = (j - 1 + r) * across + i - 1
                let line = lattice[row] * wu[0] + lattice[row + 1] * wu[1] + lattice[row + 2] * wu[2] + lattice[row + 3] * wu[3]
                out += line * wv[r]
            }
            return out
        }
        // The art's outline: the edges only one triangle has. Where the art ends is where it shows against the
        // surface, at a grazing turn to a pixel, so the outline is cut finer than the art inside it.
        func bits(_ p: SIMD2<Float>) -> UInt64 { UInt64(p.x.bitPattern) | UInt64(p.y.bitPattern) << 32 }
        struct Edge: Hashable { let from: UInt64, to: UInt64 }
        func edge(_ p: SIMD2<Float>, _ q: SIMD2<Float>) -> Edge {
            let x = bits(p), y = bits(q)
            return x < y ? Edge(from: x, to: y) : Edge(from: y, to: x)
        }
        var uses: [Edge: Int] = [:]
        k = 0
        while k + 2 < triangles.count {
            let a = triangles[k], b = triangles[k + 1], c = triangles[k + 2]
            k += 3
            for e in [edge(a, b), edge(b, c), edge(c, a)] { uses[e, default: 0] += 1 }
        }
        func outline(_ p: SIMD2<Float>, _ q: SIMD2<Float>) -> Bool { uses[edge(p, q)] == 1 }
        func corner(_ q: SIMD2<Float>) -> UInt32 {
            // Stood off along the surface's own normal, which keeps it over the mesh where the surface turns away;
            // the normal it is painted with is the mesh's.
            let at = SIMD2<Double>(q)
            positions.append(placed(at))
            let here = addressAt(at)
            normals.append(SIMD3<Float>(loft.paintedNormal(at: here).vector))
            addresses.append(SIMD2<Float>(Float(here.along), Float(here.around)))
            return UInt32(positions.count - 1)
        }
        k = 0
        while k + 2 < triangles.count {
            let a = triangles[k], b = triangles[k + 1], c = triangles[k + 2]
            k += 3
            let rimAB = outline(a, b), rimAC = outline(a, c), rimBC = outline(b, c)
            let ab = pieces(a, b, maxEdge), ac = pieces(a, c, maxEdge), bc = pieces(b, c, maxEdge)
            let cuts = max(ab, ac, bc)
            // An edge on the outline is cut finer, `outlineShare` of `maxEdge`, so where the art ends bends with the
            // surface as closely as its worked-out points: each piece the grid gives it cut again into `r` pieces.
            func again(_ p: SIMD2<Float>, _ q: SIMD2<Float>, _ rim: Bool) -> Int {
                rim ? max(1, Int((Double(pieces(p, q, maxEdge * outlineShare)) / Double(cuts)).rounded(.up))) : 1
            }
            let rAB = again(a, b, rimAB), rAC = again(a, c, rimAC), rBC = again(b, c, rimBC)
            // The grid's corners, row `i` from `a` toward `b` and `j` across toward `c`, i + j ≤ cuts, laid in that
            // order from `base`, so row `i` starts `i` rows of shrinking length on; those on an edge shared with
            // another triangle are that edge's own, and those on the outline the grid's.
            let base = UInt32(positions.count)
            for i in 0 ... cuts {
                for j in 0 ... (cuts - i) {
                    let u = Float(i) / Float(cuts), v = Float(j) / Float(cuts)
                    let inside = a + (b - a) * u + (c - a) * v
                    // The three corners are themselves, the points every triangle that has them shares.
                    if i == 0 && j == 0 { _ = corner(a) }
                    else if i == cuts { _ = corner(b) }
                    else if j == cuts { _ = corner(c) }
                    else if j == 0 { _ = corner(rimAB ? inside : onEdge(a, b, u, ab)) }
                    else if i == 0 { _ = corner(rimAC ? inside : onEdge(a, c, v, ac)) }
                    else if i + j == cuts { _ = corner(rimBC ? b + (c - b) * v : onEdge(b, c, v, bc)) }
                    else { _ = corner(inside) }
                }
            }
            func at(_ i: Int, _ j: Int) -> UInt32 { base + UInt32(i * (cuts + 1) - i * (i - 1) / 2 + j) }
            func triangle(_ x: UInt32, _ y: UInt32, _ z: UInt32) { indices.append(x); indices.append(y); indices.append(z) }
            let n = Float(cuts)
            for i in 0 ..< cuts {
                for j in 0 ..< (cuts - i) {
                    // The cell's lower triangle, whose sides may lie on the triangle's own: on `ab` where `j` is 0,
                    // on `ac` where `i` is, on `bc` where its far side reaches it.
                    let onAB = j == 0 && rAB > 1, onAC = i == 0 && rAC > 1, onBC = i + j + 1 == cuts && rBC > 1
                    if onAB || onAC || onBC {
                        // Its outline cut again, gone round from its first corner, and fanned from its middle.
                        var ring: [UInt32] = [at(i, j)]
                        if onAB { for s in 1 ..< rAB { ring.append(corner(a + (b - a) * ((Float(i) + Float(s) / Float(rAB)) / n))) } }
                        ring.append(at(i + 1, j))
                        if onBC { for s in 1 ..< rBC { ring.append(corner(b + (c - b) * ((Float(j) + Float(s) / Float(rBC)) / n))) } }
                        ring.append(at(i, j + 1))
                        if onAC { for s in 1 ..< rAC { ring.append(corner(a + (c - a) * ((Float(j + 1) - Float(s) / Float(rAC)) / n))) } }
                        let p = Float(i), q = Float(j)
                        let middle = corner(a + (b - a) * ((p + 1 / 3) / n) + (c - a) * ((q + 1 / 3) / n))
                        for s in ring.indices { triangle(middle, ring[s], ring[(s + 1) % ring.count]) }
                    } else {
                        triangle(at(i, j), at(i + 1, j), at(i, j + 1))
                    }
                    if j + 1 < cuts - i { triangle(at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)) }
                }
            }
        }
        return SurfaceMesh(positions: positions, normals: normals, indices: indices, addresses: addresses)
    }
}
