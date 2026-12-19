import Foundation
import simd

/// Flat art laid on a surface: its triangles, in its own px about an address, cut fine enough to bend with the
/// surface and each corner lifted onto it, so the art turns with the surface, narrows toward its edge and passes
/// behind it.
public enum SurfaceArt {
    /// How far a lifted corner stands off the surface along its normal, in the surface's px, so the art and the
    /// surface under it, cut differently, never round to one depth.
    public static let lift = 0.25
    /// The longest edge a shell's region is cut to, as a share of its host's own grid step at its address.
    public static let edgeShare = 0.25
    /// The most pieces a shell's triangle's edge is cut into.
    static let mostCuts = 64
    /// The longest piece of a shell's outline, as a share of the longest piece inside it.
    static let outlineShare = 0.25
    /// The longest piece of art, in the tolerances it is cut within: art is cut where the surface bends under it, and
    /// over a surface that barely bends still this fine, 8 px of the picture, about as fine as a mesh's own grid is
    /// sampled, so the normals it is painted with follow its surface's.
    static let longestPiece = 32.0
    /// The shortest piece of art halved again, in the tolerances it is cut within: a fall sharper than a piece this
    /// short can follow is left as it stands.
    static let shortestPiece = 0.5
    /// The stray art is judged by at the points it reads, as a share of the tolerance it is cut within: held closer
    /// there, the stray between those points stays within the tolerance.
    static let judgedShare = 0.75
    /// The most points of a surface a lift works out exactly on a lattice; art over a larger one works out each place.
    static let mostLattice = 16_384
    /// The lattice's step, in longest pieces.
    static let latticeSteps = 2.0
    /// The most times one piece of art is halved.
    static let mostHalvings = 24

    /// `triangles`, three points each in the art's px with y down, about `address` on `loft`, lifted onto it: each
    /// corner `q` stands at the address `q.x` px around and `q.y` px down from `address`, read by the surface's own
    /// lengths per degree and per share there, and `lift` off it along the surface's own normal, which keeps it over
    /// the mesh where the surface turns away; it is painted with the normal the surface is painted with there, so art
    /// toned by the light steps where the surface does, and carries its address there, so art on a surface that bends
    /// is carried by the same bones as the surface under it.
    ///
    /// The art is cut by what the surface needs where each part of it lies, in its own px, `tolerance` being a quarter
    /// px of the picture at the size it is drawn: an edge is halved where the straight line between its two lifted ends
    /// strays from the lifted surface by more than `judgedShare` of `tolerance` at a quarter, a half or three quarters
    /// of its way, or where it is longer than `longestPiece` tolerances, and each half is judged again; a triangle is
    /// cut as its edges are, and where none is halved but the surface strays from it at its middle, fanned from there.
    /// Each edge's judgment is its own, from its lesser end, so two triangles that share an edge cut it at the same
    /// points, and each flat point is one vertex for every triangle that has it. So art over a fall is cut fine across
    /// the fall alone, and over the rest of the surface as its curve needs.
    ///
    /// Art laid on a shell is lifted onto the shell's host, `loft`, and each corner stands off it by the shell's
    /// height at the corner's own address and `lift` more, so the art lies on the shell where the shell is and on the
    /// host where it runs off the shell's edge, and is cut across the shell's lip as across any fall.
    ///
    /// Over a surface with relief the art is read from `Relieved`, the rings' smooth surface blended from a lattice
    /// and each relief's height worked out exactly on it, so a place costs a blend and its heights where the loft's
    /// own point and normal over relief cost twenty-five places of its rings: the same cut, judged the same way, at
    /// a cost its triangles set. Before, a disc over a round pit took seconds a lift at a large size, and on the
    /// nose of a head drawn close, never finished.
    package static func lift(triangles: [SIMD2<Float>], loft: Loft, at address: SurfaceAddress, lift: Double = SurfaceArt.lift, tolerance: Double,
                             over shell: Shell? = nil) -> SurfaceMesh {
        let ways = loft.flatWays(at: address)
        let perDegree = max(ways.perDegree, 1e-9), perShare = max(ways.perShare, 1e-9)
        let longest = tolerance * longestPiece, shortest = tolerance * shortestPiece, judged = tolerance * judgedShare
        func addressAt(_ q: SIMD2<Float>) -> SurfaceAddress {
            SurfaceAddress(min(max(address.along - Double(q.y) / perShare, 0), 1), address.around + Double(q.x) / perDegree)
        }
        func exactly(_ q: SIMD2<Double>) -> SIMD3<Double> {
            let here = SurfaceAddress(min(max(address.along - q.y / perShare, 0), 1), address.around + q.x / perDegree)
            let (point, normal) = loft.pointAndNormal(at: here)
            return point + normal * ((shell?.height(at: here) ?? 0) + lift)
        }
        // Over a surface with no relief and no shell, which bends smoothly, the surface is worked out exactly on a
        // lattice over the art's box two longest pieces apart, and each place read blends the sixteen points about it
        // by a Catmull-Rom curve each way, which passes through every point it reads and strays from the surface by the
        // fourth power of the step: a hundredth of a px where a place costs three frames of the axis worked out. A
        // relief and a shell fall faster than any lattice holds, so over them each place is worked out exactly.
        // So is each place of a surface of rings in space, which may fold in a few px, where no lattice holds, and
        // whose point costs no frame of an axis.
        var low = SIMD2<Double>(repeating: .infinity), high = SIMD2<Double>(repeating: -.infinity)
        for p in triangles {
            low = simd_min(low, SIMD2<Double>(p))
            high = simd_max(high, SIMD2<Double>(p))
        }
        let spacing = longest * latticeSteps
        low -= SIMD2(repeating: spacing)
        let across = triangles.isEmpty ? 0 : Int(((high.x - low.x) / spacing).rounded(.up)) + 3
        let down = triangles.isEmpty ? 0 : Int(((high.y - low.y) / spacing).rounded(.up)) + 3
        var lattice: [SIMD3<Double>] = []
        if shell == nil, loft.spec.reliefs.isEmpty, loft.spec.free == nil, longest > 0, across * down <= mostLattice {
            lattice.reserveCapacity(across * down)
            for j in 0 ..< down {
                for i in 0 ..< across { lattice.append(exactly(low + SIMD2(Double(i), Double(j)) * spacing)) }
            }
            // A surface of rings may still turn faster than the lattice holds, as across a ridge a few px long
            // written into its rings: the blend is checked at the middle of each cell the art's box touches, as a
            // relieved surface's is, and where it strays each place is worked out exactly.
            let allowed = tolerance * Relieved.checkedShare
            check: for j in 1 ..< down - 2 {
                for i in 1 ..< across - 2 {
                    let q = low + SIMD2(Double(i) + 0.5, Double(j) + 0.5) * spacing
                    if simd_distance(blend(lattice, across: across, down: down, low: low, spacing: spacing, at: q), exactly(q)) > allowed {
                        lattice = []
                        break check
                    }
                }
            }
        }
        func blended(_ q: SIMD2<Double>) -> SIMD3<Double> { blend(lattice, across: across, down: down, low: low, spacing: spacing, at: q) }
        let relieved: Relieved? = shell == nil && !loft.spec.reliefs.isEmpty && !triangles.isEmpty && longest > 0
            ? Relieved(loft: loft, address: address, perDegree: perDegree, perShare: perShare, low: low + SIMD2(repeating: spacing), high: high, spacing: spacing, within: tolerance) : nil
        // Where the art stands at a flat point, worked out once a place.
        var stoodAt: [UInt64: SIMD3<Double>] = [:]
        func stood(_ q: SIMD2<Float>) -> SIMD3<Double> {
            let key = bits(q)
            if let known = stoodAt[key] { return known }
            let p = relieved?.stood(SIMD2<Double>(q), lift: lift) ?? (lattice.isEmpty ? exactly(SIMD2<Double>(q)) : blended(SIMD2<Double>(q)))
            stoodAt[key] = p
            return p
        }
        // Whether an edge is halved, judged once an edge from its lesser end.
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
                let sa = stood(a), sb = stood(b)
                for t in [Float(0.25), 0.5, 0.75] where simd_distance(stood(a + (b - a) * t), sa + (sb - sa) * Double(t)) > judged {
                    cut = true
                    break
                }
            }
            halvings[key] = cut
            return cut
        }
        func middle(_ p: SIMD2<Float>, _ q: SIMD2<Float>) -> SIMD2<Float> {
            let (a, b) = ordered(p, q)
            return a + (b - a) * 0.5
        }
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], addresses: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        var made: [UInt64: UInt32] = [:]
        func corner(_ q: SIMD2<Float>) -> UInt32 {
            let key = bits(q)
            if let known = made[key] { return known }
            let here = addressAt(q)
            positions.append(SIMD3<Float>(stood(q)))
            normals.append(SIMD3<Float>(loft.paintedNormal(at: here).vector))
            addresses.append(SIMD2<Float>(Float(here.along), Float(here.around)))
            let i = UInt32(positions.count - 1)
            made[key] = i
            return i
        }
        func laid(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>) {
            indices.append(corner(a))
            indices.append(corner(b))
            indices.append(corner(c))
        }
        // A triangle cut as its edges are, its corners in their written turn.
        func cut(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>, _ depth: Int) {
            guard depth < mostHalvings else { return laid(a, b, c) }
            let ab = halved(a, b), bc = halved(b, c), ca = halved(c, a)
            switch (ab, bc, ca) {
            case (false, false, false):
                // Its edges hold to the surface; its middle may stand over a fall none of them crosses.
                let m = (a + b + c) / 3
                let wide = Double(max(simd_distance(a, b), simd_distance(b, c), simd_distance(c, a))) > shortest
                if wide, simd_distance(stood(m), (stood(a) + stood(b) + stood(c)) / 3) > judged {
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
        // `ab` halved alone.
        func halve(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>, _ depth: Int) {
            let m = middle(a, b)
            cut(a, m, c, depth + 1)
            cut(m, b, c, depth + 1)
        }
        // `ab` and `bc` halved, `ca` not: the corner at `b` cut off, and what is left cut across its shorter diagonal.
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
        return SurfaceMesh(positions: positions, normals: normals, indices: indices, addresses: addresses, carried: loft.carriedShares(addresses))
    }

    /// The blend of the sixteen points of `lattice` about `q` by a Catmull-Rom curve each way: `lattice` holds `across`
    /// by `down` points `spacing` apart from `low`, row by row.
    static func blend(_ lattice: [SIMD3<Double>], across: Int, down: Int, low: SIMD2<Double>, spacing: Double, at q: SIMD2<Double>) -> SIMD3<Double> {
        let x = (q.x - low.x) / spacing, y = (q.y - low.y) / spacing
        let i = min(max(Int(x.rounded(.down)), 1), across - 3), j = min(max(Int(y.rounded(.down)), 1), down - 3)
        func weights(_ t: Double) -> SIMD4<Double> {
            let t2 = t * t, t3 = t2 * t
            return SIMD4((-t3 + 2 * t2 - t) / 2, (3 * t3 - 5 * t2 + 2) / 2, (-3 * t3 + 4 * t2 + t) / 2, (t3 - t2) / 2)
        }
        let wu = weights(x - Double(i)), wv = weights(y - Double(j))
        var out = SIMD3<Double>.zero
        for r in 0 ..< 4 {
            let row = (j - 1 + r) * across + i - 1
            out += (lattice[row] * wu[0] + lattice[row + 1] * wu[1] + lattice[row + 2] * wu[2] + lattice[row + 3] * wu[3]) * wv[r]
        }
        return out
    }

    /// A surface with relief as art over it reads it, in the art's flat px about its address: the rings' surface and
    /// its normal, which bend smoothly, blended from a lattice of them worked out exactly over the art's box, and
    /// each relief's height, which falls faster than a lattice holds, worked out exactly at each place. So a place
    /// costs a blend and its heights, where the loft's own point and normal over relief cost it twenty-five places
    /// of its rings. The lattice is checked when it is made, at the middle of each of its cells: the blend must give
    /// the rings' point, and their normal times the reliefs' deepest rise, within `checkedShare` of the tolerance the
    /// art is cut within, and a lattice that does not, as about a form's blunt tip, where the rings turn in a few px,
    /// is laid again at half the spacing, twice. Art no lattice holds, or whose box reaches an end of the loft, where
    /// a flat px no longer moves along it, or is too large for one, reads the rings exactly, five places of them a
    /// place of the art: their point, their ways and their normal, with the reliefs' slope laid over the rings' ways,
    /// less the turn of the rings' normal across the reliefs' height, a few hundredths of a px of the art's place.
    struct Relieved {
        let loft: Loft
        let address: SurfaceAddress
        let perDegree: Double, perShare: Double
        private(set) var low = SIMD2<Double>.zero
        private(set) var across = 0, down = 0
        private(set) var spacing = 0.0
        /// The rings' points and normals on the lattice; empty where each place is worked out.
        private(set) var points: [SIMD3<Double>] = [], normals: [SIMD3<Double>] = []
        /// The step a normal is measured across each way, in flat px.
        static let step = 1e-3
        /// How near the blend stands to the rings at the middle of each cell, as a share of the art's tolerance.
        static let checkedShare = 0.125

        /// Over the art's box from `low` to `high`, a lattice `spacing` apart or closer, for art cut within `tolerance`.
        init(loft: Loft, address: SurfaceAddress, perDegree: Double, perShare: Double, low: SIMD2<Double>, high: SIMD2<Double>, spacing: Double, within tolerance: Double) {
            self.loft = loft
            self.address = address
            self.perDegree = perDegree
            self.perShare = perShare
            let deepest = loft.spec.reliefs.reduce(0.0) { $0 + abs($1.rise) + $1.swells.reduce(0) { $0 + abs($1.rise) } }
            for halving in 0 ..< 3 where points.isEmpty && spacing > 0 && high.x >= low.x && high.y >= low.y {
                let s = spacing / Double(1 << halving)
                let from = low - SIMD2(repeating: s)
                let across = Int(((high.x - from.x) / s).rounded(.up)) + 3, down = Int(((high.y - from.y) / s).rounded(.up)) + 3
                let top = address.along - from.y / perShare, foot = address.along - (from.y + Double(down - 1) * s) / perShare
                guard across * down <= SurfaceArt.mostLattice else { break }
                guard top < 1, foot > 0 else { continue }
                (self.low, self.across, self.down, self.spacing) = (from, across, down, s)
                var points: [SIMD3<Double>] = [], normals: [SIMD3<Double>] = []
                points.reserveCapacity(across * down)
                normals.reserveCapacity(across * down)
                for j in 0 ..< down {
                    for i in 0 ..< across {
                        let here = self.address(of: from + SIMD2(Double(i), Double(j)) * s)
                        points.append(loft.ringedPosition(at: here))
                        normals.append(loft.ringedNormal(at: here))
                    }
                }
                (self.points, self.normals) = (points, normals)
                if !holds(within: tolerance * Self.checkedShare, deepest: deepest) { (self.points, self.normals) = ([], []) }
            }
        }

        /// Whether the blend stands within `allowed` of the rings at the middle of each cell the art's box touches: the
        /// point, and the normal times `deepest`, which is how far a relief's height moves a place by it.
        private func holds(within allowed: Double, deepest: Double) -> Bool {
            for j in 1 ..< down - 2 {
                for i in 1 ..< across - 2 {
                    let q = low + SIMD2(Double(i) + 0.5, Double(j) + 0.5) * spacing
                    let here = address(of: q)
                    if simd_distance(ringed(q), loft.ringedPosition(at: here)) > allowed { return false }
                    if deepest > 0, simd_distance(ringedNormal(q), loft.ringedNormal(at: here)) * deepest > allowed { return false }
                }
            }
            return true
        }

        func address(of q: SIMD2<Double>) -> SurfaceAddress {
            SurfaceAddress(min(max(address.along - q.y / perShare, 0), 1), address.around + q.x / perDegree)
        }

        /// The rings' point at a flat point.
        func ringed(_ q: SIMD2<Double>) -> SIMD3<Double> {
            points.isEmpty ? loft.ringedPosition(at: address(of: q)) : SurfaceArt.blend(points, across: across, down: down, low: low, spacing: spacing, at: q)
        }

        /// The rings' normal at a flat point.
        func ringedNormal(_ q: SIMD2<Double>) -> SIMD3<Double> {
            guard !normals.isEmpty else { return loft.ringedNormal(at: address(of: q)) }
            let n = SurfaceArt.blend(normals, across: across, down: down, low: low, spacing: spacing, at: q)
            return simd_length(n) > 1e-12 ? simd_normalize(n) : loft.ringedNormal(at: address(of: q))
        }

        /// The surface's point at a flat point whose reliefs stand `height` there.
        private func point(_ q: SIMD2<Double>, height: Double) -> SIMD3<Double> {
            height == 0 ? ringed(q) : ringed(q) + height * ringedNormal(q)
        }

        /// The surface's point at a flat point: the rings', and over it the reliefs' height along the rings' normal.
        func point(_ q: SIMD2<Double>) -> SIMD3<Double> { point(q, height: loft.reliefHeight(at: address(of: q))) }

        /// Where art stands at a flat point: `lift` off the surface along its own normal there, measured across
        /// `step` each way, which is the rings' normal wherever no relief stands within a step.
        func stood(_ q: SIMD2<Double>, lift: Double) -> SIMD3<Double> {
            let d = Self.step
            let east = q + SIMD2(d, 0), west = q - SIMD2(d, 0), south = q + SIMD2(0, d), north = q - SIMD2(0, d)
            let h = loft.reliefHeight(at: address(of: q))
            let he = loft.reliefHeight(at: address(of: east)), hw = loft.reliefHeight(at: address(of: west))
            let hs = loft.reliefHeight(at: address(of: south)), hn = loft.reliefHeight(at: address(of: north))
            if points.isEmpty {
                let ways = loft.ringedWays(at: address(of: q))
                if h == 0, he == 0, hw == 0, hs == 0, hn == 0 { return ways.point + ways.normal * lift }
                let east = ways.around / perDegree + (he - hw) / (2 * d) * ways.normal
                let south = -ways.along / perShare + (hs - hn) / (2 * d) * ways.normal
                var normal = simd_cross(east, south)
                normal = simd_length(normal) > 1e-12 ? simd_normalize(normal) : ways.normal
                if simd_dot(normal, ways.normal) < 0 { normal = -normal }
                return ways.point + h * ways.normal + normal * lift
            }
            let out = ringedNormal(q)
            if h == 0, he == 0, hw == 0, hs == 0, hn == 0 { return ringed(q) + out * lift }
            var normal = simd_cross(point(east, height: he) - point(west, height: hw), point(south, height: hs) - point(north, height: hn))
            if simd_length(normal) > 1e-12 {
                normal = simd_normalize(normal)
                // A relief is a height over the rings' surface, so its normal never turns from the rings'.
                if simd_dot(normal, out) < 0 { normal = -normal }
            } else {
                normal = out
            }
            return point(q, height: h) + normal * lift
        }
    }

    /// A flat point as one number: its two coordinates' bits.
    static func bits(_ p: SIMD2<Float>) -> UInt64 { UInt64(p.x.bitPattern) | UInt64(p.y.bitPattern) << 32 }

    /// The even conforming cut a shell's region is cut by, of flat triangles alone: every edge cut into even pieces
    /// no longer than `maxEdge`, by its length alone and from its lesser end, so two triangles that share an edge cut
    /// it at the same points, and every triangle cut into an even grid as fine as its longest edge's, the grid's
    /// points on an edge moved onto that edge's own, and the outline cut finer still (`outlineShare`). `corner` is
    /// called once for each corner the cut makes, in order, and the indices given back count those calls, three a
    /// triangle. `key` says which flat points are one place, by which an edge two triangles have is told from one on
    /// the outline; a caller whose surface meets itself gives the two flat points that meet one key.
    static func cut(triangles: [SIMD2<Float>], maxEdge: Double, key: (SIMD2<Float>) -> UInt64 = SurfaceArt.bits, corner place: (SIMD2<Float>) -> Void) -> [UInt32] {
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
        var indices: [UInt32] = []
        var made: UInt32 = 0
        // The outline: the edges only one triangle has. Where the art ends is where it shows against the
        // surface, at a grazing turn to a pixel, so the outline is cut finer than the art inside it.
        struct Edge: Hashable { let from: UInt64, to: UInt64 }
        func edge(_ p: SIMD2<Float>, _ q: SIMD2<Float>) -> Edge {
            let x = key(p), y = key(q)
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
            place(q)
            made += 1
            return made - 1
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
            let base = made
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
        return indices
    }
}
