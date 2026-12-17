import Foundation
import simd

/// Ambient occlusion baked per vertex: how open the hemisphere above each vertex of a surface is, cast against
/// every surface of its use at rest. Each vertex casts the same fixed set of rays, cosine-weighted about its normal,
/// and keeps the share that meet nothing within the reach, 1 wholly open and 0 wholly closed. Given each source's
/// albedo, a ray that meets a surface is not wholly closed but gives back the light that surface bounces, its
/// albedo times `bounce`, so a narrow gap closed by a bright surface, a lid's margin against its eyeball, stays partly
/// lit while a recess closed by a dark one stays dark. It is deterministic, so a cast made twice gives the same floats.
package enum Occlusion {
    /// The rays each vertex casts unless a caller says otherwise: within a fortieth of 64 on average, measured on
    /// the skull's skin.
    package static let rays = 16

    /// The share of the reach a ray starts above its vertex, so the surface it leaves does not meet it at once.
    package static let lift = 0.01

    /// The reach, px in a member's own space, a mesh casts within unless it writes its own: about the depth of an
    /// eye's socket on the skull at the size it is written.
    package static let reach = 16.0

    /// The share of a closing surface's albedo, its linear luminance, a ray that meets it gives back: one bounce of
    /// light off a neighbor lit as the vertex itself would be were it open, which is 1, held lower since what closes a
    /// hollow is commonly turned from the light. Settled by eye on the lit blink reel (`reels/skull-blink-lit.liven`).
    package static let bounce = 0.6

    /// How near, px, two crossings of one source along a probe are read as one.
    static let together = 1e-6

    /// The three ways a vertex is tested for being buried: one rising, two falling, none along an axis, so a ray seldom
    /// runs along a seam of the triangles it crosses.
    static let probes: [SIMD3<Double>] = [
        simd_normalize(SIMD3(0.267, 0.802, 0.535)),
        simd_normalize(SIMD3(-0.701, -0.302, 0.646)),
        simd_normalize(SIMD3(0.408, -0.571, -0.712)),
    ]

    /// Whether `point` lies inside one source other than `own`: a ray each of the `probes` ways crosses that source's
    /// surface an odd number of times, crossings of one source within `together` of each other one crossing, since a
    /// ray through an edge or a seam meets the triangles on both sides of it at once. A point under an open sheet, a
    /// bowl's inside or a lid's underside, sees out through its opening one way at least, and is not buried; only a
    /// closed surface holds a point in every way.
    static func buried(_ point: SIMD3<Double>, in caster: MeshRays, sourceOf: [Int32], own: Int32?) -> Bool {
        var odd: Set<Int32>?
        for way in probes {
            guard let ray = Ray(from: Point3(point), along: Direction3(way)) else { return false }
            var hits: [Int32: [Double]] = [:]
            for crossing in caster.crossings(ray) where Int(crossing.owner) < sourceOf.count {
                let source = sourceOf[Int(crossing.owner)]
                if source != own { hits[source, default: []].append(crossing.at) }
            }
            let these = Set(hits.compactMap { source, at -> Int32? in
                let sorted = at.sorted()
                var count = 1
                for k in 1 ..< sorted.count where sorted[k] - sorted[k - 1] > together { count += 1 }
                return count % 2 == 1 ? source : nil
            })
            odd = odd.map { $0.intersection(these) } ?? these
            if odd!.isEmpty { return false }
        }
        return !(odd ?? []).isEmpty
    }

    /// `count` directions over the hemisphere about +z, cosine-weighted: a Fibonacci spiral on the unit disc lifted
    /// onto the hemisphere, so each stands for an equal share of the light a diffuse surface takes in.
    package static func directions(_ count: Int) -> [SIMD3<Double>] {
        let golden = Double.pi * (3 - 5.0.squareRoot())
        return (0 ..< max(0, count)).map { i in
            let u = (Double(i) + 0.5) / Double(count)
            let r = u.squareRoot(), phi = Double(i) * golden
            return SIMD3(r * cos(phi), r * sin(phi), (1 - u).squareRoot())
        }
    }

    /// Each vertex's open share, its rays cast from `positions[i]` about `normals[i]` against `rays`, within `reach`
    /// in the same space, worked across the cores. A vertex with a normal of no length is open. Given `sourceOf`, the
    /// source each of the caster's triangles came from, a vertex that is not wholly open and lies inside a closed source
    /// other than `own`, its own surface's, is open too: no light reaches it and no eye sees it, and read closed it would
    /// darken the visible surface beside it wherever two meshes pass through each other (`buried`).
    package static func open(positions: [SIMD3<Double>], normals: [SIMD3<Double>], against caster: MeshRays,
                             reach: Double, rays count: Int = Occlusion.rays,
                             sourceOf: [Int32]? = nil, own: Int32? = nil, albedos: [Double]? = nil) -> [Float] {
        let n = min(positions.count, normals.count)
        guard reach > 0, count > 0 else { return Array(repeating: 1, count: n) }
        let set = directions(count)
        let lifted = reach * lift
        let giving = Giving(albedos, sourceOf: sourceOf)
        let shares = Wrap.across(n) { i -> Double in
            let share = cast(positions[i], normals[i], against: caster, reach: reach, lifted: lifted, set: set, giving: giving)
            if share < 1, let sourceOf, buried(positions[i], in: caster, sourceOf: sourceOf, own: own) { return 1 }
            return share
        }
        return shares.map(Float.init)
    }

    /// Each vertex of `surface` given its open share, cast against `sources`, every surface of its use at rest placed
    /// in the same space as `surface`, itself among them as `sources[own]`, and a vertex buried in another of them open.
    /// Given `albedos`, one a source, each closed ray gives back what the surface it meets bounces (`bounce`).
    package static func open(_ surface: SurfaceMesh, against sources: [WrapSource], own: Int? = nil, reach: Double,
                             rays count: Int = Occlusion.rays, albedos: [Double]? = nil) -> [Float] {
        let (caster, sourceOf, positions, normals) = prepared(surface, against: sources)
        let albedos = albedos.flatMap { $0.count == sources.count ? $0 : nil }
        let shares = open(positions: positions, normals: normals, against: caster, reach: reach, rays: count,
                          sourceOf: sourceOf, own: own.map(Int32.init), albedos: albedos)
        return mended(shares, indices: surface.indices, positions: positions, normals: normals, against: caster,
                      sourceOf: sourceOf, own: own.map(Int32.init), reach: reach, rays: count, albedos: albedos)
    }

    /// What a closed ray gives back: the light bounced by the source each of the caster's triangles came from, its
    /// albedo times `bounce` held to 1; none where no albedos are given.
    struct Giving {
        let back: [Double]
        let sourceOf: [Int32]

        init?(_ albedos: [Double]?, sourceOf: [Int32]?) {
            guard let albedos, let sourceOf, albedos.contains(where: { $0 > 0 }) else { return nil }
            back = albedos.map { min(max($0 * Occlusion.bounce, 0), 1) }
            self.sourceOf = sourceOf
        }

        /// What the nearest surface `ray` meets within `reach` gives back, nil where it meets none.
        func met(_ ray: Ray, on caster: MeshRays, within reach: Double) -> Double? {
            var nearest: (at: Double, owner: Int32)?
            for crossing in caster.crossings(ray, within: reach) where crossing.at <= reach {
                if nearest.map({ crossing.at < $0.at }) ?? true { nearest = (crossing.at, crossing.owner) }
            }
            guard let owner = nearest?.owner, Int(owner) < sourceOf.count else { return nil }
            let source = Int(sourceOf[Int(owner)])
            return source < back.count ? back[source] : 0
        }
    }

    /// The share of the hemisphere about `normal` at `point` whose rays meet nothing within `reach`, the rays started
    /// `lifted` off the surface, a ray that meets a surface counted for what it gives back where `giving` says; 1 for
    /// a normal of no length.
    static func cast(_ point: SIMD3<Double>, _ normal: SIMD3<Double>, against caster: MeshRays, reach: Double,
                     lifted: Double, set: [SIMD3<Double>], giving: Giving? = nil) -> Double {
        let length = simd_length(normal)
        guard length > 0, length.isFinite, !set.isEmpty else { return 1 }
        let z = normal / length
        let (x, y) = basis(z)
        let origin = Point3(point + z * lifted)
        var escaped = 0.0
        for d in set {
            guard let ray = Ray(from: origin, along: Direction3(x * d.x + y * d.y + z * d.z)) else { continue }
            if let giving {
                escaped += giving.met(ray, on: caster, within: reach) ?? 1
            } else if !caster.blocked(ray, within: reach) {
                escaped += 1
            }
        }
        return escaped / Double(set.count)
    }

    /// The shares a surface's vertices are painted with, mended where one of its edges passes through another source.
    /// A share belongs to a vertex and the painter blends it along the edge, so a vertex on the closed side of a sheet
    /// the edge crosses, a bone's just under an open skin, lends its darkness to the open side as far as the far end:
    /// the visible surface takes black from one it cannot see. So the share is cast again at the crossing itself, about
    /// the normal blended there, which the sheet passing through cuts as it truly does; and where the blend at the
    /// crossing is darker than that, the darker end is raised, and no more, until the blend there meets it. No share is
    /// lowered and none away from a crossing moves, so a point under an open sheet with no edge through it stays as cast.
    static func mended(_ shares: [Float], indices: [UInt32], positions: [SIMD3<Double>], normals: [SIMD3<Double>],
                       against caster: MeshRays, sourceOf: [Int32], own: Int32?, reach: Double, rays count: Int,
                       albedos: [Double]? = nil) -> [Float] {
        guard reach > 0, count > 0, shares.count == positions.count, normals.count == positions.count else { return shares }
        let step = 1 / Float(count)
        var edges = Set<SIMD2<UInt32>>()
        for k in stride(from: 0, to: indices.count - 2, by: 3) {
            for (a, b) in [(indices[k], indices[k + 1]), (indices[k + 1], indices[k + 2]), (indices[k + 2], indices[k])]
            where Int(a) < shares.count && Int(b) < shares.count && abs(shares[Int(a)] - shares[Int(b)]) > step {
                edges.insert(SIMD2(min(a, b), max(a, b)))
            }
        }
        guard !edges.isEmpty else { return shares }
        let list = Array(edges)
        let set = directions(count)
        let lifted = reach * lift
        let giving = Giving(albedos, sourceOf: sourceOf)
        func ends(_ e: Int) -> (dark: Int, light: Int) {
            let a = Int(list[e].x), b = Int(list[e].y)
            return shares[a] > shares[b] ? (b, a) : (a, b)
        }
        // The least share each edge's darker end needs, or -1 where it needs none.
        let raises = Wrap.across(list.count) { e -> Double in
            let (dark, light) = ends(e)
            let from = positions[light], span = positions[dark] - from, length = simd_length(span)
            guard length > 0, let ray = Ray(from: Point3(from), along: Direction3(span / length)) else { return -1 }
            let through = caster.crossings(ray, within: length).filter { crossing in
                Int(crossing.owner) < sourceOf.count && sourceOf[Int(crossing.owner)] != own
                    && crossing.at > 0 && crossing.at < length
            }
            // The crossing nearest the light end: past it the edge is on the far side of the sheet.
            guard let at = through.map(\.at).min() else { return -1 }
            let t = at / length
            let point = from + span * t
            let normal = normals[light] * (1 - t) + normals[dark] * t
            let line = cast(point, normal, against: caster, reach: reach, lifted: lifted, set: set, giving: giving)
            let sl = Double(shares[light]), sd = Double(shares[dark])
            guard sd * t + sl * (1 - t) < line, t > 0 else { return -1 }
            let need = min(1, (line - sl * (1 - t)) / t)
            return need > sd ? need : -1
        }
        var out = shares
        for (e, need) in raises.enumerated() where need >= 0 {
            let v = ends(e).dark
            out[v] = max(out[v], Float(need))
        }
        return out
    }

    /// Everything of `sources` a cast against them reads: one caster of all their triangles, the source of each, and
    /// `surface`'s own vertices and normals in doubles.
    static func prepared(_ surface: SurfaceMesh, against sources: [WrapSource])
        -> (MeshRays, [Int32], [SIMD3<Double>], [SIMD3<Double>]) {
        var triangles: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = []
        var sourceOf: [Int32] = []
        let total = sources.reduce(0) { $0 + $1.indices.count / 3 }
        triangles.reserveCapacity(total)
        sourceOf.reserveCapacity(total)
        for (s, source) in sources.enumerated() {
            let p = source.positions, ix = source.indices
            for k in stride(from: 0, to: ix.count - 2, by: 3) {
                triangles.append((p[Int(ix[k])], p[Int(ix[k + 1])], p[Int(ix[k + 2])]))
                sourceOf.append(Int32(s))
            }
        }
        let positions = surface.positions.map { SIMD3<Double>(Double($0.x), Double($0.y), Double($0.z)) }
        let normals = surface.normals.map { SIMD3<Double>(Double($0.x), Double($0.y), Double($0.z)) }
        return (MeshRays(triangles: triangles), sourceOf, positions, normals)
    }

    /// `art` lying on `host` given the host's open shares: each of its vertices the host's share at the nearest point
    /// of the host's surface, blended across the corners of the triangle that point lies in, so toned art lit with its
    /// host is darkened where its host is. Art as it is where the host casts none. Made once for each art and host,
    /// kept by `SurfaceCache`.
    package static func carried(onto art: SurfaceMesh, from host: SurfaceMesh) -> SurfaceMesh {
        guard let shares = host.openShare, !art.positions.isEmpty, !host.indices.isEmpty else { return art }
        return SurfaceCache.shared.carriedOpen(art: art, host: host) {
            let caster = SurfaceCache.shared.hostRays(host)
            let p = host.positions, ix = host.indices
            let out = Wrap.across(art.positions.count) { v -> Double in
                let a = art.positions[v]
                guard let near = caster.nearest(to: SIMD3(Double(a.x), Double(a.y), Double(a.z))) else { return 1 }
                let t = near.triangle * 3
                guard t + 2 < ix.count else { return 1 }
                let i = Int(ix[t]), j = Int(ix[t + 1]), k = Int(ix[t + 2])
                let w = barycentric(near.point, d(p[i]), d(p[j]), d(p[k]))
                return w.x * Double(shares[i]) + w.y * Double(shares[j]) + w.z * Double(shares[k])
            }
            return art.opened(out.map { Float(min(max($0, 0), 1)) })
        }
    }

    static func d(_ v: SIMD3<Float>) -> SIMD3<Double> { SIMD3(Double(v.x), Double(v.y), Double(v.z)) }

    /// The weights of `p`, a point of the triangle `a`, `b`, `c`, on its three corners, summing to 1; a third each for
    /// a triangle of no area.
    static func barycentric(_ p: SIMD3<Double>, _ a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>) -> SIMD3<Double> {
        let v0 = b - a, v1 = c - a, v2 = p - a
        let d00 = simd_dot(v0, v0), d01 = simd_dot(v0, v1), d11 = simd_dot(v1, v1)
        let d20 = simd_dot(v2, v0), d21 = simd_dot(v2, v1)
        let den = d00 * d11 - d01 * d01
        guard abs(den) > 1e-18 else { return SIMD3(repeating: 1.0 / 3) }
        let y = (d11 * d20 - d01 * d21) / den, z = (d00 * d21 - d01 * d20) / den
        let w = simd_clamp(SIMD3(1 - y - z, y, z), .zero, SIMD3(repeating: 1))
        let sum = w.x + w.y + w.z
        return sum > 0 ? w / sum : SIMD3(repeating: 1.0 / 3)
    }

    /// Two unit directions square to `z` and to each other, chosen from `z` alone.
    static func basis(_ z: SIMD3<Double>) -> (SIMD3<Double>, SIMD3<Double>) {
        let helper: SIMD3<Double> = abs(z.x) < 0.9 ? SIMD3(1, 0, 0) : SIMD3(0, 1, 0)
        let x = simd_normalize(simd_cross(helper, z))
        return (x, simd_cross(z, x))
    }
}

/// What a surface's open shares are cast from: its own vertices and normals, every surface of its use placed beside
/// it with which of them is its own and the albedo of each, the reach and the rays. Two casts with equal keys give the
/// same shares, so `SurfaceCache` keeps one for both.
package struct OcclusionKey: Hashable, Sendable {
    var surface: SurfaceDigest
    var normals: SurfaceDigest
    var sources: [SurfaceDigest]
    var own: Int?
    var reach: Double
    var rays: Int
    /// Each source's albedo, its linear luminance, which a closed ray gives back a share of; empty for none.
    var albedos: [Double]

    package init(surface: SurfaceMesh, sources: [WrapSource], own: Int? = nil, reach: Double, rays: Int = Occlusion.rays,
                 albedos: [Double] = []) {
        self.own = own
        self.surface = SurfaceDigest(positions: surface.positions.map { SIMD3(Double($0.x), Double($0.y), Double($0.z)) }, indices: surface.indices)
        normals = SurfaceDigest(positions: surface.normals.map { SIMD3(Double($0.x), Double($0.y), Double($0.z)) }, indices: [])
        self.sources = sources.map { SurfaceDigest(positions: $0.positions, indices: $0.indices) }
        self.reach = reach
        self.rays = rays
        self.albedos = albedos
    }

    /// The name the key's shares are kept under on disk: every field's bits, a digest's counts and hashes among them.
    package var diskName: String {
        var key = DiskKey("occlusion")
        func digest(_ d: SurfaceDigest) {
            key.int(d.count)
            key.word(d.a)
            key.word(d.b)
        }
        digest(surface)
        digest(normals)
        key.int(sources.count)
        sources.forEach(digest)
        key.int(own ?? -1)
        key.number(reach)
        key.int(rays)
        key.int(albedos.count)
        albedos.forEach { key.number($0) }
        return key.name
    }
}
