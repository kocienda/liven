import Foundation
import simd

/// The points of a surface written as rings in space, row by row, held by reference and equal by a digest worked
/// once: a spec that holds them is hashed on every lookup of the surface cache, and a grid is thousands of points.
public final class FreePoints: Hashable, Sendable {
    /// Ring `r`'s point `c` stands at `r * around + c`.
    public let points: [SIMD3<Double>]
    let digest: SurfaceDigest

    public init(_ points: [SIMD3<Double>]) {
        self.points = points
        digest = SurfaceDigest(positions: points, indices: [])
    }

    public static func == (a: FreePoints, b: FreePoints) -> Bool { a === b || a.digest == b.digest }
    public func hash(into hasher: inout Hasher) { hasher.combine(digest) }
}

extension LoftSpec {
    /// A surface given whole, as closed rings anywhere in the space the loft is built in: `rows` rings of `around`
    /// points each, any shape, not flat, with no axis. The surface passes through every point, smooth round each ring
    /// and from each ring to the next, and both its ends are open. The rings wind so that the way round crossed with
    /// the way from one ring to the next points out of the surface.
    public struct Free: Hashable, Sendable {
        /// Rings, 2 to 128.
        public var rows: Int
        /// Points a ring, 8 to 256.
        public var around: Int
        public var points: FreePoints
        /// The depth, px, of the wall each open edge is given, turned in from it. 0 gives none.
        public var rim: Double

        public init(rows: Int, around: Int, points: FreePoints, rim: Double = 0) {
            self.rows = rows
            self.around = around
            self.points = points
            self.rim = rim
        }
    }

    /// A surface of rings in space. `around` is the columns its grid is drawn by, the rings' own count of points
    /// unless given, and `steps` the samples drawn between two written rings.
    public init(free: Free, around: Int? = nil, steps: Int = 2) {
        self.init(axis: [], stations: [], around: around ?? free.around, steps: steps)
        self.free = free
    }
}

extension Loft {
    /// The most rings a surface of rings in space may be written by.
    static let freeRowsMost = 128

    /// A free spec checked, and what is worked from its rings once: each written ring's mean, and the unit normal of
    /// its polygon, signed to agree with the way the means run where that has length and with the ring before
    /// otherwise.
    static func freeTables(_ spec: LoftSpec, free: LoftSpec.Free) throws -> (means: [SIMD3<Double>], normals: [SIMD3<Double>]) {
        guard (2 ... freeRowsMost).contains(free.rows) else {
            throw LivenError("a mesh of rings in space needs 2 to \(freeRowsMost) rings, and has \(free.rows)")
        }
        guard (8 ... aroundMost).contains(free.around) else {
            throw LivenError("a mesh of rings in space needs 8 to \(aroundMost) points round each ring, and has \(free.around)")
        }
        let points = free.points.points
        guard points.count == free.rows * free.around else {
            throw LivenError("a mesh of rings in space of \(free.rows) rings of \(free.around) points needs \(free.rows * free.around) points, and has \(points.count)")
        }
        guard free.rim.isFinite, free.rim >= 0 else { throw LivenError("a mesh of rings in space has a rim of 0 or more, not \(free.rim)") }
        guard (8 ... 256).contains(spec.around) else { throw LivenError("a loft's around must be from 8 to 256, and is \(spec.around)") }
        guard (1 ... 64).contains(spec.steps) else { throw LivenError("a loft's steps must be from 1 to 64, and is \(spec.steps)") }
        guard spec.within.isFinite, spec.within >= 0 else { throw LivenError("a loft's grid is laid within a tolerance of 0 or more, not \(spec.within)") }
        guard spec.stepsEach.isEmpty || spec.stepsEach.count == free.rows - 1, spec.stepsEach.allSatisfy({ (1 ... stepsMost).contains($0) }) else {
            throw LivenError("a loft's steps for each stretch must be one a stretch, each from 1 to \(stepsMost)")
        }
        let evenRows = (spec.stepsEach.isEmpty ? (free.rows - 1) * spec.steps : spec.stepsEach.reduce(0, +)) + 1
        let vertices = evenRows * spec.around + (free.rim > 0 ? 4 * (spec.around + 1) : 0)
        guard vertices <= vertexCap else {
            throw LivenError("a mesh of rings in space of \(vertices) vertices is more than \(vertexCap): lower its around (\(spec.around)) or its steps (\(spec.steps))")
        }
        var means: [SIMD3<Double>] = [], newell: [SIMD3<Double>] = []
        for r in 0 ..< free.rows {
            let row = points[r * free.around ..< (r + 1) * free.around]
            let first = row[row.startIndex]
            var sum = SIMD3<Double>.zero, n = SIMD3<Double>.zero, wide = false
            for (c, p) in row.enumerated() {
                guard p.x.isFinite, p.y.isFinite, p.z.isFinite else {
                    throw LivenError("a mesh of rings in space has a point that is no number, point \(c + 1) of ring \(r + 1)")
                }
                sum += p
                if simd_distance(p, first) > 1e-9 { wide = true }
                // Newell's sum, about the ring's first point so a ring far from the origin loses nothing.
                let a = p - first, b = row[row.startIndex + (c + 1) % free.around] - first
                n += SIMD3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
            }
            guard wide else { throw LivenError("a mesh of rings in space has open ends, and ring \(r + 1) is a single point") }
            means.append(sum / Double(free.around))
            newell.append(n)
        }
        var normals: [SIMD3<Double>] = []
        for r in 0 ..< free.rows {
            let run = means[min(r + 1, free.rows - 1)] - means[max(r - 1, 0)]
            let length = simd_length(newell[r])
            var n = length > 1e-12 ? newell[r] / length : (simd_length(run) > 1e-12 ? simd_normalize(run) : (normals.last ?? SIMD3(0, 1, 0)))
            let toward = simd_dot(n, run)
            if abs(toward) > 1e-9 * max(simd_length(run), 1e-300), simd_length(run) > 1e-9 {
                if toward < 0 { n = -n }
            } else if let before = normals.last, simd_dot(n, before) < 0 {
                n = -n
            }
            normals.append(n)
        }
        return (means, normals)
    }

    /// The written rows about a share along, and the cubic Hermite weights that join them: rows `i` and `i + 1`, the
    /// span's two, with `t` the share of the way from the first to the second.
    private func freeSpan(_ along: Double) -> (i: Int, h00: Double, h10: Double, h01: Double, h11: Double) {
        let rows = freeMeans.count
        let x = min(max(along, 0), 1) * Double(rows - 1)
        let i = min(Int(x), rows - 2)
        let t = min(max(x - Double(i), 0), 1)
        let t2 = t * t, t3 = t2 * t
        return (i, 2 * t3 - 3 * t2 + 1, t3 - 2 * t2 + t, -2 * t3 + 3 * t2, t3 - t2)
    }

    /// Rows `i` and `i + 1` of `value`, one a written row, joined by the span's weights. A row's slope is the change
    /// between its two neighbors; an end row's is one-sided, through its three nearest rows where there are three,
    /// so the surface runs out to its edge by the curve its last rings are on. The slopes are per row, so the
    /// span's length is 1.
    private func freeJoined(_ span: (i: Int, h00: Double, h10: Double, h01: Double, h11: Double), _ value: (Int) -> SIMD3<Double>) -> SIMD3<Double> {
        let rows = freeMeans.count, i = span.i
        let a = value(i), b = value(i + 1)
        guard rows > 2 else { return span.h00 * a + span.h01 * b + (span.h10 + span.h11) * (b - a) }
        let before = i > 0 ? value(i - 1) : nil, after = i + 2 < rows ? value(i + 2) : nil
        let slopeA = before.map { (b - $0) / 2 } ?? (-3 * a + 4 * b - after!) / 2
        let slopeB = after.map { ($0 - a) / 2 } ?? (3 * b - 4 * a + before!) / 2
        return span.h00 * a + span.h10 * slopeA + span.h01 * b + span.h11 * slopeB
    }

    /// The point of a surface of rings in space at an address: each written row about `along` read at `around` by a
    /// uniform Catmull-Rom round its points, and the rows joined along by a cubic Hermite. It passes through every
    /// written point.
    func freePosition(at a: SurfaceAddress) -> SIMD3<Double> {
        guard let points = spec.free?.points.points else { return .zero }
        let around = points.count / freeMeans.count
        var x = a.around / 360 * Double(around)
        x -= floor(x / Double(around)) * Double(around)
        var k = Int(x)
        if k >= around { k = 0; x = 0 }
        let f = x - Double(k), f2 = f * f, f3 = f2 * f
        let w0 = 0.5 * (-f3 + 2 * f2 - f), w1 = 0.5 * (3 * f3 - 5 * f2 + 2), w2 = 0.5 * (-3 * f3 + 4 * f2 + f), w3 = 0.5 * (f3 - f2)
        let c0 = (k + around - 1) % around, c2 = (k + 1) % around, c3 = (k + 2) % around
        return points.withUnsafeBufferPointer { p in
            freeJoined(freeSpan(a.along)) { r in
                let row = r * around
                return w0 * p[row + c0] + w1 * p[row + k] + w2 * p[row + c2] + w3 * p[row + c3]
            }
        }
    }

    /// What stands for an axis under a surface of rings in space, read where a reader of the axis falls back on it:
    /// the middle of the ring at `along`, the written rows' means joined as the rows are; the unit normal of the
    /// nearest written ring's polygon; and the way from the middle to the ring's point at 0°, made square to that.
    func freeFrame(along: Double) -> (center: SIMD3<Double>, tangent: SIMD3<Double>, front: SIMD3<Double>) {
        let span = freeSpan(along), means = freeMeans
        let center = freeJoined(span) { means[$0] }
        let rows = means.count
        let nearest = min(max(Int((min(max(along, 0), 1) * Double(rows - 1)).rounded()), 0), rows - 1)
        let tangent = freeNormals[nearest]
        let out = freePosition(at: SurfaceAddress(along, 0)) - center
        var front = out - simd_dot(out, tangent) * tangent
        if simd_length(front) < 1e-12 {
            front = simd_cross(tangent, abs(tangent.x) < 0.9 ? SIMD3(1, 0, 0) : SIMD3(0, 1, 0))
        }
        return (center, tangent, simd_normalize(front))
    }
}

extension Loft {
    // MARK: Sizing

    /// The vertices a surface of rings in space drawn by `around` columns and these steps has, its edge walls with it.
    private func freeVertices(around: Int, steps: [Int]) -> Int {
        (steps.reduce(0, +) + 1) * around + ((spec.free?.rim ?? 0) > 0 ? 4 * (around + 1) : 0)
    }

    /// The sampling at which a surface of rings in space stands within `tolerance` of its smooth surface, never below
    /// the spec's own. A ring is any closed curve, so no one radius says how many columns it needs: `around` is grown
    /// from the spec's by the square root of how far past the tolerance the middle of a chord between two neighboring
    /// columns stands from the surface, the farthest over every drawn row and every column, since a ring may turn
    /// sharply at one place alone, to a multiple of 4, and then until its chords hold as laid. The steps of each
    /// stretch between two written rings are measured as an axis loft's are, at 16 places round. A chord each way
    /// that holds still leaves a cell that bends both ways at once past the tolerance at its middle, so the grid is
    /// then measured as its mesh is drawn, the middle of every cell's diagonal against the surface there, and grown
    /// both ways where one does not hold. Held to `aroundMost` and `stepsMost`, and then lowered, the steps first,
    /// until the surface is within `vertexCap`.
    func freeSampling(within tolerance: Double) -> (around: Int, steps: Int, each: [Int]) {
        let rows = alongs
        /// How far the farthest chord's middle stands from the ringed surface with `n` columns.
        func stray(_ n: Int, stoppingPast limit: Double = .infinity) -> Double {
            var most = 0.0
            for along in rows {
                var a = freePosition(at: SurfaceAddress(along, 0))
                for c in 0 ..< n {
                    let b = freePosition(at: SurfaceAddress(along, 360 * Double(c + 1) / Double(n)))
                    let middle = freePosition(at: SurfaceAddress(along, 360 * (Double(c) + 0.5) / Double(n)))
                    most = max(most, simd_distance((a + b) / 2, middle))
                    if most > limit { return most }
                    a = b
                }
            }
            return most
        }
        let cap = max(Self.aroundMost, spec.around)
        var around = spec.around
        let first = stray(around)
        if first > tolerance {
            around = min(cap, (Int((Double(around) * (first / tolerance).squareRoot()).rounded(.up)) + 3) / 4 * 4)
            while around < cap, stray(around, stoppingPast: tolerance) > tolerance { around = min(cap, around + max(4, around / 32 * 4)) }
        }
        var each = stretchSteps(within: tolerance, places: 16)
        let shares = stationShares, most = max(Self.stepsMost, spec.steps)
        for _ in 0 ..< 12 {
            // How far the middle of the worst cell's diagonal stands from the surface, in each stretch.
            var worst = [Double](repeating: 0, count: each.count)
            for (i, steps) in each.enumerated() {
                var before = (0 ... around).map { freePosition(at: SurfaceAddress(shares[i], 360 * Double($0) / Double(around))) }
                for k in 1 ... steps {
                    let from = shares[i] + (shares[i + 1] - shares[i]) * Double(k - 1) / Double(steps)
                    let to = shares[i] + (shares[i + 1] - shares[i]) * Double(k) / Double(steps)
                    let row = (0 ... around).map { freePosition(at: SurfaceAddress(to, 360 * Double($0) / Double(around))) }
                    for c in 0 ..< around {
                        let middle = freePosition(at: SurfaceAddress((from + to) / 2, 360 * (Double(c) + 0.5) / Double(around)))
                        worst[i] = max(worst[i], simd_distance((before[c] + row[c + 1]) / 2, middle))
                    }
                    before = row
                }
            }
            guard let over = worst.max(), over > tolerance else { break }
            var grew = false
            for i in each.indices where worst[i] > tolerance && each[i] < most {
                each[i] = min(most, max(each[i] + 1, Int((Double(each[i]) * (worst[i] / tolerance).squareRoot()).rounded(.up))))
                grew = true
            }
            if around < cap {
                around = min(cap, max(around + 4, (Int((Double(around) * (over / tolerance).squareRoot()).rounded(.up)) + 3) / 4 * 4))
                grew = true
            }
            if !grew { break }
        }
        while freeVertices(around: around, steps: each) > Self.vertexCap {
            if let most = each.max(), most > spec.steps {
                each = each.map { $0 == most ? $0 - 1 : $0 }
            } else if around > spec.around { around -= 4 } else { break }
        }
        return (max(around, spec.around), each.max() ?? spec.steps, each)
    }
}

extension Loft {
    // MARK: Open edges

    /// The wall under each open edge of a surface of rings in space, appended to a mesh being laid: for each end,
    /// the first ring's and then the last's, the vertices of the mesh's own edge there, in their order round from
    /// 0° to 360°, again, and then a foot under each, `rim` px from it against the normal the rings alone give
    /// there, joined by a strip that faces square to the edge's run and to that normal, away from the surface past
    /// the edge. The edge is read from the triangles, the sides only one of them has whose two ends stand within
    /// `near` of the end's share, so a grid laid closer over relief and a crease that crosses the edge are met
    /// vertex for vertex. A wall vertex carries its edge vertex's address.
    func edgeWalls(_ ends: [(share: Double, near: Double)], rim: Double, positions: inout [SIMD3<Float>], normals: inout [SIMD3<Float>],
                   addresses: inout [SIMD2<Float>], indices: inout [UInt32]) -> [Laid.EdgeWall] {
        var walls: [Laid.EdgeWall] = []
        let laid = indices
        for (k, end) in ends.enumerated() {
            let share = end.share
            let close = addresses.map { abs(Double($0.x) - share) < end.near }
            var sides: [UInt64: Int] = [:]
            for t in stride(from: 0, to: laid.count - 2, by: 3) {
                for s in 0 ..< 3 {
                    let a = laid[t + s], b = laid[t + (s + 1) % 3]
                    guard close[Int(a)], close[Int(b)] else { continue }
                    sides[UInt64(min(a, b)) << 32 | UInt64(max(a, b)), default: 0] += 1
                }
            }
            var onEdge = Set<Int>()
            for (side, count) in sides where count == 1 {
                onEdge.insert(Int(side >> 32))
                onEdge.insert(Int(side & 0xFFFF_FFFF))
            }
            let edge = onEdge.sorted { (addresses[$0].y, $0) < (addresses[$1].y, $1) }
            var kept: [Int] = []
            for v in edge where kept.last.map({ addresses[v].y - addresses[$0].y > 1e-6 }) ?? true { kept.append(v) }
            let count = kept.count
            guard count > 3, addresses[kept[0]].y < 1e-4, addresses[kept[count - 1]].y > 360 - 1e-4 else { continue }
            let tops = kept.map { positions[$0] }
            let places = kept.map { addresses[$0] }
            // The way out of the surface past the edge: against the way along at the first ring, with it at the last.
            let past: Float = k == 0 ? -1 : 1
            var outs: [SIMD3<Float>] = [], faces: [SIMD3<Float>] = []
            for i in 0 ..< count {
                let at = SurfaceAddress(share, Double(addresses[kept[i]].y))
                let ways = ringedWays(at: at)
                let out = SIMD3<Float>(ringedNormal(at: at))
                // The edge's run through this vertex, the ring being closed: its first and last vertices are one place.
                let before = tops[(i + count - 2) % (count - 1)], after = tops[(i + 1) % (count - 1)]
                let beyond = past * SIMD3<Float>(ways.along)
                var face = simd_cross(out, after - before)
                if simd_length(face) < 1e-9 { face = beyond - simd_dot(beyond, out) * out }
                if simd_dot(face, beyond) < 0 { face = -face }
                outs.append(out)
                faces.append(simd_length(face) > 1e-9 ? simd_normalize(face) : out)
            }
            let top = positions.count
            for i in 0 ..< count {
                positions.append(tops[i])
                normals.append(faces[i])
                addresses.append(places[i])
            }
            let foot = positions.count
            for i in 0 ..< count {
                positions.append(tops[i] - Float(rim) * outs[i])
                normals.append(faces[i])
                addresses.append(places[i])
            }
            for i in 0 ..< count - 1 {
                let a = UInt32(top + i), b = UInt32(top + i + 1), d = UInt32(foot + i), e = UInt32(foot + i + 1)
                let facing = simd_cross(positions[Int(b)] - positions[Int(a)], positions[Int(e)] - positions[Int(a)])
                indices += simd_dot(facing, faces[i] + faces[i + 1]) >= 0 ? [a, b, e, a, e, d] : [a, e, b, a, d, e]
            }
            walls.append(Laid.EdgeWall(top: top, foot: foot, count: count, depth: Float(rim)))
        }
        return walls
    }
}
