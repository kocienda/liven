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

    /// `triangles`, three points each in the art's px with y down, about `address` on `loft`: every triangle cut
    /// into the same even grid of smaller ones, so two triangles that share an edge cut it at the same points, until
    /// no edge is longer than `maxEdge`; each corner `q` then stands at the address `q.x` px around and `q.y` px
    /// down from `address`, read by the surface's own lengths per degree and per share there, and `lift` off it.
    package static func lift(triangles: [SIMD2<Float>], loft: Loft, at address: SurfaceAddress, lift: Double = SurfaceArt.lift, maxEdge: Double) -> SurfaceMesh {
        let ways = loft.tangents(at: address)
        let perDegree = max(ways.perDegree, 1e-9), perShare = max(ways.perShare, 1e-9)
        var longest: Float = 0
        var k = 0
        while k + 2 < triangles.count {
            let a = triangles[k], b = triangles[k + 1], c = triangles[k + 2]
            longest = max(longest, simd_distance(a, b), simd_distance(b, c), simd_distance(c, a))
            k += 3
        }
        let cuts = maxEdge > 0 ? min(mostCuts, max(1, Int((Double(longest) / maxEdge).rounded(.up)))) : 1
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], indices: [UInt32] = []
        func corner(_ q: SIMD2<Float>) -> UInt32 {
            let along = min(max(address.along - Double(q.y) / perShare, 0), 1)
            let at = SurfaceAddress(along, address.around + Double(q.x) / perDegree)
            let normal = loft.normal(at: at).vector
            positions.append(SIMD3<Float>(loft.point(at: at).vector + normal * lift))
            normals.append(SIMD3<Float>(normal))
            return UInt32(positions.count - 1)
        }
        k = 0
        while k + 2 < triangles.count {
            let a = triangles[k], b = triangles[k + 1], c = triangles[k + 2]
            k += 3
            // The grid's corners, row `i` from `a` toward `b` and `j` across toward `c`, i + j ≤ cuts.
            var row: [[UInt32]] = []
            for i in 0 ... cuts {
                var line: [UInt32] = []
                for j in 0 ... (cuts - i) {
                    let u = Float(i) / Float(cuts), v = Float(j) / Float(cuts)
                    line.append(corner(a + (b - a) * u + (c - a) * v))
                }
                row.append(line)
            }
            for i in 0 ..< cuts {
                for j in 0 ..< (cuts - i) {
                    indices += [row[i][j], row[i + 1][j], row[i][j + 1]]
                    if j + 1 < cuts - i { indices += [row[i + 1][j], row[i + 1][j + 1], row[i][j + 1]] }
                }
            }
        }
        return SurfaceMesh(positions: positions, normals: normals, indices: indices)
    }
}
