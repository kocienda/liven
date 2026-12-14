@testable import LivenEngine
import simd
import XCTest

/// A sheet of rings in space cast onto placed surfaces, by numbers on plain solids: each point its depth off the
/// outermost source and no nearer any other, a point that meets nothing where it was written, and the ray's start
/// tried on a long bar.
final class SheetCastTests: XCTestCase {
    /// A solid of revolution about the line through `center` along x, from `low` to `high` of it, its radius
    /// `radius(x)` there and its rings closest at its two ends.
    func revolved(center: SIMD3<Double> = .zero, low: Double, high: Double, rings: Int = 240, around: Int = 240, depth: Double,
                  radius: (Double) -> Double) -> WrapSource {
        var positions: [SIMD3<Double>] = [], indices: [UInt32] = []
        for i in 0 ... rings {
            let x = low + (high - low) * (1 - cos(Double.pi * Double(i) / Double(rings))) / 2
            let r = i == 0 || i == rings ? 0 : radius(x)
            for j in 0 ..< around {
                let angle = 2 * Double.pi * Double(j) / Double(around)
                positions.append(center + SIMD3(x, r * cos(angle), r * sin(angle)))
            }
        }
        func v(_ i: Int, _ j: Int) -> UInt32 { UInt32(i * around + j % around) }
        for i in 0 ..< rings {
            for j in 0 ..< around {
                if i > 0 { indices += [v(i, j), v(i, j + 1), v(i + 1, j)] }
                if i < rings - 1 { indices += [v(i + 1, j), v(i, j + 1), v(i + 1, j + 1)] }
            }
        }
        return WrapSource(positions: positions, indices: indices, depth: depth)
    }

    func ball(center: SIMD3<Double>, radius: Double, depth: Double) -> WrapSource {
        revolved(center: center, low: -radius, high: radius, depth: depth) { x in max(0, radius * radius - x * x).squareRoot() }
    }

    /// A bar with round ends, `radius` across, its ends' tips at `-half` and `half` along x.
    func bar(center: SIMD3<Double> = .zero, half: Double, radius: Double, rings: Int = 480, depth: Double) -> WrapSource {
        let straight = half - radius
        return revolved(center: center, low: -half, high: half, rings: rings, depth: depth) { x in
            abs(x) <= straight ? radius : max(0, radius * radius - (abs(x) - straight) * (abs(x) - straight)).squareRoot()
        }
    }

    /// A sheet of `rows` rings round the x axis from `low` to `high`, each of `around` points, its radius
    /// `radius(x, angle)`; it faces away from the axis.
    func sheet(rows: Int, around: Int, low: Double, high: Double, radius: (Double, Double) -> Double) -> [SIMD3<Double>] {
        var out: [SIMD3<Double>] = []
        for r in 0 ..< rows {
            let x = low + (high - low) * Double(r) / Double(rows - 1)
            for c in 0 ..< around {
                let angle = 2 * Double.pi * Double(c) / Double(around)
                let d = radius(x, angle)
                out.append(SIMD3(x, d * cos(angle), d * sin(angle)))
            }
        }
        return out
    }

    /// The caster over one source's bare triangles.
    func bare(_ source: WrapSource) -> MeshRays {
        let p = source.positions, ix = source.indices
        return MeshRays(triangles: stride(from: 0, to: ix.count, by: 3).map { (p[Int(ix[$0])], p[Int(ix[$0 + 1])], p[Int(ix[$0 + 2])]) })
    }

    /// How far `x` stands past each source's depth off it, the least over the sources: 0 on the cover, less inside it.
    func clear(_ x: SIMD3<Double>, of sources: [WrapSource], _ casters: [MeshRays]) -> Double {
        zip(sources, casters).map { $1.nearest(to: x)!.distance - $0.depth }.min()!
    }

    // MARK: The way out

    func testAPointsWayOutIsItsWrittenSheetsNormal() throws {
        let rows = 9, around = 24
        let points = sheet(rows: rows, around: around, low: -80, high: 80) { x, a in 50 + 6 * cos(3 * a) + 5 * sin(x / 30) }
        let ways = SheetCast.normals(rows: rows, around: around, points: points)
        let loft = try Loft(LoftSpec(free: LoftSpec.Free(rows: rows, around: around, points: FreePoints(points))))
        for r in 0 ..< rows {
            for c in 0 ..< around {
                let at = SurfaceAddress(Double(r) / Double(rows - 1), 360 * Double(c) / Double(around))
                let (p, n) = loft.pointAndNormal(at: at)
                XCTAssertLessThan(simd_distance(p, points[r * around + c]), 1e-9, "the surface passes through its points")
                XCTAssertGreaterThan(simd_dot(ways[r * around + c], n), 1 - 1e-6, "ring \(r) point \(c)")
                // Out of a sheet round the x axis is away from it.
                XCTAssertGreaterThan(simd_dot(ways[r * around + c], SIMD3(0, p.y, p.z)), 0)
            }
        }
    }

    func testAPointWithNoWayOutIsLeftAsWritten() throws {
        let rows = 5, around = 12
        var points = sheet(rows: rows, around: around, low: -20, high: 20) { _, _ in 50 }
        // One ring drawn to a point has no way round.
        for c in 0 ..< around { points[2 * around + c] = SIMD3(0, 50, 0) }
        let cast = try SheetCast.cast(rows: rows, around: around, points: points, behind: 60,
                                      onto: [ball(center: .zero, radius: 30, depth: 2)])
        XCTAssertEqual(Array(cast.points[2 * around ..< 3 * around]), Array(points[2 * around ..< 3 * around]))
        XCTAssertTrue((2 * around ..< 3 * around).allSatisfy(cast.missed.contains))
    }

    // MARK: Two balls and a bar

    func testEachPointStandsItsDepthOffTheOutermostSourceAndNoNearerAnyOther() throws {
        let sources = [ball(center: SIMD3(-30, 0, 0), radius: 40, depth: 4), ball(center: SIMD3(30, 0, 0), radius: 40, depth: 4),
                       bar(center: SIMD3(0, 0, 6), half: 130, radius: 20, depth: 2)]
        let casters = sources.map(bare)
        let rows = 41, around = 48
        let points = sheet(rows: rows, around: around, low: -170, high: 170) { x, a in 70 + 2 * cos(3 * a) + 4 * sin(x / 40) }
        let cast = try SheetCast.cast(rows: rows, around: around, points: points, behind: 75, onto: sources)
        XCTAssertEqual(cast.points.count, points.count)
        let ways = SheetCast.normals(rows: rows, around: around, points: points)
        let missed = Set(cast.missed)
        XCTAssertFalse(missed.isEmpty, "the sheet runs on past the bar's ends")
        XCTAssertLessThan(missed.count, points.count / 4)
        var overBalls = 0, overBar = 0
        for i in points.indices {
            let x = cast.points[i]
            if missed.contains(i) {
                XCTAssertEqual(x, points[i], "a point whose ray meets nothing is where it was written")
                XCTAssertGreaterThan(abs(points[i].x), 120, "only past the bar's ends does a ray meet nothing")
                continue
            }
            // Its depth off the outermost source within a twentieth of a px, and no nearer any other.
            let off = clear(x, of: sources, casters)
            XCTAssertEqual(off, 0, accuracy: 0.05, "point \(i)")
            XCTAssertGreaterThan(off, -1e-6, "point \(i) stands inside a cover")
            // Moved along its own way out and nowhere else.
            let moved = x - points[i], along = simd_dot(moved, ways[i])
            XCTAssertLessThan(simd_length(moved - ways[i] * along), 1e-9)
            XCTAssertGreaterThan(along, -75 - 1e-9, "no farther in than the ray's start")
            let each = zip(sources, casters).map { $1.nearest(to: x)!.distance - $0.depth }
            if each[2] < 1e-6 { overBar += 1 } else { overBalls += 1 }
        }
        XCTAssertGreaterThan(overBalls, 200, "the balls are the outermost about the middle")
        XCTAssertGreaterThan(overBar, 200, "the bar is the outermost past them")
        // The middle ring goes down into the crease of the two balls, whose covers meet 32.2 px from the axis, and
        // stands in it nearer the axis than the covers' widest, 44 px.
        let middle = (rows / 2) * around
        for c in 0 ..< around {
            let x = cast.points[middle + c]
            let far = (x.y * x.y + x.z * x.z).squareRoot()
            XCTAssertLessThan(abs(x.x), 6)
            XCTAssertGreaterThan(far, 32.2 - 1e-6)
            XCTAssertLessThan(far, 37)
        }
    }

    func testARayStartsNoFartherBehindThanAsked() throws {
        let source = ball(center: .zero, radius: 40, depth: 3), caster = bare(source)
        let rows = 7, around = 24
        let outside = sheet(rows: rows, around: around, low: -15, high: 15) { _, _ in 70 }
        // From 10 px behind a sheet 27 px off the cover, no ray reaches it.
        let short = try SheetCast.cast(rows: rows, around: around, points: outside, behind: 10, onto: [source])
        XCTAssertEqual(short.points, outside)
        XCTAssertEqual(short.missed, Array(outside.indices))
        // From behind enough, every point is set down.
        let long = try SheetCast.cast(rows: rows, around: around, points: outside, behind: 40, onto: [source])
        XCTAssertTrue(long.missed.isEmpty)
        for x in long.points { XCTAssertEqual(caster.nearest(to: x)!.distance, 3, accuracy: 1e-6) }
        // A sheet written inside the cover is moved out to it from no distance behind at all.
        let inside = sheet(rows: rows, around: around, low: -15, high: 15) { _, _ in 30 }
        let out = try SheetCast.cast(rows: rows, around: around, points: inside, behind: 0, onto: [source])
        XCTAssertTrue(out.missed.isEmpty)
        for (p, x) in zip(inside, out.points) {
            XCTAssertEqual(caster.nearest(to: x)!.distance, 3, accuracy: 1e-6)
            XCTAssertGreaterThan(simd_length(x), simd_length(p))
        }
    }

    // MARK: The ray's start

    /// The start tried on the shape a ray from a center fails on: a long bar. Along the written sheet's own way out
    /// every ray meets the bar nearly square and the rings stay evenly apart; from a center at one end the same
    /// places are met at a graze.
    func testTheWrittenWayOutMeetsALongBarSquareWhereACenterGrazesIt() throws {
        let source = bar(half: 220, radius: 20, rings: 960, depth: 2), caster = bare(source)
        let rows = 81, around = 32
        let points = sheet(rows: rows, around: around, low: -180, high: 180) { x, a in 32 + 3 * cos(2 * a) + 2 * sin(x / 15) }
        let cast = try SheetCast.cast(rows: rows, around: around, points: points, behind: 30, onto: [source])
        XCTAssertTrue(cast.missed.isEmpty)
        let ways = SheetCast.normals(rows: rows, around: around, points: points)
        let center = SIMD3<Double>(-200, 0, 0)
        var squarest = 1.0, grazing = 1.0
        for i in points.indices {
            let x = cast.points[i], near = caster.nearest(to: x)!
            XCTAssertEqual(near.distance, 2, accuracy: 1e-6)
            let out = (x - near.point) / near.distance
            squarest = min(squarest, simd_dot(ways[i], out))
            grazing = min(grazing, simd_dot(simd_normalize(x - center), out))
        }
        XCTAssertGreaterThan(squarest, 0.9, "the written way out leans \(squarest) out of the bar at worst")
        XCTAssertLessThan(grazing, 0.1, "a ray from the bar's end leans \(grazing) out of it at worst")
        // Each column's rings stay as far apart as written, within a half.
        let written = 360.0 / Double(rows - 1)
        for c in 0 ..< around {
            for r in 0 ..< rows - 1 {
                let gap = simd_distance(cast.points[r * around + c], cast.points[(r + 1) * around + c])
                XCTAssertGreaterThan(gap, written * 0.5)
                XCTAssertLessThan(gap, written * 1.5)
            }
        }
    }

    // MARK: A smooth source

    func testASourceWithALoftIsReadByItsSmoothSurface() throws {
        let landing = LandingTests()
        let made = try landing.ball(radius: 60)
        let source = WrapSource(mesh: made.mesh, depth: 4, loft: made.loft)
        let rows = 17, around = 40
        let points = sheet(rows: rows, around: around, low: -40, high: 40) { x, a in 80 + 4 * cos(4 * a) + 3 * sin(x / 20) }
        let cast = try SheetCast.cast(rows: rows, around: around, points: points, behind: 85, onto: [source])
        XCTAssertTrue(cast.missed.isEmpty)
        var smooth = 0
        for x in cast.points {
            let at = landing.off(made, x)
            XCTAssertEqual(at.height, 4, accuracy: 0.05)
            if abs(at.height - 4) < 1e-3 { smooth += 1 }
        }
        XCTAssertGreaterThan(smooth, cast.points.count * 9 / 10, "nearly every point stands on the loft's own offset")
    }

    // MARK: Refusals

    func testWhatCannotBeCastIsRefused() throws {
        let source = ball(center: .zero, radius: 30, depth: 2)
        let points = sheet(rows: 4, around: 12, low: -10, high: 10) { _, _ in 50 }
        XCTAssertThrowsError(try SheetCast.cast(rows: 4, around: 12, points: points, behind: 30, onto: [])) {
            XCTAssertEqual("\($0)", "a sheet is cast onto one or more meshes, and is given none")
        }
        XCTAssertThrowsError(try SheetCast.cast(rows: 5, around: 12, points: points, behind: 30, onto: [source])) {
            XCTAssertEqual("\($0)", "a sheet of 5 rings of 12 points needs 60 points, and has 48")
        }
        XCTAssertThrowsError(try SheetCast.cast(rows: 4, around: 12, points: points, behind: -1, onto: [source])) {
            XCTAssertEqual("\($0)", "a sheet is cast from 0 px or more behind it, not -1.0")
        }
        XCTAssertThrowsError(try SheetCast.cast(rows: 4, around: 12, points: points, behind: 30,
                                                onto: [WrapSource(positions: [], indices: [], depth: 2)])) {
            XCTAssertEqual("\($0)", "the meshes it is cast onto have no triangles")
        }
    }
}
