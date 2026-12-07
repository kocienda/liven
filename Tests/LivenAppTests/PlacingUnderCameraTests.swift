import CoreGraphics
import LivenAppCore
import LivenKit
import XCTest

/// Picking and sizing a thing a camera sees on a plane of its own: the pointer is the picture's, a handle is hit
/// where the picture shows it, and what a gesture makes is still said on the thing's plane.
final class PlacingUnderCameraTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A left wall running back from the picture plane, seen from the right, and a square on the picture plane
    /// behind where the wall is seen.
    let movie = """
    size = [400, 400]
    end = 1

    [camera]
    at = [350, 260, 520]

    [[shape]]
    kind = "rect"
    at = [330, 200]
    size = [40, 40]
    radius = 0

    [[shape]]
    kind = "rect"
    at = [200, 200]
    size = [200, 100]
    radius = 0
    plane = "right"
    """

    func layout() throws -> SceneLayout {
        try XCTUnwrap(try loadDrawing(text: movie, at: package.appendingPathComponent("Examples/placing-under-camera.toml")) as? Scene).layout(at: 0)
    }

    func testAClickTakesWhatThePictureShows() throws {
        let l = try layout()
        let wall = try XCTUnwrap(l.items[1].outline)
        // The wall's middle on the picture, and a point of its flat rect the picture shows no wall at.
        let mid = wall.onPicture(x: wall.x, y: wall.y)
        XCTAssertEqual(Selection.topmost(x: mid.x, y: mid.y, in: l), 1)
        let flatOnly = (x: wall.x - wall.w / 2 + 3, y: wall.y)
        XCTAssertFalse(wall.contains(x: flatOnly.x, y: flatOnly.y))
        XCTAssertNil(Selection.topmost(x: flatOnly.x, y: flatOnly.y, in: l))
        // The upright box about it is the picture's, which a rectangle dragged on the Stage chooses by.
        let box = Selection.bounds(wall)
        for c in wall.corners { XCTAssertTrue(box.insetBy(dx: -1e-9, dy: -1e-9).contains(CGPoint(x: c.x, y: c.y))) }
        XCTAssertLessThan(box.width, wall.w - 10)
    }

    func testAHandleIsHitWhereThePictureShowsIt() throws {
        let wall = try XCTUnwrap(try layout().items[1].outline)
        for h in Handle.allCases {
            let on = h.point(on: wall, lift: 20), shown = wall.onPicture(x: on.x, y: on.y)
            XCTAssertEqual(Handle.hit(x: shown.x, y: shown.y, on: wall, radius: 2, lift: 20), h, "\(h)")
        }
        // The wall's far corner on its plane is far from where it is seen: the plane's point hits nothing.
        let flat = Handle.topLeft.point(on: wall, lift: 20)
        XCTAssertNil(Handle.hit(x: flat.x, y: flat.y, on: wall, radius: 2, lift: 20))
    }

    func testASizedOutlineStaysOnItsPlane() throws {
        let wall = try XCTUnwrap(try layout().items[1].outline)
        // The right edge's handle dragged to a point of the picture, read on the wall's plane.
        let grip = Handle.right.point(on: wall, lift: 20)
        let pointer = wall.onPicture(x: grip.x + 30, y: grip.y)
        let on = try XCTUnwrap(wall.inPlane(x: pointer.x, y: pointer.y))
        let sized = Handle.right.resize(wall, to: on.x, on.y, keepAspect: false)
        XCTAssertEqual(sized.w, wall.w + 30, accuracy: 1e-6)
        XCTAssertEqual(sized.seen, wall.seen)
        XCTAssertEqual(sized.moves, wall.moves)
        // Its dragged edge is under the pointer, and its far edge where it was.
        let edge = Handle.right.point(on: sized, lift: 20), shown = sized.onPicture(x: edge.x, y: edge.y)
        XCTAssertEqual(shown.x, pointer.x, accuracy: 1e-6)
        XCTAssertEqual(shown.y, pointer.y, accuracy: 1e-6)
        XCTAssertEqual(sized.corners[0].x, wall.corners[0].x, accuracy: 1e-6)
        // An outline the Stage shows moved keeps its plane too.
        let moved = Placing.moved(wall, by: CGAffineTransform(translationX: 10, y: 0))
        XCTAssertEqual(moved.seen, wall.seen)
    }
}
