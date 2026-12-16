import Foundation
import simd

/// A cage's limit surface given as a `SurfaceMesh`: each face of the limit's level drawn as two triangles between
/// its limit corners, each vertex with its limit normal, its address zero, since a cage has no `(along, around)`, and
/// its shares of the carriers its control points ride, carried through the same sums that place it.
///
/// A point on a crease is drawn once a side: the faces round it are cut at each crease edge into sectors, and each
/// sector has a vertex of its own at the one limit point, its normal read off that sector's fan alone, so a crease
/// is sharp in tone as it is in shape. A point with one sector, smooth, a dart or on a border, is one vertex. Which
/// vertex each face corner takes depends on the arrangement alone, so the indices are the same for any points.
public struct CageSurface: Sendable {
    /// The limit the surface is drawn from.
    public let limit: CageLimit
    /// Each vertex's limit point, by its index among the level's points; a point on a crease is named once a side.
    public let vertexPoints: [Int32]
    /// Three to a triangle, into the vertices: each face of the level split on its diagonal from corner 0 to corner 2,
    /// counter-clockwise seen from outside as the face is.
    public let indices: [UInt32]
    /// For a vertex of a point with more than one sector, the pairs of ring neighbors whose spokes make its sector's
    /// fan normal; empty for a vertex that takes the limit's own normal.
    private let fanOffsets: [Int]
    private let fanPairs: [SIMD2<Int32>]

    /// The bytes it keeps: the subdivision's rows, the limit's three sets of rows, its arrangement's faces and
    /// topology, and its own vertex and triangle tables.
    package var heldBytes: Int {
        func rows(_ r: CageMap.Rows) -> Int {
            r.offsets.count * MemoryLayout<Int>.stride + r.sources.count * (MemoryLayout<Int32>.stride + MemoryLayout<Double>.stride)
        }
        let a = limit.map.arrangement
        let corners = a.faces.reduce(0) { $0 + $1.count }
        // Each face's corners and edges, each edge's ends, faces and mark, and each ring's neighbors and faces.
        let arrangement = (2 * corners + 4 * a.edges.count + 2 * corners) * MemoryLayout<Int>.stride
        return rows(limit.map.rows) + rows(limit.positions) + rows(limit.tangents.across) + rows(limit.tangents.round)
            + arrangement + limit.fanPairs.count * 8 + vertexPoints.count * 4 + indices.count * 4
            + fanOffsets.count * MemoryLayout<Int>.stride + fanPairs.count * 8
    }

    /// The surface of a limit, its vertices and triangles laid out from its level's arrangement.
    public init(limit: CageLimit) {
        let a = limit.map.arrangement
        var corner = [Int32](repeating: -1, count: a.faces.count * 4)
        var points: [Int32] = [], offsets = [0], pairs: [SIMD2<Int32>] = []
        for p in 0..<a.pointCount {
            let ring = a.rings[p]
            guard !ring.faces.isEmpty else { continue }
            let sectors = Self.sectors(p, a)
            for sector in sectors {
                let v = Int32(points.count)
                points.append(Int32(p))
                for i in sector {
                    let f = ring.faces[i]
                    corner[4 * f + a.faces[f].firstIndex(of: p)!] = v
                    if sectors.count > 1 {
                        let m = ring.neighbors.count
                        pairs.append(SIMD2(Int32(ring.neighbors[i]), Int32(ring.neighbors[(i + 1) % m])))
                    }
                }
                offsets.append(pairs.count)
            }
        }
        var triangles: [UInt32] = []
        triangles.reserveCapacity(a.faces.count * 6)
        for f in a.faces.indices {
            let c = (0..<4).map { UInt32(corner[4 * f + $0]) }
            triangles += [c[0], c[1], c[2], c[0], c[2], c[3]]
        }
        self.limit = limit
        vertexPoints = points
        indices = triangles
        fanOffsets = offsets
        fanPairs = pairs
    }

    /// The surface of an arrangement subdivided to `levels` levels.
    public init(subdividing arrangement: Cage.Arrangement, levels: Int) {
        self.init(limit: CageLimit(subdividing: arrangement, levels: levels))
    }

    /// The runs of a point's ring faces, by their places in the ring, between its crease edges: one run of every face
    /// where fewer than two crease edges cut a closed ring, else a run between each two. A border's two edges are the
    /// ring's ends and cut nothing more.
    static func sectors(_ p: Int, _ a: Cage.Arrangement) -> [[Int]] {
        let ring = a.rings[p], count = ring.faces.count
        // The edge to neighbor `i` lies between ring faces `i - 1` and `i`; on an open ring only the inner ones do.
        let inner = ring.isOpen ? Array(1..<ring.neighbors.count - 1) : Array(0..<ring.neighbors.count)
        let cuts = inner.filter { i in a.edge(p, ring.neighbors[i]).map { a.edgeCreased[$0] } ?? false }
        if ring.isOpen {
            var runs: [[Int]] = [], run: [Int] = []
            for i in 0..<count {
                if cuts.contains(i), !run.isEmpty {
                    runs.append(run)
                    run = []
                }
                run.append(i)
            }
            return runs + [run]
        }
        guard cuts.count >= 2 else { return [Array(0..<count)] }
        return cuts.indices.map { k in
            let from = cuts[k], to = k + 1 < cuts.count ? cuts[k + 1] : cuts[0] + count
            return (from..<to).map { $0 % count }
        }
    }

    /// Each vertex's shares of the carriers, for control points each with its own `shares`: a level point's share of
    /// a carrier is the sum, over the control points its limit position reads, of each one's weight times its share of
    /// that carrier; the four largest are kept, ties to the lesser carrier, and divided by their sum where it is over 1.
    public func carried(_ shares: [CarriedShare]) -> [CarriedShare] {
        let rows = limit.positions
        precondition(shares.count == limit.map.controlCount,
                     "a cage surface made for \(limit.map.controlCount) points was given \(shares.count) shares")
        var byPoint = [CarriedShare](repeating: .none, count: rows.count)
        var sums = [Double](repeating: 0, count: 256), touched: [Int] = []
        for i in 0..<rows.count {
            for k in rows.offsets[i]..<rows.offsets[i + 1] {
                let w = rows.weights[k], c = shares[Int(rows.sources[k])]
                for slot in 0..<CarriedShare.most where c.share[slot] > 0 {
                    let carrier = Int(c.index[slot])
                    if sums[carrier] == 0 { touched.append(carrier) }
                    sums[carrier] += w * Double(c.share[slot])
                }
            }
            guard !touched.isEmpty else { continue }
            let top = touched.filter { sums[$0] > 0 }
                .sorted { sums[$0] != sums[$1] ? sums[$0] > sums[$1] : $0 < $1 }
                .prefix(CarriedShare.most)
            let total = top.reduce(0) { $0 + sums[$1] }
            let scale = total > 1 ? 1 / total : 1
            var out = CarriedShare.none
            for (slot, carrier) in top.enumerated() {
                out.share[slot] = Float(sums[carrier] * scale)
                out.index[slot] = UInt8(carrier)
            }
            byPoint[i] = out
            for carrier in touched { sums[carrier] = 0 }
            touched.removeAll(keepingCapacity: true)
        }
        return vertexPoints.map { byPoint[Int($0)] }
    }

    /// The surface for control points at `points`, with each control point's `shares` of the carriers where given.
    public func mesh(for points: [Point3], shares: [CarriedShare]? = nil) -> SurfaceMesh {
        let surface = limit.surface(for: points)
        var positions = [SIMD3<Float>](), normals = [SIMD3<Float>]()
        positions.reserveCapacity(vertexPoints.count)
        normals.reserveCapacity(vertexPoints.count)
        for (v, point) in vertexPoints.enumerated() {
            let p = Int(point), place = surface.positions[p]
            positions.append(SIMD3<Float>(place.vector))
            var normal = surface.normals[p]
            if fanOffsets[v] != fanOffsets[v + 1] {
                var n = SIMD3<Double>.zero
                for k in fanOffsets[v]..<fanOffsets[v + 1] {
                    let pair = fanPairs[k]
                    n += simd_cross(surface.positions[Int(pair.x)].vector - place.vector,
                                    surface.positions[Int(pair.y)].vector - place.vector)
                }
                normal = Direction3(n).unit ?? .zero
            }
            normals.append(SIMD3<Float>(normal.vector))
        }
        return SurfaceMesh(positions: positions, normals: normals, indices: indices, carried: shares.map(carried))
    }
}
