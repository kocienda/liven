import CoreGraphics
import LivenAppCore
import LivenKit
import XCTest

/// Selecting on the canvas, over `Examples/chirp.toml` at 3 s, when everything in it stands still and is drawn:
/// the cable is a group, the terminal a group placed on the MacBook, the phone a cast member's use.
final class SelectionTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func chirp(_ text: String? = nil) throws -> SceneLayout {
        let url = package.appendingPathComponent("Examples/chirp.toml")
        let drawing = try text.map { try loadDrawing(text: $0, at: url) } ?? loadDrawing(scene: url)
        return try XCTUnwrap(drawing as? Scene).layout(at: 3)
    }

    // Points of the frame on one thing each.
    let alongTheDesk = (x: 1230.0, y: 962.0)     // the cable's piece along the desk, shape[3]
    let downToTheDesk = (x: 1060.0, y: 851.0)    // the cable's piece down to the desk, shape[2]
    let macEdge = (x: 200.0, y: 780.0)           // the MacBook, left of the terminal
    let phone = (x: 1400.0, y: 300.0)            // the phone's face
    let empty = (x: 60.0, y: 60.0)

    func testAClickSelectsTheOutermostGroupAndADoubleClickGoesIn() throws {
        let layout = try chirp()
        var s = Selection()
        s.click(x: alongTheDesk.x, y: alongTheDesk.y, shift: false, in: layout)
        XCTAssertEqual(s, Selection(["group.cable"]))
        s.doubleClick(x: alongTheDesk.x, y: alongTheDesk.y, in: layout)
        XCTAssertEqual(s, Selection(["shape[3]"], scope: "group.cable"))
        // Inside the group a click chooses among its children.
        s.click(x: downToTheDesk.x, y: downToTheDesk.y, shift: false, in: layout)
        XCTAssertEqual(s, Selection(["shape[2]"], scope: "group.cable"))
        // A click on something outside it leaves it.
        s.click(x: macEdge.x, y: macEdge.y, shift: false, in: layout)
        XCTAssertEqual(s, Selection(["shape[6]"]))
    }

    func testACastMembersUseIsOneThingAndCannotBeEntered() throws {
        let layout = try chirp()
        var s = Selection()
        s.click(x: phone.x, y: phone.y, shift: false, in: layout)
        XCTAssertEqual(s, Selection(["shape[13]"]))
        s.doubleClick(x: phone.x, y: phone.y, in: layout)
        XCTAssertEqual(s, Selection(["shape[13]"]))
    }

    func testAGroupPlacedOnAShapeSelectsOverIt() throws {
        let layout = try chirp()
        let window = try XCTUnwrap(layout.items[layout.index(of: "shape[7]")!].outline)
        var s = Selection()
        s.click(x: window.x, y: window.y, shift: false, in: layout)
        XCTAssertEqual(s, Selection(["group.terminal"]))
        s.doubleClick(x: window.x, y: window.y - 30, in: layout)
        XCTAssertEqual(s.scope, "group.terminal")
        XCTAssertEqual(s.addresses, ["shape[8]"])       // the dark page, over the window
    }

    /// Where a `frame.z` reorders the frame, a click takes the shape drawn on top at the playhead: the red disc in
    /// front before 1 s, the blue one after.
    func testAClickTakesTheShapeOnTopInTheFrame() throws {
        func disc(_ color: String, _ more: String) -> String {
            "\n[[shape]]\nkind = \"disc\"\ncolor = \"\(color)\"\nsize = 100\nat = [200, 200]\nshadow = false\n\(more)\n"
        }
        let text = "size = [400, 400]\nfps = 30\nend = 2\n" + disc("#ff0000", "frame = { z = \"= if t < 1 then 1 else -1\" }") + disc("#0000ff", "")
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/chirp.toml")) as? Scene)
        let red = try XCTUnwrap(scene.layout(at: 0.5).index(of: "shape[0]"))
        let blue = try XCTUnwrap(scene.layout(at: 0.5).index(of: "shape[1]"))
        XCTAssertEqual(Selection.topmost(x: 200, y: 200, in: scene.layout(at: 0.5)), red)
        XCTAssertEqual(Selection.topmost(x: 200, y: 200, in: scene.layout(at: 1.5)), blue)
        var s = Selection()
        s.click(x: 200, y: 200, shift: false, in: scene.layout(at: 0.5))
        XCTAssertEqual(s, Selection(["shape[0]"]))
    }

    func testShiftAddsAndTakesAwayAndAnEmptyClickClears() throws {
        let layout = try chirp()
        var s = Selection()
        s.click(x: alongTheDesk.x, y: alongTheDesk.y, shift: false, in: layout)
        s.click(x: macEdge.x, y: macEdge.y, shift: true, in: layout)
        XCTAssertEqual(s, Selection(["group.cable", "shape[6]"]))
        s.click(x: alongTheDesk.x, y: alongTheDesk.y, shift: true, in: layout)
        XCTAssertEqual(s, Selection(["shape[6]"]))
        s.click(x: empty.x, y: empty.y, shift: true, in: layout)
        XCTAssertEqual(s, Selection(["shape[6]"]))
        s.click(x: empty.x, y: empty.y, shift: false, in: layout)
        XCTAssertEqual(s, Selection())
    }

    func testEscapeStepsOutALevelAndThenClears() throws {
        let layout = try chirp()
        var s = Selection()
        s.doubleClick(x: alongTheDesk.x, y: alongTheDesk.y, in: layout)
        s.doubleClick(x: alongTheDesk.x, y: alongTheDesk.y, in: layout)
        XCTAssertEqual(s, Selection(["shape[3]"], scope: "group.cable"))
        s.escape(in: layout)
        XCTAssertEqual(s, Selection(["group.cable"]))
        s.escape(in: layout)
        XCTAssertEqual(s, Selection())
    }

    func testARectangleSelectsWhatItTouchesAtItsLevel() throws {
        let layout = try chirp()
        var s = Selection()
        s.select(in: CGRect(x: 100, y: 700, width: 60, height: 60), shift: false, in: layout)
        XCTAssertEqual(s, Selection(["shape[6]"]))
        s.select(in: CGRect(x: 0, y: 0, width: 1920, height: 1080), shift: false, in: layout)
        XCTAssertEqual(Set(s.addresses), ["group.cable", "group.terminal", "shape[6]", "shape[13]"])
        // Inside a group, its children only.
        s.doubleClick(x: alongTheDesk.x, y: alongTheDesk.y, in: layout)
        s.select(in: CGRect(x: 1000, y: 830, width: 300, height: 200), shift: false, in: layout)
        XCTAssertEqual(Set(s.addresses), ["shape[2]", "shape[3]"])
        XCTAssertEqual(s.scope, "group.cable")
    }

    func testSelectAllTakesEverythingAtItsLevel() throws {
        let layout = try chirp()
        var s = Selection()
        s.selectAll(in: layout)
        XCTAssertEqual(Set(s.addresses), ["group.cable", "group.terminal", "shape[6]", "shape[13]"])
        XCTAssertNil(s.scope)
        // Inside a group, its children only.
        s.doubleClick(x: alongTheDesk.x, y: alongTheDesk.y, in: layout)
        s.selectAll(in: layout)
        XCTAssertEqual(s.scope, "group.cable")
        XCTAssertTrue(Set(s.addresses).isSuperset(of: ["shape[2]", "shape[3]"]))
        XCTAssertFalse(s.addresses.contains("shape[6]"))
    }

    func testOnlyWhatIsDrawnIsHit() throws {
        // At 0.2 s nothing of the terminal is drawn yet, so the MacBook's screen is what a click there takes.
        let url = package.appendingPathComponent("Examples/chirp.toml")
        let layout = try XCTUnwrap(try loadDrawing(scene: url) as? Scene).layout(at: 0.2)
        var s = Selection()
        s.click(x: 560, y: 470, shift: false, in: layout)
        XCTAssertEqual(s, Selection(["shape[6]"]))
    }

    func testASelectionIsResolvedAgainstTheNextLayout() throws {
        var file = try SceneFile(contentsOf: package.appendingPathComponent("Examples/chirp.toml"))
        var s = Selection(["shape[13]", "shape[6]"])
        try file.delete(at: "shape[13]")
        s.resolve(in: try chirp(file.text))
        XCTAssertEqual(s, Selection(["shape[6]"]))

        var inside = Selection(["shape[3]"], scope: "group.cable")
        let noCable = file.text
            .replacingOccurrences(of: "[group.cable]\nat = [1400, 862]\nfly = { land = \"plug\", from = [0, 420], flight = 0.5 }\n", with: "")
            .replacingOccurrences(of: "in = \"cable\"\n", with: "")
        XCTAssertFalse(noCable.contains("group.cable"))
        inside.resolve(in: try chirp(noCable))
        XCTAssertEqual(inside, Selection(["shape[3]"]))
    }
}
