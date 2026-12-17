import XCTest
import simd
@testable import LivenEngine

/// A cage's chart by numbers: a flat sheet unfolds to itself, a tube cut once to a rectangle of its own lengths, a
/// cube cut along a path through its corners with no stretch, pins held where they are written, and a cage that
/// cannot lie flat refused with where a seam is needed; and the chart carried to the surface as its `lay`, the same at
/// every level, a seam's two sides one place apart on the chart alone, and a moving cage keeping its rest chart.
final class CageChartTests: XCTestCase {
    /// An open tube of `around` points round and `rows` quads up, radius `radius` and each row `height` tall, its
    /// faces counter-clockwise seen from outside, its points row by row.
    private func tube(around n: Int = 8, rows: Int = 3, radius: Double = 50, height: Double = 30) throws -> Cage {
        var points: [Point3] = []
        for r in 0...rows {
            for k in 0..<n {
                let a = Double(k) / Double(n) * 2 * .pi
                points.append(Point3(radius * cos(a), Double(r) * height, -radius * sin(a)))
            }
        }
        var faces: [[Int]] = []
        for r in 0..<rows {
            for k in 0..<n {
                let a = r * n + k, b = r * n + (k + 1) % n
                faces.append([a, b, b + n, a + n])
            }
        }
        return try Cage(points: points, faces: faces)
    }

    /// The tube's seam: the edges up its first column.
    private func tubeSeam(around n: Int = 8, rows: Int = 3) -> [Cage.Edge] {
        (0..<rows).map { Cage.Edge($0 * n, ($0 + 1) * n) }
    }

    func testAFlatSheetUnfoldsToItself() throws {
        let (sheetPoints, faces) = CageShapes.sheet(4)
        let points = CageShapes.jostled(sheetPoints, by: 0.2).map { Point3($0.x * 40, $0.y * 40, 0) }
        let cage = try Cage(points: points, faces: faces)
        let pinned = try CageChart(unfolding: cage, pins: [0: SIMD2(points[0].x, points[0].y),
                                                           24: SIMD2(points[24].x, points[24].y)])
        for p in points.indices {
            let place = try XCTUnwrap(pinned.place(ofPoint: p), "point \(p)")
            XCTAssertEqual(simd_distance(place, SIMD2(points[p].x, points[p].y)), 0, accuracy: 1e-7, "point \(p)")
        }
        // Laid by its own two points, it is the same sheet turned and moved: every length kept, its area its own.
        let free = try CageChart(unfolding: cage)
        XCTAssertEqual(free.lengthStray(over: points), 0, accuracy: 1e-9)
        XCTAssertTrue(free.pointVertices.allSatisfy { $0.count == 1 }, "no seam, no point split")
    }

    func testATubeCutOnceUnfoldsToARectangleOfItsLengths() throws {
        let n = 8, rows = 3, radius = 50.0, height = 30.0
        let cage = try tube(around: n, rows: rows, radius: radius, height: height)
        let chart = try CageChart(unfolding: cage, seams: tubeSeam(around: n, rows: rows))
        XCTAssertEqual(chart.lengthStray(over: cage.points), 0, accuracy: 1e-9, "a prism's faces lie flat as they are")
        let width = Double(n) * 2 * radius * sin(.pi / Double(n))
        for r in 0...rows {
            let sides = chart.pointVertices[r * n]
            XCTAssertEqual(sides.count, 2, "row \(r): the seam's point has a place a side")
            XCTAssertEqual(simd_distance(chart.places[sides[0]], chart.places[sides[1]]), width, accuracy: 1e-7,
                           "row \(r): the two sides stand the tube's girth apart")
            XCTAssertNil(chart.place(ofPoint: r * n), "row \(r)")
        }
        // The seam's two sides run parallel, each the tube's height long.
        let bottom = chart.pointVertices[0], top = chart.pointVertices[rows * n]
        for side in 0..<2 {
            let a = chart.places[bottom[side]]
            let b = top.map { chart.places[$0] }.min { simd_distance($0, a) < simd_distance($1, a) }!
            XCTAssertEqual(simd_distance(a, b), Double(rows) * height, accuracy: 1e-7, "side \(side)")
        }
        XCTAssertTrue((1..<n).allSatisfy { chart.pointVertices[$0].count == 1 }, "off the seam, one place a point")
    }

    func testACubeCutAlongAPathThroughItsCornersLiesFlat() throws {
        let cube = try Cage(points: CageShapes.cubePoints.map { Point3($0.vector * 20) }, faces: CageShapes.cubeFaces)
        let path = [4, 5, 6, 7, 3, 2, 1, 0]
        let seams = zip(path, path.dropFirst()).map { Cage.Edge($0, $1) }
        let chart = try CageChart(unfolding: cube, seams: seams)
        XCTAssertEqual(chart.lengthStray(over: cube.points), 0, accuracy: 1e-7, "a cube's net keeps every length")
        XCTAssertEqual(chart.pointVertices[4].count, 1, "the path's end is a slit's tip, one place")
        XCTAssertEqual(chart.pointVertices[5].count, 2, "the path runs through its inner points")
    }

    func testPinsHold() throws {
        let (sheetPoints, faces) = CageShapes.sheet(3)
        let points = sheetPoints.map { Point3($0.x * 30, $0.y * 30, 4 * ($0.x - 1.5) * ($0.x - 1.5) + 2 * $0.y) }
        let cage = try Cage(points: points, faces: faces)
        let pins: [Int: SIMD2<Double>] = [0: SIMD2(10, 20), 3: SIMD2(105, 18), 15: SIMD2(100, 115)]
        let chart = try CageChart(unfolding: cage, pins: pins)
        for (p, place) in pins {
            XCTAssertEqual(simd_distance(try XCTUnwrap(chart.place(ofPoint: p)), place), 0, accuracy: 1e-9, "point \(p)")
        }
        // One pin moves the island to it, laid at the surface's own scale.
        let one = try CageChart(unfolding: cage, pins: [5: SIMD2(-40, 60)])
        XCTAssertEqual(simd_distance(try XCTUnwrap(one.place(ofPoint: 5)), SIMD2(-40, 60)), 0, accuracy: 1e-9)
        XCTAssertLessThan(one.lengthStray(over: points), 0.25, "a gently curved sheet stays near its lengths")
    }

    func testIslandsWithNoPinStandApart() throws {
        let cage = try tube()
        // Cut round its middle as well as up its side: two islands.
        let ring = (0..<8).map { Cage.Edge(8 + $0, 8 + ($0 + 1) % 8) }
        let chart = try CageChart(unfolding: cage, seams: tubeSeam() + ring)
        let lower = Set(chart.faceCorners[0..<8].flatMap { $0 }), upper = Set(chart.faceCorners[8...].flatMap { $0 })
        XCTAssertTrue(lower.isDisjoint(with: upper), "the ring's points have a place an island")
        let lowRight = lower.map { chart.places[$0].x }.max()!, highLeft = upper.map { chart.places[$0].x }.min()!
        XCTAssertEqual(highLeft - lowRight, CageChart.islandGap, accuracy: 1e-7, "the second island set beside the first")
    }

    func testACageThatCannotLieFlatIsRefusedWithWhereASeamIsNeeded() throws {
        let cube = try Cage(points: CageShapes.cubePoints, faces: CageShapes.cubeFaces)
        XCTAssertThrowsError(try CageChart(unfolding: cube)) { error in
            XCTAssertTrue("\(error)".contains("close on themselves"), "\(error)")
            XCTAssertTrue("\(error)".contains("seams"), "\(error)")
        }
        XCTAssertThrowsError(try CageChart(unfolding: try tube())) { error in
            XCTAssertTrue("\(error)".contains("go round a hole"), "\(error)")
            XCTAssertTrue("\(error)".contains("from point 0 to point 24"), "\(error)")
        }
        XCTAssertThrowsError(try CageChart(unfolding: try tube(), seams: [Cage.Edge(0, 9)])) { error in
            XCTAssertTrue("\(error)".contains("is no edge"), "\(error)")
        }
        XCTAssertThrowsError(try CageChart(unfolding: try tube(), seams: tubeSeam(), pins: [8: SIMD2(0, 0)],
                                           naming: { "'p\($0)'" })) { error in
            XCTAssertTrue("\(error)".contains("pins 'p8', which a seam runs through"), "\(error)")
        }
    }

    // MARK: The chart on the surface

    func testAFlatSheetLaysItsSurfaceAtItsOwnPlaces() throws {
        let (sheetPoints, faces) = CageShapes.sheet(4)
        let points = sheetPoints.map { Point3($0.x * 40, $0.y * 40, 0) }
        let cage = try Cage(points: points, faces: faces)
        let chart = try CageChart(unfolding: cage, pins: [0: SIMD2(0, 0), 24: SIMD2(160, 160)])
        let mesh = CageSurface(subdividing: cage.arrangement, levels: 3, chart: chart).mesh(for: points)
        let lay = try XCTUnwrap(mesh.lay)
        XCTAssertEqual(lay.count, mesh.positions.count)
        for v in lay.indices {
            XCTAssertEqual(simd_distance(lay[v], SIMD2(mesh.positions[v].x, mesh.positions[v].y)), 0, accuracy: 1e-3, "vertex \(v)")
        }
        XCTAssertNil(CageSurface(subdividing: cage.arrangement, levels: 3).mesh(for: points).lay, "no chart, no lay")
    }

    func testTheSameSurfacePlaceHasTheSameChartPlaceAtEveryLevel() throws {
        let cage = try tube(), chart = try CageChart(unfolding: cage, seams: tubeSeam())
        // The points of level one are points of every level after it, at the same limit place.
        let shared = CageSurface(subdividing: cage.arrangement, levels: 1).limit.map.arrangement.pointCount
        func readings(_ levels: Int) -> [Int: [(lay: SIMD2<Float>, at: SIMD3<Float>)]] {
            let surface = CageSurface(subdividing: cage.arrangement, levels: levels, chart: chart)
            let mesh = surface.mesh(for: cage.points)
            var out: [Int: [(lay: SIMD2<Float>, at: SIMD3<Float>)]] = [:]
            for (v, p) in surface.vertexPoints.enumerated() where Int(p) < shared {
                out[Int(p), default: []].append((mesh.lay![v], mesh.positions[v]))
            }
            return out.mapValues { $0.sorted { $0.lay.x < $1.lay.x } }
        }
        let first = readings(1)
        XCTAssertEqual(first.count, shared)
        for levels in 2...4 {
            let deeper = readings(levels)
            for (p, sides) in first {
                let there = try XCTUnwrap(deeper[p], "level \(levels), point \(p)")
                XCTAssertEqual(there.count, sides.count, "level \(levels), point \(p): one vertex a side of a seam")
                for (a, b) in zip(sides, there) {
                    XCTAssertEqual(simd_distance(a.lay, b.lay), 0, accuracy: 1e-3, "level \(levels), point \(p)")
                    XCTAssertEqual(simd_distance(a.at, b.at), 0, accuracy: 1e-3, "level \(levels), point \(p)")
                }
            }
        }
    }

    func testASeamPartsTheChartAndCreasesNothing() throws {
        let n = 8, rows = 3, radius = 50.0, levels = 3
        let cage = try tube(around: n, rows: rows, radius: radius)
        let chart = try CageChart(unfolding: cage, seams: tubeSeam(around: n, rows: rows))
        let charted = CageSurface(subdividing: cage.arrangement, levels: levels, chart: chart)
        let mesh = charted.mesh(for: cage.points)
        let plain = CageSurface(subdividing: cage.arrangement, levels: levels).mesh(for: cage.points)
        let seamPoints = rows * (1 << levels) + 1
        XCTAssertEqual(mesh.positions.count, plain.positions.count + seamPoints, "each point of the seam drawn once a side")
        let width = Float(Double(n) * 2 * radius * sin(.pi / Double(n)))
        var byPoint: [Int32: [Int]] = [:]
        for (v, p) in charted.vertexPoints.enumerated() { byPoint[p, default: []].append(v) }
        let split = byPoint.values.filter { $0.count == 2 }
        XCTAssertEqual(split.count, seamPoints)
        let lay = try XCTUnwrap(mesh.lay)
        // The chart is a rectangle laid at whatever angle its two farthest points give, its corners where the seam
        // meets the tube's ends held, so its two seam sides are two parallel lines one step of the girth apart, the
        // same step at every place along them, out to the ends.
        var step: SIMD2<Float>?
        for pair in split {
            let a = pair[0], b = pair[1]
            XCTAssertEqual(mesh.positions[a], mesh.positions[b], "one place on the surface")
            XCTAssertEqual(simd_distance(mesh.normals[a], mesh.normals[b]), 0, accuracy: 1e-6, "the seam creases nothing")
            var d = lay[b] - lay[a]
            if let s = step, simd_dot(d, s) < 0 { d = -d }
            XCTAssertEqual(simd_length(d), width, accuracy: 1e-3, "the two sides stand the girth apart")
            if let s = step { XCTAssertEqual(simd_distance(d, s), 0, accuracy: 1e-3, "the same step all along the seam") }
            step = step ?? d
        }
    }

    func testAMovingCageKeepsItsRestChart() throws {
        let cage = try tube(), chart = try CageChart(unfolding: cage, seams: tubeSeam())
        let surface = CageSurface(subdividing: cage.arrangement, levels: 2, chart: chart)
        let rest = surface.mesh(for: cage.points)
        let moved = CageShapes.jostled(cage.points, by: 12)
        XCTAssertEqual(surface.mesh(for: moved).lay, rest.lay, "still: smoothed again from moved points")
        let shape = zip(moved, cage.points).map { $0.vector - $1.vector }
        XCTAssertEqual(surface.morph(base: cage.points, shapes: [shape]).base.lay, rest.lay, "blended")
        var placed = cage
        placed.points = moved
        let cached = SurfaceCache.shared.mesh(for: placed, levels: 2, chart: chart)
        XCTAssertEqual(cached.lay, rest.lay, "rebuilt through the cache")
        XCTAssertEqual(cached.indices, rest.indices)
        XCTAssertNil(SurfaceCache.shared.mesh(for: placed, levels: 2).lay, "the same cage with no chart is kept apart")
    }
}
