import Foundation
import simd

/// Points set down on the cover of surfaces: each moved to the nearest place that stands its source's depth off that
/// source and no nearer than its own depth to any other.
///
/// A source is read by its triangles, and by its smooth surface where it has a loft behind it, as a wrap reads it. Its
/// outside is the side its triangles face as wound, which is the side a loft's, a shell's and a slab's mesh faces.
package enum Landing {
    /// How far inside another source's cover, px, a landed point may stand.
    package static let clearance = 1e-3
    /// How many times a candidate is read again from where it would land before it is taken.
    static let rereads = 2
    /// The most moves a point makes onto the line where two covers meet.
    static let moves = 16
    /// The most moves a place makes onto a source's smooth surface.
    static let smoothMoves = 4

    /// A point that could not be landed: it stands in the crease of two sources and no place near it is outside both
    /// covers. `first` and `second` are the two sources' places in the list given, and `inside` how far inside the
    /// second's cover, px, the point was left.
    package struct Refusal: Error, Equatable, CustomStringConvertible {
        package var point: Int
        package var first: Int
        package var second: Int
        package var inside: Double

        package var description: String {
            "point \(point) stands in the crease of sources \(first) and \(second), \(Wrap.number(inside)) px inside "
                + "source \(second)'s cover"
        }
    }

    /// Where a place stands against one source: the nearest place of the source's surface, the way out of the surface
    /// there, and how far out the place stands, less when it is behind the surface.
    struct Reading {
        var foot: SIMD3<Double>
        var normal: SIMD3<Double>
        var height: Double
    }

    /// One source with the caster over its bare triangles.
    struct Cover {
        var source: WrapSource
        var rays: MeshRays

        init(_ source: WrapSource) {
            self.source = source
            let p = source.positions, ix = source.indices
            var triangles: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = []
            triangles.reserveCapacity(ix.count / 3)
            for t in stride(from: 0, to: ix.count - ix.count % 3, by: 3) {
                triangles.append((p[Int(ix[t])], p[Int(ix[t + 1])], p[Int(ix[t + 2])]))
            }
            rays = MeshRays(triangles: triangles)
        }

        /// The place `x` read against the source: by its loft where it has one and the loft's nearest place agrees
        /// with the triangles', and by its triangles otherwise.
        func reading(_ x: SIMD3<Double>) -> Reading {
            let hit = rays.nearest(to: x)!
            let p = source.positions, ix = source.indices
            let a = p[Int(ix[3 * hit.triangle])], b = p[Int(ix[3 * hit.triangle + 1])], c = p[Int(ix[3 * hit.triangle + 2])]
            if let smooth = smoothed(x, triangle: hit.triangle, near: hit.distance) { return smooth }
            let face = simd_cross(b - a, c - a), area = simd_length(face)
            let away = x - hit.point
            guard hit.distance > 1e-9 else {
                return Reading(foot: hit.point, normal: area > 0 ? face / area : SIMD3(0, 0, 1), height: 0)
            }
            let sign: Double = simd_dot(away, face) >= 0 ? 1 : -1
            return Reading(foot: hit.point, normal: away / hit.distance * sign, height: hit.distance * sign)
        }

        /// The reading of `x` on the loft the source's triangles were cut from, found from the address of the nearest
        /// triangle's first vertex. Nil, so the triangles' answer stands, for a source with no loft, where the loft's
        /// nearest place lies to the side of its own normal (an end, a pole, a crease), and where that place is
        /// nearer or farther than the triangles' nearest, `near` px away, by more than triangles stand from their loft.
        func smoothed(_ x: SIMD3<Double>, triangle: Int, near: Double) -> Reading? {
            guard let smooth = source.smooth else { return nil }
            let vertex = Int(source.indices[3 * triangle])
            guard vertex < smooth.addresses.count else { return nil }
            var address = SurfaceAddress(Double(smooth.addresses[vertex].x), Double(smooth.addresses[vertex].y))
            let local4 = smooth.into * SIMD4(x.x, x.y, x.z, 1)
            let local = SIMD3(local4.x, local4.y, local4.z)
            for _ in 0 ..< Landing.smoothMoves {
                let next = smooth.loft.nearestAddress(to: local, from: address)
                let moved = abs(next.along - address.along) + abs(next.around - address.around) / 360
                address = next
                if moved < 1e-9 { break }
            }
            let (q, n) = smooth.loft.pointAndNormal(at: address)
            let placed = smooth.place * SIMD4(q.x, q.y, q.z, 1), turned = smooth.place * SIMD4(n.x, n.y, n.z, 0)
            let foot = SIMD3(placed.x, placed.y, placed.z)
            let length = simd_length(SIMD3(turned.x, turned.y, turned.z))
            guard length > 0, abs(simd_distance(foot, x) - near) <= 2 * Wrap.tolerance else { return nil }
            let normal = SIMD3(turned.x, turned.y, turned.z) / length
            let away = x - foot, height = simd_dot(away, normal)
            guard height.isFinite, simd_length(away - normal * height) < 0.05 else { return nil }
            return Reading(foot: foot, normal: normal, height: height)
        }
    }

    /// Each of `points` landed on `sources`: at the candidate nearest it, a source's nearest place stood off by that
    /// source's depth, that stands no nearer than its depth, less `clearance`, to every other source; and where no
    /// candidate does, on the line where the covers of the two sources in its way meet, the nearest place of it.
    /// A point with no such place throws a `Refusal`, the first of them in the points' order.
    package static func landed(_ points: [SIMD3<Double>], on sources: [WrapSource]) throws -> [SIMD3<Double>] {
        guard !sources.isEmpty else { throw LivenError("a ring is landed on one or more meshes, and is given none") }
        let covers = sources.map(Cover.init)
        guard covers.allSatisfy({ $0.rays.elementCount > 0 }) else { throw LivenError("a mesh it is landed on has no triangles") }
        let out = across(points.count) { i in (try? land(points[i], at: i, on: covers)) ?? SIMD3(repeating: .nan) }
        if let failed = out.firstIndex(where: { $0.x.isNaN }) { _ = try land(points[failed], at: failed, on: covers) }
        return out
    }

    /// One point landed, as `landed` says.
    static func land(_ p: SIMD3<Double>, at index: Int, on covers: [Cover]) throws -> SIMD3<Double> {
        /// The source whose cover `x` stands deepest inside, other than `skip`, with how deep; nil where it clears all.
        func blocked(_ x: SIMD3<Double>, skip: Int) -> (source: Int, inside: Double)? {
            var worst: (source: Int, inside: Double)?
            for (t, cover) in covers.enumerated() where t != skip {
                let inside = cover.source.depth - cover.reading(x).height
                if inside > clearance, inside > (worst?.inside ?? 0) { worst = (t, inside) }
            }
            return worst
        }
        var candidates: [(place: SIMD3<Double>, source: Int, far: Double)] = covers.enumerated().map { s, cover in
            // A point far off its source may be read by the triangles alone, the loft's nearest place too far to
            // find from there; read again from where it would land, near the surface, where the loft answers.
            var r = cover.reading(p)
            var place = r.foot + r.normal * cover.source.depth
            for _ in 0 ..< rereads {
                let again = cover.reading(place)
                guard simd_distance(again.foot, r.foot) > 1e-9 else { break }
                r = again
                place = r.foot + r.normal * cover.source.depth
            }
            return (place, s, simd_distance(place, p))
        }
        candidates.sort { ($0.far, $0.source) < ($1.far, $1.source) }
        var way: (source: Int, inside: Double)?
        for candidate in candidates {
            guard let block = blocked(candidate.place, skip: candidate.source) else { return candidate.place }
            if way == nil { way = block }
        }
        // No candidate clears: the nearest stands inside another source's cover, so the point belongs on the line
        // where those two covers meet. Each move is the shortest that would put the place at its depth off both at
        // once, were each cover flat where the place reads it.
        let first = candidates[0].source, second = way!.source
        var x = candidates[0].place
        var left = way!.inside
        for _ in 0 ..< moves {
            let a = covers[first].reading(x), b = covers[second].reading(x)
            let ha = a.height - covers[first].source.depth, hb = b.height - covers[second].source.depth
            left = max(abs(ha), abs(hb))
            if left < 1e-7 { break }
            let c = simd_dot(a.normal, b.normal), det = 1 - c * c
            // Two covers that face the same way or opposite ways there meet in no line.
            guard det > 1e-9 else { break }
            let la = (-ha + c * hb) / det, lb = (-hb + c * ha) / det
            x += a.normal * la + b.normal * lb
        }
        guard left.isFinite, x.x.isFinite, x.y.isFinite, x.z.isFinite else {
            throw Refusal(point: index, first: first, second: second, inside: way!.inside)
        }
        let a = covers[first].reading(x), b = covers[second].reading(x)
        let inFirst = covers[first].source.depth - a.height, inSecond = covers[second].source.depth - b.height
        guard abs(inFirst) <= clearance, abs(inSecond) <= clearance else {
            throw Refusal(point: index, first: first, second: second, inside: max(inSecond, inFirst))
        }
        for (t, cover) in covers.enumerated() where t != first && t != second {
            let inside = cover.source.depth - cover.reading(x).height
            if inside > clearance { throw Refusal(point: index, first: first, second: t, inside: inside) }
        }
        return x
    }

    /// `body` of each index from 0 to `count`, worked in runs across the cores.
    static func across(_ count: Int, _ body: (Int) -> SIMD3<Double>) -> [SIMD3<Double>] {
        guard count >= 64 else { return (0 ..< count).map(body) }
        let run = 16, runs = (count + run - 1) / run
        return [SIMD3<Double>](unsafeUninitializedCapacity: count) { buffer, filled in
            let base = buffer.baseAddress!
            DispatchQueue.concurrentPerform(iterations: runs) { k in
                for i in k * run ..< min(count, (k + 1) * run) { (base + i).initialize(to: body(i)) }
            }
            filled = count
        }
    }
}

/// What a landing is worked from: the points, by their digest, and each source's placed triangles and depth. Two
/// landings with equal keys give equal points.
package struct LandingKey: Hashable, Sendable {
    package let points: [SIMD3<Double>]
    let digest: SurfaceDigest
    let sources: [WrapKey.Source]

    package init(points: [SIMD3<Double>], sources: [WrapSource]) {
        self.points = points
        digest = SurfaceDigest(positions: points, indices: [])
        self.sources = sources.map(WrapKey.Source.init)
    }

    package static func == (a: LandingKey, b: LandingKey) -> Bool { a.digest == b.digest && a.sources == b.sources }

    package func hash(into hasher: inout Hasher) {
        hasher.combine(digest)
        hasher.combine(sources)
    }
}
