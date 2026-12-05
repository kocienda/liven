import CoreGraphics
import LivenAppCore
import LivenKit
import Metal
import XCTest

/// What a gesture does to a thing as it is drawn, as the affine the Stage sets it down by before the gesture's
/// edit is read.
final class GestureAffineTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A plain box, a tilted one with square corners, a tilted and skewed one, and a locked one. The square
    /// corners are for the size: a box stretched by an affine has its corners' rounds stretched with it, where
    /// one sized by its edit keeps them round, until the edit is read.
    let movie = """
    size = [800, 600]
    fps = 30
    end = 1

    [[shape]]
    kind = "rect"
    at = [200, 150]
    size = [100, 50]

    [[shape]]
    kind = "rect"
    at = [400, 300]
    size = [100, 50]
    tilt = 30
    radius = 0

    [[shape]]
    kind = "rect"
    at = [600, 450]
    size = [100, 50]
    tilt = 20
    skew = [15, 0]

    [[shape]]
    kind = "rect"
    at = [100, 500]
    size = [60, 60]
    lock = true
    """

    func layout() throws -> SceneLayout {
        try XCTUnwrap(try loadDrawing(text: movie, at: package.appendingPathComponent("Examples/gesture-affine.toml")) as? Scene).layout(at: 0.5)
    }

    func outline(_ a: SceneFile.Address, in l: SceneLayout) throws -> SceneLayout.Outline {
        try XCTUnwrap(l.items[try XCTUnwrap(l.index(of: a))].outline)
    }

    func assertNear(_ p: CGPoint, _ q: (x: Double, y: Double), file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(Double(p.x), q.x, accuracy: 1e-6, file: file, line: line)
        XCTAssertEqual(Double(p.y), q.y, accuracy: 1e-6, file: file, line: line)
    }

    func testAMoveIsTheTranslationForEveryThing() throws {
        let l = try layout()
        let m = try XCTUnwrap(Placing.affine(of: .move(dx: 40, dy: -12), for: ["shape[0]", "shape[1]"], in: l))
        XCTAssertEqual(m.count, 2)
        XCTAssertEqual(m["shape[0]"], CGAffineTransform(translationX: 40, y: -12))
        XCTAssertEqual(m["shape[1]"], CGAffineTransform(translationX: 40, y: -12))
    }

    func testATurnIsAboutTheBoxesCenter() throws {
        let l = try layout()
        let o = try outline("shape[0]", in: l)
        let m = try XCTUnwrap(Placing.affine(of: .turn(by: 90), for: ["shape[0]"], in: l)?["shape[0]"])
        // The middle of its top goes to the middle of its right: a quarter turn the way the tilt counts.
        let top = o.frame(0, -o.h / 2)
        assertNear(CGPoint(x: top.x, y: top.y).applying(m), (o.x + o.h / 2, o.y))
        assertNear(CGPoint(x: o.x, y: o.y).applying(m), (o.x, o.y))
    }

    func testASizeTakesEachOldCornerToTheNewCorner() throws {
        let l = try layout()
        let old = try outline("shape[1]", in: l)
        XCTAssertEqual(old.tilt, 30, accuracy: 1e-9)
        // Twice as wide with its left edge where it was: the center goes half the old width along its first axis.
        let along = old.frame(old.w / 2, 0)
        var new = old
        new.w = 200
        new.x = along.x
        new.y = along.y
        let m = try XCTUnwrap(Placing.affine(of: .size(new), for: ["shape[1]"], in: l)?["shape[1]"])
        for (a, b) in zip(old.corners, new.corners) { assertNear(CGPoint(x: a.x, y: a.y).applying(m), b) }
        // The left edge did not move.
        assertNear(CGPoint(x: old.corners[0].x, y: old.corners[0].y).applying(m), old.corners[0])
        assertNear(CGPoint(x: old.corners[3].x, y: old.corners[3].y).applying(m), old.corners[3])
    }

    func testASizeOfASkewedBoxTakesItsMatrixsCornersToTheNewOnes() throws {
        let l = try layout()
        let old = try outline("shape[2]", in: l)
        XCTAssertNotNil(old.affine)
        var new = old
        new.w = 160
        new.h = 80
        let m = try XCTUnwrap(Placing.affine(of: .size(new), for: ["shape[2]"], in: l)?["shape[2]"])
        for (a, b) in zip(old.corners, new.corners) { assertNear(CGPoint(x: a.x, y: a.y).applying(m), b) }
    }

    func testASkewLeansAPlainBoxAboutItsCenterAndLeavesAMatrixAlone() throws {
        let l = try layout()
        let o = try outline("shape[1]", in: l)
        let m = try XCTUnwrap(Placing.affine(of: .skew(x: 45), for: ["shape[1]"], in: l)?["shape[1]"])
        assertNear(CGPoint(x: o.x, y: o.y).applying(m), (o.x, o.y))
        // A point half the height below the center goes that far along the box's first axis too.
        let below = o.frame(0, o.h / 2), leaned = o.frame(o.h / 2, o.h / 2)
        assertNear(CGPoint(x: below.x, y: below.y).applying(m), leaned)
        XCTAssertNil(Placing.affine(of: .skew(x: 30), for: ["shape[2]"], in: l))
    }

    func testARefusedSelectionGivesNothing() throws {
        let l = try layout()
        XCTAssertNotNil(Placing.refusal("shape[3]", in: l))
        XCTAssertNil(Placing.affine(of: .move(dx: 5, dy: 5), for: ["shape[3]"], in: l))
        XCTAssertNil(Placing.affine(of: .move(dx: 5, dy: 5), for: ["shape[0]", "shape[3]"], in: l))
        XCTAssertNil(Placing.affine(of: .move(dx: 5, dy: 5), for: ["shape[9]"], in: l))
    }

    func testAMovedOutlineIsWhereTheAffinePutsIt() throws {
        let l = try layout()
        let o = try outline("shape[1]", in: l)
        let shifted = Placing.moved(o, by: CGAffineTransform(translationX: 12, y: 7))
        XCTAssertNil(shifted.affine)
        XCTAssertEqual(shifted.x, o.x + 12, accuracy: 1e-9)
        XCTAssertEqual(shifted.y, o.y + 7, accuracy: 1e-9)
        XCTAssertEqual(shifted.tilt, o.tilt, accuracy: 1e-9)
        let m = try XCTUnwrap(Placing.affine(of: .turn(by: 25), for: ["shape[1]"], in: l)?["shape[1]"])
        let turned = Placing.moved(o, by: m)
        XCTAssertEqual(turned.tilt, 55, accuracy: 1e-6)
        for (a, b) in zip(o.corners, turned.corners) { assertNear(CGPoint(x: a.x, y: a.y).applying(m), b) }
    }

    /// A sprite the Stage sets down moved looks as the movie does once the move is written and read.
    func testAMovedPaintLooksLikeTheEditedMovie() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        let url = package.appendingPathComponent("Examples/gesture-affine.toml")
        let text = movie
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        var wide = try outline("shape[1]", in: scene.layout(at: 0.5))
        wide.w = 160
        wide.h = 80
        for (address, gesture) in [("shape[0]", Gesture.move(dx: 40, dy: 0)), ("shape[1]", .turn(by: 20)), ("shape[1]", .size(wide)), ("shape[1]", .skew(x: 20)), ("shape[2]", .move(dx: -30, dy: 12))] as [(SceneFile.Address, Gesture)] {
            let l = scene.layout(at: 0.5)
            var file = try SceneFile(text: text)
            try Placing.edit(gesture, of: [address], in: l, file: file).get().make(&file)
            let edited = try loadDrawing(text: file.text, at: url)
            let reference = try LookBitmap(Painter.during(.gpu) { try edited.image(at: 0.5, scale: 1, ground: true) })
            // Warm, so what rests is kept and is set down moved from the store.
            let still = try LookBitmap(Painter.during(.gpu) { try scene.image(at: 0.5, scale: 1, ground: true) })
            if case .identical = LookComparison.compare(reference, still, tolerance: .standard) { XCTFail("\(gesture) changed nothing") }
            let moved = try XCTUnwrap(Placing.affine(of: gesture, for: [address], in: l))
            let now = try LookBitmap(scene.image(at: 0.5, moved: moved))
            switch LookComparison.compare(reference, now, tolerance: .standard) {
            case .identical, .within: break
            case let other: XCTFail("\(gesture): \(other)")
            }
        }
    }

    func testATypedNumberIsItsGesture() throws {
        let l = try layout()
        let file = try SceneFile(text: movie)
        XCTAssertEqual(Measuring.gesture(.x, to: 260, of: "shape[0]", in: l, file: file), .move(dx: 60, dy: 0))
        XCTAssertEqual(Measuring.gesture(.y, to: 140, of: "shape[0]", in: l, file: file), .move(dx: 0, dy: -10))
        XCTAssertEqual(Measuring.gesture(.angle, to: 45, of: "shape[1]", in: l, file: file), .turn(by: 15))
        var wide = try outline("shape[0]", in: l)
        wide.w = 150
        XCTAssertEqual(Measuring.gesture(.width, to: 150, of: "shape[0]", in: l, file: file), .size(wide))
        XCTAssertNil(Measuring.gesture(.width, to: 150, of: "shape[2]", in: l, file: file))
        XCTAssertNil(Measuring.gesture(.scale, to: 2, of: "shape[0]", in: l, file: file))
    }
}
