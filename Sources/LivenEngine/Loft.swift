import Foundation
import simd

/// A place on a loft's surface: `along` the share of its axis's length, 0 at the first ring and 1 at the last, and
/// `around` degrees from the ring's front, growing toward the axis's tangent crossed with the front.
public struct SurfaceAddress: Hashable, Sendable {
    public var along: Double
    public var around: Double

    public init(_ along: Double, _ around: Double) {
        self.along = along
        self.around = around
    }
}

/// What a loft is made from: an axis through points, and rings standing on it at shares of its length. Two equal
/// specs loft one surface, so a spec is the key every use of the same numbers shares a mesh by.
public struct LoftSpec: Hashable, Sendable {
    /// One cross-section's measures.
    public enum Ring: Hashable, Sendable {
        /// An ellipse `w` across and `d` deep, whole widths.
        case ellipse(w: Double, d: Double)
        /// Distances from the axis at even angles, the first at the front.
        case radii([Double])
    }

    /// A ring standing on the axis at `at`, its middle moved `shift.x` across and `shift.y` forward.
    public struct Station: Hashable, Sendable {
        public var at: Double
        public var ring: Ring
        public var shift: SIMD2<Double>

        public init(at: Double, ring: Ring, shift: SIMD2<Double> = .zero) {
            self.at = at
            self.ring = ring
            self.shift = shift
        }
    }

    /// Two or more points in the space the loft is built in.
    public var axis: [Point3]
    /// Two or more, the first at 0 and the last at 1, increasing.
    public var stations: [Station]
    /// Samples a ring, 8 to 256.
    public var around: Int
    /// Samples between two rings, 1 to 64.
    public var steps: Int
    /// The way the first ring's front is made square to the axis's tangent from.
    public var front: Direction3

    public init(axis: [Point3], stations: [Station], around: Int = 32, steps: Int = 8, front: Direction3 = .near) {
        self.axis = axis
        self.stations = stations
        self.around = around
        self.steps = steps
        self.front = front
    }

    /// This spec grown from an address on `host`: its axis, written in the frame there (x around, y along, z out of
    /// the surface) from `[0, 0, 0]`, carried into the host's space, and its first ring's front the host's way along.
    public func rooted(on host: Loft, at address: SurfaceAddress) -> LoftSpec {
        let root = host.frame(at: address)
        var spec = self
        spec.axis = axis.map { root.moved($0) }
        spec.front = root.applied(to: Direction3.up)
        return spec
    }
}

/// A surface lofted from rings along a smooth axis, every point of it addressed. The axis is a centripetal
/// Catmull-Rom curve measured by its length, the rings are carried along it on a frame that does not twist, and a
/// ring's measures between two stations are a Catmull-Rom over their shares. An address is read from these smooth
/// functions, not from the sampled grid, so it is exact; `mesh()` samples them.
public struct Loft: Sendable {
    public let spec: LoftSpec
    /// What the surface reaches, in the space it is built in.
    public private(set) var bounds: Box3
    /// The shortest edge of the sampled grid that has any length, in the space's px.
    public private(set) var finestStep: Double

    /// The axis's points, with one more reflected past each end.
    private let knots: [SIMD3<Double>]
    /// The axis's parameter at each tabulated sample, a span to a whole number, with the length up to it.
    private let samples: [(u: Double, length: Double)]
    /// The ring frame's front at each tabulated sample, carried from the first.
    private let fronts: [SIMD3<Double>]
    /// The axis's tangent at each tabulated sample.
    private let tangentsAt: [SIMD3<Double>]
    /// The axis's point at each tabulated sample.
    private let pointsAt: [SIMD3<Double>]
    /// Each span's three knot times past its first, which depend on the knots alone.
    private let spanTimes: [SIMD3<Double>]
    private let length: Double
    /// What a step of the axis is measured against: the axis's length or how far it stands from its space's origin,
    /// the larger, since a point's rounding grows with the second.
    private let reach: Double
    /// Whether the first and last rings close at a point.
    let closedStart: Bool, closedEnd: Bool
    /// The grid, a row an `along` and `around` samples a row, in the order `mesh()` lays its vertices.
    private var grid: [SIMD3<Double>]
    /// The normal at each of the grid's vertices, in the same order: what the mesh is painted with there.
    private var gridNormals: [SIMD3<Double>] = []
    private let alongs: [Double]

    /// Samples a span the axis's length and frames are tabulated at.
    static let perSpan = 256
    /// The most vertices one mesh may have.
    static let vertexCap = 65_536

    public init(_ spec: LoftSpec) throws {
        self.spec = spec
        guard spec.axis.count >= 2 else { throw LivenError("a loft needs 2 or more axis points, and has \(spec.axis.count)") }
        guard spec.stations.count >= 2 else { throw LivenError("a loft needs 2 or more rings, and has \(spec.stations.count)") }
        guard spec.stations.first!.at == 0 else { throw LivenError("a loft's first ring must stand at 0, and stands at \(spec.stations.first!.at)") }
        guard spec.stations.last!.at == 1 else { throw LivenError("a loft's last ring must stand at 1, and stands at \(spec.stations.last!.at)") }
        for (i, pair) in zip(spec.stations, spec.stations.dropFirst()).enumerated() where !(pair.1.at > pair.0.at) {
            throw LivenError("a loft's rings must stand at increasing shares, and ring \(i + 2) at \(pair.1.at) does not follow \(pair.0.at)")
        }
        for (i, station) in spec.stations.enumerated() {
            switch station.ring {
            case let .ellipse(w, d):
                guard w >= 0, d >= 0 else { throw LivenError("ring \(i + 1) of a loft has a negative size, [\(w), \(d)]") }
            case let .radii(radii):
                guard radii.count >= 3 else { throw LivenError("ring \(i + 1) of a loft needs 3 or more radii, and has \(radii.count)") }
                guard radii.allSatisfy({ $0 >= 0 }) else { throw LivenError("ring \(i + 1) of a loft has a negative radius") }
            }
        }
        guard (8 ... 256).contains(spec.around) else { throw LivenError("a loft's around must be from 8 to 256, and is \(spec.around)") }
        guard (1 ... 64).contains(spec.steps) else { throw LivenError("a loft's steps must be from 1 to 64, and is \(spec.steps)") }
        closedStart = Self.closes(spec.stations.first!.ring)
        closedEnd = Self.closes(spec.stations.last!.ring)
        let rows = (spec.stations.count - 1) * spec.steps + 1
        let vertices = rows * spec.around + (closedStart ? 0 : spec.around + 1) + (closedEnd ? 0 : spec.around + 1)
        guard vertices <= Self.vertexCap else {
            throw LivenError("a loft of \(vertices) vertices is more than \(Self.vertexCap): lower its around (\(spec.around)) or its steps (\(spec.steps))")
        }

        let points = spec.axis.map(\.vector)
        let knots = [2 * points[0] - points[1]] + points + [2 * points[points.count - 1] - points[points.count - 2]]
        self.knots = knots
        let spanTimes = Self.spanTimes(knots)
        self.spanTimes = spanTimes

        // The length, tabulated along every span.
        let spans = points.count - 1
        var samples: [(u: Double, length: Double)] = [(0, 0)]
        var last = Self.curve(knots, at: 0), run = 0.0
        for k in 1 ... spans * Self.perSpan {
            let u = Double(k) / Double(Self.perSpan)
            let p = Self.curve(knots, at: u)
            run += simd_distance(p, last)
            last = p
            samples.append((u, run))
        }
        guard run > 1e-9 else { throw LivenError("a loft's axis has no length") }
        self.samples = samples
        length = run
        let reach = max(run, knots.reduce(0) { max($0, simd_reduce_max(simd_abs($1))) })
        self.reach = reach

        // The ring frame, carried from its first front without twist.
        let tangents = samples.map { Self.tangent(knots, at: $0.u, spans: spans) }
        let sampled = samples.map { Self.curve(knots, at: $0.u) }
        var front = Self.square(spec.front.vector, to: tangents[0])
        if simd_length(front) < 1e-9 || abs(simd_dot(simd_normalize(spec.front.vector), tangents[0])) > cos(8 * Double.pi / 180) {
            front = Self.square(SIMD3(0, -1, 0), to: tangents[0])
            if simd_length(front) < 1e-9 { front = Self.square(SIMD3(0, 0, 1), to: tangents[0]) }
        }
        var fronts = [simd_normalize(front)]
        for k in 1 ..< samples.count {
            fronts.append(Self.carried(fronts[k - 1], from: sampled[k - 1], tangent: tangents[k - 1], to: sampled[k], tangent: tangents[k], scale: reach))
        }
        self.fronts = fronts
        tangentsAt = tangents
        pointsAt = sampled

        // The grid, sampled once for the bounds and the finest step.
        var alongs: [Double] = []
        for (a, b) in zip(spec.stations, spec.stations.dropFirst()) {
            for k in 0 ..< spec.steps { alongs.append(a.at + (b.at - a.at) * Double(k) / Double(spec.steps)) }
        }
        alongs.append(1)
        self.alongs = alongs
        grid = []
        bounds = Box3(.origin, .origin)
        finestStep = 0
        var made: [SIMD3<Double>] = []
        made.reserveCapacity(rows * spec.around)
        for along in alongs {
            for c in 0 ..< spec.around { made.append(position(at: SurfaceAddress(along, 360 * Double(c) / Double(spec.around)))) }
        }
        var finest = Double.infinity
        for r in 0 ..< rows {
            for c in 0 ..< spec.around {
                let here = made[r * spec.around + c]
                let next = simd_distance(here, made[r * spec.around + (c + 1) % spec.around])
                if next > 1e-9 { finest = min(finest, next) }
                if r + 1 < rows {
                    let up = simd_distance(here, made[(r + 1) * spec.around + c])
                    if up > 1e-9 { finest = min(finest, up) }
                }
            }
        }
        grid = made
        bounds = Box3(holding: made.map { Point3($0) }) ?? Box3(.origin, .origin)
        finestStep = finest.isFinite ? finest : 0
        gridNormals = gridAddresses.map { normal(at: $0).vector }
    }

    /// The bytes this loft holds besides its spec: its axis tables, its grid and the grid's normals.
    package var heldBytes: Int {
        let v = MemoryLayout<SIMD3<Double>>.stride
        return (knots.count + fronts.count + tangentsAt.count + pointsAt.count + grid.count + gridNormals.count) * v
            + samples.count * MemoryLayout<(u: Double, length: Double)>.stride + alongs.count * MemoryLayout<Double>.stride
    }

    // MARK: Sampling

    /// The most samples a ring and a stretch between two rings may have.
    static let aroundMost = 256, stepsMost = 64

    /// The vertices a loft of this spec's rings sampled at `around` and `steps` has.
    private func vertices(around: Int, steps: Int) -> Int {
        let rows = (spec.stations.count - 1) * steps + 1
        return rows * around + (closedStart ? 0 : around + 1) + (closedEnd ? 0 : around + 1)
    }

    /// The sampling at which the grid stands within `tolerance` of the smooth surface, never below the spec's own:
    /// `around` the least multiple of 4 at which a chord of the widest ring stands that near its arc, and `steps` the
    /// spec's own grown by the square root of how far past the tolerance the middle of a chord between two rows
    /// stands from the surface. Held to `aroundMost` and `stepsMost`, and then lowered, the steps first, until the
    /// loft is within `vertexCap`.
    package func sampling(within tolerance: Double) -> (around: Int, steps: Int) {
        guard tolerance > 0 else { return (spec.around, spec.steps) }
        let rows = alongs.count, base = spec.around
        // The widest ring: the farthest a grid point stands from its row's middle.
        var widest = 0.0
        for r in 0 ..< rows {
            let row = grid[r * base ..< (r + 1) * base]
            let middle = row.reduce(SIMD3<Double>.zero, +) / Double(base)
            for p in row { widest = max(widest, simd_distance(p, middle)) }
        }
        var around = spec.around
        let needed = Int((Double.pi * (widest / (2 * tolerance)).squareRoot()).rounded(.up))
        if needed > around { around = (needed + 3) / 4 * 4 }
        around = min(around, max(Self.aroundMost, spec.around))
        // How far the middle of a chord between two rows stands from the surface, at eight places round.
        var strays = 0.0
        for r in 0 ..< rows - 1 {
            let a = alongs[r], b = alongs[r + 1]
            for k in 0 ..< 8 {
                let angle = Double(k) * 45
                let chord = (position(at: SurfaceAddress(a, angle)) + position(at: SurfaceAddress(b, angle))) / 2
                strays = max(strays, simd_distance(chord, position(at: SurfaceAddress((a + b) / 2, angle))))
            }
        }
        var steps = spec.steps
        if strays > tolerance { steps = Int((Double(spec.steps) * (strays / tolerance).squareRoot()).rounded(.up)) }
        steps = min(steps, max(Self.stepsMost, spec.steps))
        while vertices(around: around, steps: steps) > Self.vertexCap {
            if steps > spec.steps { steps -= 1 } else if around > spec.around { around -= 4 } else { break }
        }
        return (max(around, spec.around), steps)
    }

    // MARK: Addresses

    /// The point on the surface at an address.
    public func point(at a: SurfaceAddress) -> Point3 { Point3(position(at: a)) }

    /// The surface's outward normal at an address: at an end that closes at a point, the axis's tangent away from the
    /// surface.
    public func normal(at a: SurfaceAddress) -> Direction3 {
        let along = min(max(a.along, 0), 1)
        if along <= 0, closedStart { return Direction3(-axisFrame(along: 0).tangent) }
        if along >= 1, closedEnd { return Direction3(axisFrame(along: 1).tangent) }
        let (aroundWay, alongWay) = differences(at: SurfaceAddress(along, a.around))
        let n = simd_cross(aroundWay, alongWay)
        if simd_length(n) > 1e-12 { return Direction3(simd_normalize(n)) }
        // A place the surface pinches to: out from the axis.
        let frame = axisFrame(along: along)
        let out = position(at: SurfaceAddress(along, a.around)) - frame.center
        if simd_length(out) > 1e-12 { return Direction3(simd_normalize(out)) }
        return Direction3(along < 0.5 ? -frame.tangent : frame.tangent)
    }

    /// The point at an address and the outward normal there, as `point(at:)` and `normal(at:)` give them, worked out
    /// together for half the price: the point and its two neighbors around share one frame of the axis, and the way
    /// along is measured from the point to one neighbor along, toward the middle at the far end, where `normal(at:)`
    /// measures it between two. The normal differs from `normal(at:)`'s by about the step along, a hundred-thousandth.
    package func pointAndNormal(at a: SurfaceAddress) -> (point: SIMD3<Double>, normal: SIMD3<Double>) {
        let along = min(max(a.along, 0), 1)
        let frame = axisFrame(along: along)
        let side = simd_cross(frame.tangent, frame.front)
        func placed(_ around: Double) -> SIMD3<Double> {
            let offset = ringOffset(along: along, around: around)
            return frame.center + offset.x * side + offset.y * frame.front
        }
        let p = placed(a.around)
        if along <= 0, closedStart { return (p, -frame.tangent) }
        if along >= 1, closedEnd { return (p, frame.tangent) }
        let hd = 1e-3, hs = 1e-5
        let aroundWay = (placed(a.around + hd) - placed(a.around - hd)) / (2 * hd)
        let next = along + hs <= 1 ? along + hs : along - hs
        let alongWay = (position(at: SurfaceAddress(next, a.around)) - p) / (next - along)
        let n = simd_cross(aroundWay, alongWay)
        if simd_length(n) > 1e-12 { return (p, simd_normalize(n)) }
        let out = p - frame.center
        if simd_length(out) > 1e-12 { return (p, simd_normalize(out)) }
        return (p, along < 0.5 ? -frame.tangent : frame.tangent)
    }

    /// The normal the surface's mesh is painted with at an address: its grid's normals blended across the triangle
    /// of the cell that holds it, as the painter blends them, so a step of tone falls on art laid there where it
    /// falls on the surface.
    package func paintedNormal(at a: SurfaceAddress) -> Direction3 {
        let rows = alongs.count, around = spec.around
        guard rows >= 2, gridNormals.count >= rows * around else { return normal(at: a) }
        let along = min(max(a.along, 0), 1)
        // The last row at or before `along`, found by halves: the rows rise.
        var lo = 0, hi = rows - 1
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if alongs[mid] <= along { lo = mid } else { hi = mid }
        }
        let r = max(0, min(rows - 2, alongs[hi] <= along ? hi : lo))
        let span = alongs[r + 1] - alongs[r]
        let v = span > 0 ? min(max((along - alongs[r]) / span, 0), 1) : 0
        var turned = a.around.truncatingRemainder(dividingBy: 360)
        if turned < 0 { turned += 360 }
        let x = turned / 360 * Double(around)
        let c = min(Int(x), around - 1), u = min(max(x - Double(c), 0), 1)
        func at(_ row: Int, _ col: Int) -> SIMD3<Double> { gridNormals[row * around + col % around] }
        // The cell's two triangles as `mesh()` lays them: a, b, e below its diagonal and a, e, d above it.
        let a0 = at(r, c), b = at(r, c + 1), d = at(r + 1, c), e = at(r + 1, c + 1)
        let n = u >= v ? (1 - u) * a0 + (u - v) * b + v * e : (1 - v) * a0 + u * e + (v - u) * d
        return simd_length(n) > 1e-12 ? Direction3(simd_normalize(n)) : normal(at: a)
    }

    /// The surface's two ways at an address, each a unit direction with its length: `around` per degree and `along`
    /// per unit share.
    public func tangents(at a: SurfaceAddress) -> (around: Direction3, perDegree: Double, along: Direction3, perShare: Double) {
        let along = min(max(a.along, 0), 1)
        let (aroundWay, alongWay) = differences(at: SurfaceAddress(along, a.around))
        let frame = axisFrame(along: along)
        let side = simd_cross(frame.tangent, frame.front)
        let aroundUnit = simd_length(aroundWay) > 1e-12 ? simd_normalize(aroundWay) : simd_normalize(cos(Self.radians(a.around)) * side - sin(Self.radians(a.around)) * frame.front)
        let alongUnit = simd_length(alongWay) > 1e-12 ? simd_normalize(alongWay) : frame.tangent
        return (Direction3(aroundUnit), simd_length(aroundWay), Direction3(alongUnit), simd_length(alongWay))
    }

    /// The surface's own grid step at an address, in its px: the shorter of the step from one sample of its ring to
    /// the next and the step from its ring to the next ring sampled, each measured by the surface's lengths there.
    package func gridStep(at a: SurfaceAddress) -> Double {
        let along = min(max(a.along, 0), 1)
        let ways = tangents(at: SurfaceAddress(along, a.around))
        let i = max(0, min(alongs.count - 2, (alongs.lastIndex { $0 <= along } ?? 0)))
        let steps = [ways.perDegree * 360 / Double(spec.around), ways.perShare * (alongs[i + 1] - alongs[i])].filter { $0 > 1e-9 }
        return steps.min() ?? finestStep
    }

    /// The frame at an address: x around, y along, z out along the normal, standing on the surface there.
    public func frame(at a: SurfaceAddress) -> Transform3 {
        let z = normal(at: a).vector
        let ways = tangents(at: a)
        var x = ways.around.vector - simd_dot(ways.around.vector, z) * z
        if simd_length(x) < 1e-12 {
            x = ways.along.vector - simd_dot(ways.along.vector, z) * z
            x = simd_cross(simd_normalize(x), z)
        }
        x = simd_normalize(x)
        let y = simd_cross(z, x)
        let p = position(at: a)
        return Transform3(simd_double4x4(columns: (SIMD4(x, 0), SIMD4(y, 0), SIMD4(z, 0), SIMD4(p, 1))))
    }

    /// The address of each of the grid's vertices, in the order `mesh()` lays them, before any cap's.
    package var gridAddresses: [SurfaceAddress] {
        alongs.flatMap { along in (0 ..< spec.around).map { SurfaceAddress(along, 360 * Double($0) / Double(spec.around)) } }
    }

    /// The share of the axis's length from its start to its `k`th written point, 0 at the first and 1 at the last:
    /// where a vertex's `along` stands at that point.
    public func share(atAxisPoint k: Int) -> Double {
        let i = min(max(k, 0), spec.axis.count - 1) * Self.perSpan
        return min(max(samples[i].length / length, 0), 1)
    }

    // MARK: The mesh

    /// The surface as triangles: the grid, a row an along and its samples round, and a flat cap fanned to the
    /// ring's middle at each end that does not close at a point, its vertices its own with the axis's normal.
    ///
    /// Each vertex carries its address, which a pattern is laid by. Since an address goes once round, the last
    /// column of each row closes on a copy of the row's first vertex at 360°, laid after the grid, and each cap's
    /// ring does the same; each of a cap's triangles has a middle of its own, at the around between its two ring
    /// vertices, so a stripe meets the cap's middle as a slice. The copies stand where their originals do, so the
    /// triangles are those of a mesh without them.
    package func mesh() -> SurfaceMesh {
        let around = spec.around
        var positions = grid.map { SIMD3<Float>($0) }
        var normals = gridNormals.map { SIMD3<Float>($0) }
        var addresses = gridAddresses.map { SIMD2<Float>(Float($0.along), Float($0.around)) }
        var indices: [UInt32] = []
        let rows = alongs.count
        // Each row's first vertex again, at 360°.
        let seam = UInt32(positions.count)
        for r in 0 ..< rows {
            positions.append(positions[r * around])
            normals.append(normals[r * around])
            addresses.append(SIMD2<Float>(Float(alongs[r]), 360))
        }
        for r in 0 ..< rows - 1 {
            for c in 0 ..< around {
                let a = UInt32(r * around + c), d = a + UInt32(around)
                let closes = c + 1 == around
                let b = closes ? seam + UInt32(r) : a + 1, e = closes ? seam + UInt32(r + 1) : d + 1
                indices += [a, b, e, a, e, d]
            }
        }
        for (end, closed) in [(0, closedStart), (rows - 1, closedEnd)] where !closed {
            let frame = axisFrame(along: alongs[end])
            let station = spec.stations[end == 0 ? 0 : spec.stations.count - 1]
            let middle = frame.center + station.shift.x * simd_cross(frame.tangent, frame.front) + station.shift.y * frame.front
            let n = SIMD3<Float>(end == 0 ? -frame.tangent : frame.tangent)
            let along = Float(alongs[end])
            // The ring, closed on a copy of its first vertex at 360°, then a middle a triangle.
            let base = UInt32(positions.count)
            for c in 0 ... around {
                positions.append(SIMD3<Float>(grid[end * around + c % around]))
                normals.append(n)
                addresses.append(SIMD2<Float>(along, Float(360 * Double(c) / Double(around))))
            }
            let middles = UInt32(positions.count)
            for c in 0 ..< around {
                positions.append(SIMD3<Float>(middle))
                normals.append(n)
                addresses.append(SIMD2<Float>(along, Float(360 * (Double(c) + 0.5) / Double(around))))
            }
            for c in 0 ..< UInt32(around) {
                let a = base + c, b = base + c + 1, m = middles + c
                indices += end == 0 ? [m, b, a] : [m, a, b]
            }
        }
        return SurfaceMesh(positions: positions, normals: normals, indices: indices, addresses: addresses)
    }

    // MARK: The smooth functions

    private func position(at a: SurfaceAddress) -> SIMD3<Double> {
        let along = min(max(a.along, 0), 1)
        let frame = axisFrame(along: along)
        let offset = ringOffset(along: along, around: a.around)
        return frame.center + offset.x * simd_cross(frame.tangent, frame.front) + offset.y * frame.front
    }

    /// The surface's change per degree around and per unit share along, by central differences of the smooth
    /// functions, one-sided at an end.
    private func differences(at a: SurfaceAddress) -> (around: SIMD3<Double>, along: SIMD3<Double>) {
        let hd = 1e-3, hs = 1e-5
        let aroundWay = (position(at: SurfaceAddress(a.along, a.around + hd)) - position(at: SurfaceAddress(a.along, a.around - hd))) / (2 * hd)
        let low = max(a.along - hs, 0), high = min(a.along + hs, 1)
        let alongWay = (position(at: SurfaceAddress(high, a.around)) - position(at: SurfaceAddress(low, a.around))) / (high - low)
        return (aroundWay, alongWay)
    }

    /// The axis at a share of its length: its point, its unit tangent and the ring frame's front there.
    private func axisFrame(along: Double) -> (center: SIMD3<Double>, tangent: SIMD3<Double>, front: SIMD3<Double>) {
        let target = min(max(along, 0), 1) * length
        var lo = 0, hi = samples.count - 1
        while hi - lo > 1 {
            let mid = (lo + hi) / 2
            if samples[mid].length <= target { lo = mid } else { hi = mid }
        }
        let span = samples[hi].length - samples[lo].length
        let t = span > 0 ? (target - samples[lo].length) / span : 0
        let u = samples[lo].u + (samples[hi].u - samples[lo].u) * t
        let spans = spec.axis.count - 1
        let center = Self.curve(knots, spanTimes, at: u), tangent = Self.tangent(knots, spanTimes, at: u, spans: spans)
        let front = Self.carried(fronts[lo], from: pointsAt[lo], tangent: tangentsAt[lo], to: center, tangent: tangent, scale: reach)
        return (center, tangent, front)
    }

    /// A ring's middle-relative place at a share and an angle, across and forward: each station's ring at the angle,
    /// shifted, joined over the stations' shares by Catmull-Rom.
    private func ringOffset(along: Double, around: Double) -> SIMD2<Double> {
        let stations = spec.stations
        var i = 0
        while i < stations.count - 2, along > stations[i + 1].at { i += 1 }
        // The four rings the span reads, each worked out once: the span's two and the one beyond each, where there is one.
        let first = max(i - 1, 0), last = min(i + 2, stations.count - 1)
        let theta = Self.radians(around), sine = sin(theta), cosine = cos(theta)
        var rings = (SIMD2<Double>.zero, SIMD2<Double>.zero, SIMD2<Double>.zero, SIMD2<Double>.zero)
        withUnsafeMutableBytes(of: &rings) { raw in
            let o = raw.bindMemory(to: SIMD2<Double>.self)
            for k in first ... last { o[k - first] = Self.offset(stations[k], theta: theta, sine: sine, cosine: cosine) }
        }
        func o(_ k: Int) -> SIMD2<Double> {
            switch k - first {
            case 0: return rings.0
            case 1: return rings.1
            case 2: return rings.2
            default: return rings.3
            }
        }
        func slope(_ k: Int) -> SIMD2<Double> {
            let lo = max(k - 1, 0), hi = min(k + 1, stations.count - 1)
            return (o(hi) - o(lo)) / (stations[hi].at - stations[lo].at)
        }
        let h = stations[i + 1].at - stations[i].at
        let t = min(max((along - stations[i].at) / h, 0), 1)
        let t2 = t * t, t3 = t2 * t
        let h00 = 2 * t3 - 3 * t2 + 1, h10 = t3 - 2 * t2 + t, h01 = -2 * t3 + 3 * t2, h11 = t3 - t2
        return h00 * o(i) + h10 * h * slope(i) + h01 * o(i + 1) + h11 * h * slope(i + 1)
    }

    /// One station's ring at an angle: across and forward of the axis, shift included.
    private static func offset(_ station: LoftSpec.Station, theta: Double, sine: Double, cosine: Double) -> SIMD2<Double> {
        switch station.ring {
        case let .ellipse(w, d):
            return station.shift + SIMD2(w / 2 * sine, d / 2 * cosine)
        case let .radii(radii):
            let m = radii.count
            var x = theta / (2 * .pi) * Double(m)
            x -= floor(x / Double(m)) * Double(m)
            let k = Int(floor(x)), f = x - floor(x)
            func r(_ j: Int) -> Double { radii[((j % m) + m) % m] }
            let p0 = r(k - 1), p1 = r(k), p2 = r(k + 1), p3 = r(k + 2)
            let radius = 0.5 * (2 * p1 + (p2 - p0) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f + (3 * p1 - p0 - 3 * p2 + p3) * f * f * f)
            return station.shift + radius * SIMD2(sine, cosine)
        }
    }

    private static func closes(_ ring: LoftSpec.Ring) -> Bool {
        switch ring {
        case let .ellipse(w, d): w == 0 && d == 0
        case let .radii(radii): radii.allSatisfy { $0 == 0 }
        }
    }

    private static func radians(_ degrees: Double) -> Double { degrees * .pi / 180 }

    /// `v` made square to the unit `t`.
    private static func square(_ v: SIMD3<Double>, to t: SIMD3<Double>) -> SIMD3<Double> { v - simd_dot(v, t) * t }

    /// A front carried from one place on the axis to the next without twist, by two reflections: the first across
    /// the step between the two places, which turns the tangent about, and the second across the way from that
    /// tangent to the new one.
    ///
    /// The two stand or fall together on whether the step has length. Across a step of none, where a place asked for
    /// lands on a tabulated one to within rounding, the first has nothing to reflect across, and the second alone
    /// would reflect across the difference of two tangents that are equal but for the noise of their own differences:
    /// a direction that is noise, which turns the ring about the axis by any angle. So such a step reflects nothing,
    /// and the front is only made square to the new tangent. `scale` is what a step's length is measured against.
    private static func carried(_ front: SIMD3<Double>, from x0: SIMD3<Double>, tangent t0: SIMD3<Double>, to x1: SIMD3<Double>, tangent t1: SIMD3<Double>, scale: Double) -> SIMD3<Double> {
        let v1 = x1 - x0, c1 = simd_dot(v1, v1)
        var r = front
        if c1.squareRoot() > 1e-9 * scale {
            var t = t0
            r -= (2 / c1) * simd_dot(v1, r) * v1
            t -= (2 / c1) * simd_dot(v1, t) * v1
            let v2 = t1 - t, c2 = simd_dot(v2, v2)
            if c2 > 1e-12 { r -= (2 / c2) * simd_dot(v2, r) * v2 }
        }
        let squared = square(r, to: t1)
        return simd_length(squared) > 1e-12 ? simd_normalize(squared) : front
    }

    /// The centripetal Catmull-Rom curve through the knots at `u`, span `floor(u)` running between knots `u + 1` and
    /// `u + 2` (the first and last knots are the reflections).
    private static func curve(_ knots: [SIMD3<Double>], _ times: [SIMD3<Double>]? = nil, at u: Double) -> SIMD3<Double> {
        let spans = knots.count - 3
        let span = min(max(Int(floor(u)), 0), spans - 1)
        let s = min(max(u - Double(span), 0), 1)
        let p0 = knots[span], p1 = knots[span + 1], p2 = knots[span + 2], p3 = knots[span + 3]
        let t0 = 0.0
        let times = times?[span] ?? spanTime(p0, p1, p2, p3)
        let t1 = times.x, t2 = times.y, t3 = times.z
        let t = t1 + (t2 - t1) * s
        let a1 = (t1 - t) / (t1 - t0) * p0 + (t - t0) / (t1 - t0) * p1
        let a2 = (t2 - t) / (t2 - t1) * p1 + (t - t1) / (t2 - t1) * p2
        let a3 = (t3 - t) / (t3 - t2) * p2 + (t - t2) / (t3 - t2) * p3
        let b1 = (t2 - t) / (t2 - t0) * a1 + (t - t0) / (t2 - t0) * a2
        let b2 = (t3 - t) / (t3 - t1) * a2 + (t - t1) / (t3 - t1) * a3
        return (t2 - t) / (t2 - t1) * b1 + (t - t1) / (t2 - t1) * b2
    }

    /// The curve's unit tangent at `u`, by a central difference, one-sided at an end.
    private static func tangent(_ knots: [SIMD3<Double>], _ times: [SIMD3<Double>]? = nil, at u: Double, spans: Int) -> SIMD3<Double> {
        let h = 1e-6
        let lo = max(u - h, 0), hi = min(u + h, Double(spans))
        let d = curve(knots, times, at: hi) - curve(knots, times, at: lo)
        return simd_length(d) > 0 ? simd_normalize(d) : SIMD3(0, 1, 0)
    }

    /// A span's knot times past its first, centripetal: each the one before plus the square root of the distance.
    private static func spanTime(_ p0: SIMD3<Double>, _ p1: SIMD3<Double>, _ p2: SIMD3<Double>, _ p3: SIMD3<Double>) -> SIMD3<Double> {
        let t1 = max(sqrt(simd_distance(p0, p1)), 1e-9)
        let t2 = t1 + max(sqrt(simd_distance(p1, p2)), 1e-9)
        let t3 = t2 + max(sqrt(simd_distance(p2, p3)), 1e-9)
        return SIMD3(t1, t2, t3)
    }

    private static func spanTimes(_ knots: [SIMD3<Double>]) -> [SIMD3<Double>] {
        (0 ..< max(knots.count - 3, 0)).map { spanTime(knots[$0], knots[$0 + 1], knots[$0 + 2], knots[$0 + 3]) }
    }
}
