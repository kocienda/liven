import Foundation
import simd

/// A cage's Catmull-Clark subdivision to a level, kept as a linear map: each output point a fixed weighted sum of the
/// cage's control points, with the arrangement of the output's faces. It is worked once for an arrangement and a level,
/// and a cage whose points move is subdivided again by applying it (`applied(to:)`), with no arrangement work.
///
/// A level makes a point of every control point, every edge and every face, and splits a face of `k` corners into `k`
/// four-cornered faces, so every face past the first level has four. The rules:
///
/// - A face point is the mean of its face's corners.
/// - An edge point on a smooth inner edge is the mean of its two ends and its two faces' points; on a border or a
///   crease, the edge's middle.
/// - A vertex point by the number of sharp edges at it, a border edge or a crease: none or one (a dart), the smooth
///   rule, `(n − 2)/n` of itself and `1/n²` of each neighbor and each face point round it; two, the crease rule, `3/4`
///   of itself and `1/8` of each sharp edge's other end, which makes a border or a crease a cubic B-spline curve of its
///   own points alone; three or more, a corner, which stays where it is.
///
/// A crease edge's two halves are creases at the next level, so a crease stays sharp at every level.
public struct CageMap: Sendable {
    /// The control points the map reads.
    public let controlCount: Int
    /// The levels of subdivision it makes.
    public let levels: Int
    /// The output's faces and creases, over its points.
    public let arrangement: Cage.Arrangement
    /// The output points' rows.
    package let rows: Rows

    /// How many output points it gives.
    public var count: Int { rows.count }

    /// The subdivision of an arrangement to `levels` levels, 0 giving the control points as they are.
    public init(subdividing arrangement: Cage.Arrangement, levels: Int) {
        precondition(levels >= 0, "a cage is subdivided 0 or more levels")
        var total = Rows.identity(arrangement.pointCount)
        var current = arrangement
        for _ in 0..<levels {
            let step = Self.step(current)
            total = step.rows.composed(after: total, controlCount: arrangement.pointCount)
            current = step.arrangement
        }
        controlCount = arrangement.pointCount
        self.levels = levels
        self.arrangement = current
        rows = total
    }

    /// Output point `i` as its control points and their weights, the points in increasing order.
    public func row(_ i: Int) -> [(point: Int, weight: Double)] {
        (rows.offsets[i]..<rows.offsets[i + 1]).map { (Int(rows.sources[$0]), rows.weights[$0]) }
    }

    /// The output points for control points standing at `points`, as many as the map reads.
    public func applied(to points: [Point3]) -> [Point3] {
        precondition(points.count == controlCount, "a cage map made for \(controlCount) points was given \(points.count)")
        return rows.applied(to: points)
    }

    /// The cage subdivided level by level, each level's rules applied to the points the level before gave, with no
    /// map kept. It gives what `CageMap(subdividing:levels:)` applied to the cage's points gives.
    public static func subdivided(_ cage: Cage, levels: Int) -> Cage {
        var points = cage.points, current = cage.arrangement
        for _ in 0..<levels {
            let step = step(current)
            points = step.rows.applied(to: points)
            current = step.arrangement
        }
        return Self.made(points: points, arrangement: current)
    }

    // MARK: One level

    /// One level's rows over the level before's points, and the arrangement it gives.
    private static func step(_ a: Cage.Arrangement) -> (rows: Rows, arrangement: Cage.Arrangement) {
        var rows = Rows.Builder()
        for p in 0..<a.pointCount { vertexRow(p, a, into: &rows) }
        for e in a.edges.indices { edgeRow(e, a, into: &rows) }
        for face in a.faces { rows.add(face.map { ($0, 1 / Double(face.count)) }) }
        return (rows.rows, next(a))
    }

    /// A face point's weights, for the rules that read one.
    private static func facePoint(_ f: Int, _ a: Cage.Arrangement, times k: Double) -> [(Int, Double)] {
        let face = a.faces[f]
        return face.map { ($0, k / Double(face.count)) }
    }

    /// Whether an edge, by index, is sharp: a border or a crease.
    private static func sharp(_ e: Int, _ a: Cage.Arrangement) -> Bool { a.isBorder(e) || a.edgeCreased[e] }

    private static func edgeRow(_ e: Int, _ a: Cage.Arrangement, into rows: inout Rows.Builder) {
        let edge = a.edges[e]
        guard !sharp(e, a) else {
            rows.add([(edge.a, 0.5), (edge.b, 0.5)])
            return
        }
        var terms = [(edge.a, 0.25), (edge.b, 0.25)]
        for f in a.edgeFaces[e] { terms += facePoint(f, a, times: 0.25) }
        rows.add(terms)
    }

    private static func vertexRow(_ p: Int, _ a: Cage.Arrangement, into rows: inout Rows.Builder) {
        let ring = a.rings[p]
        let sharpEnds = ring.neighbors.filter { q in a.edge(p, q).map { sharp($0, a) } ?? false }
        if ring.neighbors.isEmpty || sharpEnds.count > 2 || a.cornered[p] {
            rows.add([(p, 1)])
        } else if sharpEnds.count == 2 {
            rows.add([(p, 0.75), (sharpEnds[0], 0.125), (sharpEnds[1], 0.125)])
        } else {
            // A closed ring: an open one has its two border edges at least.
            let n = Double(ring.neighbors.count)
            var terms = [(p, (n - 2) / n)]
            for q in ring.neighbors { terms.append((q, 1 / (n * n))) }
            for f in ring.faces { terms += facePoint(f, a, times: 1 / (n * n)) }
            rows.add(terms)
        }
    }

    /// The next level's arrangement: its points the vertex points, then the edge points, then the face points; each
    /// face of `k` corners split into `k` faces running the same way round, and each crease's two halves creases.
    private static func next(_ a: Cage.Arrangement) -> Cage.Arrangement {
        let n = a.pointCount, edges = a.edges.count
        var faces: [[Int]] = []
        faces.reserveCapacity(a.faces.reduce(0) { $0 + $1.count })
        for (f, face) in a.faces.enumerated() {
            let k = face.count, own = a.faceEdges[f]
            for i in 0..<k { faces.append([face[i], n + own[i], n + edges + f, n + own[(i + k - 1) % k]]) }
        }
        var creases: [Cage.Edge] = []
        for (e, edge) in a.edges.enumerated() where a.edgeCreased[e] {
            creases += [Cage.Edge(edge.a, n + e), Cage.Edge(n + e, edge.b)]
        }
        do {
            // A point's vertex point keeps its index, so a corner is the same point at the next level.
            return try Cage.Arrangement(pointCount: n + edges + a.faces.count, faces: faces, creases: creases, corners: a.corners)
        } catch {
            preconditionFailure("a subdivided cage is arranged as its cage is: \(error)")
        }
    }

    private static func made(points: [Point3], arrangement: Cage.Arrangement) -> Cage {
        do {
            return try Cage(points: points, arrangement: arrangement)
        } catch {
            preconditionFailure("a subdivision gives a point for every point its arrangement names: \(error)")
        }
    }

    // MARK: Rows

    /// Sparse rows: row `i` reads `sources[offsets[i]..<offsets[i + 1]]` at those `weights`, its sources increasing.
    package struct Rows: Sendable {
        package var offsets: [Int] = [0]
        package var sources: [Int32] = []
        package var weights: [Double] = []

        package var count: Int { offsets.count - 1 }

        static func identity(_ n: Int) -> Rows {
            Rows(offsets: Array(0...n), sources: (0..<n).map(Int32.init), weights: [Double](repeating: 1, count: n))
        }

        func applied(to points: [Point3]) -> [Point3] {
            (0..<count).map { i in
                var sum = SIMD3<Double>.zero
                for k in offsets[i]..<offsets[i + 1] { sum += weights[k] * points[Int(sources[k])].vector }
                return Point3(sum)
            }
        }

        /// These rows read over the points `inner` gives: each row's weights carried through `inner`'s rows to the
        /// control points `inner` reads.
        func composed(after inner: Rows, controlCount: Int) -> Rows {
            var out = Rows()
            out.offsets.reserveCapacity(count + 1)
            var scratch = [Double](repeating: 0, count: controlCount)
            var marked = [Bool](repeating: false, count: controlCount)
            var touched: [Int32] = []
            for i in 0..<count {
                for k in offsets[i]..<offsets[i + 1] {
                    let w = weights[k], s = Int(sources[k])
                    for m in inner.offsets[s]..<inner.offsets[s + 1] {
                        let c = Int(inner.sources[m])
                        if !marked[c] {
                            marked[c] = true
                            touched.append(inner.sources[m])
                        }
                        scratch[c] += w * inner.weights[m]
                    }
                }
                touched.sort()
                for c in touched {
                    let w = scratch[Int(c)]
                    scratch[Int(c)] = 0
                    marked[Int(c)] = false
                    if w != 0 {
                        out.sources.append(c)
                        out.weights.append(w)
                    }
                }
                touched.removeAll(keepingCapacity: true)
                out.offsets.append(out.sources.count)
            }
            return out
        }

        /// Rows added one at a time, a row's repeated sources summed.
        struct Builder {
            var rows = Rows()

            mutating func add(_ terms: [(Int, Double)]) {
                for (s, w) in terms.sorted(by: { $0.0 < $1.0 }) {
                    if rows.sources.count > rows.offsets.last!, rows.sources.last == Int32(s) {
                        rows.weights[rows.weights.count - 1] += w
                    } else {
                        rows.sources.append(Int32(s))
                        rows.weights.append(w)
                    }
                }
                rows.offsets.append(rows.sources.count)
            }
        }
    }
}
