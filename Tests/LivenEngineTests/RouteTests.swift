import XCTest
import LivenEngine

/// A route by numbers: its length, its place and its way along it, across a rounded corner and past its ends.
final class RouteTests: XCTestCase {
    private func assertEqual(_ a: Point3, _ b: Point3, accuracy: Double = 1e-9, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.x, b.x, accuracy: accuracy, "x", file: file, line: line)
        XCTAssertEqual(a.y, b.y, accuracy: accuracy, "y", file: file, line: line)
        XCTAssertEqual(a.z, b.z, accuracy: accuracy, "z", file: file, line: line)
    }

    private func assertEqual(_ a: Direction3, _ b: Direction3, accuracy: Double = 1e-9, file: StaticString = #filePath, line: UInt = #line) {
        assertEqual(.origin + a, .origin + b, accuracy: accuracy, file: file, line: line)
    }

    /// A square 200 on a side on the floor, walked round once from one corner, its three inner corners rounded by 20.
    private let square = Route(through: [Point3(0, 0, 0), Point3(200, 0, 0), Point3(200, 0, -200),
                                         Point3(0, 0, -200), Point3(0, 0, 0)], radius: 20)!

    func testARoundedSquareIsAsLongAsItsSidesLessItsCornersPlusTheirArcs() {
        // Each rounded corner takes 20 off each of its two sides and puts back a quarter circle of radius 20.
        let want = 4 * 200 - 3 * 2 * 20 + 3 * (Double.pi / 2) * 20
        XCTAssertEqual(square.length, want, accuracy: 1e-9)
        XCTAssertEqual(square.pieces.count, 7)
    }

    func testAPlaceAlongAStretchAndAlongAnArc() {
        // The middle of the first side.
        assertEqual(square.point(at: 90), Point3(90, 0, 0))
        // The middle of the first arc: 180 along, then an eighth of a circle about (180, 0, -20).
        let mid = 180 + (Double.pi / 4) * 20
        let s = 20 / 2.0.squareRoot()
        assertEqual(square.point(at: mid), Point3(180 + s, 0, -20 + s))
        // Its way there is halfway between the two sides'.
        assertEqual(square.direction(at: mid), Direction3(1, 0, -1).unit!)
    }

    func testTheWayRunsOnAcrossACornerWithoutAJump() {
        for corner in [180.0, 180 + (Double.pi / 2) * 20] {
            let before = square.direction(at: corner - 1e-7), after = square.direction(at: corner + 1e-7)
            assertEqual(before, after, accuracy: 1e-6)
        }
        assertEqual(square.direction(at: 10), .right)
        assertEqual(square.direction(at: 250), -Direction3.near)
    }

    func testTheEndsAreHeld() {
        assertEqual(square.point(at: -50), .origin)
        assertEqual(square.point(at: square.length + 50), .origin)
        assertEqual(square.direction(at: -50), .right)
        assertEqual(square.direction(at: square.length + 50), Direction3(0, 0, 1))
        assertEqual(square.point(at: .nan), .origin)
    }

    func testACornerIsHeldToHalfTheShorterStretch() {
        // A right angle with a short first stretch: the arc reaches back 5, half of 10, and its radius is 5.
        let route = Route(through: [Point3(0, 0, 0), Point3(10, 0, 0), Point3(10, 100, 0)], radius: 40)!
        XCTAssertEqual(route.length, 5 + (Double.pi / 2) * 5 + 95, accuracy: 1e-9)
        assertEqual(route.point(at: 5), Point3(5, 0, 0))
    }

    func testFewerThanTwoPlacesIsNoRoute() {
        XCTAssertNil(Route(through: []))
        XCTAssertNil(Route(through: [Point3(1, 2, 3), Point3(1, 2, 3)]))
        let straight = Route(through: [Point3(0, 0, 0), Point3(0, 0, 0), Point3(0, 0, 50)], radius: 10)!
        XCTAssertEqual(straight.length, 50, accuracy: 1e-12)
        // A corner that does not turn is left as it was.
        let line = Route(through: [Point3(0, 0, 0), Point3(10, 0, 0), Point3(30, 0, 0)], radius: 10)!
        XCTAssertEqual(line.length, 30, accuracy: 1e-12)
    }
}
