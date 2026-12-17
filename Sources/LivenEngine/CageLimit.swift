import Foundation
import simd

/// A cage's limit surface, sampled at a level of its subdivision: each output point of the `CageMap` placed where the
/// subdivision would take it at the limit, with the limit surface's normal there. Both are kept as linear maps of the
/// control points, folded into the subdivision's rows, so a cage whose points move is placed again by sums alone.
///
/// The masks, over a point's ring at the level (every face there has four corners):
///
/// - A smooth point of `n` neighbors `e` and diagonals `f`, regular or not, a dart among them: its limit is
///   `(n² P + 4 Σe + Σf) / (n (n + 5))`, and its two tangents are the general masks `Σ A cos(2πi/n) eᵢ + (cos(2πi/n) +
///   cos(2π(i+1)/n)) fᵢ` and the same in sines, `A = 1 + cos(2π/n) + cos(π/n) √(2 (9 + cos(2π/n)))`, exact at any
///   valence, so an irregular point needs no level more than a regular one.
/// - A point on a border or a crease: the cubic B-spline's limit, `(P₋ + 4P + P₊) / 6` of its two sharp edges' ends.
/// - A corner, three sharp edges or more: the point itself.
///
/// A sharp point's normal is two-sided across its crease, and a vertex holds one, so it is read off the fan of limit
/// points round it, each face's spokes crossed and summed.
public struct CageLimit: Sendable {
    /// How far a triangle may stand from the limit surface, in px of the picture.
    public static let tolerance = 0.25
    /// The most levels a cage is subdivided to: what a nose-sized cage of 98 points drawn 2,000 px tall wants by its
    /// sag, though the vertex cap holds that nose to five.
    public static let levelCap = 6
    /// The most vertices a cage's surface is given, the loft's cap.
    public static let vertexCap = 262_144

    /// The subdivision the limit is sampled at.
    public let map: CageMap
    package let positions: CageMap.Rows
    package let tangents: (across: CageMap.Rows, round: CageMap.Rows)
    /// For each output point, the pairs of ring neighbors whose spokes make its fan normal, empty for a smooth point.
    package let fanOffsets: [Int]
    package let fanPairs: [SIMD2<Int32>]

    /// The limit of an arrangement's subdivision to `levels` levels, every face there four-cornered.
    public init(subdividing arrangement: Cage.Arrangement, levels: Int) {
        self.init(map: CageMap(subdividing: arrangement, levels: levels))
    }

    /// The limit sampled at a subdivision's points.
    public init(map: CageMap) {
        let a = map.arrangement
        precondition(a.faces.allSatisfy { $0.count == 4 }, "a limit is sampled where every face has four corners")
        var place = CageMap.Rows.Builder(), across = CageMap.Rows.Builder(), round = CageMap.Rows.Builder()
        var offsets = [0], pairs: [SIMD2<Int32>] = []
        for p in 0..<a.pointCount {
            let masks = Self.masks(p, a)
            place.add(masks.place)
            across.add(masks.across)
            round.add(masks.round)
            pairs += masks.fan
            offsets.append(pairs.count)
        }
        self.map = map
        positions = place.rows.composed(after: map.rows, controlCount: map.controlCount)
        tangents = (across.rows.composed(after: map.rows, controlCount: map.controlCount),
                    round.rows.composed(after: map.rows, controlCount: map.controlCount))
        fanOffsets = offsets
        fanPairs = pairs
    }

    /// The limit points and their unit normals for control points standing at `points`; a point with no faces round
    /// it has a zero normal.
    public func surface(for points: [Point3]) -> (positions: [Point3], normals: [Direction3]) {
        precondition(points.count == map.controlCount, "a cage limit made for \(map.controlCount) points was given \(points.count)")
        let placed = positions.applied(to: points)
        let t1 = tangents.across.applied(to: points), t2 = tangents.round.applied(to: points)
        var normals = [Direction3](repeating: .zero, count: placed.count)
        for i in placed.indices {
            var n: SIMD3<Double>
            if fanOffsets[i] == fanOffsets[i + 1] {
                n = simd_cross(t1[i].vector, t2[i].vector)
            } else {
                n = .zero
                let p = placed[i].vector
                for k in fanOffsets[i]..<fanOffsets[i + 1] {
                    let pair = fanPairs[k]
                    n += simd_cross(placed[Int(pair.x)].vector - p, placed[Int(pair.y)].vector - p)
                }
            }
            normals[i] = Direction3(n).unit ?? .zero
        }
        return (placed, normals)
    }

    /// The farthest a face of this level, drawn as two triangles between its limit corners, stands from the limit
    /// surface at its middle, which is its face point's limit at the next level, `finer`: each diagonal's middle
    /// measured, for control points at `points`.
    public func sag(for points: [Point3], finer: CageLimit) -> Double {
        precondition(finer.map.levels == map.levels + 1, "a sag is read against the next level")
        let corners = positions.applied(to: points), middles = finer.positions.applied(to: points)
        let a = map.arrangement, first = a.pointCount + a.edges.count
        var sag = 0.0
        for (f, face) in a.faces.enumerated() {
            let middle = middles[first + f]
            for (p, q) in [(0, 2), (1, 3)] {
                sag = max(sag, middle.distance(to: corners[face[p]].mixed(with: corners[face[q]], by: 0.5)))
            }
        }
        return sag
    }

    // MARK: Choosing the level

    /// The level a cage is drawn at for a drawn step, px of the picture per unit of the cage: the fewest levels, one at
    /// least, at which the sag stands within `tolerance` px, held to `cap` and to the vertex cap. The sag is measured
    /// at level one and falls a level by the cage's `rate`.
    public static func level(for cage: Cage, step: Double, cap: Int = levelCap) -> Int {
        let one = CageLimit(subdividing: cage.arrangement, levels: 1)
        let two = CageLimit(subdividing: cage.arrangement, levels: 2)
        let sag = one.sag(for: cage.points, finer: two)
        return level(sag: sag, rate: rate(of: one.map.arrangement), at: one.map.arrangement, step: step, cap: cap)
    }

    /// The level for a sag measured at level one, whose arrangement is `one`, falling by `rate` a level, held to `cap`
    /// levels and to `vertexCap` vertices of the surface laid out, a crease point counted once a side.
    public static func level(sag: Double, rate: Double, at one: Cage.Arrangement, step: Double,
                             cap: Int = levelCap, vertexCap: Int = vertexCap) -> Int {
        var level = 1, sag = sag * step
        var v = one.pointCount, e = one.edges.count, f = one.faces.count
        // A point on a crease is drawn once a side, so the surface has a vertex more than its points for each sector
        // past a point's first. A level keeps every point's sectors, gives each inner crease edge's new point two and
        // halves each crease into two. A point no face names is kept at every level and drawn at none.
        var extra = (0..<one.pointCount).reduce(0) { sum, p in
            one.rings[p].faces.isEmpty ? sum - 1 : sum + CageSurface.sectors(p, one).count - 1
        }
        var creases = one.edges.indices.filter { one.edgeCreased[$0] && !one.isBorder($0) }.count
        while sag > tolerance, level < cap {
            let next = (v: v + e + f, e: 2 * e + 4 * f, f: 4 * f)
            guard next.v + extra + creases <= vertexCap else { break }
            (v, e, f) = next
            extra += creases
            creases *= 2
            sag *= rate
            level += 1
        }
        return level
    }

    /// How much a level shrinks the sag, at most: a quarter where every smooth point is regular, as a bicubic's does,
    /// and else the largest subdominant eigenvalue of its irregular points, `(5 + cos(2π/n) + cos(π/n) √(2 (9 +
    /// cos(2π/n)))) / 16`, 0.41 at three neighbors and 0.55 at five, which the sag falls by near such a point. A
    /// point's valence holds from level one on, where every face has four corners.
    public static func rate(of one: Cage.Arrangement) -> Double {
        var rate = 0.25
        for p in 0..<one.pointCount {
            let ring = one.rings[p], n = ring.neighbors.count
            guard n > 0, n != 4, ring.faces.count == n else { continue }
            let turn = 2 * Double.pi / Double(n)
            rate = max(rate, (5 + cos(turn) + cos(turn / 2) * (2 * (9 + cos(turn))).squareRoot()) / 16)
        }
        return rate
    }

    // MARK: Masks

    private typealias Terms = [(Int, Double)]

    /// A point's position and tangent masks over the level's points, and its fan for a sharp point.
    private static func masks(_ p: Int, _ a: Cage.Arrangement)
        -> (place: Terms, across: Terms, round: Terms, fan: [SIMD2<Int32>]) {
        let ring = a.rings[p]
        guard !ring.neighbors.isEmpty else { return ([(p, 1)], [], [], []) }
        let sharpEnds = ring.neighbors.filter { q in a.edge(p, q).map { a.isBorder($0) || a.edgeCreased[$0] } ?? false }
        if sharpEnds.count >= 2 || a.cornered[p] {
            let place: Terms = sharpEnds.count == 2 && !a.cornered[p]
                ? [(p, 4.0 / 6), (sharpEnds[0], 1.0 / 6), (sharpEnds[1], 1.0 / 6)] : [(p, 1)]
            let m = ring.neighbors.count
            let fan = ring.faces.indices.map { i in
                SIMD2(Int32(ring.neighbors[i]), Int32(ring.neighbors[(i + 1) % m]))
            }
            return (place, [], [], fan)
        }
        let n = ring.neighbors.count, nn = Double(n)
        let diagonals = ring.faces.map { f -> Int in
            let face = a.faces[f]
            return face[(face.firstIndex(of: p)! + 2) % 4]
        }
        var place: Terms = [(p, nn * nn / (nn * (nn + 5)))]
        for q in ring.neighbors { place.append((q, 4 / (nn * (nn + 5)))) }
        for d in diagonals { place.append((d, 1 / (nn * (nn + 5)))) }
        let turn = 2 * Double.pi / nn
        let weight = 1 + cos(turn) + cos(Double.pi / nn) * (2 * (9 + cos(turn))).squareRoot()
        var across: Terms = [], round: Terms = []
        for i in 0..<n {
            let c = cos(turn * Double(i)), c1 = cos(turn * Double(i + 1))
            let s = sin(turn * Double(i)), s1 = sin(turn * Double(i + 1))
            across += [(ring.neighbors[i], weight * c), (diagonals[i], c + c1)]
            round += [(ring.neighbors[i], weight * s), (diagonals[i], s + s1)]
        }
        return (place, across, round, [])
    }
}
