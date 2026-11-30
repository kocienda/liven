import CoreGraphics
import LivenAppCore
import LivenKit
import XCTest

/// What each gesture of point editing writes into a path's `d`, in the path's own box from a gesture in the frame;
/// a hand-written `d` read and written back; and the paths that are not edited on the canvas, with why.
final class PointEditingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A wave written in a 100 box, drawn 200 by 100 at the frame's center: x doubles about it, y keeps its scale.
    private func scene(_ d: String = "M 0 50 C 25 0 75 100 100 50", extra: String = "") -> String {
        "size = [400, 300]\nend = 3\n\n[[shape]]\nkind = \"path\"\nid = \"wave\"\nd = \"\(d)\"\nbox = [100, 100]\nat = [200, 150]\nsize = [200, 100]\n" + extra
    }

    private func loaded(_ text: String) throws -> (Scene, SceneLayout, SceneFile) {
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/new.toml")) as? Scene)
        return (scene, scene.layout(at: 0), try SceneFile(text: text))
    }

    private let wave = try! SceneFile.Address(parsing: "shape[0]")

    private func target(_ text: String) throws -> PointEditing.Target {
        let (s, l, f) = try loaded(text)
        return try PointEditing.target(wave, in: s, layout: l, file: f, at: 0).get()
    }

    /// The `d` an outline's edit writes, read back from the saved text, and that the text still draws.
    private func written(_ outline: PointEditing.Outline, on text: String) throws -> String {
        let after = try Editing.preview(PointEditing.edit("Move Points", outline, of: wave), on: try SceneFile(text: text)).text
        XCTAssertNoThrow(try loadDrawing(text: after, at: package.appendingPathComponent("Examples/new.toml")))
        return try XCTUnwrap(try SceneFile(text: after).value(at: "shape[0].d") as? String)
    }

    private func assertPoint(_ p: CGPoint?, _ x: Double, _ y: Double, file: StaticString = #filePath, line: UInt = #line) {
        guard let p else { return XCTFail("no point", file: file, line: line) }
        XCTAssertEqual(p.x, x, accuracy: 1e-6, file: file, line: line)
        XCTAssertEqual(p.y, y, accuracy: 1e-6, file: file, line: line)
    }

    func testAHandWrittenDIsWrittenBackAsAbsoluteCommandsDrawingTheSame() throws {
        // Already in the written form: unchanged.
        XCTAssertEqual(PointEditing.Outline(try PathData(parsing: "M 0 50 C 25 0 75 100 100 50")).d, "M 0 50 C 25 0 75 100 100 50")
        // Relative commands, `H`, `V` and a `Z` after a line back to the start, as absolute lines and a `Z`.
        XCTAssertEqual(PointEditing.Outline(try PathData(parsing: "m10 10 h20 v20 L 10 10 z")).d, "M 10 10 L 30 10 L 30 30 Z")
        // `S` with its reflected control written out; two places.
        XCTAssertEqual(PointEditing.Outline(try PathData(parsing: "M0 0 C 0 10 10 10 10 0 S 20 -10 20.004 0.333")).d,
                       "M 0 0 C 0 10 10 10 10 0 C 10 -10 20 -10 20 0.33")
        // A quadratic becomes the cubic that draws it: the same outline.
        let quad = try PathData(parsing: "M 0 0 Q 30 60 60 0")
        let cubic = PointEditing.Outline(quad)
        XCTAssertEqual(cubic.d, "M 0 0 C 20 40 40 40 60 0")
        XCTAssertEqual(cubic.data.cgPath().boundingBoxOfPath, quad.cgPath().boundingBoxOfPath)
        // A closed curve comes back to its start by its curve, and the start is listed once.
        let round = PointEditing.Outline(try PathData(parsing: "M 0 0 C 10 -10 20 -10 30 0 C 20 10 10 10 0 0 Z"))
        XCTAssertEqual(round.subs[0].points.count, 2)
        XCTAssertEqual(round.d, "M 0 0 C 10 -10 20 -10 30 0 C 20 10 10 10 0 0 Z")
        // Two subpaths.
        XCTAssertEqual(PointEditing.Outline(try PathData(parsing: "M0 0 L 5 5 M 9 9 L 1 1")).d, "M 0 0 L 5 5 M 9 9 L 1 1")
    }

    func testThePointsStandInTheFrameAsTheGuidesDo() throws {
        let (s, _, _) = try loaded(scene())
        XCTAssertEqual(try target(scene()).framed, s.guides(at: 0).paths[0].subpaths)
    }

    func testDraggingAnAnchorMovesItsHandlesWithItInTheBox() throws {
        let t = try target(scene())
        // 20 right in the frame is 10 in the box, and 10 down is 10.
        let moved = t.moving([PointEditing.Ref(0, 0)], dx: 20, dy: 10)
        XCTAssertEqual(try written(moved, on: scene()), "M 10 60 C 35 10 75 100 100 50")
        // Several points move together.
        let both = t.moving([PointEditing.Ref(0, 0), PointEditing.Ref(0, 1)], dx: -20, dy: 0)
        XCTAssertEqual(both.d, "M -10 50 C 15 0 65 100 90 50")
        // The anchor's grip moves the anchor.
        XCTAssertEqual(t.pulling(.anchor(PointEditing.Ref(0, 1)), to: 300, 160, breaking: false).d, "M 0 50 C 25 0 75 110 100 60")
    }

    func testDraggingAHandleKeepsASmoothPointInLineUnlessOptionBreaksIt() throws {
        // The middle point is smooth: its handles 25 either side of it, level.
        let text = scene("M 0 50 C 0 0 25 50 50 50 C 75 50 100 0 100 50")
        let t = try target(text)
        let mid = PointEditing.Ref(0, 1)
        // Its outgoing handle, at (75, 50) in the box and (250, 150) in the frame, pulled up 30 to (250, 120).
        let kept = t.pulling(.outgoing(mid), to: 250, 120, breaking: false)
        XCTAssertEqual(kept.subs[0].points[1].outgoing, CGPoint(x: 75, y: 20))
        // The other turns to the far side, keeping its length of 25.
        let incoming = try XCTUnwrap(kept.subs[0].points[1].incoming)
        let v = (x: Double(incoming.x) - 50, y: Double(incoming.y) - 50)
        XCTAssertEqual(hypot(v.x, v.y), 25, accuracy: 1e-9)
        XCTAssertEqual(v.x / v.y, -25.0 / 30.0, accuracy: 1e-9)
        XCTAssertLessThan(v.x, 0)
        XCTAssertGreaterThan(v.y, 0)
        // Broken with Option: the other stays.
        let broken = t.pulling(.outgoing(mid), to: 250, 120, breaking: true)
        XCTAssertEqual(broken.subs[0].points[1].incoming, CGPoint(x: 25, y: 50))
        XCTAssertEqual(try written(broken, on: text), "M 0 50 C 0 0 25 50 50 50 C 75 20 100 0 100 50")
        // A corner's handles are free: the wave's start has one handle, and its end's is its own.
        let corner = try target(scene()).pulling(.incoming(PointEditing.Ref(0, 1)), to: 260, 200, breaking: false)
        XCTAssertEqual(corner.d, "M 0 50 C 25 0 80 100 100 50")
    }

    func testAPointAddedOnASegmentLeavesTheOutlineAsItWas() throws {
        let t = try target(scene())
        let (added, ref) = t.adding(sub: 0, from: 0, t: 0.5)
        XCTAssertEqual(ref, PointEditing.Ref(0, 1))
        XCTAssertEqual(added.subs[0].points.count, 3)
        // De Casteljau at a half: the point is the curve's middle, (50, 50), with handles either side.
        XCTAssertEqual(added.d, "M 0 50 C 12.5 25 31.25 37.5 50 50 C 68.75 62.5 87.5 75 100 50")
        let before = t.outline.data.cgPath(), after = added.data.cgPath()
        for k in 0...10 {
            let probe = CGPoint(x: Double(k) * 10, y: 50)
            XCTAssertEqual(before.contains(probe), after.contains(probe))
        }
        // On a line, a corner where the line is.
        let square = try target(scene("M 0 0 L 100 0 L 100 100 Z"))
        let (lined, at) = square.adding(sub: 0, from: 2, t: 0.5)
        XCTAssertEqual(at, PointEditing.Ref(0, 3))
        XCTAssertEqual(lined.d, "M 0 0 L 100 0 L 100 100 L 50 50 Z")
        // The segment a press is on, in the frame: the wave's middle stands at (200, 150).
        let hit = try XCTUnwrap(t.segment(x: 200, y: 151, radius: 3))
        XCTAssertEqual(hit.sub, 0)
        XCTAssertEqual(hit.from, 0)
        XCTAssertEqual(hit.t, 0.5, accuracy: 0.01)
        XCTAssertNil(t.segment(x: 200, y: 60, radius: 3))
        // The closing line of a closed subpath is a segment too, from its last point.
        XCTAssertEqual(square.segment(x: 200, y: 150, radius: 3)?.from, 2)
    }

    func testDeleteRemovesTheSelectedPointsAndNeverTheLast() throws {
        let square = try target(scene("M 0 0 L 100 0 L 100 100 L 0 100 Z"))
        XCTAssertEqual(square.deleting([PointEditing.Ref(0, 1)])?.d, "M 0 0 L 100 100 L 0 100 Z")
        // An open path's new end keeps no handle past it.
        let curve = try target(scene("M 0 50 C 25 0 75 100 100 50 L 100 100"))
        XCTAssertEqual(curve.deleting([PointEditing.Ref(0, 2)])?.d, "M 0 50 C 25 0 75 100 100 50")
        XCTAssertEqual(curve.deleting([PointEditing.Ref(0, 0)])?.d, "M 100 50 L 100 100")
        // A subpath of one point goes; nothing left is nil.
        let two = try target(scene("M 0 0 L 10 10 M 50 50 L 60 60"))
        XCTAssertEqual(two.deleting([PointEditing.Ref(1, 0)])?.d, "M 0 0 L 10 10")
        XCTAssertNil(try target(scene()).deleting([PointEditing.Ref(0, 0)]))
    }

    func testADoubleClickSwitchesAPointBetweenCornerAndSmooth() throws {
        let square = try target(scene("M 0 0 L 100 0 L 100 100 Z"))
        // The corner at (100, 0) between (0, 0) and (100, 100): handles along the way from one to the other, a third
        // of the way to each.
        let smooth = square.switching(PointEditing.Ref(0, 1))
        let p = smooth.subs[0].points[1]
        let k = 100 / 3 / 2.0.squareRoot()
        assertPoint(p.incoming, 100 - k, -k)
        assertPoint(p.outgoing, 100 + k, k)
        // And back: a corner again, written with lines.
        let corner = PointEditing.Target(address: wave, outline: smooth, transform: square.transform).switching(PointEditing.Ref(0, 1))
        XCTAssertEqual(corner.d, "M 0 0 L 100 0 L 100 100 Z")
        // An open path's end has one neighbor and gets the one handle.
        let end = try target(scene("M 0 0 L 100 0")).switching(PointEditing.Ref(0, 0))
        XCTAssertNil(end.subs[0].points[0].incoming)
        assertPoint(end.subs[0].points[0].outgoing, 100.0 / 3, 0)
    }

    func testPressesPickAnchorsBeforeHandlesAndARectanglePicksAnchors() throws {
        let t = try target(scene())
        XCTAssertEqual(t.hit(x: 101, y: 150, radius: 4), .anchor(PointEditing.Ref(0, 0)))
        XCTAssertEqual(t.hit(x: 150, y: 102, radius: 4), .outgoing(PointEditing.Ref(0, 0)))
        XCTAssertEqual(t.hit(x: 250, y: 199, radius: 4), .incoming(PointEditing.Ref(0, 1)))
        XCTAssertNil(t.hit(x: 200, y: 150, radius: 4))
        XCTAssertEqual(t.refs(in: CGRect(x: 90, y: 140, width: 20, height: 20)), [PointEditing.Ref(0, 0)])
        XCTAssertEqual(t.refs(in: CGRect(x: 0, y: 0, width: 400, height: 300)).count, 2)
    }

    func testAGripSnapsToTheLinesAShapeSnapsTo() throws {
        let t = try target(scene())
        // The start, at (100, 150), dragged to (196, 148): the frame's center line at x = 200 is within 5.
        let s = t.snapped(.anchor(PointEditing.Ref(0, 0)), dx: 96, dy: -2, to: (xs: [0, 200, 400], ys: [0, 150, 300]), reach: 5)
        XCTAssertEqual(s.dx, 100)
        XCTAssertEqual(s.dy, 0)
        XCTAssertEqual(s.guides, [Snapping.Guide(.x, 200), Snapping.Guide(.y, 150)])
    }

    func testAnArrowNudgeAndATiltedPathAreSaidInTheFrame() throws {
        // Turned a quarter, a step right in the frame is a step up the box.
        let turned = try target(scene(extra: "tilt = 90\n"))
        XCTAssertEqual(turned.moving([PointEditing.Ref(0, 0)], dx: 10, dy: 0).d, "M 0 40 C 25 -10 75 100 100 50")
    }

    func testThePathsTheCanvasDoesNotEditSayWhy() throws {
        func refusal(_ text: String, _ address: String = "shape[0]") throws -> String? {
            let (s, l, f) = try loaded(text)
            return PointEditing.refusal(try SceneFile.Address(parsing: address), in: s, layout: l, file: f, at: 0)?.message
        }
        XCTAssertNil(try refusal(scene()))
        XCTAssertEqual(try refusal("size = [400, 300]\n\n[[shape]]\nkind = \"rect\"\nat = [50, 50]\nsize = [10, 10]\n"), "only a `path` has points to edit: `shape[0]` is not one")
        // From a template.
        let templated = "size = [400, 300]\n\n[template.road]\nkind = \"path\"\nd = \"M 0 0 L 10 10\"\nat = [50, 50]\nsize = [10, 10]\n\n[[shape]]\nlike = \"road\"\n"
        XCTAssertEqual(try refusal(templated), "`shape[0]`'s `d` comes from its template `road`: give the shape a `d` of its own to edit it here")
        // A boolean.
        let made = "size = [400, 300]\n\n[[shape]]\nkind = \"rect\"\nid = \"a\"\nat = [20, 20]\nsize = [50, 50]\nhide = true\n\n[[shape]]\nkind = \"rect\"\nid = \"b\"\nat = [40, 40]\nsize = [50, 50]\nhide = true\n"
            + "\n[[shape]]\nkind = \"path\"\nop = \"union\"\nof = [\"a\", \"b\"]\n"
        XCTAssertEqual(try refusal(made, "shape[2]"), "`shape[2]` is built by `op` from the shapes in its `of`: its outline is theirs, so edit them")
        // Locked, and at the end of a morph.
        XCTAssertEqual(try refusal(scene(extra: "lock = true\n")), "`shape[0]` is locked: unlock it in the Score to change it")
        let morph = scene(extra: "move = { at = 0, dur = 0.01, d = \"M 0 50 C 25 100 75 0 100 50\" }\n")
        let (s, l, f) = try loaded(morph)
        XCTAssertEqual(PointEditing.refusal(wave, in: s, layout: s.layout(at: 1), file: f, at: 1)?.message,
                       "`shape[0]` stands at the end of a move that changes its `d`: edit that move's `d`, or its points where it has not moved")
        XCTAssertNil(PointEditing.refusal(wave, in: s, layout: l, file: f, at: 0))
        // A cast member's `$` param.
        let castMember = "[params]\nroad = \"M 0 0 L 9 9\"\n\n[[shape]]\nkind = \"path\"\nd = \"$road\"\nat = [50, 50]\nsize = [100, 100]\n"
        let castMemberURL = package.appendingPathComponent("Examples/props/road.toml")
        let drawn = try loadDrawing(castMember: castMemberURL, text: castMember)
        XCTAssertEqual(PointEditing.refusal(wave, in: drawn, layout: drawn.layout(at: 0), file: try SceneFile(text: castMember), at: 0)?.message,
                       "`shape[0]`'s `d` is held by the param `$road`: change the param, or release the field to a plain value")
    }
}
