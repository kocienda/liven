import Foundation
import simd

/// How a surface bends at each vertex, worked out from its triangles: what wear reads to find what stands proud and
/// what lies hollow.
package enum SurfaceBend {
    /// Each vertex's signed mean curvature, in 1 over the length its positions are in: positive where the surface is
    /// convex, as a ball's outside is, negative where it is hollow, 0 where it is flat.
    ///
    /// Vertices that stand at one place, a crease's or a seam's twins, are read as one point with the mean of their
    /// normals, so a slab's edge bends as one edge rather than as two flat faces that never meet. Each edge from a
    /// point to a neighbor gives the curvature of the surface along that edge, the change of the normal along it
    /// over its length, `(n_a − n_b) · (p_a − p_b) / |p_a − p_b|²`, which is `1/r` on a ball of radius `r`; their
    /// mean over every edge about the point is its mean curvature.
    package static func worked(positions: [SIMD3<Float>], normals: [SIMD3<Float>], indices: [UInt32]) -> [Float] {
        let count = positions.count
        guard count > 0 else { return [] }
        // Each vertex's point: the first vertex standing at its place.
        var first: [SIMD3<UInt32>: Int32] = [:]
        first.reserveCapacity(count)
        var point = [Int32](repeating: 0, count: count)
        for k in 0 ..< count {
            let p = positions[k]
            let key = SIMD3<UInt32>((p.x + 0).bitPattern, (p.y + 0).bitPattern, (p.z + 0).bitPattern)
            if let at = first[key] {
                point[k] = at
            } else {
                first[key] = Int32(k)
                point[k] = Int32(k)
            }
        }
        // Each point's normal, the mean of its vertices'.
        var normal = [SIMD3<Float>](repeating: .zero, count: count)
        for k in 0 ..< count { normal[Int(point[k])] += normals[k] }
        for k in 0 ..< count where point[k] == Int32(k) {
            let n = normal[k], length = simd_length(n)
            normal[k] = length > 1e-12 ? n / length : .zero
        }
        // The curvature along every edge of every triangle, summed at both its points.
        var sum = [Float](repeating: 0, count: count), edges = [Float](repeating: 0, count: count)
        var t = 0
        while t + 2 < indices.count {
            let corners = (Int(indices[t]), Int(indices[t + 1]), Int(indices[t + 2]))
            for (i, j) in [(corners.0, corners.1), (corners.1, corners.2), (corners.2, corners.0)] {
                let a = Int(point[i]), b = Int(point[j])
                guard a != b else { continue }
                let d = positions[a] - positions[b], length2 = simd_length_squared(d)
                guard length2 > 1e-20 else { continue }
                let curve = simd_dot(normal[a] - normal[b], d) / length2
                sum[a] += curve
                sum[b] += curve
                edges[a] += 1
                edges[b] += 1
            }
            t += 3
        }
        var bend = [Float](repeating: 0, count: count)
        for k in 0 ..< count {
            let p = Int(point[k])
            bend[k] = edges[p] > 0 ? sum[p] / edges[p] : 0
        }
        return bend
    }
}

extension Loft {
    /// How many rings along and points round the table the surface's lay is read from has.
    static let layRows = 64
    static let layColumns = 96

    /// Where each address lies on the surface, in px of its own space: the length round its ring from the seam to
    /// the address's degrees, and the length down its column from the first ring to the address's share, each
    /// measured on the surface its rings alone give, so a relief raised over it moves no thread laid on it. Read from
    /// a table of the lengths at `layRows` rings by `layColumns` points round, cumulated, between which an address
    /// is blended, so a lofted surface's vertices are laid in one pass. A wall's vertices are laid at their rim's
    /// address, where their edge is.
    package func lays(_ addresses: [SIMD2<Float>]) -> [SIMD2<Float>] {
        guard !addresses.isEmpty else { return [] }
        let rows = Self.layRows, columns = Self.layColumns
        var points = [SIMD3<Double>](repeating: .zero, count: (rows + 1) * (columns + 1))
        for r in 0 ... rows {
            let along = Double(r) / Double(rows)
            for c in 0 ... columns {
                points[r * (columns + 1) + c] = ringedPosition(at: SurfaceAddress(along, 360 * Double(c) / Double(columns)))
            }
        }
        // The length round each ring from its seam, and down each column from the first ring.
        var round = [Double](repeating: 0, count: points.count), down = [Double](repeating: 0, count: points.count)
        for r in 0 ... rows {
            for c in 1 ... columns {
                let k = r * (columns + 1) + c
                round[k] = round[k - 1] + simd_distance(points[k], points[k - 1])
            }
        }
        for r in 1 ... rows {
            for c in 0 ... columns {
                let k = r * (columns + 1) + c
                down[k] = down[k - columns - 1] + simd_distance(points[k], points[k - columns - 1])
            }
        }
        return addresses.map { a in
            let u = min(max(Double(a.x), 0), 1) * Double(rows)
            var degrees = Double(a.y)
            if degrees < 0 || degrees > 360 {
                degrees = degrees.truncatingRemainder(dividingBy: 360)
                if degrees < 0 { degrees += 360 }
            }
            let v = degrees / 360 * Double(columns)
            let r = min(Int(u), rows - 1), c = min(Int(v), columns - 1)
            let fu = u - Double(r), fv = v - Double(c)
            func blend(_ table: [Double]) -> Double {
                let k = r * (columns + 1) + c
                let top = table[k] * (1 - fv) + table[k + 1] * fv
                let bottom = table[k + columns + 1] * (1 - fv) + table[k + columns + 2] * fv
                return top * (1 - fu) + bottom * fu
            }
            return SIMD2(Float(blend(round)), Float(blend(down)))
        }
    }
}
