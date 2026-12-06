import CoreGraphics
import XCTest
import simd
import LivenEngine

/// The engine's math, held by numbers. It is the engine's public surface, so nothing here is `@testable`.
final class MathTests: XCTestCase {
    private let eps = 1e-12

    private func assertEqual(_ a: Direction3, _ b: Direction3, accuracy: Double = 1e-12, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.x, b.x, accuracy: accuracy, "x", file: file, line: line)
        XCTAssertEqual(a.y, b.y, accuracy: accuracy, "y", file: file, line: line)
        XCTAssertEqual(a.z, b.z, accuracy: accuracy, "z", file: file, line: line)
    }

    private func assertEqual(_ a: Point3?, _ b: Point3, accuracy: Double = 1e-12, file: StaticString = #filePath, line: UInt = #line) {
        guard let a else { return XCTFail("no point", file: file, line: line) }
        assertEqual(a - .origin, b - .origin, accuracy: accuracy, file: file, line: line)
    }

    // MARK: The axes

    func testTheSpaceIsRightHanded() {
        XCTAssertEqual(Direction3.right, Direction3(1, 0, 0))
        XCTAssertEqual(Direction3.up, Direction3(0, 1, 0))
        XCTAssertEqual(Direction3.near, Direction3(0, 0, 1))
        XCTAssertEqual(Direction3.right.cross(.up), .near)
        XCTAssertEqual(Direction3.up.cross(.near), .right)
        XCTAssertEqual(Direction3.near.cross(.right), .up)
        XCTAssertEqual(Direction3.up.cross(.right), -Direction3.near)
    }

    func testAPositiveTurnIsCounterClockwiseSeenFromItsAxisTip() {
        let quarter = Double.pi / 2
        // Seen from the tip of z, the viewer's side, x swings to y: counter-clockwise on a frame with y up.
        assertEqual(Turn3.z(quarter).turned(Direction3.right), .up)
        assertEqual(Turn3.z(quarter).turned(Direction3.up), -Direction3.right)
        // About x, up tips toward the viewer; about y, the near side swings to the right.
        assertEqual(Turn3.x(quarter).turned(Direction3.up), .near)
        assertEqual(Turn3.y(quarter).turned(Direction3.near), .right)
        // And a negative turn goes the other way.
        assertEqual(Turn3.z(-quarter).turned(Direction3.right), -Direction3.up)
    }

    // MARK: Points and directions

    func testPointsAndDirectionsAddUp() {
        let a = Point3(1, 2, 3), b = Point3(4, 6, 3)
        XCTAssertEqual(b - a, Direction3(3, 4, 0))
        XCTAssertEqual(a + (b - a), b)
        XCTAssertEqual(b - (b - a), a)
        XCTAssertEqual(a.distance(to: b), 5)
        XCTAssertEqual((b - a).length, 5)
        XCTAssertEqual(a.mixed(with: b, by: 0.5), Point3(2.5, 4, 3))
        XCTAssertEqual(Point3(7, 8), Point3(7, 8, 0))
        var p = a
        p += Direction3(1, 1, 1)
        p -= Direction3(0, 0, 4)
        XCTAssertEqual(p, Point3(2, 3, 0))
    }

    func testADirectionsUnitDotAndAngle() throws {
        let d = Direction3(3, 0, 4)
        assertEqual(try XCTUnwrap(d.unit), Direction3(0.6, 0, 0.8))
        XCTAssertNil(Direction3.zero.unit)
        XCTAssertEqual(d.dot(Direction3(1, 5, 1)), 7)
        XCTAssertEqual(Direction3.right.angle(to: .up), .pi / 2, accuracy: eps)
        XCTAssertEqual(Direction3.right.angle(to: -Direction3.right), .pi, accuracy: eps)
        XCTAssertEqual(Direction3(2, 0, 0).angle(to: Direction3(5, 5, 0)), .pi / 4, accuracy: eps)
        XCTAssertEqual(Direction3.zero.angle(to: .up), 0)
        XCTAssertEqual(2 * d - d / 2, Direction3(4.5, 0, 6))
    }

    // MARK: Turns

    func testTurnsComposeLastWrittenFirst() {
        let quarter = Double.pi / 2
        // z then x: right goes up, then up tips toward the viewer.
        let both = Turn3.x(quarter) * Turn3.z(quarter)
        assertEqual(both.turned(Direction3.right), .near)
        // The other order leaves right where the z turn put it: x does not move right.
        assertEqual((Turn3.z(quarter) * Turn3.x(quarter)).turned(Direction3.right), .up)
        // Two turns about one axis add.
        XCTAssertTrue((Turn3.y(0.3) * Turn3.y(0.5)).isSame(as: .y(0.8)))
        XCTAssertEqual((Turn3.y(0.3) * Turn3.y(0.5)).angle, 0.8, accuracy: eps)
    }

    func testATurnInverts() {
        let turn = Turn3(about: Direction3(1, 2, -3), by: 1.1)
        XCTAssertTrue((turn * turn.inverse).isSame(as: .none))
        XCTAssertTrue((turn.inverse * turn).isSame(as: .none))
        let d = Direction3(0.5, -4, 2)
        assertEqual(turn.inverse.turned(turn.turned(d)), d)
        XCTAssertEqual(turn.turned(d).length, d.length, accuracy: eps)
        // A turn leaves its own axis alone.
        assertEqual(turn.turned(Direction3(1, 2, -3)), Direction3(1, 2, -3))
    }

    func testATurnsAngleAndAxisReadBack() {
        let turn = Turn3(about: Direction3(0, 0, 5), by: 0.7)
        XCTAssertEqual(turn.angle, 0.7, accuracy: eps)
        assertEqual(turn.axis, .near)
        // The long way round reads as the short way about the opposite axis.
        let long = Turn3.z(.pi * 1.5)
        XCTAssertEqual(long.angle, .pi / 2, accuracy: eps)
        assertEqual(long.axis, -Direction3.near)
        XCTAssertEqual(Turn3.none.angle, 0)
        XCTAssertEqual(Turn3(about: .zero, by: 2), .none)
        XCTAssertEqual(Turn3(simd_quatd(ix: 0, iy: 0, iz: 0, r: 0)), .none)
        XCTAssertEqual(Turn3(simd_quatd(ix: 0, iy: 0, iz: 0, r: 4)), .none)
    }

    func testATurnFromOneWayToAnother() {
        let a = Direction3(2, 0, 0), b = Direction3(0, 0, -7)
        let turn = Turn3(from: a, to: b)
        assertEqual(turn.turned(a), Direction3(0, 0, -2))
        XCTAssertEqual(turn.angle, .pi / 2, accuracy: eps)
        // Opposite ways: a half turn, about an axis square to them.
        for way in [Direction3.right, .up, .near, Direction3(1, -2, 3)] {
            let half = Turn3(from: way, to: -way)
            assertEqual(half.turned(way), -way)
            XCTAssertEqual(half.angle, .pi, accuracy: 1e-9)
            XCTAssertEqual(half.axis.dot(way), 0, accuracy: eps)
        }
        XCTAssertEqual(Turn3(from: .zero, to: .up), .none)
    }

    func testTurnsMixTheShortWayAtAnEvenSpeed() {
        let from = Turn3.none, to = Turn3.z(1.2)
        XCTAssertTrue(from.mixed(with: to, by: 0).isSame(as: from))
        XCTAssertTrue(from.mixed(with: to, by: 1).isSame(as: to))
        XCTAssertTrue(from.mixed(with: to, by: 0.25).isSame(as: .z(0.3)))
        // The same end written as the negative quaternion still goes the short way.
        let negative = Turn3(simd_quatd(vector: -to.quaternion.vector))
        XCTAssertTrue(from.mixed(with: negative, by: 0.5).isSame(as: .z(0.6)))
    }

    // MARK: Transforms

    func testATransformMovesScalesAndTurns() {
        let p = Point3(1, 2, 3)
        XCTAssertEqual(Transform3.identity.moved(p), p)
        XCTAssertEqual(Transform3.move(Direction3(10, 20, 30)).moved(p), Point3(11, 22, 33))
        XCTAssertEqual(Transform3.scale(2, 3, 4).moved(p), Point3(2, 6, 12))
        XCTAssertEqual(Transform3.scale(2).moved(p), Point3(2, 4, 6))
        assertEqual(Transform3.turn(.z(.pi / 2)).moved(p), Point3(-2, 1, 3))
        // Last written, first done: scale, then move.
        XCTAssertEqual((Transform3.move(Direction3(1, 0, 0)) * Transform3.scale(2)).moved(p), Point3(3, 4, 6))
        XCTAssertEqual((Transform3.scale(2) * Transform3.move(Direction3(1, 0, 0))).moved(p), Point3(4, 4, 6))
        // A direction is turned and scaled, never moved.
        let placed = Transform3(turn: .z(.pi / 2), move: Direction3(5, 5, 5))
        assertEqual(placed.moved(p), Point3(3, 6, 8))
        assertEqual(placed.applied(to: Direction3.right), .up)
        assertEqual(placed.applied(to: p), Point3(3, 6, 8))
    }

    func testATransformInverts() throws {
        let t = Transform3(turn: Turn3(about: Direction3(1, 1, 0), by: 0.4), move: Direction3(3, -2, 9)) * .scale(2, 1, 0.5)
        let back = try XCTUnwrap(t.inverse)
        let p = Point3(4, 5, 6)
        assertEqual(back.moved(t.moved(p)), p, accuracy: 1e-11)
        XCTAssertNil(Transform3.scale(1, 0, 1).inverse)
    }

    func testAnAffineRoundTripsThroughATransform() throws {
        let affines = [
            CGAffineTransform.identity,
            CGAffineTransform(translationX: 30, y: -12),
            CGAffineTransform(rotationAngle: 0.6).scaledBy(x: 2, y: 0.5).translatedBy(x: 7, y: 9),
            CGAffineTransform(a: 1, b: 0.25, c: -0.5, d: 3, tx: 100, ty: 200),
            CGAffineTransform(scaleX: 1, y: -1),
        ]
        for affine in affines {
            let t = Transform3(affine)
            XCTAssertEqual(try XCTUnwrap(t.affine), affine)
            // It does to a point in the plane what the affine does, and leaves z alone.
            let flat = CGPoint(x: 3, y: -8).applying(affine)
            assertEqual(t.moved(Point3(3, -8, 5)), Point3(flat.x, flat.y, 5), accuracy: 1e-9)
        }
        // Two affines as one are the two transforms as one, in the order Core Graphics joins them: `a` first.
        let a = affines[2], b = affines[3]
        let joined = try XCTUnwrap((Transform3(b) * Transform3(a)).affine)
        let expected = a.concatenating(b)
        for (got, want) in zip([joined.a, joined.b, joined.c, joined.d, joined.tx, joined.ty], [expected.a, expected.b, expected.c, expected.d, expected.tx, expected.ty]) {
            XCTAssertEqual(got, want, accuracy: 1e-9)
        }
    }

    func testATransformOutOfThePlaneIsNoAffine() {
        XCTAssertNotNil(Transform3.turn(.z(0.3)).affine)
        XCTAssertNotNil(Transform3.scale(2, 3).affine)
        XCTAssertNil(Transform3.turn(.x(0.3)).affine)
        XCTAssertNil(Transform3.turn(.y(0.3)).affine)
        XCTAssertNil(Transform3.move(Direction3(0, 0, 1)).affine)
        XCTAssertNil(Transform3.scale(1, 1, 2).affine)
        let camera = Camera(eye: Point3(0, 0, 5), target: .origin, lens: .perspective(fieldOfView: 1), near: 1, far: 10)
        XCTAssertNil(camera.projection(aspect: 1).affine)
    }

    // MARK: Planes, rays and boxes

    func testAPlaneMeasuresFromItsFront() throws {
        let floor = try XCTUnwrap(Plane(through: Point3(0, 2, 0), normal: Direction3(0, 10, 0)))
        XCTAssertEqual(floor.normal, .up)
        XCTAssertEqual(floor.offset, 2)
        XCTAssertEqual(floor.distance(to: Point3(5, 7, -3)), 5)
        XCTAssertEqual(floor.distance(to: Point3(5, -1, -3)), -3)
        XCTAssertEqual(floor.nearest(to: Point3(5, 7, -3)), Point3(5, 2, -3))
        XCTAssertNil(Plane(through: .origin, normal: .zero))
    }

    func testAPlaneThroughThreePointsFacesTheSideTheyRunCounterClockwiseFrom() throws {
        // Counter-clockwise seen from the viewer's side, on the frame's plane: it faces the viewer.
        let wall = try XCTUnwrap(Plane(through: Point3(0, 0, 0), Point3(1, 0, 0), Point3(0, 1, 0)))
        assertEqual(wall.normal, .near)
        let back = try XCTUnwrap(Plane(through: Point3(0, 0, 0), Point3(0, 1, 0), Point3(1, 0, 0)))
        assertEqual(back.normal, -Direction3.near)
        XCTAssertNil(Plane(through: Point3(0, 0, 0), Point3(1, 1, 1), Point3(2, 2, 2)))
    }

    func testARayMeetsAPlaneWhereArithmeticSays() throws {
        let floor = try XCTUnwrap(Plane(through: .origin, normal: .up))
        // Down and forward at 3-4-5 from 8 up: 10 along, landing 6 in.
        let ray = try XCTUnwrap(Ray(from: Point3(1, 8, 0), along: Direction3(0, -4, -3)))
        XCTAssertEqual(ray.direction.length, 1, accuracy: eps)
        XCTAssertEqual(try XCTUnwrap(ray.distance(to: floor)), 10, accuracy: eps)
        assertEqual(ray.meeting(floor), Point3(1, 0, -6))
        // From below it meets the plane's back all the same.
        let rising = try XCTUnwrap(Ray(from: Point3(0, -2, 0), along: .up))
        XCTAssertEqual(try XCTUnwrap(rising.distance(to: floor)), 2, accuracy: eps)
        // Away from it, and beside it: never.
        XCTAssertNil(try XCTUnwrap(Ray(from: Point3(0, 3, 0), along: .up)).distance(to: floor))
        XCTAssertNil(try XCTUnwrap(Ray(from: Point3(0, 3, 0), along: .right)).distance(to: floor))
        XCTAssertNil(Ray(from: .origin, along: .zero))
        XCTAssertEqual(ray.point(at: 5), Point3(1, 4, -3))
    }

    func testARayMeetsABoxWhereArithmeticSays() throws {
        let box = Box3(Point3(4, 1, -1), Point3(2, -1, 1))
        XCTAssertEqual(box.min, Point3(2, -1, -1))
        XCTAssertEqual(box.max, Point3(4, 1, 1))
        // Straight through along x from the origin: in at 2, out at 4.
        let through = try XCTUnwrap(Ray(from: .origin, along: .right))
        XCTAssertEqual(through.span(in: box), 2...4)
        // From inside: from 0 to the far face.
        XCTAssertEqual(try XCTUnwrap(Ray(from: Point3(3, 0, 0), along: .right)).span(in: box), 0...1)
        // Across a corner at 45° in the plane: in through x = 2 at y = 0, out through y = 1 at x = 3.
        let slant = try XCTUnwrap(Ray(from: Point3(0, -2, 0), along: Direction3(1, 1, 0)))
        let span = try XCTUnwrap(slant.span(in: box))
        XCTAssertEqual(span.lowerBound, 2 * 2.0.squareRoot(), accuracy: eps)
        XCTAssertEqual(span.upperBound, 3 * 2.0.squareRoot(), accuracy: eps)
        assertEqual(slant.point(at: span.lowerBound), Point3(2, 0, 0))
        assertEqual(slant.point(at: span.upperBound), Point3(3, 1, 0))
        // Behind the ray, wide of it, and beside it outside the faces it runs along: a miss.
        XCTAssertNil(try XCTUnwrap(Ray(from: .origin, along: -Direction3.right)).span(in: box))
        XCTAssertNil(try XCTUnwrap(Ray(from: .origin, along: Direction3(1, 1, 0))).span(in: box))
        XCTAssertNil(try XCTUnwrap(Ray(from: Point3(0, 5, 0), along: .right)).span(in: box))
        // Along a face counts as inside.
        XCTAssertEqual(try XCTUnwrap(Ray(from: Point3(0, 1, 0), along: .right)).span(in: box), 2...4)
    }

    func testABoxHoldsContainsAndJoins() throws {
        let box = try XCTUnwrap(Box3(holding: [Point3(1, 5, 0), Point3(-2, 0, 3), Point3(0, 2, -4)]))
        XCTAssertEqual(box.min, Point3(-2, 0, -4))
        XCTAssertEqual(box.max, Point3(1, 5, 3))
        XCTAssertEqual(box.center, Point3(-0.5, 2.5, -0.5))
        XCTAssertEqual(box.size, Direction3(3, 5, 7))
        XCTAssertNil(Box3(holding: [Point3]()))
        XCTAssertTrue(box.contains(Point3(0, 0, 0)))
        XCTAssertTrue(box.contains(box.max))
        XCTAssertFalse(box.contains(Point3(0, 0, 3.01)))
        XCTAssertEqual(box.corners.count, 8)
        XCTAssertEqual(box.corners.first, box.min)
        XCTAssertEqual(box.corners.last, box.max)
        XCTAssertEqual(Set(box.corners).count, 8)
        let other = Box3(Point3(0, 0, 0), Point3(10, 1, 1))
        XCTAssertEqual(box.union(other), Box3(Point3(-2, 0, -4), Point3(10, 5, 3)))
    }

    func testABoxTransformedIsTheBoxOfItsCorners() {
        let box = Box3(Point3(0, 0, 0), Point3(2, 1, 4))
        let moved = box.transformed(by: Transform3(turn: .z(.pi / 2), move: Direction3(10, 0, 0)))
        // A quarter turn about z sends x to y and y to -x: the box 2 by 1 stands 1 by 2, then moves 10 right.
        assertEqual(moved.min, Point3(9, 0, 0))
        assertEqual(moved.max, Point3(10, 2, 4))
        // An eighth turn grows it: a unit square's diagonal across.
        let turned = Box3(Point3(-0.5, -0.5, 0), Point3(0.5, 0.5, 0)).transformed(by: .turn(.z(.pi / 4)))
        XCTAssertEqual(turned.size.x, 2.0.squareRoot(), accuracy: eps)
        XCTAssertEqual(turned.size.y, 2.0.squareRoot(), accuracy: eps)
        XCTAssertEqual(turned.size.z, 0, accuracy: eps)
    }

    // MARK: Cameras

    func testTheViewPutsTheEyeAtTheOriginLookingDownNegativeZ() {
        let camera = Camera(eye: Point3(0, 0, 10), target: .origin, lens: .orthographic(height: 2), near: 1, far: 20)
        assertEqual(camera.view.moved(Point3(0, 0, 10)), .origin)
        assertEqual(camera.view.moved(.origin), Point3(0, 0, -10))
        // Looking away from the viewer, the world's right and up are the camera's.
        assertEqual(camera.view.moved(Point3(3, 4, 0)), Point3(3, 4, -10))
        assertEqual(camera.axes.right, .right)
        assertEqual(camera.axes.up, .up)
        assertEqual(camera.axes.forward, -Direction3.near)

        // From the right, looking left: what is nearer the viewer is on the camera's right.
        let side = Camera(eye: Point3(10, 0, 0), target: .origin, lens: .orthographic(height: 2), near: 1, far: 20)
        assertEqual(side.axes.right, -Direction3.near)
        assertEqual(side.axes.up, .up)
        assertEqual(side.view.moved(Point3(0, 2, -3)), Point3(3, 2, -10))
        // The view keeps the hand: right crossed with up is the way back toward the eye.
        assertEqual(side.axes.right.cross(side.axes.up), -side.axes.forward)
    }

    func testACameraLookingAlongItsUpStillHasAxes() {
        let down = Camera(eye: Point3(0, 10, 0), target: .origin, lens: .orthographic(height: 2), near: 1, far: 20)
        let (r, u, f) = down.axes
        assertEqual(f, -Direction3.up)
        XCTAssertEqual(r.length, 1, accuracy: eps)
        XCTAssertEqual(u.length, 1, accuracy: eps)
        XCTAssertEqual(r.dot(f), 0, accuracy: eps)
        XCTAssertEqual(u.dot(f), 0, accuracy: eps)
        assertEqual(r.cross(u), -f)
        // And one with nowhere to look looks away from the viewer.
        let lost = Camera(eye: .origin, target: .origin, lens: .orthographic(height: 2), near: 1, far: 20)
        assertEqual(lost.axes.forward, -Direction3.near)
    }

    func testAnOrthographicLensMapsKnownPointsToKnownClipCoordinates() {
        // 100 high and, at 2 to 1, 200 wide; near 10 and far 110 from an eye at z 60.
        let camera = Camera(eye: Point3(0, 0, 60), target: .origin, lens: .orthographic(height: 100), near: 10, far: 110)
        let clip = camera.clip(aspect: 2)
        assertEqual(clip.applied(to: Point3(0, 0, 50)), Point3(0, 0, 0))       // on the near plane
        assertEqual(clip.applied(to: Point3(0, 0, -50)), Point3(0, 0, 1))      // on the far plane
        assertEqual(clip.applied(to: Point3(0, 0, 0)), Point3(0, 0, 0.5))
        assertEqual(clip.applied(to: Point3(100, 50, 0)), Point3(1, 1, 0.5))   // the top right corner
        assertEqual(clip.applied(to: Point3(-100, -50, 0)), Point3(-1, -1, 0.5))
        assertEqual(clip.applied(to: Point3(50, -25, 25)), Point3(0.5, -0.5, 0.25))
        // No narrowing: w stays 1, and the same x and y at any depth.
        XCTAssertEqual(clip.homogeneous(Point3(50, -25, -40)).w, 1)
        assertEqual(clip.applied(to: Point3(50, -25, -40)), Point3(0.5, -0.5, 0.9))
    }

    func testAPerspectiveLensMapsKnownPointsToKnownClipCoordinates() {
        // A quarter turn of view top to bottom: at distance d the picture is 2d high. Near 1, far 5, eye at the origin.
        let camera = Camera(eye: .origin, target: Point3(0, 0, -1), lens: .perspective(fieldOfView: .pi / 2), near: 1, far: 5)
        let clip = camera.clip(aspect: 2)
        assertEqual(clip.applied(to: Point3(0, 0, -1)), Point3(0, 0, 0))       // on the near plane
        assertEqual(clip.applied(to: Point3(0, 0, -5)), Point3(0, 0, 1))       // on the far plane
        assertEqual(clip.applied(to: Point3(2, 1, -1)), Point3(1, 1, 0))       // the near plane's top right corner
        assertEqual(clip.applied(to: Point3(-10, -5, -5)), Point3(-1, -1, 1))  // the far plane's bottom left
        // The same thing twice as far is half the size on the picture.
        assertEqual(clip.applied(to: Point3(2, 1, -2)), Point3(0.5, 0.5, 0.625))
        // w is the distance ahead of the eye, and depth is not even: z = far (d - near) / (d (far - near)).
        XCTAssertEqual(clip.homogeneous(Point3(2, 1, -2)).w, 2, accuracy: eps)
        XCTAssertEqual(clip.homogeneous(Point3(0, 0, 3)).w, -3, accuracy: eps)  // behind the eye
        // A point in the eye's own plane has no place on the picture.
        XCTAssertNil(clip.applied(to: Point3(1, 1, 0)))
    }

    func testAFocalLengthLaysThirtySixMillimetersAcrossThePicturesLongerSide() {
        // At distance d the film's half width, 18 mm, over the focal length shows d · 18 / f of the world.
        let d = 10.0, half = 18.0 / 50 * d
        for aspect in [16.0 / 9, 1, 9.0 / 16] {
            let lens = Lens.perspective(focalLength: 50, aspect: aspect)
            let camera = Camera(eye: .origin, target: Point3(0, 0, -1), lens: lens, near: 1, far: 100)
            let clip = camera.clip(aspect: aspect)
            // The longer side is the film's 36 mm; the shorter is that over the aspect.
            let (w, h) = aspect >= 1 ? (half, half / aspect) : (half * aspect, half)
            assertEqual(clip.applied(to: Point3(w, 0, -d)).map { Point3($0.x, $0.y, 0) }, Point3(1, 0, 0))
            assertEqual(clip.applied(to: Point3(0, -h, -d)).map { Point3($0.x, $0.y, 0) }, Point3(0, -1, 0))
        }
        // 18 mm on a square picture is a quarter turn across, and a longer lens a narrower field.
        guard case .perspective(let quarter) = Lens.perspective(focalLength: 18, aspect: 1),
              case .perspective(let wide) = Lens.perspective(focalLength: 24, aspect: 16.0 / 9),
              case .perspective(let long) = Lens.perspective(focalLength: 85, aspect: 16.0 / 9) else {
            return XCTFail("a focal length gives a perspective lens")
        }
        XCTAssertEqual(quarter, .pi / 2, accuracy: eps)
        XCTAssertGreaterThan(wide, long)
    }

    func testARollTurnsTheWorldOnThePictureAboutItsMiddle() throws {
        let lens = Lens.perspective(fieldOfView: .pi / 2)
        let level = Camera(eye: .origin, target: Point3(0, 0, -1), lens: lens, near: 1, far: 10)
        var rolled = level
        rolled.roll = .pi / 2
        // A quarter roll tips the camera's up to the world's right: up in the world shows at the picture's left,
        // and right in the world at its top. The picture turns counter-clockwise.
        let (r, u, f) = rolled.axes
        assertEqual(Point3.origin + r, Point3(0, -1, 0))
        assertEqual(Point3.origin + u, Point3(1, 0, 0))
        assertEqual(Point3.origin + f, Point3(0, 0, -1))
        let clip = rolled.clip(aspect: 1)
        let up = try XCTUnwrap(clip.applied(to: Point3(0, 1, -5)))
        let right = try XCTUnwrap(clip.applied(to: Point3(1, 0, -5)))
        XCTAssertEqual(up.x, -0.2, accuracy: eps)
        XCTAssertEqual(up.y, 0, accuracy: eps)
        XCTAssertEqual(right.x, 0, accuracy: eps)
        XCTAssertEqual(right.y, 0.2, accuracy: eps)
        // Any roll leaves the middle where it was and keeps depth, and no roll is the camera as it was.
        var some = level
        some.roll = 0.4
        let middle = some.clip(aspect: 1).applied(to: Point3(0, 0, -5))
        assertEqual(middle, try XCTUnwrap(level.clip(aspect: 1).applied(to: Point3(0, 0, -5))))
        XCTAssertEqual(Camera(eye: .origin, target: Point3(0, 0, -1), lens: lens, near: 1, far: 10, roll: 0).view, level.view)
        // A point right of the middle shows turned 0.4 counter-clockwise about it.
        let p = try XCTUnwrap(some.clip(aspect: 1).applied(to: Point3(1, 0, -5)))
        XCTAssertEqual(p.x, 0.2 * cos(0.4), accuracy: eps)
        XCTAssertEqual(p.y, 0.2 * sin(0.4), accuracy: eps)
        // A ray through a place on the rolled picture comes back to it.
        let ray = try XCTUnwrap(some.ray(throughClipX: 0.3, y: -0.4, aspect: 1))
        let back = try XCTUnwrap(some.clip(aspect: 1).applied(to: ray.origin + ray.direction * 3))
        XCTAssertEqual(back.x, 0.3, accuracy: 1e-9)
        XCTAssertEqual(back.y, -0.4, accuracy: 1e-9)
    }

    func testAMovedCameraStillCentersItsTarget() {
        let target = Point3(40, -10, 7)
        for lens in [Lens.orthographic(height: 50), .perspective(fieldOfView: 0.8)] {
            let camera = Camera(eye: Point3(100, 60, 90), target: target, lens: lens, near: 1, far: 500)
            let seen = camera.clip(aspect: 1.5).applied(to: target)
            XCTAssertEqual(try XCTUnwrap(seen).x, 0, accuracy: 1e-9)
            XCTAssertEqual(try XCTUnwrap(seen).y, 0, accuracy: 1e-9)
            // What is above the target in the world is above it on the picture.
            let above = camera.clip(aspect: 1.5).applied(to: target + Direction3.up * 5)
            XCTAssertGreaterThan(try XCTUnwrap(above).y, 0)
            XCTAssertEqual(try XCTUnwrap(above).x, 0, accuracy: 1e-9)
        }
    }

    func testAFlatMoviesCameraShowsTheFrameAPixelAUnitWithYUp() {
        let camera = Camera.flat(width: 1080, height: 1920, depth: 100)
        let clip = camera.clip(aspect: 1080.0 / 1920.0)
        assertEqual(clip.applied(to: Point3(540, 960, 0)), Point3(0, 0, 0.5))
        assertEqual(clip.applied(to: Point3(0, 0, 0)), Point3(-1, -1, 0.5))        // the frame's bottom left
        assertEqual(clip.applied(to: Point3(1080, 1920, 0)), Point3(1, 1, 0.5))    // its top right
        // Nearer the viewer is nearer the camera: a smaller depth.
        assertEqual(clip.applied(to: Point3(540, 960, 50)), Point3(0, 0, 0.25))
        // The frame's plane is an affine's: a pixel is 2 / width across in clip space.
        XCTAssertEqual(clip.applied(to: Point3(541, 960, 0))!.x, 2.0 / 1080, accuracy: eps)
    }

    func testARayThroughThePictureComesBackToItsPlaceOnThePicture() throws {
        let aspect = 1.5
        for lens in [Lens.orthographic(height: 50), .perspective(fieldOfView: 0.8)] {
            let camera = Camera(eye: Point3(100, 60, 90), target: Point3(40, -10, 7), lens: lens, near: 2, far: 500)
            let clip = camera.clip(aspect: aspect)
            for (x, y) in [(0.0, 0.0), (0.5, -0.25), (-1.0, 1.0)] {
                let ray = try XCTUnwrap(camera.ray(throughClipX: x, y: y, aspect: aspect))
                // It starts on the near plane and stays on its place all the way along.
                assertEqual(clip.applied(to: ray.origin), Point3(x, y, 0), accuracy: 1e-9)
                let far = try XCTUnwrap(clip.applied(to: ray.point(at: 120)))
                XCTAssertEqual(far.x, x, accuracy: 1e-9)
                XCTAssertEqual(far.y, y, accuracy: 1e-9)
                XCTAssertGreaterThan(far.z, 0)
            }
        }
        // Under an orthographic lens every ray runs the way the camera looks; under a perspective one they spread.
        let ortho = Camera(eye: Point3(0, 0, 10), target: .origin, lens: .orthographic(height: 4), near: 1, far: 20)
        let edge = try XCTUnwrap(ortho.ray(throughClipX: 1, y: 1, aspect: 1))
        assertEqual(edge.direction, -Direction3.near)
        assertEqual(edge.origin, Point3(2, 2, 9))
        let persp = Camera(eye: Point3(0, 0, 10), target: .origin, lens: .perspective(fieldOfView: .pi / 2), near: 1, far: 20)
        let corner = try XCTUnwrap(persp.ray(throughClipX: 1, y: 1, aspect: 1))
        assertEqual(corner.direction, try XCTUnwrap(Direction3(1, 1, -1).unit))
        assertEqual(corner.origin, Point3(1, 1, 9))
        // And it finds the floor where arithmetic says: straight ahead from 10 up, a quarter turn down, 10 away.
        let above = Camera(eye: Point3(0, 10, 10), target: Point3(0, 0, 0), lens: .perspective(fieldOfView: 1), near: 1, far: 100)
        let middle = try XCTUnwrap(above.ray(throughClipX: 0, y: 0, aspect: 1))
        let floor = try XCTUnwrap(Plane(through: .origin, normal: .up))
        assertEqual(middle.meeting(floor), .origin, accuracy: 1e-9)
    }

    func testAFlatTransformFlattensToItsAffineAndATurnedOneDropsItsDepth() {
        let affine = CGAffineTransform(a: 2, b: 0.5, c: -1, d: 3, tx: 7, ty: -4)
        XCTAssertEqual(Transform3(affine).flattened, affine)
        XCTAssertEqual(Transform3(affine).affine, Transform3(affine).flattened)
        // A quarter turn about x lays y along z: seen straight on, y has nothing left and z is dropped.
        let turned = Transform3(turn: .x(.pi / 2), move: Direction3(5, 6, 7)).flattened
        XCTAssertEqual(turned.a, 1, accuracy: eps)
        XCTAssertEqual(turned.b, 0, accuracy: eps)
        XCTAssertEqual(turned.c, 0, accuracy: eps)
        XCTAssertEqual(turned.d, 0, accuracy: eps)
        XCTAssertEqual(turned.tx, 5, accuracy: eps)
        XCTAssertEqual(turned.ty, 6, accuracy: eps)
    }

    func testTheFrameIsLaidInTheWorldWithItsYTurnedUp() {
        assertEqual(Transform3.frame(height: 100).moved(Point3(10, 20, 0)), Point3(10, 80, 0))
        assertEqual(Transform3.frame(height: 100).moved(Point3(0, 0, 3)), Point3(0, 100, 3))
    }

    func testAPlanesStretchIsItsLargestInThePlane() {
        XCTAssertEqual(Transform3.scale(2, 3, 5).planeStretch, 3, accuracy: eps)
        XCTAssertEqual(Transform3.turn(.x(.pi / 3)).planeStretch, 1, accuracy: eps)
        // A turn in the plane stretches nothing, and a shear stretches past either column.
        XCTAssertEqual(Transform3(turn: .z(0.7)).planeStretch, 1, accuracy: eps)
        let shear = Transform3(CGAffineTransform(a: 1, b: 0, c: 1, d: 1, tx: 0, ty: 0)).planeStretch
        XCTAssertEqual(shear, (3 + 5.0.squareRoot()).squareRoot() / 2.0.squareRoot(), accuracy: eps)
    }
}
