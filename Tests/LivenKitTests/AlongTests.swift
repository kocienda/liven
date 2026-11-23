import XCTest
@testable import LivenKit

/// A `move` that travels `along` a path: path data laid from where the thing stands, or a `path` shape followed where
/// it is drawn; by distance under the move's curve; turned with the path by `orient`; on a group too; held where the
/// canvas reads it; the note `check` gives a traveller off its track's start; and what it refuses.
final class AlongTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    private func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: "size = [400, 300]\nend = 5\n" + text, at: url) as? Scene)
    }

    /// A small rect, the traveller, at `at`, with `acts`.
    private func dot(_ acts: String, at: String = "[100, 100]") -> String {
        "\n[[shape]]\nkind = \"rect\"\nid = \"dot\"\nat = \(at)\nsize = [10, 10]\nshadow = false\n\(acts)\n"
    }

    private func place(_ s: Scene, _ t: Double, _ address: String = "shape[0]") throws -> SceneLayout.Outline {
        let layout = s.layout(at: t)
        return try XCTUnwrap(layout.items[try XCTUnwrap(layout.index(of: try SceneFile.Address(parsing: address)))].outline)
    }

    func testItTravelsByDistanceSoTheSpeedIsEvenWhereTheCurveIsTight() throws {
        // One cubic whose controls sit at its start: by its parameter it creeps out and races at the end, and by its
        // length it runs at one speed from x 100 to x 300.
        let s = try scene(dot("move = { at = 1, dur = 1, along = \"M 0 0 C 0 0, 0 0, 200 0\", ease = \"linear\" }"))
        for (t, x) in [(1.0, 100.0), (1.25, 150), (1.5, 200), (1.75, 250), (2, 300), (3, 300)] {
            let o = try place(s, t)
            XCTAssertEqual(o.x, x, accuracy: 0.5, "at \(t)")
            XCTAssertEqual(o.y, 100, accuracy: 1e-9)
        }
        // Round a corner of a tight arc, by length: a quarter circle of radius 20 after a line of 100.
        let arc = try scene(dot("move = { at = 0, dur = 1, along = \"M 0 0 L 100 0 A 20 20 0 0 1 120 20\", ease = \"linear\" }"))
        let length = 100 + 10 * Double.pi
        let o = try place(arc, 100 / length)
        XCTAssertEqual(o.x, 200, accuracy: 0.5)
        XCTAssertEqual(o.y, 100, accuracy: 0.5)
        let end = try place(arc, 2)
        XCTAssertEqual(end.x, 220, accuracy: 1e-6)
        XCTAssertEqual(end.y, 120, accuracy: 1e-6)
    }

    func testOrientTurnsItWithThePathAndKeepsTheLastDirection() throws {
        let s = try scene(dot("move = { at = 1, dur = 1, along = \"M 0 0 L 100 0 L 100 100\", ease = \"linear\", orient = true }"))
        XCTAssertEqual(try place(s, 0.5).tilt, 0)
        XCTAssertEqual(try place(s, 1.25).tilt, 0, accuracy: 1e-6)
        XCTAssertEqual(try place(s, 1.75).tilt, 90, accuracy: 1e-6)
        let after = try place(s, 3)
        XCTAssertEqual(after.tilt, 90, accuracy: 1e-6)
        XCTAssertEqual(after.x, 200, accuracy: 1e-6)
        XCTAssertEqual(after.y, 200, accuracy: 1e-6)
        // Its own `tilt` adds to the direction; without `orient` the path's direction is no part of it.
        let tilted = try scene(dot("move = { at = 1, dur = 1, along = \"M 0 0 L 100 0 L 100 100\", tilt = 10, orient = true }"))
        XCTAssertEqual(try place(tilted, 3).tilt, 100, accuracy: 1e-6)
        let plain = try scene(dot("move = { at = 1, dur = 1, along = \"M 0 0 L 100 0 L 100 100\" }"))
        XCTAssertEqual(try place(plain, 1.75).tilt, 0)
    }

    func testScaleAndFadeGoWithItAndTheNextMoveStartsAtItsEnd() throws {
        let s = try scene(dot("move = [{ at = 1, dur = 1, along = \"M 0 0 L 100 0\", scale = 2, ease = \"linear\" }, { at = 3, dur = 1, along = \"M 0 0 L 0 50\", ease = \"linear\" }]"))
        let middle = try place(s, 1.5)
        XCTAssertEqual(middle.x, 150, accuracy: 1e-6)
        XCTAssertEqual(middle.w, 15, accuracy: 1e-6)
        let second = try place(s, 3.5)
        XCTAssertEqual(second.x, 200, accuracy: 1e-6)
        XCTAssertEqual(second.y, 125, accuracy: 1e-6)
        XCTAssertEqual(second.w, 20, accuracy: 1e-6)
        // At rest after it, the canvas reads its place as the move's.
        let layout = s.layout(at: 2.5)
        XCTAssertEqual(layout.items[0].holders?.place, .move(index: 0, address: try SceneFile.Address(parsing: "shape[0].move[0]")))
    }

    func testANamedTrackIsFollowedWhereItIsDrawn() throws {
        // The road runs from (100, 150) to (300, 150) in the frame; it moves down 50 while the dot rides it.
        let road = "\n[[shape]]\nkind = \"path\"\nid = \"road\"\nd = \"M 0 50 L 200 50\"\nbox = [200, 100]\nstroke = \"#00ff00\"\nfill = false\nat = [200, 150]\nsize = [200, 100]\nshadow = false\nmove = { at = 1, dur = 1, to = [200, 200], ease = \"linear\" }\n"
        let s = try scene(road + dot("move = { at = 1, dur = 1, along = \"road\", ease = \"linear\", orient = true }", at: "[100, 150]"))
        let middle = try place(s, 1.5, "shape[1]")
        XCTAssertEqual(middle.x, 200, accuracy: 0.5)
        XCTAssertEqual(middle.y, 175, accuracy: 0.5)
        XCTAssertEqual(middle.tilt, 0, accuracy: 1e-6)
        let end = try place(s, 3, "shape[1]")
        XCTAssertEqual(end.x, 300, accuracy: 1e-6)
        XCTAssertEqual(end.y, 200, accuracy: 1e-6)
        XCTAssertFalse(s.summary.contains { $0.hasPrefix("note: things that jump") })

        // A traveller in a group rides the track in the frame, its place written in the group's space.
        let grouped = try scene(road + "\n[group.cart]\nat = [100, 0]\nscale = 2\n" + dot("in = \"cart\"\nmove = { at = 1, dur = 1, along = \"road\", ease = \"linear\" }", at: "[0, 75]"))
        let rider = try place(grouped, 1.5, "shape[1]")
        XCTAssertEqual(rider.x, 200, accuracy: 0.5)
        XCTAssertEqual(rider.y, 175, accuracy: 0.5)

        // One that does not stand at the start jumps there, and `check` says so.
        let off = try scene(road + dot("move = { at = 1, along = \"road\" }", at: "[50, 50]"))
        XCTAssertTrue(off.summary.contains("note: things that jump to the track they travel along as the move starts (the scene draws as it is):"), "\(off.summary)")
        XCTAssertTrue(off.summary.contains("  `shape[1].move.along` names `road`, whose start is 112 px from where it stands as the move starts"), "\(off.summary)")
    }

    func testAGroupTravelsAlongAPath() throws {
        let s = try scene("\n[group.cart]\nat = [100, 100]\nmove = { at = 1, dur = 1, along = \"M 0 0 L 0 100 L 100 100\", ease = \"linear\", orient = true }\n" + dot("in = \"cart\"", at: "[10, 0]"))
        let layout = s.layout(at: 1.25)
        let origin = try XCTUnwrap(layout.items[try XCTUnwrap(layout.index(of: try SceneFile.Address(parsing: "group.cart")))].origin)
        XCTAssertEqual(origin.x, 100, accuracy: 1e-6)
        XCTAssertEqual(origin.y, 150, accuracy: 1e-6)
        XCTAssertEqual(origin.tilt, 90, accuracy: 1e-6)
        // The shape in it, 10 along the group's x, is turned with it: below the origin.
        let o = try place(s, 1.25, "shape[0]")
        XCTAssertEqual(o.x, 100, accuracy: 1e-6)
        XCTAssertEqual(o.y, 160, accuracy: 1e-6)
    }

    func testFramesOfAShapeWithNoAlongAreUnchangedByOne() throws {
        let a = try scene(dot("move = { at = 1, dur = 1, to = [300, 100] }"))
        let b = try scene(dot("move = { at = 1, dur = 1, along = \"M 0 0 L 200 0\" }"))
        for t in [0.5, 1.5, 2.5] {
            XCTAssertEqual(try place(a, t).x, try place(b, t).x, accuracy: 1e-6, "at \(t)")
        }
    }

    func testWhatAMoveAlongAPathRefuses() {
        func message(_ text: String) -> String {
            do { _ = try loadDrawing(text: "size = [400, 300]\nend = 5\n" + text, at: url); return "" } catch { return "\(error)" }
        }
        XCTAssertEqual(message(dot("move = { at = 1, along = \"M 0 0 H 9\", to = [1, 1] }")),
                       "`shape[0].move.along` beside `to`: a move along a path ends where the path does")
        XCTAssertEqual(message(dot("move = { at = 1, along = \"M 0 0 H 9\", arc = 20 }")),
                       "`shape[0].move.along` beside `arc`: a move along a path ends where the path does")
        XCTAssertEqual(message(dot("move = { at = 1, to = [1, 1], orient = true }")),
                       "`shape[0].move.orient` turns the thing with the path it travels along: give `along`")
        XCTAssertEqual(message(dot("move = { at = 1, along = \"lane\" }")),
                       "`shape[0].move.along` names `lane`, which no shape's `id` is: `along` is path data or the `id` of a `path`")
        XCTAssertEqual(message(dot("move = { at = 1, along = \"M 0 0 C 1 2\" }")),
                       "`shape[0].move.along`: a number after `C` at offset 11")
        XCTAssertEqual(message(dot("move = { at = 1, along = \"M 5 5\" }")),
                       "`shape[0].move.along` has no length to travel")
        XCTAssertEqual(message(dot("") + "\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [5, 5]\nmove = { at = 1, along = \"dot\" }\n"),
                       "`shape[1].move.along` names `dot`, a `rect`: a move travels along a `path` or a `text`")
        let track = "\n[[shape]]\nkind = \"path\"\nid = \"road\"\nd = \"M 0 0 H 9\"\nat = [0, 0]\nsize = [9, 9]\n"
        XCTAssertEqual(message(track + "move = { at = 1, along = \"road\" }\n"),
                       "`shape[0].move.along` names `road`, which travels along a shape itself, or is in a group that does: a track follows no track")
        XCTAssertEqual(message("\n[group.g]\nat = [0, 0]\nmove = { at = 1, along = \"road\" }\n" + track + "in = \"g\"\n"),
                       "`group.g.move.along` names `road`, which travels along a shape itself, or is in a group that does: a track follows no track")
    }
}
