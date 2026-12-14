import Foundation
import simd

/// A sheet of rings in space set down on the cover of surfaces: each point of its grid moved along the way its own
/// written sheet faces there, to where that way last leaves every source grown by its depth.
///
/// The sheet is `rows` closed rings of `around` points, ring `r`'s point `c` at `r * around + c`, wound as a surface
/// of rings in space is: the way round crossed with the way from one ring to the next points out of it. A source is
/// read as a wrap reads it, by its triangles grown by its depth and, where it has a loft behind it, by that loft's
/// smooth surface.
package enum SheetCast {
    package struct Result: Sendable, Equatable {
        /// The grid as cast, a point that met nothing where it was written.
        package var points: [SIMD3<Double>]
        /// The points whose way out met no source, in the grid's order.
        package var missed: [Int]
        /// Bytes held, for the cache's count.
        var size: Int { points.count * MemoryLayout<SIMD3<Double>>.stride + missed.count * MemoryLayout<Int>.stride }
    }

    /// Which points of a sheet are cast: rings `rows` and, round each, `columns` points from `column` on, wrapping.
    /// A point's move is eased to nothing over a reach at each end, counted in rings (`rowReach`, at the first ring
    /// and at the last) and in points round (`columnReach`, at the first column and at the last), so with a reach the
    /// span's own border stands as written; a reach of 0 casts the span whole to that border. A span of every column
    /// has no ends round.
    package struct Span: Hashable, Sendable {
        package var rows: ClosedRange<Int>
        package var column: Int
        package var columns: Int
        package var rowReach: SIMD2<Double>
        package var columnReach: SIMD2<Double>

        package init(rows: ClosedRange<Int>, column: Int, columns: Int, rowReach: SIMD2<Double> = .zero, columnReach: SIMD2<Double> = .zero) {
            self.rows = rows
            self.column = column
            self.columns = columns
            self.rowReach = rowReach
            self.columnReach = columnReach
        }

        /// The share of its cast move the point at ring `r`, column `c` of rings of `around` takes: 0 outside the
        /// span, rising smoothly to 1 over each reach.
        package func weight(row r: Int, column c: Int, around: Int) -> Double {
            guard rows.contains(r) else { return 0 }
            func eased(_ distance: Int, _ reach: Double) -> Double {
                guard reach > 0 else { return 1 }
                let s = min(1, Double(distance) / reach)
                return s * s * (3 - 2 * s)
            }
            var w = min(eased(r - rows.lowerBound, rowReach.x), eased(rows.upperBound - r, rowReach.y))
            if columns < around {
                let k = ((c - column) % around + around) % around
                guard k < columns else { return 0 }
                w = min(w, eased(k, columnReach.x), eased(columns - 1 - k, columnReach.y))
            }
            return w
        }
    }

    /// How a sheet is cast: how far behind each point its ray starts, the radius of the ball its hollows are closed
    /// by, which points move, and a distance added to each along the cast sheet's way out.
    package struct Measures: Hashable, Sendable {
        package var behind: Double
        package var bridge: Double
        /// Nil for the whole sheet.
        package var span: Span?
        /// One a point in the grid's order, px, or nil for none.
        package var offsets: [Double]?

        package init(behind: Double, bridge: Double = 0, span: Span? = nil, offsets: [Double]? = nil) {
            self.behind = behind
            self.bridge = bridge
            self.span = span
            self.offsets = offsets
        }
    }

    /// The way out of the written sheet at each point of its grid, a unit vector: the way round crossed with the way
    /// along, each the slope a surface of rings in space has there (`Loft.freePosition`), round by the two neighbors
    /// in the ring and along by the two neighboring rings, an end ring's through its three nearest. Zero where the
    /// sheet has no way out, at a point its neighbors stand on.
    package static func normals(rows: Int, around: Int, points: [SIMD3<Double>]) -> [SIMD3<Double>] {
        var out = [SIMD3<Double>](repeating: .zero, count: rows * around)
        func p(_ r: Int, _ c: Int) -> SIMD3<Double> { points[r * around + (c + around) % around] }
        for r in 0 ..< rows {
            for c in 0 ..< around {
                let round = (p(r, c + 1) - p(r, c - 1)) / 2
                let along: SIMD3<Double>
                if rows == 2 {
                    along = p(1, c) - p(0, c)
                } else if r == 0 {
                    along = (-3 * p(0, c) + 4 * p(1, c) - p(2, c)) / 2
                } else if r == rows - 1 {
                    along = (3 * p(r, c) - 4 * p(r - 1, c) + p(r - 2, c)) / 2
                } else {
                    along = (p(r + 1, c) - p(r - 1, c)) / 2
                }
                let n = simd_cross(round, along), length = simd_length(n)
                // A way out is read only where both slopes have length and do not run together.
                if length > 1e-9 * max(simd_length(round) * simd_length(along), 1e-300), length > 1e-12 { out[r * around + c] = n / length }
            }
        }
        return out
    }

    /// The grid `points` cast onto `sources` from `behind` px behind it, whole, with no bridge and no offset.
    package static func cast(rows: Int, around: Int, points: [SIMD3<Double>], behind: Double,
                             onto sources: [WrapSource]) throws -> Result {
        try cast(rows: rows, around: around, points: points, measures: Measures(behind: behind), onto: sources)
    }

    /// The grid `points` cast onto `sources`. Each point's ray starts `behind` px behind it, against the way its
    /// written sheet faces there, and runs out along that way; the point is set down where the ray last leaves the
    /// sources grown by their depths, so it stands its depth off the outermost of them and no nearer any other, and
    /// may move in by no more than `behind`. A source with a loft behind it is read by its smooth surface where a
    /// wrap would read it so, unless that would set the point inside another source's cover. A point whose ray meets
    /// nothing, or whose sheet has no way out there, is left as written and listed.
    ///
    /// A point outside the measures' span is exactly as written, and one inside takes its span's share of each move.
    /// A bridge closes the sheet by a ball of that radius: each point is moved out along its ray to where a ball
    /// rolled over the sheet's outside would leave it, never back toward its sources. An offset is added last along
    /// the way the cast sheet faces at its point, and is cut short where it would take the point nearer a source
    /// than that source's depth, or than the point already stood.
    package static func cast(rows: Int, around: Int, points: [SIMD3<Double>], measures: Measures,
                             onto sources: [WrapSource]) throws -> Result {
        guard rows >= 2, around >= 3, points.count == rows * around else {
            throw LivenError("a sheet of \(rows) rings of \(around) points needs \(rows * around) points, and has \(points.count)")
        }
        let behind = measures.behind, bridge = measures.bridge
        guard behind.isFinite, behind >= 0 else { throw LivenError("a sheet is cast from 0 px or more behind it, not \(behind)") }
        guard bridge.isFinite, bridge >= 0 else { throw LivenError("a sheet is bridged by 0 px or more, not \(bridge)") }
        if let span = measures.span {
            guard span.rows.lowerBound >= 0, span.rows.upperBound < rows else {
                throw LivenError("a sheet of \(rows) rings has no rings \(span.rows.lowerBound) to \(span.rows.upperBound)")
            }
            guard span.column >= 0, span.column < around, span.columns >= 1, span.columns <= around else {
                throw LivenError("a sheet of rings of \(around) points has no \(span.columns) points round from \(span.column)")
            }
            for reach in [span.rowReach.x, span.rowReach.y, span.columnReach.x, span.columnReach.y] {
                guard reach.isFinite, reach >= 0 else { throw LivenError("a cast is eased over a reach of 0 or more, not \(reach)") }
            }
        }
        if let offsets = measures.offsets {
            guard offsets.count == points.count else {
                throw LivenError("a sheet of \(points.count) points takes an offset a point, and is given \(offsets.count)")
            }
            guard offsets.allSatisfy(\.isFinite) else { throw LivenError("a sheet's offsets are numbers, and one is not") }
        }
        guard !sources.isEmpty else { throw LivenError("a sheet is cast onto one or more meshes, and is given none") }
        let cover = Wrap.caster(sources)
        guard cover.elementCount > 0 else { throw LivenError("the meshes it is cast onto have no triangles") }
        let ways = normals(rows: rows, around: around, points: points)
        let weights = (0 ..< points.count).map { i in measures.span?.weight(row: i / around, column: i % around, around: around) ?? 1 }
        /// The ray of point `i`, from `behind` behind it, where its sheet has a way out.
        func ray(_ i: Int) -> Ray? {
            ways[i] == .zero ? nil : Ray(from: Point3(points[i] - ways[i] * behind), along: Direction3(ways[i]))
        }
        func at(_ i: Int, _ t: Double) -> SIMD3<Double> { points[i] + ways[i] * (t - behind) }
        // How far along its ray each point of the span is cast, NaN for a miss.
        let exits = Wrap.across(points.count) { i in weights[i] > 0 ? exit(ray(i), cover: cover, sources: sources) : .nan }
        // Each point along its ray with its share of the cast taken: `behind` is where it was written.
        var along = (0 ..< points.count).map { i in exits[i].isNaN ? behind : behind + weights[i] * (exits[i] - behind) }
        var out = (0 ..< points.count).map { i in exits[i].isNaN ? points[i] : at(i, along[i]) }
        if bridge > 0 {
            let lifted = closed(rows: rows, around: around, sheet: out, along: along, bridge: bridge, moved: { exits[$0].isNaN ? nil : ray($0) },
                                rayOfAny: ray)
            for i in out.indices where !exits[i].isNaN {
                along[i] += weights[i] * (lifted[i] - along[i])
                out[i] = at(i, along[i])
            }
        }
        if let offsets = measures.offsets {
            out = offset(rows: rows, around: around, sheet: out, by: (0 ..< out.count).map { i in exits[i].isNaN ? 0 : weights[i] * offsets[i] },
                         sources: sources)
        }
        return Result(points: out, missed: out.indices.filter { weights[$0] > 0 && exits[$0].isNaN })
    }

    /// How far along `ray` it last leaves `cover`, read smooth where the source it leaves has a loft behind it; NaN
    /// where there is no ray or it meets nothing.
    private static func exit(_ ray: Ray?, cover: MeshRays, sources: [WrapSource]) -> Double {
        guard let ray, let hit = cover.farthestHit(ray) else { return .nan }
        // Each source's triangles follow the one before's in the caster's list.
        var s = 0, first = 0
        while s < sources.count - 1, first + sources[s].indices.count / 3 <= hit.triangle {
            first += sources[s].indices.count / 3
            s += 1
        }
        if let t = Wrap.smoothed(hit.distance, ray: ray, triangle: hit.triangle - first, of: sources[s]) {
            // The smooth surface's place stands, unless from there the ray still leaves another source's cover.
            let beyond = Ray(from: Point3(ray.origin.vector + ray.direction.vector * t), along: ray.direction).flatMap { cover.farthestHit($0) }
            let own = first ..< first + sources[s].indices.count / 3
            if beyond.map({ $0.distance <= 1e-6 || own.contains($0.triangle) }) ?? true { return t }
        }
        return hit.distance
    }

    /// The triangles of a sheet of rings, each ring closed and the sheet open at its first and last.
    private static func triangles(rows: Int, around: Int, _ p: [SIMD3<Double>]) -> [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] {
        var out: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = []
        out.reserveCapacity(2 * (rows - 1) * around)
        for r in 0 ..< rows - 1 {
            for c in 0 ..< around {
                let a = r * around + c, b = r * around + (c + 1) % around
                out.append((p[a], p[a + around], p[b + around]))
                out.append((p[a], p[b + around], p[b]))
            }
        }
        return out
    }

    /// `sheet` closed by a ball of radius `bridge`, as `Wrap.closed` closes a cover: the sheet dilated by the ball,
    /// every point with a ray moved out to where its ray leaves it, then each point `moved` gives a ray brought back
    /// in from there until it stands the ball's radius from the dilated sheet, never below `along`, where it stood.
    /// Each answer is a distance along its point's ray.
    private static func closed(rows: Int, around: Int, sheet: [SIMD3<Double>], along: [Double], bridge: Double,
                               moved: (Int) -> Ray?, rayOfAny: (Int) -> Ray?) -> [Double] {
        let grown = MeshRays(triangles: triangles(rows: rows, around: around, sheet), grown: bridge)
        let far = Wrap.across(sheet.count) { i in rayOfAny(i).flatMap { grown.farthest($0) } ?? .nan }
        let dilatedSheet = sheet.indices.map { i -> SIMD3<Double> in
            guard !far[i].isNaN, let ray = rayOfAny(i) else { return sheet[i] }
            return ray.origin.vector + ray.direction.vector * far[i]
        }
        let dilated = MeshRays(triangles: triangles(rows: rows, around: around, dilatedSheet))
        let settled = bridge * (1 - 1e-4)
        return Wrap.across(sheet.count) { i in
            let floor = along[i]
            guard !far[i].isNaN, let ray = moved(i) else { return floor }
            let origin = ray.origin.vector, d = ray.direction.vector
            var t = far[i] - bridge
            for _ in 0 ..< Wrap.closingMoves {
                guard t > floor else { return floor }
                guard let distance = dilated.nearestDistance(to: origin + d * t, within: bridge), distance < settled else { break }
                t -= bridge - distance
            }
            return max(floor, t)
        }
    }

    /// `sheet` with each point moved `distances[i]` along the way the sheet faces there. A move is walked in steps
    /// of half the least depth or less and stopped where it would first bring its point nearer a source than that
    /// source's depth, or than the point stood; a source of no depth holds nothing.
    private static func offset(rows: Int, around: Int, sheet: [SIMD3<Double>], by distances: [Double], sources: [WrapSource]) -> [SIMD3<Double>] {
        let ways = normals(rows: rows, around: around, points: sheet)
        let bare = sources.map { source -> MeshRays in
            let p = source.positions, ix = source.indices
            return MeshRays(triangles: stride(from: 0, to: ix.count - ix.count % 3, by: 3).map { (p[Int(ix[$0])], p[Int(ix[$0 + 1])], p[Int(ix[$0 + 2])]) })
        }
        /// How far `x` stands from source `s`, as far as its depth matters.
        func distance(_ x: SIMD3<Double>, _ s: Int) -> Double { bare[s].nearestDistance(to: x, within: sources[s].depth) ?? .infinity }
        let least = sources.map(\.depth).filter { $0 > 0 }.min()
        return Landing.across(sheet.count) { i in
            let p = sheet[i], move = ways[i] * distances[i]
            guard move != .zero else { return p }
            guard let least else { return p + move }
            let floors = sources.indices.map { min(sources[$0].depth, distance(p, $0)) - 1e-9 }
            func clears(_ x: SIMD3<Double>) -> Bool { sources.indices.allSatisfy { distance(x, $0) >= floors[$0] } }
            let steps = min(256, max(1, Int((abs(distances[i]) / (least / 2)).rounded(.up))))
            var low = 0.0
            for k in 1 ... steps {
                var high = Double(k) / Double(steps)
                if clears(p + move * high) {
                    low = high
                    continue
                }
                for _ in 0 ..< 40 {
                    let middle = (low + high) / 2
                    if clears(p + move * middle) { low = middle } else { high = middle }
                }
                return p + move * low
            }
            return p + move
        }
    }
}

/// What a sheet's cast is worked from: its grid, by its digest, its measures, and each source's placed triangles and
/// depth. Two casts with equal keys give equal sheets.
package struct SheetCastKey: Hashable, Sendable {
    package let rows: Int, around: Int
    package let points: [SIMD3<Double>]
    package let measures: SheetCast.Measures
    let digest: SurfaceDigest
    let sources: [WrapKey.Source]

    package init(rows: Int, around: Int, points: [SIMD3<Double>], measures: SheetCast.Measures, sources: [WrapSource]) {
        self.rows = rows
        self.around = around
        self.points = points
        self.measures = measures
        digest = SurfaceDigest(positions: points, indices: [])
        self.sources = sources.map(WrapKey.Source.init)
    }

    package static func == (a: SheetCastKey, b: SheetCastKey) -> Bool {
        a.rows == b.rows && a.around == b.around && a.digest == b.digest && a.measures == b.measures && a.sources == b.sources
    }

    package func hash(into hasher: inout Hasher) {
        hasher.combine(rows)
        hasher.combine(around)
        hasher.combine(digest)
        hasher.combine(measures)
        hasher.combine(sources)
    }

    /// Bytes held, for the cache's count.
    var size: Int {
        points.count * MemoryLayout<SIMD3<Double>>.stride + (measures.offsets?.count ?? 0) * MemoryLayout<Double>.stride
            + MemoryLayout<SheetCastKey>.stride + sources.count * MemoryLayout<WrapKey.Source>.stride
    }
}
