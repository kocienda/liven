import XCTest
@testable import PartsKit

/// The `target` method's reading of its spec and of a target, and the cage it writes from one.
final class TargetMethodTests: XCTestCase {
    let points = """
        # a square of two faces
        mm 1.0
        v 10 0 0 0
        v 11 2 0 0
        v 12 2 2 0
        v 13 0 2 0
        v 14 4 0 1
        v 15 4 2 1
        v 99 9 9 9
        f 10 11 12 13
        f 11 14 15 12
        region 10 11 12 13
        """
    let places = """
        # name, index, x, y, z
        place root 10 0 0 0
        place tip 14 4 0 1  # the far corner
        """

    func testTheSpecIsReadStrictly() throws {
        let spec = try TargetMethod.Spec(text: "target a.points\nyardstick a.yardstick\norigin root\nscale 5\n", path: "target.spec")
        XCTAssertEqual(spec.target, "a.points")
        XCTAssertEqual(spec.scale, 5)
        XCTAssertThrowsError(try TargetMethod.Spec(text: "target a.points\nyardstick y\n", path: "target.spec")) { error in
            XCTAssertTrue("\(error)".contains("wants a `origin` line"), "\(error)")
        }
        XCTAssertThrowsError(try TargetMethod.Spec(text: "target a\ntarget b\n", path: "target.spec"))
        XCTAssertThrowsError(try TargetMethod.Spec(text: "target a\nyardstick y\norigin root\nscale 0\n", path: "target.spec"))
        XCTAssertThrowsError(try TargetMethod.Spec(text: "grid 3 4\n", path: "target.spec"))
    }

    func testTheCageIsTheTargetsOwnPointsAndFaces() throws {
        let target = try TargetMethod.Target(points: points, places: places, path: "a.points")
        let cage = try target.cage(origin: "tip", scale: 5, path: "a.points")
        // The point no face uses is left out; a place names its point; the origin is at zero and the rest scaled.
        XCTAssertEqual(cage.points, 6)
        XCTAssertEqual(cage.faces, 2)
        XCTAssertEqual(cage.places, 2)
        XCTAssertTrue(cage.lines.contains("  { name = \"tip\", at = [0.000, 0.000, 0.000] },"), cage.lines.joined(separator: "\n"))
        XCTAssertTrue(cage.lines.contains("  { name = \"root\", at = [-20.000, 0.000, -5.000] },"))
        XCTAssertTrue(cage.lines.contains("  [\"root\", \"v11\", \"v12\", \"v13\"],"))
        XCTAssertTrue(cage.lines.contains("  [\"v11\", \"tip\", \"v15\", \"v12\"],"))
        XCTAssertFalse(cage.lines.contains { $0.contains("v99") })
    }

    func testAnOriginThatIsNoPlaceIsRefused() throws {
        let target = try TargetMethod.Target(points: points, places: places, path: "a.points")
        XCTAssertThrowsError(try target.cage(origin: "base", scale: 1, path: "a.points")) { error in
            XCTAssertTrue("\(error)".contains("no place `base`"), "\(error)")
        }
    }

    func testTwoPlacesOnOnePointAreRefused() throws {
        let target = try TargetMethod.Target(points: points, places: places + "\nplace base 10 0 0 0\n", path: "a.points")
        XCTAssertThrowsError(try target.cage(origin: "root", scale: 1, path: "a.points"))
    }

    func testATargetWithNoFacesIsRefused() {
        XCTAssertThrowsError(try TargetMethod.Target(points: "v 1 0 0 0\n", places: places, path: "a.points"))
    }
}
