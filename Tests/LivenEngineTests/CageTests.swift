import XCTest
import LivenEngine

/// A cage's arrangement by numbers: its edges, the faces on each, each point's ring in order round it, and the
/// arrangements it refuses.
final class CageTests: XCTestCase {
    private let cubePoints = CageShapes.cubePoints
    private let cubeFaces = CageShapes.cubeFaces
    private func sheet(_ n: Int, leaving gone: Set<Int> = []) -> (points: [Point3], faces: [[Int]]) {
        CageShapes.sheet(n, leaving: gone)
    }

    private func refusal(_ make: () throws -> Cage) -> String {
        do {
            _ = try make()
            return "made"
        } catch {
            return "\(error)"
        }
    }

    func testACubeIsClosedWithThreeFacesRoundEveryCorner() throws {
        let cage = try Cage(points: cubePoints, faces: cubeFaces)
        let a = cage.arrangement
        XCTAssertEqual(a.edges.count, 12)
        XCTAssertTrue(a.edgeFaces.allSatisfy { $0.count == 2 })
        XCTAssertTrue(a.edges.indices.allSatisfy { !a.isBorder($0) })
        for ring in a.rings {
            XCTAssertEqual(ring.neighbors.count, 3)
            XCTAssertEqual(ring.faces.count, 3)
            XCTAssertFalse(ring.isOpen)
        }
        // Each face's edges run round it corner to corner.
        for (f, face) in cubeFaces.enumerated() {
            for k in face.indices {
                XCTAssertEqual(a.edges[a.faceEdges[f][k]], Cage.Edge(face[k], face[(k + 1) % face.count]))
                XCTAssertTrue(a.edgeFaces[a.faceEdges[f][k]].contains(f))
            }
        }
    }

    func testARingRunsCounterClockwiseSeenFromOutside() throws {
        let (points, faces) = sheet(2)
        let cage = try Cage(points: points, faces: faces)
        // The middle point, 4 at (1, 1), has its four neighbors in order of their angle about it, seen from +z.
        let ring = cage.arrangement.rings[4]
        XCTAssertFalse(ring.isOpen)
        let angles = ring.neighbors.map { atan2(points[$0].y - 1, points[$0].x - 1) }
        let start = angles.firstIndex(of: angles.min()!)!
        let turned = Array(angles[start...] + angles[..<start])
        XCTAssertEqual(turned, turned.sorted())
        // Each face of the ring lies between the two neighbors either side of it.
        for (i, f) in ring.faces.enumerated() {
            let face = Set(faces[f])
            XCTAssertTrue(face.contains(ring.neighbors[i]))
            XCTAssertTrue(face.contains(ring.neighbors[(i + 1) % ring.neighbors.count]))
        }
    }

    func testASheetsBorderPointsHaveOpenRingsFromBorderToBorder() throws {
        let (points, faces) = sheet(2)
        let a = try Cage(points: points, faces: faces).arrangement
        XCTAssertEqual(a.edges.count, 12)
        XCTAssertEqual(a.edges.indices.filter { a.isBorder($0) }.count, 8)
        // A corner: one face, its two border neighbors.
        XCTAssertEqual(a.rings[0].faces.count, 1)
        XCTAssertEqual(a.rings[0].neighbors, [1, 3])
        // A point on a side: two faces, three neighbors, the first and last on the border.
        let side = a.rings[1]
        XCTAssertTrue(side.isOpen)
        XCTAssertEqual(side.faces.count, 2)
        XCTAssertEqual(side.neighbors.count, 3)
        XCTAssertTrue(a.isBorder(a.edge(1, side.neighbors.first!)!))
        XCTAssertTrue(a.isBorder(a.edge(1, side.neighbors.last!)!))
        XCTAssertFalse(a.isBorder(a.edge(1, side.neighbors[1])!))
    }

    func testAHoleIsOpenRoundItsRim() throws {
        // A sheet of three by three quads with its middle quad left out.
        let (points, faces) = sheet(3, leaving: [4])
        let a = try Cage(points: points, faces: faces).arrangement
        // The hole's rim, the points 5, 6, 9 and 10, each with an open ring of three faces.
        for p in [5, 6, 9, 10] {
            XCTAssertTrue(a.rings[p].isOpen, "point \(p)")
            XCTAssertEqual(a.rings[p].faces.count, 3, "point \(p)")
        }
        XCTAssertEqual(a.edges.indices.filter { a.isBorder($0) }.count, 12 + 4)
    }

    func testFacesOfThreeFiveAndMoreCornersAreArranged() throws {
        // A pentagon fanned into a middle point by five triangles, and a pentagon on its own.
        var points = (0..<5).map { k in Point3(cos(Double(k) * 2 * .pi / 5), sin(Double(k) * 2 * .pi / 5), 0) }
        points.append(Point3(0, 0, 0))
        let fan = try Cage(points: points, faces: (0..<5).map { [5, $0, ($0 + 1) % 5] })
        XCTAssertEqual(fan.arrangement.rings[5].neighbors.count, 5)
        XCTAssertFalse(fan.arrangement.rings[5].isOpen)
        let pentagon = try Cage(points: Array(points[0..<5]), faces: [[0, 1, 2, 3, 4]])
        XCTAssertEqual(pentagon.arrangement.edges.count, 5)
    }

    func testACreaseMarksItsEdgeAndTheArrangementIgnoresTheOrderCreasesAreGivenIn() throws {
        let one = try Cage(points: cubePoints, faces: cubeFaces, creases: [Cage.Edge(1, 0), Cage.Edge(2, 6)])
        let a = one.arrangement
        XCTAssertTrue(a.edgeCreased[a.edge(0, 1)!])
        XCTAssertTrue(a.edgeCreased[a.edge(6, 2)!])
        XCTAssertEqual(a.edgeCreased.filter { $0 }.count, 2)
        let other = try Cage(points: cubePoints, faces: cubeFaces, creases: [Cage.Edge(6, 2), Cage.Edge(0, 1)])
        XCTAssertEqual(a, other.arrangement)
        XCTAssertEqual(a.hashValue, other.arrangement.hashValue)
        XCTAssertNotEqual(a, try Cage(points: cubePoints, faces: cubeFaces).arrangement)
    }

    func testMovedPointsKeepTheArrangement() throws {
        let cage = try Cage(points: cubePoints, faces: cubeFaces)
        let moved = try Cage(points: cubePoints.map { Point3($0.x * 2, $0.y, $0.z) }, arrangement: cage.arrangement)
        XCTAssertEqual(moved.arrangement, cage.arrangement)
        XCTAssertNotEqual(moved, cage)
        XCTAssertTrue(refusal { try Cage(points: Array(self.cubePoints.dropLast()), arrangement: cage.arrangement) }
            .contains("made for 8 points was given 7"))
    }

    func testTheRefusalsNameWhatIsWrong() {
        let square = [Point3(0, 0), Point3(1, 0), Point3(1, 1), Point3(0, 1)]
        XCTAssertTrue(refusal { try Cage(points: square, faces: []) }.contains("at least one face"))
        XCTAssertTrue(refusal { try Cage(points: square, faces: [[0, 1, 4]]) }.contains("face 0 names point 4"))
        XCTAssertTrue(refusal { try Cage(points: square, faces: [[0, 1, -1]]) }.contains("names point -1"))
        XCTAssertTrue(refusal { try Cage(points: square, faces: [[0, 1]]) }.contains("face 0 has 2 corners"))
        XCTAssertTrue(refusal { try Cage(points: square, faces: [[0, 1, 2, 1]]) }.contains("names a point twice"))
        // Three faces on the edge 0–1.
        let fin = square + [Point3(0.5, -1), Point3(0.5, 0, 1)]
        XCTAssertTrue(refusal { try Cage(points: fin, faces: [[0, 1, 2], [1, 0, 4], [0, 1, 5]]) }
            .contains("edge 0–1 is on three or more faces"))
        // Two faces running their shared edge the same way.
        XCTAssertTrue(refusal { try Cage(points: square, faces: [[0, 1, 2], [0, 1, 3]]) }
            .contains("run edge 0–1 the same way"))
        // Two triangles touching at one point, 0, and nowhere else.
        let bow = [Point3(0, 0), Point3(1, 0), Point3(1, 1), Point3(-1, 0), Point3(-1, -1)]
        XCTAssertTrue(refusal { try Cage(points: bow, faces: [[0, 1, 2], [0, 3, 4]]) }
            .contains("point 0 joins faces that make more than one fan"))
        XCTAssertTrue(refusal { try Cage(points: square, faces: [[0, 1, 2, 3]], creases: [Cage.Edge(0, 2)]) }
            .contains("crease 0–2 is no edge"))
    }

    func testAPointNoFaceNamesHasAnEmptyRing() throws {
        let cage = try Cage(points: [Point3(0, 0), Point3(1, 0), Point3(0, 1), Point3(5, 5)], faces: [[0, 1, 2]])
        XCTAssertTrue(cage.arrangement.rings[3].neighbors.isEmpty)
        XCTAssertTrue(cage.arrangement.rings[3].faces.isEmpty)
    }
}
