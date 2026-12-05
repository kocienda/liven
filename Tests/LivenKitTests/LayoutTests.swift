import XCTest
@testable import LivenKit

/// The layout a scene gives an editor: every shape and group by its address in the file, where it stands at a time,
/// whether it is drawn, and which key holds its place.
final class LayoutTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func example(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/\(name)")) as? Scene)
    }

    func scene(_ toml: String) throws -> Scene {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-layout-\(UUID().uuidString).toml")
        try toml.write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        return try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
    }

    func assertOutline(_ o: SceneLayout.Outline?, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ tilt: Double, file: StaticString = #filePath, line: UInt = #line) {
        guard let o else { return XCTFail("no outline", file: file, line: line) }
        for (got, want, what) in [(o.x, x, "x"), (o.y, y, "y"), (o.w, w, "w"), (o.h, h, "h"), (o.tilt, tilt, "tilt")] {
            XCTAssertEqual(got, want, accuracy: 1e-9, what, file: file, line: line)
        }
    }

    func testHelloListsItsShapesByAddressWhereTheyStand() throws {
        let layout = try example("hello.toml").layout(at: 2.6)
        XCTAssertEqual(layout.width, 1080)
        XCTAssertEqual(layout.height, 1920)
        XCTAssertEqual(layout.items.map { $0.address?.description }, ["shape[0]", "shape[1]", "shape[2]", "shape[3]", "shape[4]"])
        XCTAssertEqual(layout.items.map(\.kind), [.shape("rect"), .shape("rect"), .shape("rect"), .shape("text"), .shape("symbol")])

        let block = layout.items[0]
        assertOutline(block.outline, 540, 520, 760, 250, -3)
        XCTAssertTrue(block.drawn)
        XCTAssertEqual(block.holders, SceneLayout.Holders(place: .rest, size: .rest, tilt: .rest))
        XCTAssertNil(block.parent)

        // The numeral left with its move at 2.4; the check mark has grown to its size by 2.46.
        XCTAssertNil(layout.items[3].outline)
        XCTAssertFalse(layout.items[3].drawn)
        assertOutline(layout.items[4].outline, 540, 820, 210, 210, 0)
        XCTAssertNotNil(layout.items[4].holders)
        XCTAssertEqual(layout.index(of: "shape[4]"), 4)
    }

    func testAThingUnderWayHasNoHolder() throws {
        let hello = try example("hello.toml")
        // The first block flies from 0.3 − 0.4 s to land at 0.3; the second is not yet in the frame.
        let early = hello.layout(at: 0.1)
        XCTAssertNil(early.items[0].holders)
        XCTAssertFalse(early.isStill(0))
        XCTAssertTrue(early.items[0].drawn)
        XCTAssertNotNil(early.items[0].outline)
        // The check mark appears at 2.1 and grows until 2.1 + 1.2 × 0.3.
        XCTAssertNil(hello.layout(at: 2.3).items[4].holders)
        XCTAssertNotNil(hello.layout(at: 2.5).items[4].holders)
        // On its way out.
        XCTAssertNil(hello.layout(at: 3.7).items[0].holders)
    }

    func testChirpsGroupsComeFirstAndTheCastMembersShapesBelongToItsUse() throws {
        let layout = try example("chirp.toml").layout(at: 2.5)
        XCTAssertEqual(layout.items.count, 3 + 13 + 9)
        XCTAssertEqual(layout.items[0].kind, .group("cable"))
        XCTAssertEqual(layout.items[0].address, "group.cable")
        XCTAssertEqual(layout.items[1].kind, .castMember(group: "phone", castMember: "phone"))
        XCTAssertEqual(layout.items[1].address, "shape[13]")
        XCTAssertEqual(layout.items[2].kind, .group("terminal"))
        XCTAssertEqual(layout.items[2].address, "group.terminal")

        // The scene's own shapes keep their places in the file; the cast member's are its use's.
        XCTAssertEqual(layout.items[3..<16].map { $0.address?.description }, (0..<13).map { "shape[\($0)]" })
        for item in layout.items[16...] {
            XCTAssertNil(item.address)
            XCTAssertEqual(item.parent, 1)
            XCTAssertEqual(item.use, 1)
        }
        XCTAssertEqual(layout.items[3].parent, 0)
        XCTAssertNil(layout.items[3].use)
        XCTAssertNil(layout.items[9].parent)            // the MacBook
        XCTAssertEqual(layout.items[9].kind, .shape("laptop"))
        XCTAssertEqual(layout.items[10].parent, 2)      // the terminal's window

        // The plug, through the cable's group at rest at [1400, 862].
        assertOutline(layout.items[3].outline, 968, 740, 56, 30, 0)
        // The cable's group: the box about its six pieces, from the plug's left to the dock connector's right.
        assertOutline(layout.items[0].outline, 1202.5, 847.5, 525, 245, 0)
        XCTAssertEqual(layout.items[0].holders, SceneLayout.Holders(place: .rest, size: .rest, tilt: .rest))
        // The phone's use: its chrome ring is the box about it all.
        assertOutline(layout.items[1].outline, 1400, 500, 340, 680, 0)
        assertOutline(layout.items[16].outline, 1400, 500, 340, 680, 0)
    }

    func testChirpSaysWhatIsDrawnAndWhatIsMoving() throws {
        let chirp = try example("chirp.toml")
        // At 2.5 the terminal is still growing in (telnet 2.1, for 1.2 × 0.35 s), and its first line has not typed.
        var layout = chirp.layout(at: 2.5)
        XCTAssertNil(layout.items[10].holders)
        XCTAssertTrue(layout.items[10].drawn)
        XCTAssertFalse(layout.items[12].drawn)
        XCTAssertNotNil(layout.items[12].outline)
        XCTAssertTrue(layout.items[2].drawn)

        // At 4.4 the cursor is dark in its first blink: in the frame, not drawn.
        layout = chirp.layout(at: 4.4)
        XCTAssertNotNil(layout.items[15].outline)
        XCTAssertFalse(layout.items[15].drawn)
        XCTAssertNotNil(layout.items[10].holders)

        // The phone is in flight to 0.5: its use has no holder, and its shapes are still only through it.
        layout = chirp.layout(at: 0.3)
        XCTAssertNil(layout.items[1].holders)
        XCTAssertNotNil(layout.items[16].holders)
        XCTAssertFalse(layout.isStill(16))
        XCTAssertTrue(layout.isStill(9))
        // Before the terminal's window appears, nothing of the terminal is drawn, so it has no outline.
        XCTAssertFalse(layout.items[2].drawn)
        XCTAssertNil(layout.items[2].outline)
    }

    func testAMoveHoldsWhatItSetOnceItHasRun() throws {
        let toml = """
        size = [400, 400]
        end = 3

        [[shape]]
        kind = "rect"
        color = "blue"
        at = [100, 100]
        size = [40, 20]

        [[shape.move]]
        at = 1
        to = [200, 200]

        [[shape.move]]
        at = 2
        tilt = 30
        """
        let s = try scene(toml)
        XCTAssertEqual(s.layout(at: 0.5).items[0].holders, SceneLayout.Holders(place: .rest, size: .rest, tilt: .rest))
        XCTAssertNil(s.layout(at: 1.1).items[0].holders)
        let first = SceneLayout.Holder.move(index: 0, address: "shape[0].move[0]")
        XCTAssertEqual(s.layout(at: 1.5).items[0].holders, SceneLayout.Holders(place: first, size: .rest, tilt: first))
        assertOutline(s.layout(at: 1.5).items[0].outline, 200, 200, 40, 20, 0)
        let second = SceneLayout.Holder.move(index: 1, address: "shape[0].move[1]")
        XCTAssertEqual(s.layout(at: 2.5).items[0].holders, SceneLayout.Holders(place: first, size: .rest, tilt: second))

        // The address is the one the file writes the move's keys at.
        let file = try SceneFile(text: toml)
        XCTAssertEqual(file.value(at: "shape[0].move[0].to") as? [Int], [200, 200])
        XCTAssertEqual(file.value(at: "shape[0].move[1].tilt") as? Int, 30)
    }

    func testAOneTableMoveIsAddressedWithoutAnIndex() throws {
        let s = try scene("""
        size = [400, 400]
        end = 2

        [[shape]]
        kind = "rect"
        color = "blue"
        at = [100, 100]
        size = 40
        move = { at = 0.5, size = [80], dur = 0.2 }
        """)
        XCTAssertEqual(s.layout(at: 1).items[0].holders?.size, .move(index: 0, address: "shape[0].move"))
        assertOutline(s.layout(at: 1).items[0].outline, 100, 100, 80, 80, 0)
    }

    func testAGroupsTurnAndScaleReachItsShapesAndItsOutline() throws {
        let s = try scene("""
        size = [400, 400]
        end = 1

        [group.g]
        at = [100, 100]
        tilt = 90
        scale = 2

        [[shape]]
        in = "g"
        kind = "rect"
        color = "blue"
        at = [10, 0]
        size = [4, 2]
        """)
        let layout = s.layout(at: 0)
        XCTAssertEqual(layout.items.map { $0.address?.description }, ["group.g", "shape[0]"])
        assertOutline(layout.items[1].outline, 100, 120, 8, 4, 90)
        assertOutline(layout.items[0].outline, 100, 120, 8, 4, 90)
        XCTAssertTrue(layout.items[0].outline!.contains(x: 101, y: 123))
        XCTAssertFalse(layout.items[0].outline!.contains(x: 104, y: 120))
    }

    func testEveryGroupAboveAShapeIsOutlinedAboutItAndHandsDownWhatItSays() throws {
        let s = try scene("""
        size = [400, 400]
        end = 2

        [group.outer]
        at = [100, 100]
        lock = true

        [group.inner]
        in = "outer"
        at = [50, 0]
        tilt = 90

        [group.hidden]
        in = "outer"
        at = [0, 50]
        hide = true

        [group.empty]
        at = [300, 300]

        [[shape]]
        in = "inner"
        kind = "rect"
        color = "blue"
        at = [10, 0]
        size = [4, 2]

        [[shape]]
        in = "outer"
        kind = "rect"
        color = "blue"
        at = [-20, 0]
        size = [10, 10]
        move = { at = 1, dur = 1, to = [-40, 0], ease = "linear" }

        [[shape]]
        in = "hidden"
        kind = "rect"
        color = "blue"
        at = [0, 0]
        size = [10, 10]
        """)
        let layout = s.layout(at: 0)
        XCTAssertEqual(layout.items.map { $0.address?.description }, ["group.empty", "group.hidden", "group.inner", "group.outer", "shape[0]", "shape[1]", "shape[2]"])
        // The inner group's box is about its one shape, in its own turn; the outer's about both drawn shapes below it,
        // the turned one 2 by 4 as it stands in the frame.
        assertOutline(layout.items[2].outline, 150, 110, 4, 2, 90)
        assertOutline(layout.items[3].outline, 113, 103.5, 76, 17, 0)
        XCTAssertNil(layout.items[1].outline, "nothing of a hidden group is drawn")
        XCTAssertNil(layout.items[0].outline)
        XCTAssertEqual(layout.items.map(\.drawn), [false, false, true, true, true, true, false])
        XCTAssertEqual(layout.items.map(\.hidden), [false, true, false, false, false, false, true])
        XCTAssertEqual(layout.items.map(\.locked), [false, true, true, true, true, true, true])
        // Asked again at the same time it is the layout kept; at another time it is worked out there.
        XCTAssertEqual(s.layout(at: 0).items.map(\.outline?.x), layout.items.map(\.outline?.x))
        assertOutline(s.layout(at: 2).items[3].outline, 103, 103.5, 96, 17, 0)
        assertOutline(s.layout(at: 0).items[3].outline, 113, 103.5, 76, 17, 0)
    }
}
