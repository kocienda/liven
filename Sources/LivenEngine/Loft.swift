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
    /// The samples between each two rings where they differ, one a stretch between two stations; empty for `steps`
    /// between every two. A surface sampled for a size is given these (`Loft.sampling(within:)`), so a stretch that
    /// bends is laid close and a straight one is not.
    public var stepsEach: [Int] = []
    /// For a surface with relief whose hollows are toned: the depth, px, a point stands below the surface the rings
    /// give for each tone deeper it is painted (`SurfaceMesh.sunk`, `SurfacePaint.hollow`). 0 tones none.
    public var hollow: Double = 0
    /// The distance, px, on the surface over which the normals it is painted with are smoothed, so a bump smaller
    /// than it steps no tone (a mesh's `soften`). Its shape is unchanged. 0 paints the surface its own normals give,
    /// exactly.
    public var soften: Double = 0
    /// In place of one distance, a distance at each place on the surface (a mesh's `soften` that names a `fn`): the
    /// normals about a place are smoothed over the distance the map gives there, so a part of the surface may be
    /// smoothed far and a line beside it left as it is. Nil smooths by `soften` alone.
    public var softenMap: SoftenMap? = nil
    /// Whether the surface is painted with smoothed normals at all.
    public var softens: Bool { soften > 0 || softenMap != nil }
    /// The way the first ring's front is made square to the axis's tangent from.
    public var front: Direction3
    /// Raised and sunk parts of the surface's own skin, their heights added along the ringed surface's normal. A spec
    /// with none lofts the surface its rings give, exactly.
    public var reliefs: [ReliefSpec]
    /// For a surface with relief, the tolerance in px its grid is laid within over each relief: columns and rows laid
    /// closer there, unevenly, at the step the relief's edges and swells need. 0 lays the even grid alone.
    public var within: Double
    /// For a lock grown from a host: how its painted normals are blended toward its host's near its foot. Nil paints
    /// the surface its own normals give, exactly.
    public var meld: Meld?
    /// The surfaces this one crosses and is shaded into there. None paints the surface its own normals give, exactly.
    public var joins: [Join] = []
    /// Planes the surface is cut by, each leaving out what stands past it: an end left open on a slant.
    public var cuts: [Cut] = []
    /// Regions of the surface's own skin its carriers carry, each vertex's shares of them worked out once when it is
    /// made. None makes the surface its rings and reliefs give, exactly.
    public var carried: [CarriedRegionSpec] = []
    /// The surface given whole, as rings in space (`FreeLoft.swift`): where it is set the loft has no axis and no
    /// stations, `axis` and `stations` are empty, and both its ends are open. Nil lofts the rings along the axis.
    public var free: Free? = nil

    /// A plane through `at` in the space the loft is built in: the surface on the side `facing` looks to is left
    /// out, its rim on the plane, and given a wall `thick` px deep turned in from the rim where that is more than 0.
    public struct Cut: Hashable, Sendable {
        public var at: Point3
        public var facing: Direction3
        public var thick: Double
        /// A second plane, through `alsoAt` and looking `alsoFacing`: with one, only what stands past both planes
        /// is left out, a notch with a floor rather than an end cut off whole.
        public var alsoAt: Point3?
        public var alsoFacing: Direction3?

        public init(at: Point3, facing: Direction3, thick: Double = 0, alsoAt: Point3? = nil, alsoFacing: Direction3? = nil) {
            self.at = at
            self.facing = facing
            self.thick = thick
            self.alsoAt = alsoAt
            self.alsoFacing = alsoFacing
        }
    }

    /// A surface shaded into another where the two cross: each painted normal within `reach` px of the other's
    /// surface is blended toward the other's normal at its nearest place, by `share` where the two meet and not at
    /// all at the reach. Two surfaces each joined to the other by a half meet in one tone. Its shape is unchanged.
    /// `place` carries the other surface from the space it was lofted in into this one's, the identity where the
    /// two share a space, as two meshes of one part do.
    public struct Join: Hashable, Sendable {
        public var reach: Double
        public var share: Double
        public var host: MeldHost
        public var place: Transform3

        public init(reach: Double, share: Double, host: Loft, place: Transform3 = .identity) {
            self.reach = reach
            self.share = share
            self.host = MeldHost(host)
            self.place = place
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(reach)
            hasher.combine(share)
            hasher.combine(host)
            let m = place.matrix
            for column in [m.columns.0, m.columns.1, m.columns.2, m.columns.3] { hasher.combine(column) }
        }
    }

    /// A lock's foot melded into its host's tone: within `reach` px of its first ring, measured down its own surface,
    /// each painted normal is blended toward the host's normal at the host's nearest address, wholly at the foot and
    /// not at all at the reach, so the tone step crosses the join unbroken. Its shape is unchanged.
    public struct Meld: Hashable, Sendable {
        public var reach: Double
        /// The address on the host the lock grows from.
        public var address: SurfaceAddress
        public var host: MeldHost

        public init(reach: Double, address: SurfaceAddress, host: Loft) {
            self.reach = reach
            self.address = address
            self.host = MeldHost(host)
        }
    }

    public init(axis: [Point3], stations: [Station], around: Int = 32, steps: Int = 8, front: Direction3 = .near, reliefs: [ReliefSpec] = [], within: Double = 0, meld: Meld? = nil) {
        self.axis = axis
        self.stations = stations
        self.around = around
        self.steps = steps
        self.front = front
        self.reliefs = reliefs
        self.within = within
        self.meld = meld
    }

    /// This spec grown from an address on `host`: its axis, written in the frame there (x around, y along, z out of
    /// the surface) from `[0, 0, 0]`, carried into the host's space, and its first ring's front the host's way along.
    public func rooted(on host: Loft, at address: SurfaceAddress) -> LoftSpec {
        rooted(at: host.frame(at: address))
    }

    /// This spec grown from the frame `root` on a host's surface: x and y along the surface, z out of it, its origin
    /// the foot. Its axis, written in that frame from `[0, 0, 0]`, is carried into the host's space, and its first
    /// ring's front is the frame's y.
    public func rooted(at root: Transform3) -> LoftSpec {
        var spec = self
        spec.axis = axis.map { root.moved($0) }
        spec.front = root.applied(to: Direction3.up)
        return spec
    }
}

/// A distance at each place on a surface, px: `rows` rows from the surface's start to its end, each of `around`
/// places round it from its front, read between them by the address. Held by reference and equal by its numbers.
public final class SoftenMap: Hashable, Sendable {
    public let rows: Int, around: Int
    /// Row `r`'s place `c` stands at `r * around + c`.
    public let distances: [Double]

    public init?(rows: Int, around: Int, distances: [Double]) {
        guard rows >= 2, around >= 3, distances.count == rows * around, distances.allSatisfy({ $0.isFinite && $0 >= 0 }) else { return nil }
        (self.rows, self.around, self.distances) = (rows, around, distances)
    }

    /// The distance at the share `along` the surface and `degrees` round it.
    public func distance(along: Double, degrees: Double) -> Double {
        var turn = (degrees / 360).truncatingRemainder(dividingBy: 1)
        if turn < 0 { turn += 1 }
        let x = turn * Double(around), y = min(max(along, 0), 1) * Double(rows - 1)
        let c = min(Int(x), around - 1), r = min(Int(y), rows - 2), fx = x - Double(c), fy = y - Double(r)
        func at(_ r: Int, _ c: Int) -> Double { distances[r * around + c % around] }
        return (1 - fy) * ((1 - fx) * at(r, c) + fx * at(r, c + 1)) + fy * ((1 - fx) * at(r + 1, c) + fx * at(r + 1, c + 1))
    }

    public static func == (a: SoftenMap, b: SoftenMap) -> Bool { a === b || (a.rows == b.rows && a.around == b.around && a.distances == b.distances) }
    public func hash(into hasher: inout Hasher) {
        hasher.combine(rows)
        hasher.combine(around)
        hasher.combine(distances)
    }
}

/// The host a lock melds into, held by reference so a spec need not hold a spec, and equal by the host's spec alone:
/// two equal hosts meld a lock alike.
public final class MeldHost: Hashable, Sendable {
    public let loft: Loft

    public init(_ loft: Loft) { self.loft = loft }

    public static func == (a: MeldHost, b: MeldHost) -> Bool { a === b || a.loft.spec == b.loft.spec }
    public func hash(into hasher: inout Hasher) { hasher.combine(loft.spec) }
}

/// A surface lofted from rings along a smooth axis, every point of it addressed. The axis is a centripetal
/// Catmull-Rom curve measured by its length, the rings are carried along it on a frame that does not twist, and a
/// ring's measures between two stations are a Catmull-Rom over their shares. An address is read from these smooth
/// functions, not from the sampled grid, so it is exact; `mesh()` samples them.
public struct Loft: Sendable {
    public private(set) var spec: LoftSpec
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
    /// Whether the surface is given as rings in space, with none of the axis's tables.
    let isFree: Bool
    /// For a surface of rings in space, each written ring's mean and its polygon's unit normal; empty otherwise.
    let freeMeans: [SIMD3<Double>]
    let freeNormals: [SIMD3<Double>]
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
    /// For a surface painted softened (`LoftSpec.soften`): the grid's own normals before they were smoothed, and the
    /// smoothed ones before any meld or join, by which `risen` works the smoothing again; empty otherwise.
    private var ownNormals: [SIMD3<Double>] = []
    private var softNormals: [SIMD3<Double>] = []
    /// The grid's rows, shares along, and its columns, degrees round from 0: even, or laid closer over each relief.
    private(set) var alongs: [Double]
    private var columns: [Double]
    /// The grid's size, columns round by rows along: a reading for `liven timing --surfaces`.
    package var gridSize: (around: Int, along: Int) { (columns.count, alongs.count) }
    /// Whether the grid was laid closer over relief: an even grid's places are worked by division, as they always were.
    private var uneven = false
    /// For a grid laid closer over relief: where each relief's close columns and rows are wanted, a stretch of shares
    /// along and of degrees round from `lo`, and which columns the rest of the surface is drawn by. The grid's
    /// vertices are a row a place along and a column a place round throughout; `mesh()` joins only these.
    private var fine: [(along: ClosedRange<Double>, lo: Double, width: Double, alongStep: Double, roundStep: Double)] = []
    private var coarse: [Bool] = []
    private var coarseRows: [Bool] = []
    /// The height of each of the spec's reliefs, worked from the surface its rings give.
    private var reliefs: [SurfaceHeight] = []
    /// The share of each of the spec's carried regions, worked from the surface its rings give.
    private(set) var carriedHeights: [SurfaceHeight] = []
    /// What `risen(_:mesh:)` reads of each relief, worked out the first time it is asked and shared by every copy of
    /// this surface; a copy `risen` makes keeps its own.
    private var riseReaches = RiseReaches()
    /// For a surface `risen` stood at other rises, the written surface's grid and what is kept of it, by which art lifted
    /// on the written surface is carried onto this one (`restood(art:)`); nil for a surface lofted from its spec.
    private var written: (grid: [SIMD3<Double>], reaches: RiseReaches)?

    /// Samples a span the axis's length and frames are tabulated at.
    static let perSpan = 256
    /// The most vertices one mesh may have.
    static let vertexCap = 65_536
    /// The most vertices a surface with relief may have once its grid is laid closer over each relief.
    static let reliefVertexCap = 262_144

    public init(_ spec: LoftSpec) throws {
        self.spec = spec
        if let free = spec.free {
            self = try Loft(spec, free: free)
            return
        }
        isFree = false
        freeMeans = []
        freeNormals = []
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
        guard spec.within.isFinite, spec.within >= 0 else { throw LivenError("a loft's grid is laid within a tolerance of 0 or more, not \(spec.within)") }
        closedStart = Self.closes(spec.stations.first!.ring)
        closedEnd = Self.closes(spec.stations.last!.ring)
        guard spec.stepsEach.isEmpty || spec.stepsEach.count == spec.stations.count - 1, spec.stepsEach.allSatisfy({ (1 ... Self.stepsMost).contains($0) }) else {
            throw LivenError("a loft's steps for each stretch must be one a stretch, each from 1 to \(Self.stepsMost)")
        }
        let evenRows = (spec.stepsEach.isEmpty ? (spec.stations.count - 1) * spec.steps : spec.stepsEach.reduce(0, +)) + 1
        let vertices = evenRows * spec.around + (closedStart ? 0 : spec.around + 1) + (closedEnd ? 0 : spec.around + 1)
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

        alongs = []
        columns = []
        grid = []
        bounds = Box3(.origin, .origin)
        finestStep = 0
        try lay()
    }

    /// A surface of rings in space: its rings checked and their means and normals worked once, with no axis.
    private init(_ spec: LoftSpec, free: LoftSpec.Free) throws {
        self.spec = spec
        let tables = try Self.freeTables(spec, free: free)
        isFree = true
        freeMeans = tables.means
        freeNormals = tables.normals
        knots = []
        samples = []
        fronts = []
        tangentsAt = []
        pointsAt = []
        spanTimes = []
        length = 1
        reach = 1
        closedStart = false
        closedEnd = false
        alongs = []
        columns = []
        grid = []
        bounds = Box3(.origin, .origin)
        finestStep = 0
        try lay()
    }

    /// The share along at which each written ring stands: a station's own, or for a surface of rings in space ring
    /// `k` of its rows at `k / (rows - 1)`.
    var stationShares: [Double] {
        guard let free = spec.free else { return spec.stations.map(\.at) }
        return (0 ..< free.rows).map { Double($0) / Double(free.rows - 1) }
    }

    /// The grid, its reliefs and regions and its normals, made once the surface under them can be read.
    private mutating func lay() throws {
        // The grid, sampled once for the bounds and the finest step.
        let shares = stationShares
        var alongs: [Double] = []
        for (i, (a, b)) in zip(shares, shares.dropFirst()).enumerated() {
            let steps = spec.stepsEach.isEmpty ? spec.steps : spec.stepsEach[i]
            for k in 0 ..< steps { alongs.append(a + (b - a) * Double(k) / Double(steps)) }
        }
        alongs.append(1)
        self.alongs = alongs
        columns = (0 ..< spec.around).map { 360 * Double($0) / Double(spec.around) }
        grid = []
        bounds = Box3(.origin, .origin)
        finestStep = 0
        // Each relief is measured on the ringed surface, before any relief is added to it.
        if !spec.reliefs.isEmpty {
            var heights: [SurfaceHeight] = []
            for relief in spec.reliefs { heights.append(try SurfaceHeight(relief: relief, on: self)) }
            reliefs = heights
            if spec.within > 0 {
                let evenColumns = columns, evenAlongs = self.alongs
                (columns, self.alongs, fine) = try laid(within: spec.within)
                // The columns the surface is drawn by away from relief: the one nearest each even column.
                var marks = [Bool](repeating: false, count: columns.count)
                var c = 0
                for even in evenColumns {
                    while c + 1 < columns.count, abs(columns[c + 1] - even) <= abs(columns[c] - even) { c += 1 }
                    marks[c] = true
                }
                marks[0] = true
                coarse = marks
                var rowMarks = [Bool](repeating: false, count: self.alongs.count)
                var r = 0
                for even in evenAlongs {
                    while r + 1 < self.alongs.count, abs(self.alongs[r + 1] - even) <= abs(self.alongs[r] - even) { r += 1 }
                    rowMarks[r] = true
                }
                rowMarks[0] = true
                rowMarks[rowMarks.count - 1] = true
                coarseRows = rowMarks
                uneven = true
            }
        }
        // Each carried region is measured on the ringed surface too, after the reliefs a seam names.
        for (k, region) in spec.carried.enumerated() {
            var seam: SurfaceHeight?
            if let s = region.seam {
                guard spec.reliefs.indices.contains(s), spec.reliefs[s].open else {
                    throw LivenError("carried region \(k + 1)'s seam names relief \(s + 1), which is not an open relief of the same surface")
                }
                seam = reliefs[s]
            }
            carriedHeights.append(try SurfaceHeight(carried: region, on: self, seam: seam))
        }
        let rows = self.alongs.count, around = columns.count
        let rowAlongs = self.alongs, rowColumns = columns, shaped = self
        let made = Loft.across(rows * around) { i in shaped.position(at: SurfaceAddress(rowAlongs[i / around], rowColumns[i % around])) }
        var finest = Double.infinity
        for r in 0 ..< rows {
            for c in 0 ..< around {
                let here = made[r * around + c]
                let next = simd_distance(here, made[r * around + (c + 1) % around])
                if next > 1e-9 { finest = min(finest, next) }
                if r + 1 < rows {
                    let up = simd_distance(here, made[(r + 1) * around + c])
                    if up > 1e-9 { finest = min(finest, up) }
                }
            }
        }
        grid = made
        bounds = Box3(holding: made.map { Point3($0) }) ?? Box3(.origin, .origin)
        finestStep = finest.isFinite ? finest : 0
        let addresses = gridAddresses, placed = self
        gridNormals = Loft.across(addresses.count) { placed.normal(at: addresses[$0]).vector }
        // Softened before it is melded or joined: a meld and a join each blend toward another surface's normals by a
        // share that is whole at the foot or the crossing, so worked last they still meet that surface exactly, where
        // smoothing after them would pull the meeting line's normals back toward this surface's own.
        if spec.softens {
            ownNormals = gridNormals
            softNormals = softened(gridNormals)
            gridNormals = softNormals
        }
        if let meld = spec.meld, meld.reach > 0 { gridNormals = melded(gridNormals, into: meld) }
        for join in spec.joins where join.reach > 0 && join.share > 0 { gridNormals = joined(gridNormals, with: join) }
    }

    // MARK: Softening the painted normals

    /// `normals`, the grid's, each made the weighted mean of its neighbors' within the spec's `soften` px of it, so a
    /// bump smaller than that turns no normal far enough to step a tone. The distance is measured on the grid, by
    /// its own steps' lengths, first round each row and then along each column, never through space, so a part of
    /// the surface folded back near a vertex is not mixed into it. Round, a row wraps and each neighbor counts once;
    /// along, a column stops at an open end and is walked on across an end that closes at a point, into the column
    /// half a turn round. A neighbor weighs by how near it stands, falling smoothly to nothing at the distance, and
    /// by how nearly it faces the vertex's own way, one that faces a quarter turn or more away counting for nothing,
    /// so a part thinner than the distance keeps its roundness. The mean is taken over the surface's length and not
    /// its vertices: each step between two vertices counts by its length, the last cut where it passes the distance,
    /// so rows laid close together, over a ring's bump or a relief, weigh no more than the stretch they cover.
    private func softened(_ normals: [SIMD3<Double>]) -> [SIMD3<Double>] {
        let rows = alongs.count, around = columns.count, count = rows * around
        guard spec.softens, rows >= 2, around >= 3, grid.count == count, normals.count == count else { return normals }
        let grid = self.grid
        // The distance each vertex is smoothed over: the spec's one, or its map's where the vertex stands.
        let reaches: [Double]
        if let map = spec.softenMap {
            let alongs = self.alongs, columns = self.columns
            reaches = (0 ..< count).map { map.distance(along: alongs[$0 / around], degrees: columns[$0 % around]) }
        } else {
            reaches = [Double](repeating: spec.soften, count: count)
        }
        func weight(_ run: Double, _ reach: Double) -> Double {
            let s = run / reach, k = 1 - s * s
            return k * k
        }
        let most = (around - 1) / 2
        let round = Loft.across(count) { i in
            let first = i - i % around, c = i % around, own = normals[i], reach = reaches[i]
            guard reach > 0 else { return own }
            var sum = SIMD3<Double>(repeating: 0)
            for k in 0 ..< 2 {
                let way = k == 0 ? 1 : around - 1
                var run = 0.0, at = c, last = own
                for _ in 0 ..< most {
                    let next = (at + way) % around
                    let step = simd_distance(grid[first + at], grid[first + next])
                    guard run + step < reach else {
                        sum += (reach - run) / 2 * last
                        break
                    }
                    run += step
                    at = next
                    let n = normals[first + at]
                    let term = weight(run, reach) * max(0, simd_dot(own, n)) * n
                    sum += step / 2 * (last + term)
                    last = term
                }
            }
            return simd_length(sum) > 1e-12 ? simd_normalize(sum) : own
        }
        // The column half a turn round from each, where a walk comes out across an end that closes at a point.
        let opposite: [Int] = columns.map { degrees in
            let (c, share) = column(holding: (degrees + 180).truncatingRemainder(dividingBy: 360))
            return (share >= 0.5 ? c + 1 : c) % around
        }
        let closedStart = self.closedStart, closedEnd = self.closedEnd
        return Loft.across(count) { i in
            let own = round[i], reach = reaches[i]
            guard reach > 0 else { return own }
            var sum = SIMD3<Double>(repeating: 0)
            for k in 0 ..< 2 {
                var run = 0.0, row = i / around, col = i % around, step = k == 0 ? 1 : -1, crossed = false, last = own
                while true {
                    var nextRow = row + step, nextCol = col
                    if nextRow < 0 || nextRow >= rows {
                        guard !crossed, nextRow < 0 ? closedStart : closedEnd else { break }
                        crossed = true
                        step = -step
                        nextCol = opposite[col]
                        nextRow = row + step
                    }
                    let length = simd_distance(grid[row * around + col], grid[nextRow * around + nextCol])
                    guard run + length < reach else {
                        sum += (reach - run) / 2 * last
                        break
                    }
                    run += length
                    (row, col) = (nextRow, nextCol)
                    let n = round[row * around + col]
                    let term = weight(run, reach) * max(0, simd_dot(own, n)) * n
                    sum += length / 2 * (last + term)
                    last = term
                }
            }
            return simd_length(sum) > 1e-12 ? simd_normalize(sum) : own
        }
    }

    // MARK: Shading a surface into one it crosses

    /// `normals`, the grid's, blended toward the normals of the surface `join` names near where the two cross: each
    /// vertex within the reach of that surface takes a share of its normal at its nearest grid vertex, found by a
    /// coarse pass over its grid and then the vertices about the nearest of those. The part of that surface buried
    /// inside this one is passed over, since nothing of it is seen and its normals face nowhere this surface does.
    private func joined(_ normals: [SIMD3<Double>], with join: LoftSpec.Join) -> [SIMD3<Double>] {
        let host = join.host.loft
        let rows = host.alongs.count, around = host.columns.count
        guard rows > 1, around > 2, host.grid.count == rows * around else { return normals }
        // The other surface as it stands in this one's space: its own grid where the two share one.
        let hostGrid: [SIMD3<Double>], hostNormals: [SIMD3<Double>], hostBounds: Box3
        if join.place == .identity {
            (hostGrid, hostNormals, hostBounds) = (host.grid, host.gridNormals, host.bounds)
        } else {
            let place = join.place
            hostGrid = host.grid.map { place.moved(Point3($0)).vector }
            hostNormals = host.gridNormals.map { n in
                let turned = place.applied(to: Direction3(n)).vector, length = simd_length(turned)
                return length > 1e-12 ? turned / length : n
            }
            hostBounds = Box3(holding: hostGrid.map { Point3($0) }) ?? host.bounds
        }
        let stepR = max(1, rows / 48), stepC = max(1, around / 48)
        // Whether a point stands inside this surface: found in the ring whose plane it lies nearest, by whether it
        // stands nearer that ring's middle than the ring does the same way out.
        let ownRows = alongs.count, ownAround = columns.count
        let frames = alongs.map { axisFrame(along: $0) }
        let middles: [SIMD3<Double>] = (0 ..< ownRows).map { r in
            (0 ..< ownAround).reduce(SIMD3<Double>.zero) { $0 + grid[r * ownAround + $1] } / Double(ownAround)
        }
        func holds(_ q: SIMD3<Double>) -> Bool {
            var row = 0, off = Double.infinity
            for r in 0 ..< ownRows {
                let d = abs(simd_dot(q - middles[r], frames[r].tangent))
                if d < off { (row, off) = (r, d) }
            }
            let gap = simd_distance(middles[row], middles[row == 0 ? min(1, ownRows - 1) : row - 1])
            guard off <= gap else { return false }
            let out = q - middles[row], far = simd_length(out)
            guard far > 1e-9 else { return true }
            var best = 0, most = -Double.infinity
            for c in 0 ..< ownAround {
                let v = grid[row * ownAround + c] - middles[row], l = simd_length(v)
                guard l > 1e-9 else { continue }
                let d = simd_dot(v, out) / l
                if d > most { (best, most) = (c, d) }
            }
            return far < simd_length(grid[row * ownAround + best] - middles[row])
        }
        let buried = isFree ? [Bool](repeating: false, count: hostGrid.count) : hostGrid.map(holds)
        var coarse: [(r: Int, c: Int)] = []
        for r in stride(from: 0, to: rows, by: stepR) { for c in stride(from: 0, to: around, by: stepC) where !buried[r * around + c] { coarse.append((r, c)) } }
        guard !coarse.isEmpty else { return normals }
        let reach = SIMD3<Double>(repeating: join.reach)
        let lo = hostBounds.min.vector - reach, hi = hostBounds.max.vector + reach
        let own = grid
        return Loft.across(own.count) { i in
            let p = own[i]
            guard p.x >= lo.x, p.y >= lo.y, p.z >= lo.z, p.x <= hi.x, p.y <= hi.y, p.z <= hi.z else { return normals[i] }
            var best = (r: 0, c: 0), least = Double.infinity
            for at in coarse {
                let d = simd_distance_squared(hostGrid[at.r * around + at.c], p)
                if d < least { (best, least) = (at, d) }
            }
            // Its normal there is the normals about the nearest vertex, each weighed by how near it stands, so the
            // blend does not step from one of its vertices to the next.
            var window: [(k: Int, d: Double)] = []
            let first = max(best.r - 2 * stepR, 0), last = min(best.r + 2 * stepR, rows - 1)
            for r in first ... last {
                for dc in -2 * stepC ... 2 * stepC {
                    let k = r * around + (best.c + dc + around) % around
                    guard !buried[k] else { continue }
                    let d = simd_distance_squared(hostGrid[k], p)
                    window.append((k, d))
                    if d < least { least = d }
                }
            }
            // How far it stands from the other is measured to the other's surface, the triangles between its
            // vertices, so a grid laid wider than the reach is met between its vertices as at them.
            var near = least
            for r in first ..< last {
                for dc in -2 * stepC ..< 2 * stepC {
                    let c0 = (best.c + dc + around) % around, c1 = (c0 + 1) % around
                    let k00 = r * around + c0, k01 = r * around + c1, k10 = k00 + around, k11 = k01 + around
                    for (a, b, c) in [(k00, k01, k11), (k00, k11, k10)] where !(buried[a] && buried[b] && buried[c]) {
                        near = min(near, simd_distance_squared(Loft.nearest(to: p, on: hostGrid[a], hostGrid[b], hostGrid[c]), p))
                    }
                }
            }
            let s = near.squareRoot() / join.reach
            guard s < 1 else { return normals[i] }
            let w = join.share * (1 - s * s * (3 - 2 * s))
            let soft = join.reach * join.reach / 4
            var theirs = SIMD3<Double>.zero
            for (k, d) in window { theirs += exp(-(d - least) / soft) * hostNormals[k] }
            guard simd_length(theirs) > 1e-12 else { return normals[i] }
            let blended = (1 - w) * normals[i] + w * simd_normalize(theirs)
            return simd_length(blended) > 1e-12 ? simd_normalize(blended) : normals[i]
        }
    }

    /// The point of the triangle `a`, `b`, `c` nearest `p`: inside it, on an edge or at a corner.
    static func nearest(to p: SIMD3<Double>, on a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>) -> SIMD3<Double> {
        let ab = b - a, ac = c - a, ap = p - a
        let d1 = simd_dot(ab, ap), d2 = simd_dot(ac, ap)
        if d1 <= 0, d2 <= 0 { return a }
        let bp = p - b, d3 = simd_dot(ab, bp), d4 = simd_dot(ac, bp)
        if d3 >= 0, d4 <= d3 { return b }
        let vc = d1 * d4 - d3 * d2
        if vc <= 0, d1 >= 0, d3 <= 0 { return d1 - d3 > 1e-18 ? a + d1 / (d1 - d3) * ab : a }
        let cp = p - c, d5 = simd_dot(ab, cp), d6 = simd_dot(ac, cp)
        if d6 >= 0, d5 <= d6 { return c }
        let vb = d5 * d2 - d1 * d6
        if vb <= 0, d2 >= 0, d6 <= 0 { return d2 - d6 > 1e-18 ? a + d2 / (d2 - d6) * ac : a }
        let va = d3 * d6 - d5 * d4
        if va <= 0, d4 - d3 >= 0, d5 - d6 >= 0 {
            let along = (d4 - d3) + (d5 - d6)
            return along > 1e-18 ? b + (d4 - d3) / along * (c - b) : b
        }
        let all = va + vb + vc
        guard all > 1e-18 else { return a }
        return a + vb / all * ab + vc / all * ac
    }

    /// `body(i)` for each `i` below `count`, in order, worked across the cores in runs where there are enough to be
    /// worth it: a loft's grid is thousands of places, each worked out from the spec alone.
    static func across(_ count: Int, _ body: (Int) -> SIMD3<Double>) -> [SIMD3<Double>] {
        guard count >= 4096 else { return (0 ..< count).map(body) }
        let run = 512, runs = (count + run - 1) / run
        return [SIMD3<Double>](unsafeUninitializedCapacity: count) { buffer, filled in
            let base = buffer.baseAddress!
            DispatchQueue.concurrentPerform(iterations: runs) { k in
                for i in k * run ..< min(count, (k + 1) * run) { (base + i).initialize(to: body(i)) }
            }
            filled = count
        }
    }

    // MARK: Melding a lock into its host

    /// `normals`, the grid's, blended toward the host's normal near the foot: each vertex's distance from its first
    /// ring measured down its column of the grid, its weight the smooth fall from 1 at the foot to 0 at the reach, and
    /// the host's normal taken at the address nearest the vertex, found from the root's frame and refined on the host.
    private func melded(_ normals: [SIMD3<Double>], into meld: LoftSpec.Meld) -> [SIMD3<Double>] {
        let host = meld.host.loft, rows = alongs.count, around = columns.count
        var out = normals
        for c in 0 ..< around {
            var run = 0.0
            for r in 0 ..< rows {
                if r > 0 { run += simd_distance(grid[r * around + c], grid[(r - 1) * around + c]) }
                guard run < meld.reach else { break }
                let s = run / meld.reach, w = 1 - s * s * (3 - 2 * s)
                let i = r * around + c
                let near = host.nearestAddress(to: grid[i], from: meld.address)
                let blended = (1 - w) * normals[i] + w * host.normal(at: near).vector
                if simd_length(blended) > 1e-12 { out[i] = simd_normalize(blended) }
            }
        }
        return out
    }

    /// The address on this surface nearest a point that stands near `start`: stepped from `start` by the point's
    /// offset along the surface's two ways there, three times.
    package func nearestAddress(to p: SIMD3<Double>, from start: SurfaceAddress) -> SurfaceAddress {
        var a = start
        for _ in 0 ..< 3 {
            let ways = tangents(at: a)
            let off = p - position(at: a)
            guard ways.perDegree > 1e-9, ways.perShare > 1e-9 else { break }
            a.around += simd_dot(off, ways.around.vector) / ways.perDegree
            a.along = min(max(a.along + simd_dot(off, ways.along.vector) / ways.perShare, 0), 1)
        }
        return a
    }

    /// The bytes this loft holds besides its spec: its axis tables, its grid and the grid's normals.
    package var heldBytes: Int {
        let v = MemoryLayout<SIMD3<Double>>.stride
        return (knots.count + fronts.count + tangentsAt.count + pointsAt.count + grid.count + gridNormals.count + ownNormals.count + softNormals.count + freeMeans.count + freeNormals.count) * v + reliefs.reduce(0) { $0 + $1.heldBytes } + carriedHeights.reduce(0) { $0 + $1.heldBytes }
            + samples.count * MemoryLayout<(u: Double, length: Double)>.stride + (alongs.count + columns.count) * MemoryLayout<Double>.stride
    }

    // MARK: Laying a grid over relief

    /// The columns and rows of a surface with relief laid within `tolerance`: the even grid, and over each relief's
    /// flat box, a step past it either way, columns and rows as close as its edges and swells need
    /// (`SurfaceHeight.flatStep(within:)`), the closer winning where two meet, every station's row kept. A grid past
    /// `reliefVertexCap` is laid again with every relief's step grown until it is within.
    private func laid(within tolerance: Double) throws -> (columns: [Double], alongs: [Double], fine: [(along: ClosedRange<Double>, lo: Double, width: Double, alongStep: Double, roundStep: Double)]) {
        let evenColumns = columns, evenAlongs = alongs
        var coarser = 1.0
        for _ in 0 ..< 64 {
            var round: [Span] = [], along: [Span] = []
            var fine: [(along: ClosedRange<Double>, lo: Double, width: Double, alongStep: Double, roundStep: Double)] = []
            for relief in reliefs {
                guard let box = relief.box else { continue }
                let step = relief.flatStep(within: tolerance) * coarser
                round.append(Span(lo: relief.address.around + (box.lo.x - step) / relief.perDegree,
                                  hi: relief.address.around + (box.hi.x + step) / relief.perDegree, step: step / relief.perDegree))
                along.append(Span(lo: relief.address.along - (box.hi.y + step) / relief.perShare,
                                  hi: relief.address.along - (box.lo.y - step) / relief.perShare, step: step / relief.perShare))
                var lo = round[round.count - 1].lo.truncatingRemainder(dividingBy: 360)
                if lo < 0 { lo += 360 }
                fine.append((along[along.count - 1].lo ... along[along.count - 1].hi, lo, round[round.count - 1].hi - round[round.count - 1].lo,
                             along[along.count - 1].step, round[round.count - 1].step))
            }
            let laidColumns = Self.laid(evenColumns, over: round, period: 360, keeping: [0])
            let laidAlongs = Self.laid(evenAlongs, over: along, period: nil, keeping: stationShares)
            let count = laidAlongs.count * laidColumns.count + (closedStart ? 0 : laidColumns.count + 1) + (closedEnd ? 0 : laidColumns.count + 1)
            if count <= Self.reliefVertexCap { return (laidColumns, laidAlongs, fine) }
            coarser *= max(1.05, (Double(count) / Double(Self.reliefVertexCap)).squareRoot())
        }
        throw LivenError("a surface with relief could not be laid within \(Self.reliefVertexCap) vertices")
    }

    /// A stretch of a grid's columns or rows laid `step` apart.
    private struct Span {
        var lo: Double, hi: Double, step: Double
    }

    /// `even` with every place inside a span, or within half its step of one, taken out and the span's own places
    /// put in, the spans first made whole round a `period` and joined where they meet, and every place of `keeping`
    /// kept. Rising, each place once.
    private static func laid(_ even: [Double], over spans: [Span], period: Double?, keeping: [Double]) -> [Double] {
        let lowest = even.first ?? 0, highest = period ?? (even.last ?? 1)
        var pieces: [Span] = []
        for span in spans where span.hi > span.lo && span.step > 0 {
            if let period {
                if span.hi - span.lo >= period { pieces.append(Span(lo: 0, hi: period, step: span.step)); continue }
                var lo = span.lo.truncatingRemainder(dividingBy: period)
                if lo < 0 { lo += period }
                let hi = lo + span.hi - span.lo
                if hi > period {
                    pieces.append(Span(lo: lo, hi: period, step: span.step))
                    pieces.append(Span(lo: 0, hi: hi - period, step: span.step))
                } else {
                    pieces.append(Span(lo: lo, hi: hi, step: span.step))
                }
            } else {
                let lo = max(span.lo, lowest), hi = min(span.hi, highest)
                if hi > lo { pieces.append(Span(lo: lo, hi: hi, step: span.step)) }
            }
        }
        pieces.sort { $0.lo < $1.lo }
        var joined: [Span] = []
        for piece in pieces {
            if let last = joined.last, piece.lo <= last.hi {
                joined[joined.count - 1] = Span(lo: last.lo, hi: max(last.hi, piece.hi), step: min(last.step, piece.step))
            } else {
                joined.append(piece)
            }
        }
        var places = even.filter { p in !joined.contains { p > $0.lo - $0.step / 2 && p < $0.hi + $0.step / 2 } }
        for span in joined {
            let n = max(1, Int(((span.hi - span.lo) / span.step).rounded(.up)))
            for k in 0 ... n { places.append(span.lo + (span.hi - span.lo) * Double(k) / Double(n)) }
        }
        places += keeping
        if let period { places = places.filter { $0 < period } }
        places.sort()
        var once: [Double] = []
        for p in places where once.last.map({ p - $0 > 1e-9 }) ?? true { once.append(p) }
        // A station's place is kept exactly, though a span's place stood within a hair of it.
        for k in keeping { if let i = once.firstIndex(where: { abs($0 - k) <= 1e-9 }) { once[i] = k } }
        return once
    }

    // MARK: Sampling

    /// The most samples a ring and a stretch between two rings may have.
    static let aroundMost = 256, stepsMost = 64

    /// The vertices a loft of this spec's rings sampled at `around` and `steps` has.
    private func vertices(around: Int, steps: [Int]) -> Int {
        let rows = steps.reduce(0, +) + 1
        return rows * around + (closedStart ? 0 : around + 1) + (closedEnd ? 0 : around + 1)
    }

    /// The sampling at which the grid stands within `tolerance` of the smooth surface, never below the spec's own:
    /// `around` the least multiple of 4 at which a chord of the widest ring stands that near its arc, and for each
    /// stretch between two stations (`each`) the spec's own steps grown by the square root of how far past the
    /// tolerance the middle of a chord between two of its rows stands from the surface, and then until its chords
    /// hold as laid, so a stretch that bends is laid close and a straight one is not; `steps` is the most of them.
    /// Held to `aroundMost` and `stepsMost`, and
    /// then lowered, the steps first, until the loft is within `vertexCap`. For a surface with relief this is the
    /// grid its rings need, measured on the ringed surface; what its reliefs need is laid over it by the spec's
    /// `within`.
    package func sampling(within tolerance: Double) -> (around: Int, steps: Int, each: [Int]) {
        let shares = stationShares
        let stretches = shares.count - 1
        guard tolerance > 0 else { return (spec.around, spec.steps, [Int](repeating: spec.steps, count: stretches)) }
        if isFree { return freeSampling(within: tolerance) }
        let rows = alongs.count, base = columns.count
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
        var each = stretchSteps(within: tolerance, places: 8)
        while vertices(around: around, steps: each) > Self.vertexCap {
            if let most = each.max(), most > spec.steps {
                each = each.map { $0 == most ? $0 - 1 : $0 }
            } else if around > spec.around { around -= 4 } else { break }
        }
        return (max(around, spec.around), each.max() ?? spec.steps, each)
    }

    /// The steps each stretch between two stations needs for its rows' chords to stand within `tolerance` of the
    /// surface, never below the spec's own and held to `stepsMost`: the spec's steps grown by the square root of how
    /// far past the tolerance the middle of a chord between two of its rows stands from the surface, and then until
    /// its chords hold as laid. Measured at `places` places round, evenly apart from 0°.
    func stretchSteps(within tolerance: Double, places: Int) -> [Int] {
        let shares = stationShares
        let stretches = shares.count - 1
        let rows = alongs.count
        // How far the middle of a chord between two rows stands from the surface, at a few places round: the ringed
        // surface's, since what a relief needs is laid by `within` and a few places would only alias it.
        let surface: (SurfaceAddress) -> SIMD3<Double> = !reliefs.isEmpty ? { self.ringedPosition(at: $0) } : { self.position(at: $0) }
        var strays = [Double](repeating: 0, count: stretches)
        var stretch = 0
        for r in 0 ..< rows - 1 {
            let a = alongs[r], b = alongs[r + 1]
            let middle = (a + b) / 2
            while stretch + 1 < stretches, shares[stretch + 1] <= middle { stretch += 1 }
            for k in 0 ..< places {
                let angle = Double(k) * 360 / Double(places)
                let chord = (surface(SurfaceAddress(a, angle)) + surface(SurfaceAddress(b, angle))) / 2
                strays[stretch] = max(strays[stretch], simd_distance(chord, surface(SurfaceAddress(middle, angle))))
            }
        }
        var each = strays.map { stray -> Int in
            let steps = stray > tolerance ? Int((Double(spec.steps) * (stray / tolerance).squareRoot()).rounded(.up)) : spec.steps
            return min(steps, max(Self.stepsMost, spec.steps))
        }
        // The square root is an estimate, true where a stretch bends evenly: each stretch grown past its written
        // steps is measured again as it would be laid, and given more until its chords hold.
        let most = max(Self.stepsMost, spec.steps)
        for i in 0 ..< stretches where each[i] > spec.steps {
            let from = shares[i], to = shares[i + 1]
            func holds(_ steps: Int) -> Bool {
                for k in 0 ..< steps {
                    let a = from + (to - from) * Double(k) / Double(steps), b = from + (to - from) * Double(k + 1) / Double(steps)
                    for j in 0 ..< places {
                        let angle = Double(j) * 360 / Double(places)
                        let chord = (surface(SurfaceAddress(a, angle)) + surface(SurfaceAddress(b, angle))) / 2
                        if simd_distance(chord, surface(SurfaceAddress((a + b) / 2, angle))) > tolerance { return false }
                    }
                }
                return true
            }
            while each[i] < most, !holds(each[i]) { each[i] = min(most, each[i] + max(1, each[i] / 12)) }
        }
        return each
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
        // A surface with relief is no longer a ring placed on the axis's frame, so its point and normal are its own.
        guard reliefs.isEmpty, !isFree else { return (position(at: a), normal(at: a).vector) }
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
        let rows = alongs.count, around = columns.count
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
        let (c, u) = column(holding: turned)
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

    /// How long a degree around and a unit share along are at an address, measured as flat art and a region about
    /// the address are measured: on the surface its rings alone give, so a place written flat about an address on a
    /// host with relief is where its relief's region says it is, however steep the relief stands there. On a surface
    /// with no relief, the lengths `tangents(at:)` gives.
    package func flatWays(at a: SurfaceAddress) -> (perDegree: Double, perShare: Double) {
        guard !reliefs.isEmpty else {
            let ways = tangents(at: a)
            return (ways.perDegree, ways.perShare)
        }
        let along = min(max(a.along, 0), 1), hd = 1e-3, hs = 1e-5
        let aroundWay = (ringedPosition(at: SurfaceAddress(along, a.around + hd)) - ringedPosition(at: SurfaceAddress(along, a.around - hd))) / (2 * hd)
        let low = max(along - hs, 0), high = min(along + hs, 1)
        let alongWay = (ringedPosition(at: SurfaceAddress(high, a.around)) - ringedPosition(at: SurfaceAddress(low, a.around))) / (high - low)
        return (simd_length(aroundWay), simd_length(alongWay))
    }

    /// The surface's own grid step at an address, in its px: the shorter of the step from one sample of its ring to
    /// the next and the step from its ring to the next ring sampled, each measured by the surface's lengths there.
    package func gridStep(at a: SurfaceAddress) -> Double {
        let along = min(max(a.along, 0), 1)
        let ways = tangents(at: SurfaceAddress(along, a.around))
        let i = max(0, min(alongs.count - 2, (alongs.lastIndex { $0 <= along } ?? 0)))
        var turned = a.around.truncatingRemainder(dividingBy: 360)
        if turned < 0 { turned += 360 }
        let round = uneven ? ways.perDegree * columnWidth(column(holding: turned).index) : ways.perDegree * 360 / Double(spec.around)
        let steps = [round, ways.perShare * (alongs[i + 1] - alongs[i])].filter { $0 > 1e-9 }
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
        alongs.flatMap { along in columns.map { SurfaceAddress(along, $0) } }
    }

    /// The degrees from column `c` to the next, round to 360 past the last.
    private func columnWidth(_ c: Int) -> Double {
        guard uneven else { return 360 / Double(columns.count) }
        return (c + 1 < columns.count ? columns[c + 1] : 360) - columns[c]
    }

    /// The column whose stretch holds `turned` degrees, 0 to 360, and the share of the stretch it stands at. Even
    /// columns are found by division, as they always were; laid ones by halves.
    private func column(holding turned: Double) -> (index: Int, share: Double) {
        let around = columns.count
        guard uneven else {
            let x = turned / 360 * Double(around)
            let c = min(Int(x), around - 1)
            return (c, min(max(x - Double(c), 0), 1))
        }
        var lo = 0, hi = around - 1
        while hi > lo {
            let mid = (lo + hi + 1) / 2
            if columns[mid] <= turned { lo = mid } else { hi = mid - 1 }
        }
        let width = columnWidth(lo)
        return (lo, width > 0 ? min(max((turned - columns[lo]) / width, 0), 1) : 0)
    }

    /// The share of the axis's length from its start to its `k`th written point, 0 at the first and 1 at the last:
    /// where a vertex's `along` stands at that point.
    public func share(atAxisPoint k: Int) -> Double {
        if isFree { return min(max(Double(k) / Double(freeMeans.count - 1), 0), 1) }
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
        let around = columns.count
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
        // On a grid laid closer over relief, the surface is drawn close only where a relief lies: the grid's coarse
        // rows and columns cut it into cells, a cell a relief's stretch touches drawn by the rows and columns in it
        // that relief wants, and any other as one piece, each piece a fan from its first corner through the
        // vertices its neighbors put on its sides, so no edge is left open between two cells drawn differently.
        var rings: [Int: [Int]]? = nil
        if uneven, !fine.isEmpty, coarse.count == around, coarseRows.count == rows {
            let cuts = (0 ..< around).filter { coarse[$0] } + [around]
            let bands = (0 ..< rows).filter { coarseRows[$0] }
            func degrees(_ c: Int) -> Double { c == around ? 360 : columns[c] }
            func vertex(_ r: Int, _ c: Int) -> UInt32 { c == around ? seam + UInt32(r) : UInt32(r * around + c) }
            let across = cuts.count - 1, down = bands.count - 1
            // What each cell's reliefs want of it: the closest step along and round of those whose stretch touches it,
            // and none where none does.
            var wantAlong = [Double](repeating: .infinity, count: across * down), wantRound = wantAlong
            for b in 0 ..< down {
                let lo = alongs[bands[b]], hi = alongs[bands[b + 1]]
                for stretch in fine where lo <= stretch.along.upperBound + 1e-9 && hi >= stretch.along.lowerBound - 1e-9 {
                    for k in 0 ..< across {
                        let from = degrees(cuts[k]), to = degrees(cuts[k + 1])
                        var touches = stretch.width >= 360
                        for turn in [0.0, -360.0] where from <= stretch.lo + turn + stretch.width + 1e-9 && to >= stretch.lo + turn - 1e-9 {
                            touches = true
                        }
                        guard touches else { continue }
                        wantAlong[b * across + k] = min(wantAlong[b * across + k], stretch.alongStep)
                        wantRound[b * across + k] = min(wantRound[b * across + k], stretch.roundStep)
                    }
                }
            }
            // The grid's lines a cell is drawn by: of those strictly inside it, the fewest that leave no two it keeps
            // farther apart than its reliefs want, so a line laid for a relief elsewhere along its row or column is
            // not drawn here.
            func thinned(_ lo: Int, _ hi: Int, want: Double, at: (Int) -> Double) -> [Int] {
                guard want.isFinite, hi - lo > 1 else { return [] }
                var kept: [Int] = [], last = at(lo)
                for i in lo + 1 ..< hi where at(i + 1) - last > want * (1 + 1e-6) {
                    kept.append(i)
                    last = at(i)
                }
                return kept
            }
            var keptRows = [[Int]](repeating: [], count: across * down), keptColumns = keptRows
            for b in 0 ..< down {
                for k in 0 ..< across where wantAlong[b * across + k].isFinite {
                    keptRows[b * across + k] = thinned(bands[b], bands[b + 1], want: wantAlong[b * across + k]) { alongs[$0] }
                    keptColumns[b * across + k] = thinned(cuts[k], cuts[k + 1], want: wantRound[b * across + k], at: degrees)
                }
            }
            func merged(_ a: [Int], _ b: [Int]) -> [Int] {
                if a.isEmpty { return b }
                if b.isEmpty { return a }
                var out: [Int] = [], i = 0, j = 0
                while i < a.count || j < b.count {
                    let next = j >= b.count || (i < a.count && a[i] <= b[j]) ? a[i] : b[j]
                    if i < a.count, a[i] == next { i += 1 }
                    if j < b.count, b[j] == next { j += 1 }
                    out.append(next)
                }
                return out
            }
            // The rows that put a vertex on the side cells `k - 1` and `k` of band `b` share, and the columns that put
            // one on the side cell `k` of bands `b - 1` and `b` share: each side is drawn by both cells' lines, so
            // no edge is left open between two cells drawn by different lines.
            func rowsOn(_ b: Int, _ k: Int) -> [Int] {
                merged(keptRows[b * across + (k - 1 + across) % across], keptRows[b * across + k % across])
            }
            func columnsOn(_ b: Int, _ k: Int) -> [Int] {
                merged(b > 0 ? keptColumns[(b - 1) * across + k] : [], b < down ? keptColumns[b * across + k] : [])
            }
            for b in 0 ..< down {
                for k in 0 ..< across {
                    let rowsIn = [bands[b]] + keptRows[b * across + k] + [bands[b + 1]]
                    let columnsIn = [cuts[k]] + keptColumns[b * across + k] + [cuts[k + 1]]
                    let top = columnsOn(b, k), bottom = columnsOn(b + 1, k), left = rowsOn(b, k), right = rowsOn(b, k + 1)
                    for i in 0 ..< rowsIn.count - 1 {
                        let ra = rowsIn[i], rb = rowsIn[i + 1]
                        for j in 0 ..< columnsIn.count - 1 {
                            let ca = columnsIn[j], cb = columnsIn[j + 1]
                            var side: [UInt32] = [vertex(ra, ca)]
                            if i == 0 { for c in top where c > ca && c < cb { side.append(vertex(ra, c)) } }
                            side.append(vertex(ra, cb))
                            if j == columnsIn.count - 2 { for r in right where r > ra && r < rb { side.append(vertex(r, cb)) } }
                            side.append(vertex(rb, cb))
                            if i == rowsIn.count - 2 { for c in bottom.reversed() where c > ca && c < cb { side.append(vertex(rb, c)) } }
                            side.append(vertex(rb, ca))
                            if j == 0 { for r in left.reversed() where r > ra && r < rb { side.append(vertex(r, ca)) } }
                            for n in 1 ..< side.count - 1 { indices += [side[0], side[n], side[n + 1]] }
                        }
                    }
                }
            }
            // An open end's cap meets its row's own vertices.
            var ends: [Int: [Int]] = [:]
            for (end, b) in [(0, 0), (rows - 1, down)] {
                var ring: [Int] = []
                for k in 0 ..< across { ring += [cuts[k]] + columnsOn(b, k) }
                ends[end] = ring
            }
            rings = ends
        } else {
            for r in 0 ..< rows - 1 {
                for c in 0 ..< around {
                    let a = UInt32(r * around + c), d = a + UInt32(around)
                    let closes = c + 1 == around
                    let b = closes ? seam + UInt32(r) : a + 1, e = closes ? seam + UInt32(r + 1) : d + 1
                    indices += [a, b, e, a, e, d]
                }
            }
        }
        var laid = Laid(count: 0, cut: !spec.cuts.isEmpty)
        let shaped = self, softens = spec.softens
        // Each taper relief's fall cut into the grid along its free edge and, unless its hole is cut there, the line
        // where it comes to its full rise: its slope bends at both, and a triangle that straddles a bend paints it a
        // cell off. The places it is cut are kept, so a rise stands them again.
        let tapers = reliefs.filter { $0.edge == .taper }
        if !tapers.isEmpty {
            let first = positions.count
            var made = Laid.Crease(range: first ..< first, addresses: [], ways: [])
            let blends = (spec.meld.map { $0.reach > 0 } ?? false) || spec.joins.contains { $0.reach > 0 && $0.share > 0 }
            // On a softened surface a crossing is painted as the grid about it is, meld and join and all: its own
            // normal there would draw the crease the smoothing took away.
            let on: (SurfaceAddress) -> (SIMD3<Float>, SIMD3<Float>) = { at in (SIMD3<Float>(shaped.position(at: at)), SIMD3<Float>((softens ? shaped.paintedNormal(at: at) : shaped.normal(at: at)).vector)) }
            let analytic: ((SurfaceAddress) -> SIMD3<Float>)? = blends && !softens ? { at in SIMD3<Float>(shaped.normal(at: at).vector) } : nil
            let widest = widestCell()
            for relief in tapers {
                // No triangle reaches farther than the grid's widest cell, so a place farther than that and the lip
                // outside the region's box is read by the box alone.
                let near = relief.lip + 2 * (widest.degrees * relief.perDegree + widest.share * relief.perShare) + 1, placed = addresses
                let read = Loft.across(placed.count) { i in
                    let e = relief.edgeDistance(at: SurfaceAddress(Double(placed[i].x), Double(placed[i].y)), near: near)
                    return SIMD3(e.distance, e.way.x, e.way.y)
                }
                var levels = read.map(\.x)
                indices = Self.ridged(indices, of: relief, ways: read.map { SIMD2($0.y, $0.z) }, positions: &positions, normals: &normals,
                                      addresses: &addresses, levels: &levels, made: &made, on: on, analytic: analytic)
                // A crossing on an edge from a ridge vertex reads its normal a little toward the edge's other end, on
                // its own side of the ridge, as the ridge's vertices do.
                let ridge = made, aside = 4 * max(1e-3 * relief.perDegree, 1e-5 * relief.perShare)
                let sided: (UInt32, UInt32, SurfaceAddress, SurfaceAddress, SurfaceAddress) -> SurfaceAddress = { a, b, pa, pb, at in
                    func onRidge(_ v: UInt32) -> Bool {
                        let j = Int(v) - first
                        return j >= 0 && j < ridge.ways.count && ridge.ways[j] != ridge.addresses[j]
                    }
                    guard onRidge(a) != onRidge(b) else { return at }
                    let end = onRidge(a) ? pb : pa
                    let toward = min(1, aside / max(simd_length(relief.flat(end) - relief.flat(at)), 1e-12))
                    return SurfaceAddress(at.along + (end.along - at.along) * toward, at.around + (end.around - at.around) * toward)
                }
                for level in relief.open ? [0] : [0, relief.lip] {
                    indices = Self.creased(indices, positions: &positions, normals: &normals, addresses: &addresses, levels: &levels,
                                           at: level, made: &made, on: on, analytic: analytic, sided: sided,
                                           exact: { relief.edgeDistance(at: $0, near: .infinity).distance })
                }
            }
            made.range = first ..< positions.count
            laid.crease = made
        }
        // An open relief's hole, cut out of the grid before the ends are capped.
        let opens = reliefs.filter(\.open)
        if !opens.isEmpty {
            (indices, laid.opening) = Self.opened(indices, positions: &positions, normals: &normals, addresses: &addresses,
                                  past: { _, a in
                                      let at = SurfaceAddress(Double(a.x), Double(a.y))
                                      return opens.reduce(-Double.infinity) { max($0, $1.past(at: at)) }
                                  },
                                  on: { at in (SIMD3<Float>(shaped.position(at: at)), SIMD3<Float>((softens ? shaped.paintedNormal(at: at) : shaped.normal(at: at)).vector)) },
                                  out: { a in SIMD3<Float>(shaped.ringedNormal(at: SurfaceAddress(Double(a.x), Double(a.y)))) },
                                  thick: { a in
                                      let at = SurfaceAddress(Double(a.x), Double(a.y))
                                      return opens.max { $0.past(at: at) < $1.past(at: at) }?.thick ?? 0
                                  })
        }
        // A surface of rings in space has no cap: each of its open edges has a wall where its spec gives a rim.
        if let free = spec.free, free.rim > 0, rows > 1 {
            let ends = [(alongs[0], alongs[1] - alongs[0]), (alongs[rows - 1], alongs[rows - 1] - alongs[rows - 2])]
            laid.edgeWalls = edgeWalls(ends.map { (share: $0.0, near: min(1e-3, $0.1 / 2)) }, rim: free.rim, positions: &positions,
                                       normals: &normals, addresses: &addresses, indices: &indices)
        }
        for (end, closed) in [(0, closedStart), (rows - 1, closedEnd)] where !closed && !isFree {
            let frame = axisFrame(along: alongs[end])
            let station = spec.stations[end == 0 ? 0 : spec.stations.count - 1]
            let middle = frame.center + station.shift.x * simd_cross(frame.tangent, frame.front) + station.shift.y * frame.front
            let n = SIMD3<Float>(end == 0 ? -frame.tangent : frame.tangent)
            let along = Float(alongs[end])
            // The ring, closed on a copy of its first vertex at 360°, then a middle a triangle.
            let base = UInt32(positions.count)
            if end == 0 { laid.startRing = Int(base) } else { laid.endRing = Int(base) }
            for c in 0 ... around {
                positions.append(SIMD3<Float>(grid[end * around + c % around]))
                normals.append(n)
                addresses.append(SIMD2<Float>(along, Float(uneven ? (c < around ? columns[c] : 360) : 360 * Double(c) / Double(around))))
            }
            let middles = UInt32(positions.count)
            for c in 0 ..< around {
                positions.append(SIMD3<Float>(middle))
                normals.append(n)
                addresses.append(SIMD2<Float>(along, Float(uneven ? columns[c] + columnWidth(c) / 2 : 360 * (Double(c) + 0.5) / Double(around))))
            }
            if let own = rings?[end] {
                let ring = own + [around]
                for (c, next) in zip(ring, ring.dropFirst()) {
                    let a = base + UInt32(c), b = base + UInt32(next), m = middles + UInt32(c)
                    indices += end == 0 ? [m, b, a] : [m, a, b]
                }
            } else {
                for c in 0 ..< UInt32(around) {
                    let a = base + c, b = base + c + 1, m = middles + c
                    indices += end == 0 ? [m, b, a] : [m, a, b]
                }
            }
        }
        // What stands past each cut's plane is left out, caps and all, its rim on the plane.
        for cut in spec.cuts {
            let at = SIMD3<Float>(cut.at.vector), facing = simd_normalize(SIMD3<Float>(cut.facing.vector))
            let thick = cut.thick
            var past: (SIMD3<Float>, SIMD2<Float>) -> Double = { p, _ in Double(simd_dot(p - at, facing)) }
            if let alsoAt = cut.alsoAt, let alsoFacing = cut.alsoFacing {
                let at2 = SIMD3<Float>(alsoAt.vector), facing2 = simd_normalize(SIMD3<Float>(alsoFacing.vector))
                past = { p, _ in Double(min(simd_dot(p - at, facing), simd_dot(p - at2, facing2))) }
            }
            indices = Self.opened(indices, positions: &positions, normals: &normals, addresses: &addresses,
                                  past: past, on: nil, out: nil, thick: { _ in thick }).indices
        }
        laid.count = positions.count
        riseReaches.lock.lock()
        riseReaches.laid = laid
        riseReaches.lock.unlock()
        return SurfaceMesh(positions: positions, normals: normals, indices: indices, addresses: addresses, sunk: sunk(positions, addresses, walls: laid.opening?.walls ?? [], edges: laid.edgeWalls), carried: carriedShares(addresses), lay: lays(addresses))
    }

    /// The widest cell any triangle of the grid spans, in degrees round and shares along: the coarse columns' and
    /// rows' widest gaps on a grid laid closer over relief, which its fans span, and every gap's otherwise.
    private func widestCell() -> (degrees: Double, share: Double) {
        let cols = coarse.count == columns.count ? columns.indices.filter { coarse[$0] }.map { columns[$0] } : columns
        let rows = coarseRows.count == alongs.count ? alongs.indices.filter { coarseRows[$0] }.map { alongs[$0] } : alongs
        var degrees = cols.isEmpty ? 360 : 360 - cols.last! + cols.first!
        for (a, b) in zip(cols, cols.dropFirst()) { degrees = max(degrees, b - a) }
        var share = 0.0
        for (a, b) in zip(rows, rows.dropFirst()) { share = max(share, b - a) }
        return (degrees, share)
    }

    /// How far each vertex of a mesh of this surface stands below the surface the rings alone give, along that
    /// surface's normal at the vertex's address, in the spec's `hollow`s: a sunk relief's floor and fall, and the wall
    /// under a hole's rim. A wall is counted from its own rim: its top one hollow deep at least, so the whole of it
    /// is toned past the light's own tones, and its foot as deep as the wall below that, so a wall under skin a
    /// relief raises is sunk as one under level skin is. The wall under an open edge of a surface of rings in space
    /// is counted the same way from its edge. A vertex of an open end's cap is at 0. Nil where the spec tones no
    /// hollow, or has neither a relief nor an edge wall.
    private func sunk(_ positions: [SIMD3<Float>], _ addresses: [SIMD2<Float>], walls: [Laid.Wall], edges: [Laid.EdgeWall]) -> [Float]? {
        guard spec.hollow > 0, !reliefs.isEmpty || !edges.isEmpty else { return nil }
        let first = Float(alongs.first ?? 0), last = Float(alongs.last ?? 1), hollow = spec.hollow, shaped = self
        let openStart = !closedStart && !isFree, openEnd = !closedEnd && !isFree
        var out = Loft.across(positions.count) { i in
            let a = addresses[i]
            if (openStart && a.x <= first) || (openEnd && a.x >= last) { return .zero }
            let at = SurfaceAddress(Double(a.x), Double(a.y))
            let below = simd_dot(shaped.ringedPosition(at: at) - SIMD3<Double>(positions[i]), shaped.ringedNormal(at: at))
            return SIMD3(max(below, 0) / hollow, 0, 0)
        }.map { Float($0.x) }
        for wall in walls where Int(wall.top) + 1 < out.count {
            let top = Int(wall.top)
            out[top] = max(out[top], 1)
            out[top + 1] = max(out[top + 1], out[top] + wall.depth / Float(hollow))
        }
        for edge in edges where edge.foot + edge.count <= out.count {
            for i in 0 ..< edge.count {
                out[edge.top + i] = max(out[edge.top + i], 1)
                out[edge.foot + i] = max(out[edge.foot + i], out[edge.top + i] + edge.depth / Float(hollow))
            }
        }
        return out
    }

    /// `indices`, the grid's triangles, less what open reliefs leave out: a triangle wholly past a hole's rim dropped,
    /// one wholly short of it kept, and one the rim crosses cut along it, each crossing a new vertex on the smooth
    /// surface, shared by the two triangles its edge joins, so the rim is one closed line.
    ///
    /// `past` says how far past the rim a vertex stands, by its place and its address, above 0 where it is left out.
    /// A crossing stands on the smooth surface at its address where `on` gives it, and else on the straight edge it
    /// cuts, where `past` is a plane's. Where `thick` gives a rim vertex a depth above 0 the rim is given a wall: the
    /// rim again, and again that deep under the surface, joined by a strip that faces the hole. A wall hangs against
    /// the way `out` gives at its rim vertex's address, the way out of the surface the rings alone give, so no
    /// relief's fall across the rim leans it; with no `out`, against the rim vertex's own normal.
    private static func opened(_ indices: [UInt32], positions: inout [SIMD3<Float>], normals: inout [SIMD3<Float>], addresses: inout [SIMD2<Float>],
                               past: (SIMD3<Float>, SIMD2<Float>) -> Double, on: ((SurfaceAddress) -> (SIMD3<Float>, SIMD3<Float>))?,
                               out hang: ((SIMD2<Float>) -> SIMD3<Float>)?, thick: (SIMD2<Float>) -> Double) -> (indices: [UInt32], opening: Laid.Opening) {
        var pasts: [UInt32: Double] = [:]
        for i in Set(indices) { pasts[i] = past(positions[Int(i)], addresses[Int(i)]) }
        // Each stretch of the rim, with the corner of its triangle that says which way is toward what was left out.
        var rim: [Laid.Stretch] = []
        let firstCrossing = positions.count
        var crossed: [SurfaceAddress] = []
        var crossings: [UInt64: UInt32] = [:]
        // The vertex where the rim crosses the edge from `a`, kept, to `b`, left out.
        func crossing(_ a: UInt32, _ b: UInt32) -> UInt32 {
            let key = UInt64(min(a, b)) << 32 | UInt64(max(a, b))
            if let known = crossings[key] { return known }
            let fa = pasts[a]!, fb = pasts[b]!
            let t = fb.isFinite && fa.isFinite && fb != fa ? min(max(fa / (fa - fb), 0), 1) : 0.5
            let p = addresses[Int(a)], q = addresses[Int(b)]
            let at = SurfaceAddress(Double(p.x) + Double(q.x - p.x) * t, Double(p.y) + Double(q.y - p.y) * t)
            let made = UInt32(positions.count)
            if let on {
                let (point, normal) = on(at)
                positions.append(point)
                normals.append(normal)
            } else {
                let s = Float(t)
                positions.append(positions[Int(a)] + (positions[Int(b)] - positions[Int(a)]) * s)
                let n = normals[Int(a)] + (normals[Int(b)] - normals[Int(a)]) * s
                normals.append(simd_length(n) > 1e-6 ? simd_normalize(n) : normals[Int(a)])
            }
            addresses.append(SIMD2<Float>(Float(at.along), Float(at.around)))
            crossed.append(at)
            crossings[key] = made
            return made
        }
        var out: [UInt32] = []
        out.reserveCapacity(indices.count)
        var k = 0
        while k + 2 < indices.count {
            var v = [indices[k], indices[k + 1], indices[k + 2]]
            k += 3
            let count = v.filter { pasts[$0]! > 0 }.count
            if count == 0 {
                out += v
            } else if count == 2 {
                // One corner kept: turned to the front, and the triangle cut to it.
                while pasts[v[0]]! > 0 { v = [v[1], v[2], v[0]] }
                let first = crossing(v[0], v[1]), second = crossing(v[0], v[2])
                out += [v[0], first, second]
                rim.append(Laid.Stretch(a: first, b: second, corner: v[0], sign: 1))
            } else if count == 1 {
                // One corner left out: turned to the back, and the rest kept as two triangles.
                while !(pasts[v[2]]! > 0) { v = [v[1], v[2], v[0]] }
                let far = crossing(v[1], v[2]), near = crossing(v[0], v[2])
                out += [v[0], v[1], far, v[0], far, near]
                rim.append(Laid.Stretch(a: far, b: near, corner: v[2], sign: -1))
            }
        }
        var opening = Laid.Opening(rim: firstCrossing ..< positions.count, addresses: crossed, stretches: rim)
        // The grid holds its seam twice, at 0° and at 360°, so a rim that crosses the seam has a vertex on each copy
        // of it, at one place. The two are one end of the rim's run there, and stand over one wall.
        var ends = Set<UInt32>()
        for stretch in rim { ends.formUnion([stretch.a, stretch.b]) }
        let atZero = ends.filter { addresses[Int($0)].y == 0 }.sorted()
        var twin: [UInt32: UInt32] = [:]
        for v in ends.sorted() where addresses[Int(v)].y == 360 {
            let along = addresses[Int(v)].x
            guard let nearest = atZero.min(by: { abs(addresses[Int($0)].x - along) < abs(addresses[Int($1)].x - along) }),
                  abs(addresses[Int(nearest)].x - along) <= 1e-5 else { continue }
            twin[v] = nearest
        }
        func one(_ v: UInt32) -> UInt32 { twin[v] ?? v }
        // The wall: each rim vertex again facing the hole, and again under the surface.
        var beside: [UInt32: [UInt32]] = [:]
        var meeting: [UInt32: [Int]] = [:]
        for (s, stretch) in rim.enumerated() {
            let a = one(stretch.a), b = one(stretch.b)
            beside[a, default: []].append(b)
            beside[b, default: []].append(a)
            meeting[a, default: []].append(s)
            meeting[b, default: []].append(s)
        }
        var walls: [UInt32: (top: UInt32, foot: UInt32, facing: SIMD3<Float>)] = [:]
        for v in meeting.keys.sorted() {
            let depth = Float(thick(addresses[Int(v)]))
            guard depth > 0 else { continue }
            let way = hang.map { simd_normalize($0(addresses[Int(v)])) }
            let n = way ?? normals[Int(v)]
            let wall = Laid.Wall(rim: v, top: UInt32(positions.count), depth: depth, out: way, beside: beside[v] ?? [], stretches: meeting[v]!)
            guard let facing = opening.facing(of: wall, positions: positions, normals: normals) else { continue }
            let top = UInt32(positions.count)
            positions += [positions[Int(v)], positions[Int(v)] - n * depth]
            normals += [facing, facing]
            addresses += [addresses[Int(v)], addresses[Int(v)]]
            walls[v] = (top, top + 1, facing)
            opening.walls.append(wall)
        }
        for stretch in rim {
            guard let a = walls[one(stretch.a)], let b = walls[one(stretch.b)] else { continue }
            let face = simd_cross(positions[Int(b.top)] - positions[Int(a.top)], positions[Int(b.foot)] - positions[Int(a.top)])
            if simd_dot(face, a.facing + b.facing) >= 0 {
                out += [a.top, b.top, b.foot, a.top, b.foot, a.foot]
            } else {
                out += [a.top, b.foot, b.top, a.top, a.foot, b.foot]
            }
        }
        return (out, opening)
    }

    /// `indices` with every triangle whose corners stand on both sides of a level line cut along it, both sides kept:
    /// each crossing a new vertex on the smooth surface at the address where `levels`, one a vertex, reaches `level`
    /// along its edge, shared by the two triangles the edge joins, so the line is one run of vertices and no triangle
    /// straddles it. A corner within a hair of the line counts on neither side. A crossing is placed and normaled by
    /// `on`; where `analytic` gives the surface's own normal, the grid's normals differ from it by a blend, and the
    /// crossing takes the blend of its edge's two ends, interpolated, so it paints as the grid around it does. Each
    /// crossing's level is `level`, appended to `levels`; its address is appended to `made`, with the address `sided`
    /// gives for its edge, where its normal is read. A level that bends is not straight along an edge, so the crossing
    /// is brought onto its line by two steps of false position on `exact`, the level itself.
    private static func creased(_ indices: [UInt32], positions: inout [SIMD3<Float>], normals: inout [SIMD3<Float>], addresses: inout [SIMD2<Float>],
                                levels: inout [Double], at level: Double, made: inout Laid.Crease,
                                on: (SurfaceAddress) -> (SIMD3<Float>, SIMD3<Float>), analytic: ((SurfaceAddress) -> SIMD3<Float>)?,
                                sided: (UInt32, UInt32, SurfaceAddress, SurfaceAddress, SurfaceAddress) -> SurfaceAddress,
                                exact: (SurfaceAddress) -> Double) -> [UInt32] {
        let hair = 1e-9
        func side(_ v: UInt32) -> Int {
            let d = levels[Int(v)] - level
            return d > hair ? 1 : d < -hair ? -1 : 0
        }
        func address(_ v: UInt32) -> SurfaceAddress {
            let a = addresses[Int(v)]
            return SurfaceAddress(Double(a.x), Double(a.y))
        }
        var crossings: [UInt64: UInt32] = [:]
        func crossing(_ a: UInt32, _ b: UInt32) -> UInt32 {
            let key = UInt64(min(a, b)) << 32 | UInt64(max(a, b))
            if let known = crossings[key] { return known }
            let fa = levels[Int(a)] - level, fb = levels[Int(b)] - level
            let p = addresses[Int(a)], q = addresses[Int(b)]
            func place(_ t: Double) -> SurfaceAddress { SurfaceAddress(Double(p.x) + Double(q.x - p.x) * t, Double(p.y) + Double(q.y - p.y) * t) }
            var lo = (t: 0.0, f: fa), hi = (t: 1.0, f: fb)
            var t = min(max(fa / (fa - fb), 0), 1)
            for _ in 0 ..< 2 {
                let f = exact(place(t)) - level
                guard f.isFinite, abs(f) > 1e-9 else { break }
                if (f > 0) == (lo.f > 0) { lo = (t, f) } else { hi = (t, f) }
                t = lo.t + (hi.t - lo.t) * lo.f / (lo.f - hi.f)
            }
            let at = place(t)
            let read = sided(a, b, address(a), address(b), at)
            var (point, normal) = on(at)
            if read != at { normal = on(read).1 }
            if let analytic {
                let s = Float(t)
                let ea = normals[Int(a)] - analytic(address(a)), eb = normals[Int(b)] - analytic(address(b))
                let n = normal + ea + (eb - ea) * s
                if simd_length(n) > 1e-6 { normal = simd_normalize(n) }
            }
            let v = UInt32(positions.count)
            positions.append(point)
            normals.append(normal)
            addresses.append(SIMD2<Float>(Float(at.along), Float(at.around)))
            levels.append(level)
            made.addresses.append(at)
            made.ways.append(read)
            crossings[key] = v
            return v
        }
        var out: [UInt32] = []
        out.reserveCapacity(indices.count)
        var k = 0
        while k + 2 < indices.count {
            var v = [indices[k], indices[k + 1], indices[k + 2]]
            k += 3
            var s = v.map(side)
            guard s.contains(1), s.contains(-1) else {
                out += v
                continue
            }
            if s.contains(0) {
                // One corner on the line: turned to the front, and the opposite edge cut.
                while s[0] != 0 { v = [v[1], v[2], v[0]]; s = [s[1], s[2], s[0]] }
                let p = crossing(v[1], v[2])
                out += [v[0], v[1], p, v[0], p, v[2]]
            } else {
                // One corner alone on its side: turned to the front, and the two edges from it cut.
                while s[0] == s[1] || s[0] == s[2] { v = [v[1], v[2], v[0]]; s = [s[1], s[2], s[0]] }
                let p = crossing(v[0], v[1]), q = crossing(v[0], v[2])
                out += [v[0], p, q, p, v[1], v[2], p, v[2], q]
            }
        }
        return out
    }

    /// `indices` with every triangle the fall's ridge crosses cut along it, as `creased` cuts along a level line: the
    /// ridge is where two free edges are nearest alike, which a region narrower than twice its lip has short of its
    /// full rise, so its slope turns there. An edge crosses it where its two ends lie inside the region, one nearer
    /// than the lip, and their ways away from the nearest free edge, `ways`, one a vertex, oppose: at the place their
    /// two distances, each grown along the edge by its own way, are equal. A triangle two of whose edges cross it is
    /// cut there; any other is kept. The surface is creased along the ridge and not only bent, so each crossing is
    /// two vertices at one place, one for each side, each normaled as its side is a few of `normal(at:)`'s steps
    /// toward its end, where its normal is read again (`made`'s ways). Each crossing's level is the distance there,
    /// appended to `levels`.
    private static func ridged(_ indices: [UInt32], of relief: SurfaceHeight, ways: [SIMD2<Double>], positions: inout [SIMD3<Float>],
                               normals: inout [SIMD3<Float>], addresses: inout [SIMD2<Float>], levels: inout [Double], made: inout Laid.Crease,
                               on: (SurfaceAddress) -> (SIMD3<Float>, SIMD3<Float>), analytic: ((SurfaceAddress) -> SIMD3<Float>)?) -> [UInt32] {
        // How far toward its end a side's normal is read, in flat px: four of `differences(at:)`'s steps.
        let aside = 4 * max(1e-3 * relief.perDegree, 1e-5 * relief.perShare)
        func address(_ v: UInt32) -> SurfaceAddress {
            let a = addresses[Int(v)]
            return SurfaceAddress(Double(a.x), Double(a.y))
        }
        // Where along the edge from `a` to `b` the ridge stands, if it crosses it, with how far off the ridge a step of
        // the edge's whole length moves, in flat px: the two distances part at `sa - sb` a length, and the ridge is
        // where they are equal, their difference growing `|ga - gb|` a flat px off it.
        func across(_ a: UInt32, _ b: UInt32) -> (t: Double, level: Double, off: Double)? {
            let i = Int(a), j = Int(b)
            guard i < ways.count, j < ways.count else { return nil }
            let ea = levels[i], eb = levels[j], ga = ways[i], gb = ways[j]
            guard simd_dot(ga, gb) < 0 else { return nil }
            var d = relief.flat(address(b)) - relief.flat(address(a))
            if d.x > relief.half { d.x -= 2 * relief.half } else if d.x < -relief.half { d.x += 2 * relief.half }
            let sa = simd_dot(ga, d), sb = simd_dot(gb, d)
            guard sa - sb > 1e-12 else { return nil }
            let t = min(max((eb - sb - ea) / (sa - sb), 0), 1)
            // Each end's distance runs on along the edge as a plane, across the free edge too, so the place they meet
            // is the ridge wherever it stands inside the region.
            let level = ea + t * sa
            return level > 0 ? (t, level, (sa - sb) / max(simd_length(ga - gb), 1e-12)) : nil
        }
        // Each crossed edge's two vertices, the one for its lesser end first.
        var crossings: [UInt64: (UInt32, UInt32)] = [:]
        func crossing(_ a: UInt32, _ b: UInt32, _ at: (t: Double, level: Double, off: Double)) -> (forA: UInt32, forB: UInt32) {
            let key = UInt64(min(a, b)) << 32 | UInt64(max(a, b))
            if let known = crossings[key] { return a < b ? (known.0, known.1) : (known.1, known.0) }
            let pa = address(a), pb = address(b), t = at.t
            let place = SurfaceAddress(pa.along + (pb.along - pa.along) * t, pa.around + (pb.around - pa.around) * t)
            let point = on(place).0
            var offset = SIMD3<Float>.zero
            if let analytic {
                let ea = normals[Int(a)] - analytic(pa), eb = normals[Int(b)] - analytic(pb)
                offset = ea + (eb - ea) * Float(t)
            }
            var pair: [UInt32] = []
            for (end, share) in [(pa, t), (pb, 1 - t)] {
                let toward = min(1, aside / max(share * at.off, 1e-12))
                let read = SurfaceAddress(place.along + (end.along - place.along) * toward, place.around + (end.around - place.around) * toward)
                let n = on(read).1 + offset
                pair.append(UInt32(positions.count))
                positions.append(point)
                normals.append(simd_length(n) > 1e-6 ? simd_normalize(n) : on(place).1)
                addresses.append(SIMD2<Float>(Float(place.along), Float(place.around)))
                levels.append(at.level)
                made.addresses.append(place)
                made.ways.append(read)
            }
            crossings[key] = a < b ? (pair[0], pair[1]) : (pair[1], pair[0])
            return (pair[0], pair[1])
        }
        var out: [UInt32] = []
        out.reserveCapacity(indices.count)
        var k = 0
        while k + 2 < indices.count {
            var v = [indices[k], indices[k + 1], indices[k + 2]]
            k += 3
            // The lone corner is the one both crossed edges leave from.
            var found = false
            for _ in 0 ..< 3 {
                if let p = across(v[0], v[1]), let q = across(v[0], v[2]), across(v[1], v[2]) == nil {
                    // The lone corner's side takes the copies for its end; the other side the others.
                    let pv = crossing(v[0], v[1], p), qv = crossing(v[0], v[2], q)
                    out += [v[0], pv.forA, qv.forA, pv.forB, v[1], v[2], pv.forB, v[2], qv.forB]
                    found = true
                    break
                }
                v = [v[1], v[2], v[0]]
            }
            // A triangle the ridge leaves through a corner, or whose other edge it misses, is cut at its one crossing,
            // so the triangle beside that edge, cut there too, meets it at the crossing and leaves no crack.
            for _ in 0 ..< 3 where !found {
                if let p = across(v[0], v[1]), across(v[1], v[2]) == nil, across(v[2], v[0]) == nil {
                    let pv = crossing(v[0], v[1], p)
                    out += [v[0], pv.forA, v[2], pv.forB, v[1], v[2]]
                    found = true
                    break
                }
                v = [v[1], v[2], v[0]]
            }
            if !found { out += v }
        }
        return out
    }

    // MARK: The smooth functions

    /// The point on the surface: the rings' point, and over it the reliefs' summed height along the rings' normal.
    private func position(at a: SurfaceAddress) -> SIMD3<Double> {
        let ringed = ringedPosition(at: a)
        guard !reliefs.isEmpty else { return ringed }
        var height = 0.0
        for relief in reliefs { height += relief.height(at: a) }
        guard height != 0 else { return ringed }
        return ringed + height * ringedNormal(at: a)
    }

    /// The reliefs' summed height at an address, along the rings' normal there: 0 on a surface with none.
    package func reliefHeight(at a: SurfaceAddress) -> Double {
        var height = 0.0
        for relief in reliefs { height += relief.height(at: a) }
        return height
    }

    /// The point the rings alone give.
    package func ringedPosition(at a: SurfaceAddress) -> SIMD3<Double> {
        if isFree { return freePosition(at: a) }
        let along = min(max(a.along, 0), 1)
        let frame = axisFrame(along: along)
        let offset = ringOffset(along: along, around: a.around)
        return frame.center + offset.x * simd_cross(frame.tangent, frame.front) + offset.y * frame.front
    }

    /// The outward normal of the surface the rings alone give, as `normal(at:)` works it out of that surface.
    package func ringedNormal(at a: SurfaceAddress) -> SIMD3<Double> {
        let along = min(max(a.along, 0), 1)
        if along <= 0, closedStart { return -axisFrame(along: 0).tangent }
        if along >= 1, closedEnd { return axisFrame(along: 1).tangent }
        let hd = 1e-3, hs = 1e-5
        let aroundWay = ringedPosition(at: SurfaceAddress(along, a.around + hd)) - ringedPosition(at: SurfaceAddress(along, a.around - hd))
        let low = max(along - hs, 0), high = min(along + hs, 1)
        let alongWay = ringedPosition(at: SurfaceAddress(high, a.around)) - ringedPosition(at: SurfaceAddress(low, a.around))
        let n = simd_cross(aroundWay, alongWay)
        if simd_length(n) > 1e-12 { return simd_normalize(n) }
        let frame = axisFrame(along: along)
        let out = ringedPosition(at: SurfaceAddress(along, a.around)) - frame.center
        if simd_length(out) > 1e-12 { return simd_normalize(out) }
        return along < 0.5 ? -frame.tangent : frame.tangent
    }

    /// The rings' surface at an address in five places of the rings: its point, its change per degree around and per
    /// unit share along, and its outward normal as `ringedNormal(at:)` gives it.
    package func ringedWays(at a: SurfaceAddress) -> (point: SIMD3<Double>, around: SIMD3<Double>, along: SIMD3<Double>, normal: SIMD3<Double>) {
        let along = min(max(a.along, 0), 1)
        let point = ringedPosition(at: SurfaceAddress(along, a.around))
        let hd = 1e-3, hs = 1e-5
        let aroundWay = ringedPosition(at: SurfaceAddress(along, a.around + hd)) - ringedPosition(at: SurfaceAddress(along, a.around - hd))
        let low = max(along - hs, 0), high = min(along + hs, 1)
        let alongWay = ringedPosition(at: SurfaceAddress(high, a.around)) - ringedPosition(at: SurfaceAddress(low, a.around))
        var normal = simd_cross(aroundWay, alongWay)
        if along <= 0, closedStart {
            normal = -axisFrame(along: 0).tangent
        } else if along >= 1, closedEnd {
            normal = axisFrame(along: 1).tangent
        } else if simd_length(normal) > 1e-12 {
            normal = simd_normalize(normal)
        } else {
            normal = ringedNormal(at: a)
        }
        return (point, aroundWay / (2 * hd), high > low ? alongWay / (high - low) : .zero, normal)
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

    /// The ring's frame at a share of the axis: its middle, the way across (radius `r` at angle `θ` from the front
    /// stands `r·sin θ` this way) and the front (`r·cos θ` this way), exactly as the rings are laid.
    package func ringFrame(along: Double) -> (center: SIMD3<Double>, across: SIMD3<Double>, front: SIMD3<Double>) {
        let frame = axisFrame(along: along)
        return (frame.center, simd_cross(frame.tangent, frame.front), frame.front)
    }

    /// The axis at a share of its length: its point, its unit tangent and the ring frame's front there.
    private func axisFrame(along: Double) -> (center: SIMD3<Double>, tangent: SIMD3<Double>, front: SIMD3<Double>) {
        if isFree { return freeFrame(along: along) }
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

/// What a surface's reliefs reach of its grid, worked out the first time a frame asks, so a frame's rises stand the
/// grid again by sums alone. A relief's height is its edge's share times its rise and swells, so a change of its rise
/// moves each place it reaches along the ringed surface's normal by the share times the change, and changes the
/// surface's two ways there, as `normal(at:)` measures them, by the change times a way of its own: the difference of
/// the share times the ringed normal across the same steps. Kept by relief: the vertices whose place or ways it moves,
/// each with its share, the ringed normal and those two ways; and by vertex, the written surface's two ways. A copy
/// stood at other rises keeps its own, since its ways are not these.
final class RiseReaches: @unchecked Sendable {
    struct Reach {
        var vertices: [Int] = []
        var shares: [Double] = []
        var normals: [SIMD3<Double>] = []
        var aroundWays: [SIMD3<Double>] = []
        var alongWays: [SIMD3<Double>] = []
    }

    let lock = NSLock()
    var kept: [Int: Reach] = [:]
    var ways: [Int: (around: SIMD3<Double>, along: SIMD3<Double>)] = [:]
    /// For each piece of art carried onto a risen surface, by its mesh's id, each corner's cell of the grid: its three
    /// vertices and their weights. Emptied past `mostCells` arts, since art whose outline moves is new in every frame.
    var cells: [UInt64: [(vertices: SIMD3<Int32>, weights: SIMD3<Float>)]] = [:]
    static let mostCells = 256
    /// How `mesh()` laid this surface's vertices past its grid's own, kept each time it is made.
    var laid: Loft.Laid?
    /// By relief, what it reaches of an opening's rim, a `Reach` whose vertices are the mesh's own, and the walls of
    /// the opening it moves, by their place among the opening's.
    var rims: [Int: (reach: Reach, walls: [Int])] = [:]
    /// The written surface at each of an opening's rim vertices, in their order: its point and its two ways.
    var rimWritten: [(point: SIMD3<Double>, around: SIMD3<Double>, along: SIMD3<Double>)]?
    /// By relief, what it reaches of the crease along the taper falls, as `rims` keeps the rim's.
    var creases: [Int: Reach] = [:]
    /// The written surface at each of the crease's vertices, in their order, as `rimWritten` keeps the rim's.
    var creaseWritten: [(point: SIMD3<Double>, around: SIMD3<Double>, along: SIMD3<Double>)]?
}

extension Loft {
    // MARK: How a mesh is laid

    /// Where `mesh()` put the vertices that are not the grid's own or its seam's, which follow the grid in every mesh:
    /// the crease along each taper fall, an opening's rim and walls, then each open end's cap ring. `risen(_:mesh:)`
    /// reads it to stand a mesh again without making it again.
    struct Laid {
        /// The mesh's vertices in all.
        var count: Int
        /// Whether a plane cut the mesh: its rim stands where the grid's places put it, so it is made again whole.
        var cut: Bool
        /// The first vertex of the cap ring at each end that does not close at a point.
        var startRing: Int?
        var endRing: Int?
        var opening: Opening?
        var crease: Crease?
        /// The wall under each open edge of a surface of rings in space that has one.
        var edgeWalls: [EdgeWall] = []

        /// The wall under one open edge: `count` vertices from `top`, the edge's own again in the order they were
        /// laid with the first again at 360°, and as many from `foot`, each `depth` px under its top.
        struct EdgeWall {
            var top: Int
            var foot: Int
            var count: Int
            var depth: Float
        }

        /// The vertices the grid was cut by along each taper fall's free edge and full-rise line, each on the smooth
        /// surface at its address, as the rim's are.
        struct Crease {
            var range: Range<Int>
            var addresses: [SurfaceAddress]
            /// Where each vertex's normal is read: its own address, or for one of a ridge's two, a hair toward its side.
            var ways: [SurfaceAddress]
        }

        /// One stretch of an opening's rim, between two rim vertices, and the corner of the triangle it was cut from
        /// that says which way the hole lies: away from the corner where `sign` is 1, and toward it where -1.
        struct Stretch {
            var a: UInt32
            var b: UInt32
            var corner: UInt32
            var sign: Float
        }

        /// The wall under one rim vertex: the rim vertex again at `top`, and at `top + 1` that deep under the surface,
        /// with the rim vertices beside it and the stretches that meet at it, each in the rim's order. Where the rim
        /// crosses the grid's seam it has a vertex at 0° and one at 360°, at one place: the wall is the first's, and
        /// the stretches that end on either meet at it.
        struct Wall {
            var rim: UInt32
            var top: UInt32
            var depth: Float
            /// The way out of the surface the wall hangs against, where that is not its rim vertex's own normal: a
            /// hole's wall hangs against the ringed surface's normal, which no rise turns.
            var out: SIMD3<Float>?
            var beside: [UInt32]
            var stretches: [Int]
        }

        /// What open reliefs added to a mesh: the rim's vertices, each on the smooth surface at its address, the
        /// rim's stretches and its walls. Which triangles a hole leaves out is by address alone, so no rise moves
        /// the rim along the surface; a rise moves it with the surface.
        struct Opening {
            var rim: Range<Int>
            var addresses: [SurfaceAddress]
            var stretches: [Stretch]
            var walls: [Wall] = []

            /// The way a wall faces: square to the rim's own run there, the way that leans toward the hole; a rim
            /// vertex with one neighbor, or two that stand together, faces the way it leans. Nil where it leans no way.
            func facing(of wall: Wall, positions: [SIMD3<Float>], normals: [SIMD3<Float>]) -> SIMD3<Float>? {
                let n = wall.out ?? normals[Int(wall.rim)]
                var lean = SIMD3<Float>.zero
                for s in wall.stretches {
                    let stretch = stretches[s]
                    lean += stretch.sign * ((positions[Int(stretch.a)] + positions[Int(stretch.b)]) / 2 - positions[Int(stretch.corner)])
                }
                var flat = lean - simd_dot(lean, n) * n
                if wall.beside.count == 2 {
                    let run = positions[Int(wall.beside[1])] - positions[Int(wall.beside[0])]
                    let square = simd_cross(n, run)
                    if simd_length(square) > 1e-9 { flat = simd_dot(square, flat) >= 0 ? square : -square }
                }
                guard simd_length(flat) > 1e-9 else { return nil }
                return simd_normalize(flat)
            }
        }
    }

    /// How this surface's mesh is laid, as `mesh()` last recorded it, the mesh made once to learn it where it has not
    /// been made from this surface.
    func laid() -> Laid? {
        riseReaches.lock.lock()
        let known = riseReaches.laid
        riseReaches.lock.unlock()
        if let known { return known }
        _ = mesh()
        riseReaches.lock.lock()
        defer { riseReaches.lock.unlock() }
        return riseReaches.laid
    }

    // MARK: A relief's rise in a frame

    /// What changed rises move, summed over the reliefs that changed: each vertex once, in the order first reached,
    /// with how far it moves along `up`, the ringed normal, and how far its two ways turn.
    private struct Moved {
        var vertices: [Int] = []
        var delta: [Double] = []
        var up: [SIMD3<Double>] = []
        var around: [SIMD3<Double>] = []
        var along: [SIMD3<Double>] = []
    }

    /// The reaches of the reliefs that changed, each with its change, summed by vertex. The vertices are `count` in
    /// all from `first`. Only what is reached is laid out, so a frame's cost is what its rises reach.
    private static func summed(_ reaches: [(reach: RiseReaches.Reach, by: Double)], from first: Int, count: Int) -> Moved {
        var moved = Moved()
        guard reaches.contains(where: { !$0.reach.vertices.isEmpty }) else { return moved }
        var slots = [Int32](repeating: -1, count: count)
        for (reach, by) in reaches {
            for (j, i) in reach.vertices.enumerated() {
                var slot = Int(slots[i - first])
                if slot < 0 {
                    slot = moved.vertices.count
                    slots[i - first] = Int32(slot)
                    moved.vertices.append(i)
                    moved.delta.append(0)
                    moved.up.append(reach.normals[j])
                    moved.around.append(.zero)
                    moved.along.append(.zero)
                }
                moved.delta[slot] += reach.shares[j] * by
                moved.up[slot] = reach.normals[j]
                moved.around[slot] += reach.aroundWays[j] * by
                moved.along[slot] += reach.alongWays[j] * by
            }
        }
        return moved
    }

    /// The surface with its reliefs standing at `rises`, one a relief in the spec's order, and its mesh made from
    /// `base`, this surface's own: each vertex a changed rise reaches stood again along the ringed surface's normal by
    /// the share of the change the relief's edge gives there, and its normal worked again from its two ways as they now
    /// stand, which are the ways `normal(at:)` would measure on the surface lofted at these rises, so a rise that comes
    /// back to the written one paints as the written surface does; every other vertex is `base`'s. An opening's rim is
    /// stood again the same way where a changed rise reaches it, and its walls with it; the hole's cut, the indices,
    /// the addresses and the carried shares are by address alone and are `base`'s. Its smooth functions read the new
    /// rises, so art lifted onto it lies on it. The lip a relief's edge falls over is the written one. Nil where
    /// every rise is the one it stands at.
    package func risen(_ rises: [Double], mesh base: SurfaceMesh) -> (loft: Loft, mesh: SurfaceMesh)? {
        guard rises.count == reliefs.count else { return nil }
        let changed = rises.indices.filter { rises[$0].isFinite && rises[$0] != reliefs[$0].rise }
        guard !changed.isEmpty else { return nil }
        let rows = alongs.count, around = columns.count, count = rows * around
        guard grid.count == count, gridNormals.count == count else { return nil }
        var out = self
        out.riseReaches = RiseReaches()
        out.written = written ?? (grid, riseReaches)
        for k in changed {
            out.reliefs[k].rise = rises[k]
            out.spec.reliefs[k].rise = rises[k]
        }
        let moved = Self.summed(changed.map { (riseReach(of: $0), rises[$0] - reliefs[$0].rise) }, from: 0, count: count)
        var lo = bounds.min.vector, hi = bounds.max.vector
        for (j, i) in moved.vertices.enumerated() where moved.delta[j] != 0 {
            let p = grid[i] + moved.delta[j] * moved.up[j]
            out.grid[i] = p
            lo = simd_min(lo, p)
            hi = simd_max(hi, p)
        }
        out.bounds = Box3(Point3(lo), Point3(hi))
        // A row that closes at a point keeps the axis's normal; where the two ways meet in no normal, it is worked as
        // `normal(at:)` works it.
        let ways = writtenWays(of: moved.vertices)
        let softens = spec.softens && ownNormals.count == count && softNormals.count == count
        for (j, i) in moved.vertices.enumerated() {
            let r = i / around
            guard !(r == 0 && closedStart), !(r == rows - 1 && closedEnd) else { continue }
            let n = simd_cross(ways[j].around + moved.around[j], ways[j].along + moved.along[j])
            let fresh = simd_length(n) > 1e-12 ? simd_normalize(n) : out.normal(at: SurfaceAddress(alongs[r], columns[i % around])).vector
            if softens { out.ownNormals[i] = fresh } else { out.gridNormals[i] = fresh }
        }
        // A softened surface is smoothed again from its own normals as they now stand, on the grid as it now stands:
        // a vertex no rise reaches within the distance has the neighbors and the steps it had, so it comes out the
        // very normal it was and is kept, meld and join and all, and the rest take what a surface lofted at these
        // rises would be painted with. Its mesh is made again whole, so what `mesh()` lays past the grid follows.
        if softens {
            let soft = out.softened(out.ownNormals)
            for i in 0 ..< count where soft[i] != softNormals[i] { out.gridNormals[i] = soft[i] }
            out.softNormals = soft
            return (out, out.mesh())
        }
        // `base`'s vertices with these laid over them: a grid vertex, its copy at 360° for the first column, and its
        // copy in an open end's cap ring. A mesh a plane cut, or one not laid as `mesh()` lays this grid, is made
        // again whole.
        guard let laid = laid(), !laid.cut, laid.count == base.positions.count, count + rows <= laid.count else { return (out, out.mesh()) }
        // An edge wall hangs from its end row: where a rise moves that row, the mesh is made again whole.
        if !laid.edgeWalls.isEmpty, moved.vertices.contains(where: { $0 < around || $0 >= count - around }) { return (out, out.mesh()) }
        var positions = base.positions, normals = base.normals
        for i in moved.vertices {
            let r = i / around, c = i % around
            let p = SIMD3<Float>(out.grid[i]), n = SIMD3<Float>(out.gridNormals[i])
            positions[i] = p
            normals[i] = n
            if c == 0 {
                positions[count + r] = p
                normals[count + r] = n
            }
            if r == 0, let ring = laid.startRing {
                positions[ring + c] = p
                if c == 0 { positions[ring + around] = p }
            }
            if r == rows - 1, let ring = laid.endRing {
                positions[ring + c] = p
                if c == 0 { positions[ring + around] = p }
            }
        }
        if let crease = laid.crease, !crease.range.isEmpty {
            let reaches = changed.map { creaseReach(of: $0, crease) }
            stood(crease.addresses, ways: crease.ways, from: crease.range.lowerBound,
                  written: written(at: crease.addresses, ways: crease.ways, keptAs: \.creaseWritten),
                  reaches: reaches, changed: changed, rises: rises, risen: out, positions: &positions, normals: &normals)
        }
        if let opening = laid.opening, !opening.rim.isEmpty {
            standRim(opening, crease: laid.crease, changed: changed, rises: rises, risen: out, positions: &positions, normals: &normals)
        }
        return (out, SurfaceMesh(positions: positions, normals: normals, indices: base.indices, addresses: base.addresses, sunk: out.sunk(positions, base.addresses, walls: laid.opening?.walls ?? [], edges: laid.edgeWalls), carried: base.carried, openShare: base.openShare, lay: base.lay, bend: base.bend))
    }

    /// An opening's rim and walls stood again in `positions` and `normals`, a mesh's with its grid already stood: each
    /// rim vertex a changed rise reaches moved and turned as a grid vertex is, and each wall that hangs from such a
    /// vertex, or from a stretch of the rim one of whose ends or whose corner moved, laid again from the rim as it
    /// now stands. `risen` is the surface at the new rises.
    private func standRim(_ opening: Laid.Opening, crease: Laid.Crease?, changed: [Int], rises: [Double], risen: Loft, positions: inout [SIMD3<Float>], normals: inout [SIMD3<Float>]) {
        let reaches = changed.map { rimReach(of: $0, opening, crease: crease) }
        stood(opening.addresses, ways: opening.addresses, from: opening.rim.lowerBound,
              written: written(at: opening.addresses, ways: opening.addresses, keptAs: \.rimWritten),
              reaches: reaches.map(\.reach), changed: changed, rises: rises, risen: risen, positions: &positions, normals: &normals)
        var walled = Set<Int>()
        for reach in reaches {
            for w in reach.walls where walled.insert(w).inserted {
                let wall = opening.walls[w]
                guard let facing = opening.facing(of: wall, positions: positions, normals: normals) else { continue }
                let rim = Int(wall.rim), top = Int(wall.top)
                positions[top] = positions[rim]
                positions[top + 1] = positions[rim] - (wall.out ?? normals[rim]) * wall.depth
                normals[top] = facing
                normals[top + 1] = facing
            }
        }
    }

    /// The two ways `differences(at:)` measures this surface by at each of these grid vertices, kept.
    private func writtenWays(of vertices: [Int]) -> [(around: SIMD3<Double>, along: SIMD3<Double>)] {
        var out = [(around: SIMD3<Double>, along: SIMD3<Double>)](repeating: (.zero, .zero), count: vertices.count)
        var missing: [Int] = []
        riseReaches.lock.lock()
        for (j, i) in vertices.enumerated() {
            if let known = riseReaches.ways[i] { out[j] = known } else { missing.append(j) }
        }
        riseReaches.lock.unlock()
        guard !missing.isEmpty else { return out }
        for j in missing {
            let i = vertices[j]
            out[j] = differences(at: SurfaceAddress(alongs[i / columns.count], columns[i % columns.count]))
        }
        riseReaches.lock.lock()
        defer { riseReaches.lock.unlock() }
        for j in missing { riseReaches.ways[vertices[j]] = out[j] }
        return out
    }

    /// Vertices laid past the grid on the smooth surface, `addresses` from `first` on, stood again in `positions` and
    /// `normals` as a grid vertex is: each a changed rise reaches moved along the ringed normal by the share of the
    /// change, and its normal worked again from its written ways, read at its place in `ways`, as the change turns
    /// them. `written` is the written surface at each; `reaches`, one a changed relief, what each reaches of them.
    private func stood(_ addresses: [SurfaceAddress], ways: [SurfaceAddress], from first: Int, written: [(point: SIMD3<Double>, around: SIMD3<Double>, along: SIMD3<Double>)],
                       reaches: [RiseReaches.Reach], changed: [Int], rises: [Double], risen: Loft,
                       positions: inout [SIMD3<Float>], normals: inout [SIMD3<Float>]) {
        let moved = Self.summed(zip(changed, reaches).map { ($1, rises[$0] - reliefs[$0].rise) }, from: first, count: addresses.count)
        for (j, v) in moved.vertices.enumerated() {
            let was = written[v - first], a = ways[v - first]
            positions[v] = SIMD3<Float>(was.point + moved.delta[j] * moved.up[j])
            let n = simd_cross(was.around + moved.around[j], was.along + moved.along[j])
            let closes = (a.along <= 0 && closedStart) || (a.along >= 1 && closedEnd)
            normals[v] = SIMD3<Float>(!closes && simd_length(n) > 1e-12 ? simd_normalize(n) : risen.normal(at: a).vector)
        }
    }

    /// The written surface's point at each of these addresses and its two ways at each of `ways`, kept in
    /// `riseReaches` where `kept` says.
    private func written(at addresses: [SurfaceAddress], ways: [SurfaceAddress], keptAs kept: ReferenceWritableKeyPath<RiseReaches, [(point: SIMD3<Double>, around: SIMD3<Double>, along: SIMD3<Double>)]?>)
        -> [(point: SIMD3<Double>, around: SIMD3<Double>, along: SIMD3<Double>)] {
        riseReaches.lock.lock()
        if let known = riseReaches[keyPath: kept], known.count == addresses.count {
            riseReaches.lock.unlock()
            return known
        }
        riseReaches.lock.unlock()
        let made = zip(addresses, ways).map { a, w -> (point: SIMD3<Double>, around: SIMD3<Double>, along: SIMD3<Double>) in
            let turned = differences(at: SurfaceAddress(min(max(w.along, 0), 1), w.around))
            return (position(at: a), turned.around, turned.along)
        }
        riseReaches.lock.lock()
        defer { riseReaches.lock.unlock() }
        riseReaches[keyPath: kept] = made
        return made
    }

    /// What a px of `relief`'s rise does at an address: its share there, the ringed normal, and the two ways it turns
    /// the surface by, across the steps `differences(at:)` measures about `ways`, the address itself unless a
    /// vertex's normal is read beside it. Nil where neither the address nor those steps reach it.
    private func reach(of relief: SurfaceHeight, at a: SurfaceAddress, ways w: SurfaceAddress? = nil) -> (share: Double, normal: SIMD3<Double>, around: SIMD3<Double>, along: SIMD3<Double>)? {
        let hd = 1e-3, hs = 1e-5
        let w = w ?? a
        func lifted(_ a: SurfaceAddress) -> SIMD3<Double> {
            let share = relief.riseShare(at: a)
            return share == 0 ? .zero : share * ringedNormal(at: a)
        }
        let low = max(w.along - hs, 0), high = min(w.along + hs, 1)
        let steps = [SurfaceAddress(w.along, w.around + hd), SurfaceAddress(w.along, w.around - hd), SurfaceAddress(high, w.around), SurfaceAddress(low, w.around)]
        let share = relief.riseShare(at: a)
        guard share != 0 || steps.contains(where: { relief.riseShare(at: $0) != 0 }) else { return nil }
        return (share, ringedNormal(at: a), (lifted(steps[0]) - lifted(steps[1])) / (2 * hd), (lifted(steps[2]) - lifted(steps[3])) / (high - low))
    }

    /// What relief `k` reaches of the grid: each vertex where it stands, or where the steps `differences(at:)` measures
    /// across reach it, with its share, the ringed normal, and the two ways a px of rise turns the surface by there,
    /// across the same steps.
    private func riseReach(of k: Int) -> RiseReaches.Reach {
        riseReaches.lock.lock()
        if let known = riseReaches.kept[k] {
            riseReaches.lock.unlock()
            return known
        }
        riseReaches.lock.unlock()
        var reach = RiseReaches.Reach()
        let around = columns.count, relief = reliefs[k]
        for (r, along) in alongs.enumerated() {
            for c in 0 ..< around {
                guard let at = self.reach(of: relief, at: SurfaceAddress(along, columns[c])) else { continue }
                reach.vertices.append(r * around + c)
                reach.shares.append(at.share)
                reach.normals.append(at.normal)
                reach.aroundWays.append(at.around)
                reach.alongWays.append(at.along)
            }
        }
        riseReaches.lock.lock()
        defer { riseReaches.lock.unlock() }
        if let known = riseReaches.kept[k] { return known }
        riseReaches.kept[k] = reach
        return reach
    }

    /// What relief `k` reaches of vertices laid past the grid at `addresses`, their normals read at `ways`, from
    /// `first` on: those it moves or turns, as `riseReach(of:)` gives the grid's.
    private func addressReach(of k: Int, _ addresses: [SurfaceAddress], ways: [SurfaceAddress], from first: Int) -> RiseReaches.Reach {
        var reach = RiseReaches.Reach()
        let relief = reliefs[k]
        for (j, a) in addresses.enumerated() {
            guard let at = self.reach(of: relief, at: a, ways: ways[j]) else { continue }
            reach.vertices.append(first + j)
            reach.shares.append(at.share)
            reach.normals.append(at.normal)
            reach.aroundWays.append(at.around)
            reach.alongWays.append(at.along)
        }
        return reach
    }

    /// What relief `k` reaches of the crease, kept.
    private func creaseReach(of k: Int, _ crease: Laid.Crease) -> RiseReaches.Reach {
        riseReaches.lock.lock()
        if let known = riseReaches.creases[k] {
            riseReaches.lock.unlock()
            return known
        }
        riseReaches.lock.unlock()
        let reach = addressReach(of: k, crease.addresses, ways: crease.ways, from: crease.range.lowerBound)
        riseReaches.lock.lock()
        defer { riseReaches.lock.unlock() }
        if let known = riseReaches.creases[k] { return known }
        riseReaches.creases[k] = reach
        return reach
    }

    /// What relief `k` reaches of an opening: the rim vertices it moves or turns, as `riseReach(of:)` gives the grid's,
    /// and the walls that hang from a stretch of the rim one of whose ends or whose corner it reaches.
    private func rimReach(of k: Int, _ opening: Laid.Opening, crease: Laid.Crease?) -> (reach: RiseReaches.Reach, walls: [Int]) {
        riseReaches.lock.lock()
        if let known = riseReaches.rims[k] {
            riseReaches.lock.unlock()
            return known
        }
        riseReaches.lock.unlock()
        let reach = addressReach(of: k, opening.addresses, ways: opening.addresses, from: opening.rim.lowerBound)
        var walls: [Int] = []
        if !opening.walls.isEmpty {
            let rows = alongs.count, around = columns.count, count = rows * around
            let grid = Set(riseReach(of: k).vertices), rim = Set(reach.vertices)
            let creased = crease.map { Set(creaseReach(of: k, $0).vertices) } ?? []
            // A corner is a grid vertex or its copy at 360°, or a crease vertex; an end is a rim vertex.
            func reached(_ v: UInt32) -> Bool {
                var i = Int(v)
                if i >= count, i < count + rows { i = (i - count) * around }
                return i < count ? grid.contains(i) : rim.contains(i) || creased.contains(i)
            }
            walls = opening.walls.indices.filter { w in
                opening.walls[w].stretches.contains { s in
                    let stretch = opening.stretches[s]
                    return reached(stretch.a) || reached(stretch.b) || reached(stretch.corner)
                }
            }
        }
        riseReaches.lock.lock()
        defer { riseReaches.lock.unlock() }
        if let known = riseReaches.rims[k] { return known }
        riseReaches.rims[k] = (reach, walls)
        return (reach, walls)
    }
}

extension Loft {
    // MARK: Art on a risen surface

    /// `art`, lifted onto the written surface this one was `risen` from, carried onto this one: each corner moved as the
    /// grid's triangle under it moved, blended across that triangle as the painter blends the surface's own, and painted
    /// with the normal the risen surface is painted with there, so the art lies on the risen surface as it lay on the
    /// written one. Art on a surface lofted from its spec is given back as it is.
    package func restood(art: SurfaceMesh) -> SurfaceMesh {
        guard let written, written.grid.count == grid.count else { return art }
        let cells = cells(of: art, keptIn: written.reaches)
        var positions = art.positions, normals = art.normals
        for (v, cell) in cells.enumerated() {
            let i = cell.vertices, w = SIMD3<Double>(cell.weights)
            let a = Int(i.x), b = Int(i.y), c = Int(i.z)
            let moved = w.x * (grid[a] - written.grid[a]) + w.y * (grid[b] - written.grid[b]) + w.z * (grid[c] - written.grid[c])
            if moved != .zero { positions[v] += SIMD3<Float>(moved) }
            let n = w.x * gridNormals[a] + w.y * gridNormals[b] + w.z * gridNormals[c]
            if simd_length(n) > 1e-12 { normals[v] = SIMD3<Float>(simd_normalize(n)) }
        }
        return SurfaceMesh(positions: positions, normals: normals, indices: art.indices, addresses: art.addresses, carried: art.carried, openShare: art.openShare,
                           lay: art.lay, bend: art.bend)
    }

    /// Each corner of `art`'s cell of the grid, as `paintedNormal(at:)` finds it, kept in `reaches` by the art's id.
    private func cells(of art: SurfaceMesh, keptIn reaches: RiseReaches) -> [(vertices: SIMD3<Int32>, weights: SIMD3<Float>)] {
        reaches.lock.lock()
        if let known = reaches.cells[art.id] {
            reaches.lock.unlock()
            return known
        }
        reaches.lock.unlock()
        let rows = alongs.count, around = columns.count
        let made: [(vertices: SIMD3<Int32>, weights: SIMD3<Float>)] = art.addresses.map { address in
            let along = min(max(Double(address.x), 0), 1)
            var lo = 0, hi = rows - 1
            while hi - lo > 1 {
                let mid = (lo + hi) / 2
                if alongs[mid] <= along { lo = mid } else { hi = mid }
            }
            let r = max(0, min(rows - 2, alongs[hi] <= along ? hi : lo))
            let span = alongs[r + 1] - alongs[r]
            let v = span > 0 ? min(max((along - alongs[r]) / span, 0), 1) : 0
            var turned = Double(address.y).truncatingRemainder(dividingBy: 360)
            if turned < 0 { turned += 360 }
            let (c, u) = column(holding: turned)
            func at(_ row: Int, _ col: Int) -> Int32 { Int32(row * around + col % around) }
            // The cell's two triangles as `mesh()` lays them: a, b, e below its diagonal and a, e, d above it.
            if u >= v {
                return (SIMD3(at(r, c), at(r, c + 1), at(r + 1, c + 1)), SIMD3(Float(1 - u), Float(u - v), Float(v)))
            }
            return (SIMD3(at(r, c), at(r + 1, c + 1), at(r + 1, c)), SIMD3(Float(1 - v), Float(u), Float(v - u)))
        }
        reaches.lock.lock()
        defer { reaches.lock.unlock() }
        if reaches.cells.count >= RiseReaches.mostCells { reaches.cells = [:] }
        reaches.cells[art.id] = made
        return made
    }
}
