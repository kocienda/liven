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
///
/// A surface made with a chart (`CageChart`) carries it as each vertex's `lay`: the chart's places smoothed by the cage
/// cut open along its seams (`CageChart.cut`), level by level as the surface is and placed on that cut cage's limit,
/// so a place on the surface has the same chart place at every level. A point a seam runs through is drawn once a side
/// of the seam as of a crease, each vertex with its side's chart place, and the seam creases nothing: its sides take the
/// one limit place and normal. The chart is the cage's at rest, so a surface whose points move keeps it.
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
    /// Each vertex's place on the chart the surface was made with, in px; nil for a surface made with none.
    public let lay: [SIMD2<Float>]?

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
            + fanOffsets.count * MemoryLayout<Int>.stride + fanPairs.count * 8 + (lay?.count ?? 0) * 8
    }

    /// The surface of a limit, its vertices and triangles laid out from its level's arrangement.
    public init(limit: CageLimit) {
        self.init(limit: limit, charted: nil)
    }

    /// The surface of a limit, and where given the chart it carries with the limit of the cage cut along the chart's
    /// seams to the same level.
    private init(limit: CageLimit, charted: (chart: CageChart, cut: CageLimit)?) {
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
        var lay: [SIMD2<Float>]?
        if let charted {
            (points, offsets, pairs, lay) = Self.charted(charted.chart, cut: charted.cut, in: a, corners: &corner,
                                                         points: points, offsets: offsets, pairs: pairs)
        }
        for f in a.faces.indices {
            let c = (0..<4).map { UInt32(corner[4 * f + $0]) }
            triangles += [c[0], c[1], c[2], c[0], c[2], c[3]]
        }
        self.limit = limit
        vertexPoints = points
        indices = triangles
        fanOffsets = offsets
        fanPairs = pairs
        self.lay = lay
    }

    /// The surface of an arrangement subdivided to `levels` levels, carrying `chart` where given, a chart of a cage of
    /// that arrangement.
    public init(subdividing arrangement: Cage.Arrangement, levels: Int, chart: CageChart? = nil) {
        let limit = CageLimit(subdividing: arrangement, levels: levels)
        self.init(limit: limit, charted: chart.map { ($0, CageLimit(subdividing: $0.cut(arrangement), levels: levels)) })
    }

    /// The vertices split again where the chart's cut cage parts a point's corners: one vertex for each pair of the
    /// vertex a corner took and its point of the cut cage at the level, each keeping its point and fan, with its place
    /// on the chart, the cut cage's limit applied to the chart's places. The cut cage's level faces are the cage's,
    /// in order and corner for corner, since cutting moves no face.
    private static func charted(_ chart: CageChart, cut: CageLimit, in a: Cage.Arrangement, corners: inout [Int32],
                                points: [Int32], offsets: [Int], pairs: [SIMD2<Int32>])
        -> (points: [Int32], offsets: [Int], pairs: [SIMD2<Int32>], lay: [SIMD2<Float>]) {
        let cutFaces = cut.map.arrangement.faces
        precondition(cutFaces.count == a.faces.count, "a cage cut along its seams has its faces at every level")
        let placed = cut.positions.applied(to: chart.places.map { Point3($0.x, $0.y, 0) })
        var made: [SIMD2<Int32>: Int32] = [:]
        var outPoints: [Int32] = [], outOffsets = [0], outPairs: [SIMD2<Int32>] = [], lay: [SIMD2<Float>] = []
        for (f, face) in a.faces.enumerated() {
            for i in face.indices {
                let old = corners[4 * f + i], c = Int32(cutFaces[f][i]), key = SIMD2(old, c)
                if let v = made[key] {
                    corners[4 * f + i] = v
                    continue
                }
                let v = Int32(outPoints.count)
                made[key] = v
                corners[4 * f + i] = v
                outPoints.append(points[Int(old)])
                outPairs += pairs[offsets[Int(old)]..<offsets[Int(old) + 1]]
                outOffsets.append(outPairs.count)
                let p = placed[Int(c)].vector
                lay.append(SIMD2<Float>(Float(p.x), Float(p.y)))
            }
        }
        return (outPoints, outOffsets, outPairs, lay)
    }

    /// The runs of a point's ring faces, by their places in the ring, between its crease edges: one run of every face
    /// where fewer than two crease edges cut a closed ring, else a run between each two. A border's two edges are the
    /// ring's ends and cut nothing more.
    static func sectors(_ p: Int, _ a: Cage.Arrangement) -> [[Int]] {
        sectors(p, a) { a.edgeCreased[$0] }
    }

    /// The runs of a point's ring faces between the edges `cut` names, by edge index: a crease for the surface's
    /// sectors, a seam for a chart's.
    static func sectors(_ p: Int, _ a: Cage.Arrangement, cutting cut: (Int) -> Bool) -> [[Int]] {
        let ring = a.rings[p], count = ring.faces.count
        // The edge to neighbor `i` lies between ring faces `i - 1` and `i`; on an open ring only the inner ones do.
        let inner = ring.isOpen ? Array(1..<ring.neighbors.count - 1) : Array(0..<ring.neighbors.count)
        let cuts = inner.filter { i in a.edge(p, ring.neighbors[i]).map(cut) ?? false }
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
        return SurfaceMesh(positions: positions, normals: normals, indices: indices, carried: shares.map(carried), lay: lay)
    }

    /// The surface at control points `points` and the shapes it moves between, each a change of every control point
    /// for one unit of its amount, baked through the limit's rows: since the limit's places and tangents are linear
    /// in the control points, a shape's change of each is the rows applied to the shape's changes. A vertex takes
    /// its normal as `mesh(for:shares:)` does, from the limit's two tangents or from a fan; a fan sum is quadratic
    /// in the points, and its change for a shape is its derivative along the shape, worked exactly.
    package func morph(base points: [Point3], shapes: [[SIMD3<Double>]], shares: [CarriedShare]? = nil) -> SurfaceMorph {
        precondition(shapes.allSatisfy { $0.count == limit.map.controlCount },
                     "a shape of a cage made for \(limit.map.controlCount) points moves each of them")
        let base = mesh(for: points, shares: shares)
        let place = limit.positions.applied(to: points).map(\.vector)
        let across = limit.tangents.across.applied(to: points).map(\.vector)
        let round = limit.tangents.round.applied(to: points).map(\.vector)
        let moved = shapes.map { shape -> (place: [SIMD3<Double>], across: [SIMD3<Double>], round: [SIMD3<Double>]) in
            let d = shape.map(Point3.init)
            return (limit.positions.applied(to: d).map(\.vector), limit.tangents.across.applied(to: d).map(\.vector),
                    limit.tangents.round.applied(to: d).map(\.vector))
        }
        let n = vertexPoints.count
        var restA = [SIMD3<Float>](repeating: .zero, count: n), restB = restA, fan = [Bool](repeating: false, count: n)
        var dPosition = [[SIMD3<Float>]](repeating: restA, count: shapes.count), dA = dPosition, dB = dPosition
        for (v, point) in vertexPoints.enumerated() {
            let p = Int(point)
            for s in shapes.indices { dPosition[s][v] = SIMD3<Float>(moved[s].place[p]) }
            let pairs: ArraySlice<SIMD2<Int32>>? = fanOffsets[v] != fanOffsets[v + 1]
                ? fanPairs[fanOffsets[v]..<fanOffsets[v + 1]]
                : limit.fanOffsets[p] != limit.fanOffsets[p + 1] ? limit.fanPairs[limit.fanOffsets[p]..<limit.fanOffsets[p + 1]] : nil
            // A fan of one face or two chained ones is one cross, `cross(a, b)` or `cross(a, b) + cross(b, c) =
            // cross(a − c, b)`, of spokes linear in the control points, so it blends exactly as two tangents do.
            var spokes: (a: [Int], b: [Int])?
            if let pairs, pairs.count == 1 {
                spokes = ([Int(pairs.first!.x)], [Int(pairs.first!.y)])
            } else if let pairs, pairs.count == 2, pairs.first!.y == pairs.last!.x {
                spokes = ([Int(pairs.first!.x), -Int(pairs.last!.y) - 1], [Int(pairs.first!.y)])
            }
            if let spokes {
                // A spoke named `-q - 1` is subtracted.
                func sum(_ names: [Int], _ at: [SIMD3<Double>]) -> SIMD3<Double> {
                    names.reduce(.zero) { $1 >= 0 ? $0 + at[$1] - at[p] : $0 - (at[-$1 - 1] - at[p]) }
                }
                let a = sum(spokes.a, place), b = sum(spokes.b, place)
                let ka = Self.unitScale(a), kb = Self.unitScale(b)
                restA[v] = SIMD3<Float>(ka * a)
                restB[v] = SIMD3<Float>(kb * b)
                for s in shapes.indices {
                    dA[s][v] = SIMD3<Float>(ka * sum(spokes.a, moved[s].place))
                    dB[s][v] = SIMD3<Float>(kb * sum(spokes.b, moved[s].place))
                }
            } else if let pairs {
                fan[v] = true
                var sum = SIMD3<Double>.zero
                var change = [SIMD3<Double>](repeating: .zero, count: shapes.count)
                for pair in pairs {
                    let x = Int(pair.x), y = Int(pair.y)
                    let u = place[x] - place[p], w = place[y] - place[p]
                    sum += simd_cross(u, w)
                    for s in shapes.indices {
                        let du = moved[s].place[x] - moved[s].place[p], dw = moved[s].place[y] - moved[s].place[p]
                        change[s] += simd_cross(du, w) + simd_cross(u, dw)
                    }
                }
                let k = Self.unitScale(sum)
                restA[v] = SIMD3<Float>(k * sum)
                for s in shapes.indices { dA[s][v] = SIMD3<Float>(k * change[s]) }
            } else {
                let ka = Self.unitScale(across[p]), kb = Self.unitScale(round[p])
                restA[v] = SIMD3<Float>(ka * across[p])
                restB[v] = SIMD3<Float>(kb * round[p])
                for s in shapes.indices {
                    dA[s][v] = SIMD3<Float>(ka * moved[s].across[p])
                    dB[s][v] = SIMD3<Float>(kb * moved[s].round[p])
                }
            }
        }
        return SurfaceMorph(base: base, restA: restA, restB: restB, fan: fan, dPosition: dPosition, dA: dA, dB: dB)
    }

    /// What scales a vector to unit length, 1 for a zero one: a vector and its changes scaled alike make the same
    /// normal, kept near unit length in `Float`.
    private static func unitScale(_ v: SIMD3<Double>) -> Double {
        let l = simd_length(v)
        return l > 0 ? 1 / l : 1
    }
}
