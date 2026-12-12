import Foundation
import simd

/// One surface a wrap lies over: its triangles placed in the wrapped mesh's part space, and the depth of tissue the
/// wrap stands off it, square to it.
package struct WrapSource: Sendable {
    package var positions: [SIMD3<Double>]
    package var indices: [UInt32]
    package var depth: Double

    package init(positions: [SIMD3<Double>], indices: [UInt32], depth: Double) {
        self.positions = positions
        self.indices = indices
        self.depth = depth
    }

    /// A surface's mesh as a source, its positions carried by `place`.
    package init(mesh: SurfaceMesh, place: simd_double4x4 = matrix_identity_double4x4, depth: Double) {
        positions = mesh.positions.map { p in
            let q = place * SIMD4(Double(p.x), Double(p.y), Double(p.z), 1)
            return SIMD3(q.x, q.y, q.z)
        }
        indices = mesh.indices
        self.depth = depth
    }
}

/// The rings of a loft worked out from the surfaces it wraps: at each of its stations along the axis, each ray of the
/// ring stands where it last leaves every source grown by its depth (the cover), and with a bridge the cover closed by
/// a ball of the bridge's radius rolled over its outside, so hollows narrower than the ball are spanned and every place
/// the ball touches stays on the cover.
package enum Wrap {
    /// The px a source is sampled within before it is wrapped.
    package static let tolerance = 0.25
    /// The share of a wrap's rays that may meet nothing before the wrap is refused.
    package static let missShareMost = 0.05
    /// How far, px, an end of the axis may stand from its pole on either side.
    package static let poleSlack = 1.0
    /// The most moves inward a ray of the closing makes.
    static let closingMoves = 64

    package struct Result: Sendable, Equatable {
        /// The loft's stations: a closed end a point, every other ring its radii at even angles from the front.
        package var stations: [LoftSpec.Station]
        /// The rays that met nothing and took their radius from their neighbors, and the rays that could.
        package var misses: Int
        package var rays: Int
    }

    /// Station `k` of `n` at `(1 - cos(π k / (n - 1))) / 2`: closest at the ends, where rings close round a pole.
    package static func shares(_ n: Int) -> [Double] {
        (0 ..< n).map { k in
            k == 0 ? 0 : k == n - 1 ? 1 : (1 - cos(Double.pi * Double(k) / Double(n - 1))) / 2
        }
    }

    /// The farthest place `ray` leaves the cover; nil where it meets nothing.
    package static func cover(_ rays: MeshRays, ray: Ray) -> Double? { rays.farthest(ray) }

    /// The caster over every source grown by its depth.
    package static func caster(_ sources: [WrapSource]) -> MeshRays {
        var triangles: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = [], depths: [Double] = []
        for source in sources {
            let p = source.positions, ix = source.indices
            for t in stride(from: 0, to: ix.count - ix.count % 3, by: 3) {
                triangles.append((p[Int(ix[t])], p[Int(ix[t + 1])], p[Int(ix[t + 2])]))
                depths.append(source.depth)
            }
        }
        return MeshRays(triangles: triangles, depths: depths)
    }

    /// The stations of a loft along `axis`, its first ring's front made from `front`, `around` radii a ring, wrapped
    /// over `sources` and bridged by a ball of radius `bridge`.
    package static func rings(axis: [Point3], front: Direction3, stations n: Int, around m: Int, bridge: Double,
                              sources: [WrapSource]) throws -> Result {
        guard n >= 2 else { throw LivenError("a wrap needs 2 or more stations, and has \(n)") }
        let cover = caster(sources)
        guard cover.elementCount > 0 else { throw LivenError("the meshes it wraps have no triangles") }
        let probe = try Loft(LoftSpec(axis: axis, stations: [LoftSpec.Station(at: 0, ring: .ellipse(w: 1, d: 1)),
                                                             LoftSpec.Station(at: 1, ring: .ellipse(w: 1, d: 1))],
                                      around: m, steps: 1, front: front))
        let shares = shares(n)
        let frames = shares.map { probe.ringFrame(along: $0) }
        let reach = zip(axis, axis.dropFirst()).reduce(0) { $0 + $1.0.distance(to: $1.1) } + 1
        // The way out of the axis at each end: back along the tangent at the start, on along it at the end.
        let outStart = -simd_cross(frames[0].front, frames[0].across)
        let outEnd = simd_cross(frames[n - 1].front, frames[n - 1].across)
        let startPole = try pole("first", point: frames[0].center, outward: outStart, reach: reach, cover: cover)
        let endPole = try pole("last", point: frames[n - 1].center, outward: outEnd, reach: reach, cover: cover)

        // A station is a point where it is a closed end or stands past the pole of the end it is near.
        let point: [Bool] = (0 ..< n).map { k in
            let c = frames[k].center
            if let startPole, k == 0 || simd_dot(c - startPole, outStart) > 0 { return true }
            if let endPole, k == n - 1 || simd_dot(c - endPole, outEnd) > 0 { return true }
            return false
        }
        let angles = (0 ..< m).map { 2 * Double.pi * Double($0) / Double(m) }
        func direction(_ k: Int, _ j: Int) -> SIMD3<Double> {
            sin(angles[j]) * frames[k].across + cos(angles[j]) * frames[k].front
        }
        func ray(_ k: Int, _ j: Int) -> Ray { Ray(from: Point3(frames[k].center), along: Direction3(direction(k, j)))! }

        let cast = across(n * m) { i -> Double in
            let k = i / m
            guard !point[k] else { return 0 }
            return cover.farthest(ray(k, i % m)) ?? .nan
        }
        var radii = (0 ..< n).map { Array(cast[$0 * m ..< ($0 + 1) * m]) }
        let counted = point.filter { !$0 }.count * m
        let missed = try filled(&radii, point: point, shares: shares, counted: counted)

        if bridge > 0 {
            // A point station's way out: its end's, whichever half of the axis it stands in.
            let outward = (0 ..< n).map { $0 < n / 2 ? outStart : outEnd }
            radii = closed(radii, point: point, centers: frames.map(\.center), outward: outward, direction: direction, bridge: bridge)
        }
        let stations = (0 ..< n).map { k in
            LoftSpec.Station(at: shares[k], ring: point[k] ? .ellipse(w: 0, d: 0) : .radii(radii[k]))
        }
        return Result(stations: stations, misses: missed, rays: counted)
    }

    /// The pole of one end: where the cover is last left along the end's tangent, cast outward from a place `reach`
    /// back along the axis. Nil where nothing is met, an open end; an end standing more than `poleSlack` from its pole
    /// is refused, with the pole to write it at.
    static func pole(_ which: String, point: SIMD3<Double>, outward: SIMD3<Double>, reach: Double,
                     cover: MeshRays) throws -> SIMD3<Double>? {
        let origin = point - outward * reach
        guard let t = cover.farthest(Ray(from: Point3(origin), along: Direction3(outward))!) else { return nil }
        let pole = origin + outward * t
        let signed = simd_dot(point - pole, outward)
        guard abs(signed) <= poleSlack else {
            let side = signed > 0 ? "past" : "inside"
            throw LivenError("the axis's \(which) point stands \(number(abs(signed))) px \(side) the pole of what it wraps, "
                + "which is at [\(number(pole.x)), \(number(pole.y)), \(number(pole.z))]: write the axis's \(which) point there")
        }
        return pole
    }

    /// Each missed ray's radius blended in angle between the nearest hits of its ring, and a ring with no hit at all
    /// given the mean of its nearest rings with hits at the same angle; refused past `missShareMost` of the rays.
    static func filled(_ radii: inout [[Double]], point: [Bool], shares: [Double], counted: Int) throws -> Int {
        var missed = 0, first: (station: Int, ray: Int)?
        for k in radii.indices where !point[k] {
            for j in radii[k].indices where radii[k][j].isNaN {
                missed += 1
                if first == nil { first = (k, j) }
            }
        }
        if counted > 0, Double(missed) / Double(counted) > missShareMost, let first {
            let m = radii[first.station].count
            throw LivenError("\(missed) of its \(counted) rays meet nothing it wraps (\(number(100 * Double(missed) / Double(counted)))%, "
                + "more than \(number(100 * missShareMost))%), the first at share \(number(shares[first.station])) and "
                + "\(number(360 * Double(first.ray) / Double(m)))° round: the axis leaves the meshes it wraps")
        }
        guard missed > 0 else { return 0 }
        var empty: [Int] = []
        for k in radii.indices where !point[k] {
            let ring = radii[k], m = ring.count
            let hits = ring.indices.filter { !ring[$0].isNaN }
            guard !hits.isEmpty else { empty.append(k); continue }
            for j in ring.indices where ring[j].isNaN {
                // The nearest hit before and after, round the ring.
                var b = 1
                while ring[(j - b + m) % m].isNaN { b += 1 }
                var a = 1
                while ring[(j + a) % m].isNaN { a += 1 }
                let before = ring[(j - b + m) % m], after = ring[(j + a) % m]
                radii[k][j] = before + (after - before) * Double(b) / Double(a + b)
            }
        }
        let full = radii.indices.filter { !point[$0] && !empty.contains($0) }
        for k in empty {
            let below = full.last { $0 < k }, above = full.first { $0 > k }
            let ends = [below, above].compactMap { $0 }
            guard !ends.isEmpty else { break }
            for j in radii[k].indices {
                radii[k][j] = ends.map { radii[$0][j] }.reduce(0, +) / Double(ends.count)
            }
        }
        return missed
    }

    /// The cover closed by a ball of radius `bridge`: the cover's sheet dilated by the ball, then each ray brought in
    /// from the dilated sheet until it stands the ball's radius from it, never inside the cover.
    static func closed(_ radii: [[Double]], point: [Bool], centers: [SIMD3<Double>], outward: [SIMD3<Double>],
                       direction: (Int, Int) -> SIMD3<Double>, bridge: Double) -> [[Double]] {
        let n = radii.count, m = radii[0].count
        /// The sheet through each ray's radius, a point station standing at `poles[k]`.
        func sheet(_ r: [[Double]], poles: [SIMD3<Double>]) -> [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] {
            func p(_ k: Int, _ j: Int) -> SIMD3<Double> {
                point[k] ? poles[k] : centers[k] + direction(k, j % m) * r[k][j % m]
            }
            var out: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = []
            out.reserveCapacity(2 * (n - 1) * m)
            for k in 0 ..< n - 1 {
                for j in 0 ..< m {
                    out.append((p(k, j), p(k + 1, j), p(k + 1, j + 1)))
                    out.append((p(k, j), p(k + 1, j + 1), p(k, j + 1)))
                }
            }
            return out
        }
        func ray(_ k: Int, _ j: Int) -> Ray { Ray(from: Point3(centers[k]), along: Direction3(direction(k, j)))! }
        let grown = MeshRays(triangles: sheet(radii, poles: centers), grown: bridge)
        // A point station of the dilated sheet stands where the grown sheet is left along its end's way out.
        let dilatedPoles = (0 ..< n).map { k -> SIMD3<Double> in
            guard point[k] else { return centers[k] }
            let t = grown.farthest(Ray(from: Point3(centers[k]), along: Direction3(outward[k]))!) ?? 0
            return centers[k] + outward[k] * t
        }
        let dilatedCast = across(n * m) { i -> Double in
            let k = i / m, j = i % m
            guard !point[k] else { return 0 }
            return grown.farthest(ray(k, j)) ?? radii[k][j]
        }
        let dilatedRadii = (0 ..< n).map { Array(dilatedCast[$0 * m ..< ($0 + 1) * m]) }
        let dilated = MeshRays(triangles: sheet(dilatedRadii, poles: dilatedPoles))
        let settled = bridge * (1 - 1e-4)
        let out = across(n * m) { i -> Double in
            let k = i / m, j = i % m
            let floor = radii[k][j]
            guard !point[k] else { return floor }
            let c = centers[k], d = direction(k, j)
            var t = dilatedRadii[k][j] - bridge
            for _ in 0 ..< closingMoves {
                guard t > floor else { return floor }
                guard let distance = dilated.nearestDistance(to: c + d * t, within: bridge), distance < settled else { break }
                t -= bridge - distance
            }
            return max(floor, t)
        }
        return (0 ..< n).map { Array(out[$0 * m ..< ($0 + 1) * m]) }
    }

    /// `body` of each index from 0 to `count`, worked in runs across the cores.
    static func across(_ count: Int, _ body: (Int) -> Double) -> [Double] {
        guard count >= 256 else { return (0 ..< count).map(body) }
        let run = 64, runs = (count + run - 1) / run
        return [Double](unsafeUninitializedCapacity: count) { buffer, filled in
            let base = buffer.baseAddress!
            DispatchQueue.concurrentPerform(iterations: runs) { k in
                for i in k * run ..< min(count, (k + 1) * run) { (base + i).initialize(to: body(i)) }
            }
            filled = count
        }
    }

    /// A number as a refusal writes it: at most two decimals, none for a whole number.
    static func number(_ x: Double) -> String {
        let rounded = (x * 100).rounded() / 100
        return rounded == rounded.rounded() ? String(Int(rounded)) : String(format: "%g", rounded)
    }
}

/// A digest of a surface's placed triangles: the counts and two independent 64-bit hashes of the positions' and
/// indices' bits, so a key that stands for a whole mesh costs a few words.
package struct SurfaceDigest: Hashable, Sendable {
    let count: Int
    let a: UInt64, b: UInt64

    package init(positions: [SIMD3<Double>], indices: [UInt32]) {
        count = positions.count << 32 | indices.count
        var a: UInt64 = 0xcbf2_9ce4_8422_2325, b: UInt64 = 0x9e37_79b9_7f4a_7c15
        func mix(_ bits: UInt64) {
            a = (a ^ (bits & 0xffff_ffff)) &* 0x0000_0100_0000_01b3
            a = (a ^ (bits >> 32)) &* 0x0000_0100_0000_01b3
            b = (b ^ bits) &* 0xbf58_476d_1ce4_e5b9
            b ^= b >> 31
        }
        for p in positions {
            mix((p.x + 0).bitPattern)
            mix((p.y + 0).bitPattern)
            mix((p.z + 0).bitPattern)
        }
        for i in indices { mix(UInt64(i)) }
        self.a = a
        self.b = b
    }
}

/// What a wrap is worked from: its axis and sampling, its bridge, and each source's placed triangles and depth. Two
/// wraps with equal keys have equal rings, whatever kind of mesh each source was.
package struct WrapKey: Hashable, Sendable {
    package struct Source: Hashable, Sendable {
        var digest: SurfaceDigest
        var depth: Double
    }

    var axis: [Point3]
    var front: Direction3
    var stations: Int
    var around: Int
    var bridge: Double
    var sources: [Source]

    package init(axis: [Point3], front: Direction3, stations: Int, around: Int, bridge: Double, sources: [WrapSource]) {
        self.axis = axis
        self.front = front
        self.stations = stations
        self.around = around
        self.bridge = bridge
        self.sources = sources.map { Source(digest: SurfaceDigest(positions: $0.positions, indices: $0.indices), depth: $0.depth) }
    }
}
