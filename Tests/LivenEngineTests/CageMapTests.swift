import XCTest
import LivenEngine

/// A cage's subdivision by numbers: a flat cage stays flat, a border is a curve of its own points by the B-spline
/// rule, a crease stays sharp, a hole stays open, and the kept map gives what subdividing afresh gives.
final class CageMapTests: XCTestCase {
    private func assertEqual(_ a: Point3, _ b: Point3, accuracy: Double = 1e-12, _ message: String = "",
                             file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.x, b.x, accuracy: accuracy, "x \(message)", file: file, line: line)
        XCTAssertEqual(a.y, b.y, accuracy: accuracy, "y \(message)", file: file, line: line)
        XCTAssertEqual(a.z, b.z, accuracy: accuracy, "z \(message)", file: file, line: line)
    }

    private func cube(creases: [Cage.Edge] = []) throws -> Cage {
        try Cage(points: CageShapes.cubePoints, faces: CageShapes.cubeFaces, creases: creases)
    }

    /// A four-cornered face's normal, by its diagonals.
    private func normal(of face: [Int], in points: [Point3]) -> Direction3 {
        (points[face[2]] - points[face[0]]).cross(points[face[3]] - points[face[1]])
    }

    func testLevelZeroIsTheControlPoints() throws {
        let cage = try cube()
        let map = CageMap(subdividing: cage.arrangement, levels: 0)
        XCTAssertEqual(map.applied(to: cage.points), cage.points)
        XCTAssertEqual(map.arrangement, cage.arrangement)
    }

    func testALevelMakesAPointOfEveryPointEdgeAndFaceAndFourCorneredFaces() throws {
        let (points, faces) = CageShapes.mixed()
        let cage = try Cage(points: points, faces: faces)
        let one = CageMap(subdividing: cage.arrangement, levels: 1)
        XCTAssertEqual(one.count, points.count + cage.arrangement.edges.count + faces.count)
        XCTAssertEqual(one.arrangement.faces.count, faces.reduce(0) { $0 + $1.count })
        let two = CageMap(subdividing: cage.arrangement, levels: 2)
        XCTAssertEqual(two.arrangement.faces.count, 4 * one.arrangement.faces.count)
        XCTAssertTrue(two.arrangement.faces.allSatisfy { $0.count == 4 })
    }

    func testEveryOutputPointIsAnAffineSumOfControlPoints() throws {
        let map = CageMap(subdividing: try cube(creases: CageShapes.cubeTopEdges).arrangement, levels: 3)
        for i in 0..<map.count {
            let row = map.row(i)
            XCTAssertEqual(row.reduce(0) { $0 + $1.weight }, 1, accuracy: 1e-12, "row \(i)")
            XCTAssertEqual(row.map(\.point), row.map(\.point).sorted())
        }
    }

    func testAFlatCageStaysFlat() throws {
        // A sheet with a hole and a mixed cage, each laid on a tilted plane through (2, -1, 3).
        let n = Direction3(1, 2, 2).unit!, u = Direction3(2, -1, 0).unit!, v = n.cross(u)
        let origin = Point3(2, -1, 3)
        let tilt = { (p: Point3) in origin + u * p.x + v * p.y }
        for (points, faces) in [CageShapes.sheet(3, leaving: [4]), CageShapes.mixed()] {
            let cage = try Cage(points: points.map(tilt), faces: faces)
            let out = CageMap(subdividing: cage.arrangement, levels: 3).applied(to: cage.points)
            for p in out { XCTAssertEqual((p - origin).dot(n), 0, accuracy: 1e-12) }
        }
    }

    func testABorderIsACubicBSplineOfItsOwnPointsAlone() throws {
        let (flat, faces) = CageShapes.sheet(3)
        let points = CageShapes.jostled(flat, by: 0.3)
        let cage = try Cage(points: points, faces: faces)
        let map = CageMap(subdividing: cage.arrangement, levels: 1)
        let out = map.applied(to: points)
        // The bottom border runs 0, 1, 2, 3. Its inner points take the B-spline's vertex rule and its edges' points
        // their middles.
        for p in [1, 2] {
            let want = Point3(0.75 * points[p].vector + 0.125 * (points[p - 1].vector + points[p + 1].vector))
            assertEqual(out[p], want, "point \(p)")
        }
        for p in [0, 1, 2] {
            let e = cage.arrangement.edge(p, p + 1)!
            assertEqual(out[points.count + e], Point3(0.5 * (points[p].vector + points[p + 1].vector)), "edge \(p)")
        }
        // At three levels, moving every point off the border moves no point on it.
        let three = CageMap(subdividing: cage.arrangement, levels: 3)
        let before = three.applied(to: points)
        let border = Set([0, 1, 2, 3, 7, 11, 15, 14, 13, 12, 8, 4])
        let moved = points.enumerated().map { border.contains($0.offset) ? $0.element : $0.element + Direction3(0, 0, 5) }
        let after = three.applied(to: moved)
        let a = three.arrangement
        let onBorder = a.rings.indices.filter { a.rings[$0].isOpen }
        XCTAssertEqual(onBorder.count, 4 * 3 * 8)
        for p in onBorder { assertEqual(after[p], before[p], "border point \(p)") }
    }

    func testACreaseStaysSharpAndTheSameEdgesUncreasedGoSmooth() throws {
        let creased = try cube(creases: CageShapes.cubeTopEdges), smooth = try cube()
        func angles(levels: Int) -> (creased: Double, smooth: Double) {
            let sharpMap = CageMap(subdividing: creased.arrangement, levels: levels)
            let smoothMap = CageMap(subdividing: smooth.arrangement, levels: levels)
            let sharpOut = sharpMap.applied(to: creased.points), smoothOut = smoothMap.applied(to: smooth.points)
            var least = Double.infinity, most = 0.0
            for edge in sharpMap.arrangement.creases {
                for (map, out) in [(sharpMap, sharpOut), (smoothMap, smoothOut)] {
                    let e = map.arrangement.edge(edge.a, edge.b)!
                    let faces = map.arrangement.edgeFaces[e]
                    XCTAssertEqual(faces.count, 2)
                    let angle = normal(of: map.arrangement.faces[faces[0]], in: out)
                        .angle(to: normal(of: map.arrangement.faces[faces[1]], in: out))
                    if map.arrangement.edgeCreased[e] { least = min(least, angle) } else { most = max(most, angle) }
                }
            }
            return (least, most)
        }
        let two = angles(levels: 2), four = angles(levels: 4)
        // Across the crease the two sides keep meeting at an angle; across the same edges uncreased the angle
        // between neighboring faces halves with each level.
        XCTAssertGreaterThan(four.creased, 30 * .pi / 180)
        XCTAssertGreaterThan(four.creased, 0.9 * two.creased)
        XCTAssertLessThan(four.smooth, 0.4 * two.smooth)
        XCTAssertEqual(CageMap(subdividing: creased.arrangement, levels: 4).arrangement.creases.count, 4 * 16)
    }

    func testACubeCreasedOnEveryEdgeStaysTheCube() throws {
        let cage = try cube(creases: CageShapes.cubeEdges)
        let out = CageMap(subdividing: cage.arrangement, levels: 3).applied(to: cage.points)
        for p in out {
            XCTAssertEqual(max(abs(p.x), abs(p.y), abs(p.z)), 1, accuracy: 1e-12)
        }
        // Its corners stay where they were.
        for (p, corner) in CageShapes.cubePoints.enumerated() { assertEqual(out[p], corner) }
    }

    func testAHoleStaysOpen() throws {
        let (points, faces) = CageShapes.sheet(3, leaving: [4])
        let cage = try Cage(points: points, faces: faces)
        let map = CageMap(subdividing: cage.arrangement, levels: 3)
        let a = map.arrangement
        let borders = a.edges.indices.filter { a.isBorder($0) }
        XCTAssertEqual(borders.count, (12 + 4) * 8)
        // The border edges make two loops, the sheet's outside and the hole's rim.
        var parent = Array(0..<a.pointCount)
        func root(_ p: Int) -> Int {
            var p = p
            while parent[p] != p { parent[p] = parent[parent[p]]; p = parent[p] }
            return p
        }
        for e in borders { parent[root(a.edges[e].a)] = root(a.edges[e].b) }
        let loops = Set(borders.map { root(a.edges[$0].a) })
        XCTAssertEqual(loops.count, 2)
        // The rim stays round the hole's middle: no output point stands inside the quad the hole left.
        let out = map.applied(to: points)
        let rim = borders.flatMap { [a.edges[$0].a, a.edges[$0].b] }.filter { (out[$0] - Point3(1.5, 1.5, 0)).length < 1 }
        XCTAssertFalse(rim.isEmpty)
        for p in out { XCTAssertFalse(abs(p.x - 1.5) < 0.3 && abs(p.y - 1.5) < 0.3, "\(p) inside the hole") }
    }

    func testTheMapAppliedToMovedPointsIsSubdividingThemAfresh() throws {
        let (mixedPoints, mixedFaces) = CageShapes.mixed()
        let cages = [
            try cube(creases: CageShapes.cubeTopEdges + [Cage.Edge(0, 1)]),
            try Cage(points: mixedPoints, faces: mixedFaces, creases: [Cage.Edge(6, 2)]),
            try { let s = CageShapes.sheet(3, leaving: [4]); return try Cage(points: s.points, faces: s.faces) }(),
        ]
        for cage in cages {
            let map = CageMap(subdividing: cage.arrangement, levels: 3)
            for seed in [UInt64(1), 2, 3] {
                let moved = try Cage(points: CageShapes.jostled(cage.points, by: 0.4, seed: seed), arrangement: cage.arrangement)
                let afresh = CageMap.subdivided(moved, levels: 3)
                XCTAssertEqual(afresh.arrangement, map.arrangement)
                let kept = map.applied(to: moved.points)
                for (p, q) in zip(kept, afresh.points) { assertEqual(p, q, accuracy: 1e-12) }
            }
        }
    }
}
