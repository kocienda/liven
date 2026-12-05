import XCTest
@testable import LivenKit

/// A `hide` that is a formula is worked out first, when the movie is read: anything but 0 leaves the thing out of
/// the movie with everything in it, nothing else of it filled or worked out; 0 shows it. A plain `true` is the eye's.
final class HideFormulaTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-hide-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    let head = "size = [400, 400]\nfps = 30\nend = 2\n"

    func scene(_ text: String, props: [String: String] = [:]) throws -> Scene {
        for (name, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(name).toml"))
        }
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ text: String, props: [String: String] = [:]) -> String {
        do {
            _ = try scene(text, props: props)
            XCTFail("not refused")
        } catch { return "\(error)" }
        return ""
    }

    func actor(_ s: Scene, _ name: String) -> Scene.Actor? {
        switch s.named[name] {
        case .shape(let n)?: return s.actors[n]
        default: return nil
        }
    }

    func disc(_ id: String, _ more: String = "") -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"\(id)\"\ncolor = \"blue\"\nsize = 10\nat = [100, 100]\n\(more)\n"
    }

    func testAHideFormulaLeavesAShapeOut() throws {
        let s = try scene(head + disc("shown") + disc("gone", "hide = \"= 1\"\nopacity = \"= 1 / [1, 1]\""))
        XCTAssertNotNil(actor(s, "shown"))
        XCTAssertNil(s.named["gone"])
        XCTAssertEqual(s.actors.filter { $0.kind == "disc" }.count, 1)
        XCTAssertEqual(s.leftOut["gone"], "shape[1].hide")
    }

    func testAZeroHideShows() throws {
        let s = try scene(head + disc("shown", "hide = \"= 0\""))
        let a = try XCTUnwrap(actor(s, "shown"))
        XCTAssertFalse(a.hide)
    }

    func testAHiddenGroupLeavesOutWhatIsInIt() throws {
        let s = try scene(head + """

        [group.outer]
        at = [0, 0]
        hide = "= 2 > 1"

        [group.inner]
        at = [0, 0]
        in = "outer"

        """ + disc("a", "in = \"outer\"") + disc("b", "in = \"inner\"") + disc("c"))
        XCTAssertNil(s.named["outer"])
        XCTAssertNil(s.named["inner"])
        XCTAssertNil(s.named["a"])
        XCTAssertNil(s.named["b"])
        XCTAssertNotNil(actor(s, "c"))
        XCTAssertEqual(s.leftOut["outer"], "group.outer.hide")
    }

    func testAMemberTurnsAPartOffByAParam() throws {
        let member = """
        [params]
        hat = "cap"

        [group.hat]
        joint = [0, -20]
        hide = "= '$hat' == 'none'"

        [[shape]]
        kind = "disc"
        id = "body"
        color = "blue"
        size = 20
        at = [0, 0]

        [[shape]]
        kind = "disc"
        id = "brim"
        color = "red"
        size = 10
        in = "hat"
        at = "= if '$hat' == 'none' then 1 / [1, 1] else [0, -20]"
        """
        let s = try scene(head + """

        [[shape]]
        cast-member = "person"
        id = "bare"
        at = [100, 100]
        with = { hat = "none" }

        [[shape]]
        cast-member = "person"
        id = "capped"
        at = [300, 100]
        """, props: ["person": member])
        XCTAssertNotNil(actor(s, "bare/body"))
        XCTAssertNil(s.named["bare/brim"])
        XCTAssertNil(s.named["bare/hat"])
        XCTAssertNotNil(s.leftOut["bare/hat"])
        XCTAssertNotNil(actor(s, "capped/brim"))
        let centers = s.layout(at: 1).items.filter { $0.kind == .shape("disc") }.compactMap { $0.outline.map { [$0.x, $0.y] } }
        XCTAssertEqual(centers, [[100, 100], [300, 100], [300, 80]])
    }

    func testAShapeInAPartIsLeftOutByThePartsParamsNotItsOwn() throws {
        // The brim names no param, so two uses share its work; whether its part is left out hangs on `$hat` all the
        // same, which the use with the hat on must not take from the use with it off, nor the other way round.
        let member = """
        [params]
        hat = "cap"

        [group.hat]
        joint = [0, -20]
        hide = "= '$hat' == 'none'"

        [[shape]]
        kind = "disc"
        id = "brim"
        color = "red"
        size = 10
        in = "hat"
        at = [0, 0]
        """
        for (first, second) in [("none", "cap"), ("cap", "none")] {
            let s = try scene(head + """

            [[shape]]
            cast-member = "person"
            id = "one"
            at = [100, 100]
            with = { hat = "\(first)" }

            [[shape]]
            cast-member = "person"
            id = "two"
            at = [300, 100]
            with = { hat = "\(second)" }
            """, props: ["person": member])
            let off = first == "none" ? "one" : "two", on = first == "none" ? "two" : "one"
            XCTAssertNil(s.named["\(off)/brim"], "\(first) then \(second)")
            XCTAssertNotNil(s.leftOut["\(off)/hat"], "\(first) then \(second)")
            XCTAssertNotNil(actor(s, "\(on)/brim"), "\(first) then \(second)")
        }
    }

    func testAMoviesGroupInALeftOutPartGoesWithItWithNoFormulaOfItsOwn() throws {
        // The movie writes no formula, so it is read without the Bingo pass; its group in the use's hat goes with
        // the hat all the same, and the disc in that group with it.
        let member = """
        [params]
        hat = "cap"

        [group.hat]
        joint = [0, -20]
        hide = "= '$hat' == 'none'"

        [[shape]]
        kind = "disc"
        id = "body"
        color = "blue"
        size = 20
        at = [0, 0]
        """
        let s = try scene(head + """

        [group.badge]
        at = [0, 0]
        in = "bare/hat"

        [[shape]]
        cast-member = "person"
        id = "bare"
        at = [100, 100]
        with = { hat = "none" }

        """ + disc("pin", "in = \"badge\""), props: ["person": member])
        XCTAssertNotNil(actor(s, "bare/body"))
        XCTAssertNil(s.named["badge"])
        XCTAssertNil(s.named["pin"])
        XCTAssertNotNil(s.leftOut["badge"])
    }

    func testAPlainTrueIsTheEyes() throws {
        let s = try scene(head + disc("ghost", "hide = true"))
        let a = try XCTUnwrap(actor(s, "ghost"))
        XCTAssertTrue(a.hide)
        XCTAssertTrue(s.leftOut.isEmpty)
    }

    func testANameThatReachesALeftOutThingSaysSo() {
        let refused = refusal(head + disc("gone", "hide = \"= 1\"") + disc("clipped", "clip = \"gone\""))
        XCTAssertTrue(refused.contains("left out by its `hide` formula"), refused)
        XCTAssertTrue(refused.contains("shape[0].hide"), refused)
    }

    func testAWordHideIsRefused() {
        let refused = refusal(head + disc("x", "hide = \"= 'yes'\""))
        XCTAssertTrue(refused.contains("a formula's `hide` gives a number, 0 to show the thing and any other to leave it out, not a word"), refused)
        XCTAssertTrue(refused.contains("`shape[0].hide` is `= 'yes'`"), refused)
    }
}
