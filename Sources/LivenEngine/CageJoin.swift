import simd

/// A surface a cage is shaded into where the two meet: every painted normal of the cage within `reach` of the other
/// surface is blended toward the normal the other is painted with at its nearest place, wholly where the two meet,
/// not at all at the reach, and smoothly between, by the curve a loft's join takes. No point of either surface moves,
/// and the other surface is read and never changed. The other is any made surface, set down in the cage's own space
/// (`PaintedNearness`).
package struct CageJoin: Hashable, Sendable {
    package let surface: PaintedNearness
    package let reach: Double

    package init(surface: PaintedNearness, reach: Double) {
        self.surface = surface
        self.reach = reach
    }

    package static func == (a: CageJoin, b: CageJoin) -> Bool { a.reach == b.reach && a.surface.digest == b.surface.digest }

    package func hash(into hasher: inout Hasher) {
        hasher.combine(reach)
        hasher.combine(surface.digest)
    }

    /// The share a point `distance` from the other surface takes of its normal: 1 at the meeting, 0 at the reach and
    /// past it, smooth between.
    package func share(at distance: Double) -> Double {
        guard reach > 0 else { return distance <= 0 ? 1 : 0 }
        let s = distance / reach
        guard s < 1 else { return 0 }
        return 1 - s * s * (3 - 2 * s)
    }
}

/// A cage's joins with the cage as it rests: what its mesh is blended by in every frame. The pull of each vertex is
/// worked from the cage's mesh at rest, so a frame whose points move the cage keeps the targets the rest join gave
/// and turns with them only as the cage's part turns.
package struct CageJoining: Hashable, Sendable {
    package let rest: [Point3]
    package let joins: [CageJoin]
    let restDigest: SurfaceDigest

    package init(rest: [Point3], joins: [CageJoin]) {
        self.rest = rest
        self.joins = joins
        restDigest = SurfaceDigest(positions: rest.map(\.vector), indices: [])
    }

    package static func == (a: CageJoining, b: CageJoining) -> Bool { a.restDigest == b.restDigest && a.joins == b.joins }

    package func hash(into hasher: inout Hasher) {
        hasher.combine(restDigest)
        hasher.combine(joins)
    }
}

/// How each vertex of a cage's mesh at one level is pulled toward the surfaces it is joined to: one vector a vertex,
/// the way the joined surfaces' normals point there and, as its length, the share it takes of them, 0 for a vertex
/// out of every reach. Two surfaces each pull by their own nearness; where their shares sum past 1 they are scaled
/// to it, so a vertex where both meet takes their normals whole between them.
package struct CagePull: Sendable {
    let pulls: [SIMD3<Double>]

    /// The pulls of `mesh`, the cage's mesh as it rests, toward `joins`.
    package init(resting mesh: SurfaceMesh, joins: [CageJoin]) {
        let points = mesh.positions
        pulls = Loft.across(points.count) { i in
            let p = SIMD3<Double>(points[i])
            var way = SIMD3<Double>.zero, total = 0.0
            for join in joins {
                guard let hit = join.surface.nearest(to: p, within: join.reach) else { continue }
                let w = join.share(at: hit.distance)
                guard w > 0 else { continue }
                way += w * hit.normal
                total += w
            }
            let length = simd_length(way)
            guard total > 0, length > 1e-12 else { return .zero }
            return way / length * min(total, 1)
        }
    }

    /// Whether no vertex is pulled at all.
    package var isEmpty: Bool { !pulls.contains { $0 != .zero } }

    /// The share vertex `i` takes of the joined surfaces' normals, 0 to 1.
    package func share(_ i: Int) -> Double { simd_length(pulls[i]) }

    /// `mesh`, a mesh of the same cage at the same level, with each normal blended by its vertex's pull; every
    /// position, address, depth, share of carriers and open share kept.
    package func applied(to mesh: SurfaceMesh) -> SurfaceMesh {
        precondition(mesh.positions.count == pulls.count, "a cage's pull has one vector a vertex of its mesh at its level")
        guard !isEmpty else { return mesh }
        var normals = mesh.normals
        for (i, pull) in pulls.enumerated() where pull != .zero {
            let w = simd_length(pull), theirs = pull / w
            let blended = (1 - w) * SIMD3<Double>(normals[i]) + w * theirs
            let l = simd_length(blended)
            normals[i] = SIMD3<Float>(l > 1e-12 ? blended / l : theirs)
        }
        return SurfaceMesh(positions: mesh.positions, normals: normals, indices: mesh.indices, addresses: mesh.addresses,
                           sunk: mesh.sunk, carried: mesh.carried, openShare: mesh.openShare, lay: mesh.lay, bend: mesh.bend)
    }
}
