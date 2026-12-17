import Accelerate
import Foundation
import simd

/// A cage's chart: its surface laid flat, in px of the surface's own lengths, two numbers a place, which patterns laid
/// on the surface and art placed on it both read.
///
/// The chart is worked from the control cage, cut along the edges the author marks as seams, by a least-squares
/// conformal flattening (Lévy et al., 2002): each face's angles kept as nearly as the whole allows, solved with
/// Accelerate's sparse QR. A face of more than three corners is weighed as every fan of triangles round it at once, so
/// no diagonal is preferred. Each piece the seams leave, an island, must be one piece with no hole, or it cannot be
/// laid flat; one that is not is refused, naming where a seam is needed.
///
/// A point may be pinned to a place of its own. An island with two pins or more is laid with them held where they are
/// written, at the scale they give; one with fewer is laid by two points of its own, scaled so its area on the chart is
/// its area on the surface, and moved so its one pin holds or, with none, set beside the islands laid before it.
///
/// A point a seam runs through has a place a side, a chart vertex for each run of its faces between seam edges, as a
/// crease's point has a vertex a side in `CageSurface`. Its faces run counter-clockwise on the chart with y up, as they
/// do seen from the surface's outside.
public struct CageChart: Hashable, Sendable {
    /// Each chart vertex's place, in px.
    public let places: [SIMD2<Double>]
    /// Each chart vertex's control point.
    public let vertexPoints: [Int]
    /// Each face's corners' chart vertices, in the face's own order.
    public let faceCorners: [[Int]]
    /// Each control point's chart vertices: one for a point off every seam, one a side for a point a seam runs
    /// through, none for a point no face names.
    public let pointVertices: [[Int]]
    /// The edges the chart is cut along, in order.
    public let seams: [Cage.Edge]

    /// The hash of everything above, worked once, so a surface keyed by its chart hashes no places in a frame.
    private let hashed: Int

    public func hash(into hasher: inout Hasher) { hasher.combine(hashed) }

    /// The space left between two islands laid with no pin, in px.
    public static let islandGap = 16.0

    /// The share by which a chart's lengths may stray from its cage's (`lengthStray`) before `liven check` notes it: a
    /// weave or a mark laid past it is drawn wider or narrower than written where the surface curves both ways. Set on
    /// the denim sleeve's first unfolding, a barrel twelve points round that strays 0.21 on its control cage and whose
    /// drawn lay runs from 0.91 to 1.25 of its surface's lengths. A note and never a refusal, since a stretched chart
    /// draws everything it lays.
    public static let strayNoted = 0.3

    /// A point's one place on the chart; nil for a point a seam runs through, which has a place a side, or one no face
    /// names.
    public func place(ofPoint p: Int) -> SIMD2<Double>? {
        pointVertices[p].count == 1 ? places[pointVertices[p][0]] : nil
    }

    /// Whether `q` falls on a face of the chart, inside one face's corners as they stand on it.
    public func holds(_ q: SIMD2<Double>) -> Bool {
        faceCorners.contains { corners in
            var inside = false
            var j = corners.count - 1
            for i in corners.indices {
                let a = places[corners[i]], b = places[corners[j]]
                if (a.y > q.y) != (b.y > q.y), q.x < (b.x - a.x) * (q.y - a.y) / (b.y - a.y) + a.x { inside.toggle() }
                j = i
            }
            return inside
        }
    }

    /// How far the chart strays from the surface's lengths: the largest share by which a face's edge on the chart is
    /// longer or shorter than the same edge between `points`.
    public func lengthStray(over points: [Point3]) -> Double {
        var worst = 0.0
        for corners in faceCorners {
            for k in corners.indices {
                let a = corners[k], b = corners[(k + 1) % corners.count]
                let surface = points[vertexPoints[a]].distance(to: points[vertexPoints[b]])
                guard surface > 0 else { continue }
                worst = max(worst, abs(simd_distance(places[a], places[b]) / surface - 1))
            }
        }
        return worst
    }

    /// The cage the chart was made from cut open along its seams, `arrangement` its arrangement: a point for each
    /// chart vertex, its faces in the cage's order with each corner its chart vertex, so a seam is two borders, and
    /// each crease no seam runs along kept between the chart vertices its faces give its ends. Smoothed, it takes a
    /// seam's two sides apart by the border's rule, which is the crease's, so the chart is carried to any level as the
    /// surface is. A chart vertex where a seam does anything but run on through a smooth point, where it ends, meets the
    /// cage's border or a crease or meets another seam, has its two border edges at an angle on the chart, and is held
    /// as a corner: smoothed as a border point it would be drawn in toward the island and each side of the seam by its
    /// own way, so the two sides of one place would stand apart by more than the seam parts them.
    public func cut(_ arrangement: Cage.Arrangement) -> Cage.Arrangement {
        let seamed = Set(seams)
        var creases: [Cage.Edge] = []
        for (f, face) in arrangement.faces.enumerated() {
            for k in face.indices {
                let p = face[k], q = face[(k + 1) % face.count]
                guard let e = arrangement.edge(p, q), arrangement.edgeCreased[e], !seamed.contains(Cage.Edge(p, q)) else { continue }
                creases.append(Cage.Edge(faceCorners[f][k], faceCorners[f][(k + 1) % face.count]))
            }
        }
        var corners: [Int] = []
        for (p, vertices) in pointVertices.enumerated() where !vertices.isEmpty {
            let ring = arrangement.rings[p]
            var seamsHere = 0, sharpHere = 0
            for q in ring.neighbors {
                guard let e = arrangement.edge(p, q) else { continue }
                if seamed.contains(Cage.Edge(p, q)) {
                    seamsHere += 1
                } else if arrangement.isBorder(e) || arrangement.edgeCreased[e] {
                    sharpHere += 1
                }
            }
            guard seamsHere > 0, !(seamsHere == 2 && sharpHere == 0) else { continue }
            corners += vertices
        }
        do {
            return try Cage.Arrangement(pointCount: places.count, faces: faceCorners, creases: creases, corners: corners)
        } catch {
            preconditionFailure("a cage cut along its seams is arranged as the cage is: \(error)")
        }
    }

    /// The chart of `cage` cut along `seams`, with the points `pins` names held at their places. `naming` says a point
    /// in a refusal.
    public init(unfolding cage: Cage, seams: [Cage.Edge] = [], pins: [Int: SIMD2<Double>] = [:],
                naming: (Int) -> String = { "point \($0)" }) throws {
        let a = cage.arrangement
        let cut = try Cut(a, seams: seams, naming: naming)
        var places = [SIMD2<Double>](repeating: .zero, count: cut.vertexPoints.count)
        var pinned: [Int: SIMD2<Double>] = [:]
        for (p, place) in pins.sorted(by: { $0.key < $1.key }) {
            guard p >= 0, p < a.pointCount else {
                throw LivenError("a cage's chart pins \(naming(p)), and the cage has points 0 to \(a.pointCount - 1)")
            }
            switch cut.pointVertices[p].count {
            case 0: throw LivenError("a cage's chart pins \(naming(p)), which no face names")
            case 1: pinned[cut.pointVertices[p][0]] = place
            default:
                throw LivenError("a cage's chart pins \(naming(p)), which a seam runs through, so it has a place a side; pin a point off the seams")
            }
        }
        var offset = 0.0
        for island in cut.islands(a) {
            try island.checkFlat(cut, a, naming: naming)
            let laid = try island.laid(cut, cage.points, pins: pinned)
            for (v, place) in laid.places { places[v] = place }
            guard laid.free else { continue }
            let (low, high) = Self.box(laid.places.values)
            for (v, place) in laid.places { places[v] = place - low + SIMD2(offset, 0) }
            offset += high.x - low.x + Self.islandGap
        }
        self.places = places
        vertexPoints = cut.vertexPoints
        faceCorners = cut.faceCorners
        pointVertices = cut.pointVertices
        self.seams = Array(Set(seams)).sorted()
        var hasher = Hasher()
        hasher.combine(places)
        hasher.combine(faceCorners)
        hasher.combine(self.seams)
        hashed = hasher.finalize()
    }

    private static func box(_ places: Dictionary<Int, SIMD2<Double>>.Values) -> (SIMD2<Double>, SIMD2<Double>) {
        places.reduce((SIMD2(repeating: Double.infinity), SIMD2(repeating: -Double.infinity))) {
            (simd_min($0.0, $1), simd_max($0.1, $1))
        }
    }
}

extension CageChart {
    /// The cage cut along its seams: each point split into a chart vertex a run of its faces between seam edges.
    struct Cut {
        let seamEdges: Set<Int>
        let vertexPoints: [Int]
        let faceCorners: [[Int]]
        let pointVertices: [[Int]]

        init(_ a: Cage.Arrangement, seams: [Cage.Edge], naming: (Int) -> String) throws {
            var edges = Set<Int>()
            for seam in seams {
                guard let e = a.edge(seam.a, seam.b) else {
                    throw LivenError("a cage's seam from \(naming(seam.a)) to \(naming(seam.b)) is no edge of its faces")
                }
                edges.insert(e)
            }
            var points: [Int] = [], byPoint = [[Int]](repeating: [], count: a.pointCount)
            var corners = a.faces.map { [Int](repeating: -1, count: $0.count) }
            for p in 0..<a.pointCount where !a.rings[p].faces.isEmpty {
                let ring = a.rings[p]
                for sector in CageSurface.sectors(p, a, cutting: edges.contains) {
                    let v = points.count
                    points.append(p)
                    byPoint[p].append(v)
                    for i in sector {
                        let f = ring.faces[i]
                        corners[f][a.faces[f].firstIndex(of: p)!] = v
                    }
                }
            }
            seamEdges = edges
            vertexPoints = points
            faceCorners = corners
            pointVertices = byPoint
        }

        /// Whether an edge, by index, joins its two faces on the chart: an inner edge no seam runs along.
        func joins(_ e: Int, _ a: Cage.Arrangement) -> Bool { a.edgeFaces[e].count == 2 && !seamEdges.contains(e) }

        /// The pieces the seams leave, each the faces joined across edges no seam runs along, in order of their first
        /// face.
        func islands(_ a: Cage.Arrangement) -> [Island] {
            var parent = Array(a.faces.indices)
            func root(_ f: Int) -> Int {
                var f = f
                while parent[f] != f { parent[f] = parent[parent[f]]; f = parent[f] }
                return f
            }
            for e in a.edges.indices where joins(e, a) {
                let r = root(a.edgeFaces[e][0]), s = root(a.edgeFaces[e][1])
                if r != s { parent[max(r, s)] = min(r, s) }
            }
            var byRoot: [Int: [Int]] = [:], order: [Int] = []
            for f in a.faces.indices {
                let r = root(f)
                if byRoot[r] == nil { order.append(r) }
                byRoot[r, default: []].append(f)
            }
            return order.map { Island(faces: byRoot[$0]!) }
        }
    }

    /// One piece of the cut cage, by its faces.
    struct Island {
        let faces: [Int]

        /// The island's chart vertices, in order.
        func vertices(_ cut: Cut) -> [Int] { Array(Set(faces.flatMap { cut.faceCorners[$0] })).sorted() }

        /// Refuses an island that is not one piece with no hole, the only shape that lies flat: closed, round a hole,
        /// or with a handle. Its Euler characteristic, vertices less edges plus faces on the cut cage, is 1 for such a
        /// piece alone.
        func checkFlat(_ cut: Cut, _ a: Cage.Arrangement, naming: (Int) -> String) throws {
            var edgeCount = 0, borders: [(Int, Int)] = []
            var counted = Set<Int>()
            for f in faces {
                for (k, e) in a.faceEdges[f].enumerated() {
                    if cut.joins(e, a) {
                        if counted.insert(e).inserted { edgeCount += 1 }
                    } else {
                        edgeCount += 1
                        let corners = cut.faceCorners[f]
                        borders.append((corners[k], corners[(k + 1) % corners.count]))
                    }
                }
            }
            let euler = vertices(cut).count - edgeCount + faces.count
            guard euler != 1 else { return }
            let loops = Self.loops(borders)
            let first = faces.flatMap { a.faces[$0] }.min()!
            let around = "the faces round \(naming(first))"
            if loops.isEmpty {
                let b = a.rings[first].neighbors[0]
                let c = a.rings[b].neighbors.first { $0 != first } ?? first
                throw LivenError("a cage's chart cannot lay \(around) flat, since they close on themselves: mark a run of at least two edges as `seams`, such as from \(naming(first)) to \(naming(b)) to \(naming(c))")
            }
            if euler == 2 - loops.count {
                let from = loops[0].map { cut.vertexPoints[$0] }.min()!, to = loops[1].map { cut.vertexPoints[$0] }.min()!
                throw LivenError("a cage's chart cannot lay \(around) flat, since they go round a hole: mark a run of edges as `seams` from one border to another, such as from \(naming(from)) to \(naming(to))")
            }
            throw LivenError("a cage's chart cannot lay \(around) flat, since they are not one piece with no hole: mark `seams` that cut them into such pieces")
        }

        /// The border's loops, each its chart vertices, joined by the border edges between them.
        static func loops(_ borders: [(Int, Int)]) -> [[Int]] {
            var parent: [Int: Int] = [:]
            func root(_ v: Int) -> Int {
                var v = v
                while let p = parent[v], p != v { v = p }
                return v
            }
            for (p, q) in borders {
                if parent[p] == nil { parent[p] = p }
                if parent[q] == nil { parent[q] = q }
                let r = root(p), s = root(q)
                if r != s { parent[max(r, s)] = min(r, s) }
            }
            var byRoot: [Int: [Int]] = [:]
            for v in parent.keys.sorted() { byRoot[root(v), default: []].append(v) }
            return byRoot.keys.sorted().map { byRoot[$0]! }
        }

        /// The island laid flat: its vertices' places, and whether it was laid with no pin, free to be set beside the
        /// others.
        func laid(_ cut: Cut, _ points: [Point3], pins: [Int: SIMD2<Double>]) throws
            -> (places: [Int: SIMD2<Double>], free: Bool) {
            let vertices = vertices(cut)
            let own = vertices.filter { pins[$0] != nil }
            let triangles = Triangle.all(of: faces, cut, points)
            if own.count >= 2 {
                return (try Self.solve(vertices, triangles, fixed: Dictionary(uniqueKeysWithValues: own.map { ($0, pins[$0]!) })), false)
            }
            // Laid by its two points farthest apart, then scaled to its area on the surface.
            let at = { (v: Int) in points[cut.vertexPoints[v]] }
            let start = vertices.max { at($0).distance(to: at(vertices[0])) < at($1).distance(to: at(vertices[0])) }!
            let end = vertices.max { at($0).distance(to: at(start)) < at($1).distance(to: at(start)) }!
            var places = try Self.solve(vertices, triangles, fixed: [start: .zero, end: SIMD2(at(start).distance(to: at(end)), 0)])
            let chartArea = triangles.reduce(0) { sum, t in
                let p = places[t.corners[0]]!, q = places[t.corners[1]]!, r = places[t.corners[2]]!
                let e = q - p, f = r - p
                return sum + t.weight * (e.x * f.y - e.y * f.x) / 2
            }
            let surfaceArea = triangles.reduce(0) { $0 + $1.weight * $1.area }
            guard chartArea > 0, surfaceArea > 0 else {
                throw LivenError("a cage's chart cannot lay the faces round point \(cut.vertexPoints[start]) flat: they have no area")
            }
            let scale = (surfaceArea / chartArea).squareRoot()
            for v in vertices { places[v] = places[v]! * scale }
            guard let pin = own.first else { return (places, true) }
            let shift = pins[pin]! - places[pin]!
            for v in vertices { places[v] = places[v]! + shift }
            return (places, false)
        }

        /// The least-squares conformal places of `vertices` with `fixed` held, by Accelerate's sparse QR.
        static func solve(_ vertices: [Int], _ triangles: [Triangle], fixed: [Int: SIMD2<Double>]) throws
            -> [Int: SIMD2<Double>] {
            let free = vertices.filter { fixed[$0] == nil }
            var column: [Int: Int] = [:]
            for (i, v) in free.enumerated() { column[v] = i }
            var places = fixed
            guard !free.isEmpty else { return places }
            var rows: [Int32] = [], columns: [Int32] = [], values: [Double] = [], rhs: [Double] = []
            for t in triangles {
                let re = Int32(rhs.count), im = re + 1
                var b = SIMD2<Double>.zero
                for j in 0..<3 {
                    let w = t.coefficients[j], v = t.corners[j]
                    if let i = column[v] {
                        rows += [re, re, im, im]
                        columns += [Int32(i), Int32(free.count + i), Int32(i), Int32(free.count + i)]
                        values += [w.x, -w.y, w.y, w.x]
                    } else {
                        let u = fixed[v]!
                        b -= SIMD2(w.x * u.x - w.y * u.y, w.y * u.x + w.x * u.y)
                    }
                }
                rhs += [b.x, b.y]
            }
            let x = try leastSquares(rowCount: rhs.count, columnCount: 2 * free.count, rows: rows, columns: columns,
                                     values: values, rhs: rhs)
            for (i, v) in free.enumerated() { places[v] = SIMD2(x[i], x[free.count + i]) }
            return places
        }

        /// The `x` that makes `A x` nearest `rhs` for the sparse `A` given by its entries.
        static func leastSquares(rowCount: Int, columnCount: Int, rows: [Int32], columns: [Int32], values: [Double],
                                 rhs: [Double]) throws -> [Double] {
            guard rowCount >= columnCount else {
                throw LivenError("a cage's chart has too few faces to lay its points by: \(rowCount / 2) triangles for \(columnCount / 2) points")
            }
            let matrix = SparseConvertFromCoordinate(Int32(rowCount), Int32(columnCount), values.count, 1,
                                                     SparseAttributes_t(), rows, columns, values)
            defer { SparseCleanup(matrix) }
            let factor = SparseFactor(SparseFactorizationQR, matrix)
            defer { SparseCleanup(factor) }
            guard factor.status == SparseStatusOK else {
                throw LivenError("a cage's chart could not be solved: its faces leave its points' places undecided")
            }
            var b = rhs, x = [Double](repeating: 0, count: columnCount)
            b.withUnsafeMutableBufferPointer { bp in
                x.withUnsafeMutableBufferPointer { xp in
                    SparseSolve(factor, DenseVector_Double(count: Int32(rowCount), data: bp.baseAddress!),
                                DenseVector_Double(count: Int32(columnCount), data: xp.baseAddress!))
                }
            }
            guard x.allSatisfy(\.isFinite) else {
                throw LivenError("a cage's chart could not be solved: its places came out undefined")
            }
            return x
        }
    }

    /// One triangle of a face, by chart vertex, with its weight and the coefficients that measure how far its places
    /// on the chart are from a turned and scaled copy of it on the surface.
    struct Triangle {
        let corners: [Int]
        let weight: Double
        let area: Double
        /// Each corner's coefficient, times the square root of the weight over twice the area.
        let coefficients: [SIMD2<Double>]

        /// Every fan of triangles round each face, each weighed by one over its face's corner count, so a triangle
        /// face is itself and a quad is both its diagonals at half weight.
        static func all(of faces: [Int], _ cut: Cut, _ points: [Point3]) -> [Triangle] {
            var triangles: [Triangle] = []
            for f in faces {
                let corners = cut.faceCorners[f], n = corners.count
                let apexes = n == 3 ? [0] : Array(0..<n), weight = 1 / Double(apexes.count)
                for apex in apexes {
                    for k in 1..<n - 1 {
                        let c = [corners[apex], corners[(apex + k) % n], corners[(apex + k + 1) % n]]
                        if let t = Triangle(c, weight: weight, at: c.map { points[cut.vertexPoints[$0]].vector }) {
                            triangles.append(t)
                        }
                    }
                }
            }
            return triangles
        }

        /// A triangle laid in its own plane, nil where it has no area.
        init?(_ corners: [Int], weight: Double, at p: [SIMD3<Double>]) {
            let e = p[1] - p[0], f = p[2] - p[0], normal = simd_cross(e, f)
            let area = simd_length(normal) / 2
            guard area > 1e-12 else { return nil }
            let x = simd_normalize(e), y = simd_cross(simd_normalize(normal), x)
            let z = [SIMD2<Double>.zero, SIMD2(simd_length(e), 0), SIMD2(simd_dot(f, x), simd_dot(f, y))]
            let scale = (weight / (2 * area)).squareRoot()
            self.corners = corners
            self.weight = weight
            self.area = area
            coefficients = (0..<3).map { j in (z[(j + 2) % 3] - z[(j + 1) % 3]) * scale }
        }
    }
}
