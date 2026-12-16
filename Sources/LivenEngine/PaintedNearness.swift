import simd

/// A made surface read for the normal it is painted with nearest a point: its triangles set down by a place, and
/// for a point the nearest place on them with the normal there, blended from the triangle's three vertex normals by
/// that place's barycentric weights, so a point between two vertices reads the normal the painter interpolates
/// there. It reads any `SurfaceMesh` alike, a loft, a wrap, a cast sheet, rings in space or a cage, since it reads
/// only the triangles and normals the mesh is painted with.
package final class PaintedNearness: Sendable {
    let rays: MeshRays
    let corners: [SIMD3<UInt32>]
    let points: [SIMD3<Double>]
    let normals: [SIMD3<Double>]
    /// A digest of the placed triangles and the normals they are painted with, so two readers of one surface set
    /// down alike are told equal without their points compared.
    package let digest: SurfaceDigest

    /// The surface `mesh` set down by `place`, a transform with no perspective: its points moved by it and its
    /// normals by the inverse transpose of its linear part, so a scaled place keeps them square to the surface.
    package init(_ mesh: SurfaceMesh, place: Transform3 = .identity) {
        let m = place.matrix
        let linear = simd_double3x3(SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z),
                                    SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z),
                                    SIMD3(m.columns.2.x, m.columns.2.y, m.columns.2.z))
        let normalMap = linear.inverse.transpose
        let move = SIMD3(m.columns.3.x, m.columns.3.y, m.columns.3.z)
        points = mesh.positions.map { linear * SIMD3<Double>($0) + move }
        normals = mesh.normals.map { n in
            let w = normalMap * SIMD3<Double>(n)
            let l = simd_length(w)
            return l > 0 ? w / l : .zero
        }
        var corners: [SIMD3<UInt32>] = []
        corners.reserveCapacity(mesh.indices.count / 3)
        var i = 0
        while i + 2 < mesh.indices.count {
            corners.append(SIMD3(mesh.indices[i], mesh.indices[i + 1], mesh.indices[i + 2]))
            i += 3
        }
        self.corners = corners
        let points = self.points
        rays = MeshRays(triangles: corners.map { (points[Int($0.x)], points[Int($0.y)], points[Int($0.z)]) })
        digest = SurfaceDigest(positions: points + normals, indices: mesh.indices)
    }

    /// The place on the surface nearest `p`, the normal painted there and its distance; nil for a surface with no
    /// triangles, or where nothing stands within `within`. The normal is the vertex normals blended by the place's
    /// barycentric weights; where they cancel, or the triangle has no area, the triangle's own facing or its
    /// nearest corner's normal stands in.
    package func nearest(to p: SIMD3<Double>, within: Double = .infinity) -> (point: SIMD3<Double>, normal: SIMD3<Double>, distance: Double)? {
        guard let hit = rays.nearest(to: p, within: within) else { return nil }
        let c = corners[hit.triangle]
        let ia = Int(c.x), ib = Int(c.y), ic = Int(c.z)
        let w = Self.weights(of: hit.point, points[ia], points[ib], points[ic])
        var n = normals[ia] * w.x + normals[ib] * w.y + normals[ic] * w.z
        var l = simd_length(n)
        if l < 1e-9 {
            n = simd_cross(points[ib] - points[ia], points[ic] - points[ia])
            l = simd_length(n)
        }
        if l < 1e-9 {
            let nearest = [ia, ib, ic].min { simd_distance(points[$0], hit.point) < simd_distance(points[$1], hit.point) }!
            return (hit.point, normals[nearest], hit.distance)
        }
        return (hit.point, n / l, hit.distance)
    }

    /// The barycentric weights of `q` in triangle `a`, `b`, `c`, each held to 0 and above and summing to 1; a
    /// triangle with no area gives its nearest corner whole.
    static func weights(of q: SIMD3<Double>, _ a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>) -> SIMD3<Double> {
        let v0 = b - a, v1 = c - a, v2 = q - a
        let d00 = simd_dot(v0, v0), d01 = simd_dot(v0, v1), d11 = simd_dot(v1, v1)
        let d20 = simd_dot(v2, v0), d21 = simd_dot(v2, v1)
        let den = d00 * d11 - d01 * d01
        guard den > 1e-18 * max(d00 * d11, 1e-300) else {
            let ds = [simd_distance(q, a), simd_distance(q, b), simd_distance(q, c)]
            let k = ds.firstIndex(of: ds.min()!)!
            return SIMD3(k == 0 ? 1 : 0, k == 1 ? 1 : 0, k == 2 ? 1 : 0)
        }
        let v = (d11 * d20 - d01 * d21) / den
        let w = (d00 * d21 - d01 * d20) / den
        var out = simd_max(SIMD3(1 - v - w, v, w), .zero)
        out /= out.x + out.y + out.z
        return out
    }
}
