import ImageIO
import XCTest
@testable import LivenKit

/// States and `go`: pictures of the scene by name, and the made moves a `go` becomes, merged among each thing's own
/// moves by start.
final class StateTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: "size = [400, 300]\nend = 6\n" + text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    private func refused(_ text: String, _ words: String, line: UInt = #line) {
        XCTAssertThrowsError(try loadDrawing(text: "size = [400, 300]\nend = 6\n" + text, at: package.appendingPathComponent("Examples/hello.toml")), line: line) { e in
            XCTAssertTrue("\(e)".contains(words), "\(e)", line: line)
        }
    }

    private func rect(_ id: String, _ keys: String = "") -> String {
        "\n[[shape]]\nkind = \"rect\"\nid = \"\(id)\"\nat = [100, 100]\nsize = [40, 20]\n" + keys
    }

    // MARK: Expansion

    func testAGoMovesOnlyTheThingsWhosePictureDiffersStaggeredGroupsFirst() throws {
        let text = """
        [group.rig]
        at = [200, 150]

        [state.focus]
        rig = { tilt = 10 }
        card = { at = [250, 120] }
        same = { opacity = 1 }

        [[go]]
        to = "focus"
        at = 1
        stagger = 0.1
        """ + rect("card") + rect("same") + rect("plain")
        let s = try scene(text)
        XCTAssertEqual(s.groups[0].moves.map(\.at), [1])
        XCTAssertEqual(s.groups[0].moves[0].state?.state, "focus")
        XCTAssertEqual(s.actors[0].moves.map(\.at), [1.1])
        XCTAssertEqual(s.actors[0].moves[0].stagger, 0)
        XCTAssertNil(s.actors[0].moves[0].address)
        XCTAssertTrue(s.actors[1].moves.isEmpty, "a thing whose picture is the same is not moved")
        XCTAssertTrue(s.actors[2].moves.isEmpty, "a thing no state names is never touched")
        XCTAssertFalse(s.isStill)
    }

    func testGoingToAStateAndBackToRestReturnsEveryValueExactly() throws {
        let text = """
        [state.focus]
        card = { at = [250, 120], size = [80, 30], scale = [2, -1], tilt = 30, skew = [10, 0], opacity = 0.5 }

        [[go]]
        to = "focus"
        at = 1

        [[go]]
        to = "rest"
        at = 3
        """ + rect("card", "tilt = 5\n")
        let s = try scene(text)
        let (mid, _) = try XCTUnwrap(s.pose(s.actors[0], 2.5))
        XCTAssertEqual([mid.x, mid.y, mid.w, mid.h, mid.tilt, mid.sx, mid.sy, mid.skewX, mid.opacity], [250, 120, 80, 30, 30, 2, -1, 10, 0.5])
        let (end, _) = try XCTUnwrap(s.pose(s.actors[0], 5))
        XCTAssertEqual([end.x, end.y, end.w, end.h, end.tilt, end.sx, end.sy, end.skewX, end.opacity], [100, 100, 40, 20, 5, 1, 1, 0, 1])
    }

    func testAWrittenMoveBetweenTwoGosHasTheSecondMoveTheThingEvenWhereItsPictureIsTheSame() throws {
        let text = """
        [state.one]
        card = { at = [250, 120] }
        [state.two]
        card = { at = [250, 120] }

        [[go]]
        to = "one"
        at = 1

        [[go]]
        to = "two"
        at = 3
        """ + rect("card", "move = { at = 2, to = [300, 250], dur = 0.5 }\n")
        let s = try scene(text)
        XCTAssertEqual(s.actors[0].moves.map { $0.state?.state ?? "written" }, ["one", "written", "two"])
        let (end, _) = try XCTUnwrap(s.pose(s.actors[0], 5))
        XCTAssertEqual([end.x, end.y], [250, 120])
    }

    func testAMadeMoveGoesAfterTheLastMoveStartingAtOrBeforeItAndWrittenMovesKeepTheFilesOrder() throws {
        let text = """
        [state.focus]
        card = { at = [50, 60] }

        [[go]]
        to = "focus"
        at = 1
        dur = 0.5
        """ + rect("card", "move = [{ at = 2, to = [300, 250], dur = 0.5 }, { at = 1, to = [200, 200], dur = 0.5 }]\n")
        let s = try scene(text)
        let moves = s.actors[0].moves
        XCTAssertEqual(moves.map(\.at), [2, 1, 1])
        XCTAssertEqual(moves.map { $0.state != nil }, [false, false, true])
        // The frames follow the list: the made move, last, leaves the card where the state has it.
        let (end, _) = try XCTUnwrap(s.pose(s.actors[0], 5))
        XCTAssertEqual([end.x, end.y], [50, 60])
        XCTAssertEqual(s.schedule.items[0].acts.compactMap(\.move), [0, 1], "a written move counts among written moves alone")
    }

    func testAWrittenMorphAfterAGoToAStateWithDPairsFromTheStatesOutline() throws {
        let written = "M 0 0 L 10 0 L 10 10 Z", state = "M 0 0 L 20 0 L 20 20 Z", later = "M 0 0 L 5 0 L 5 5 Z"
        let text = """
        [state.focus]
        p = { d = "\(state)" }

        [[go]]
        to = "focus"
        at = 1

        [[shape]]
        kind = "path"
        id = "p"
        d = "\(written)"
        at = [100, 100]
        size = [40, 40]
        move = { at = 3, d = "\(later)" }
        """
        let s = try scene(text)
        let moves = s.actors[0].moves
        XCTAssertEqual(moves.count, 2)
        let made = try XCTUnwrap(try PathData.paired(PathData(parsing: written), PathData(parsing: state)))
        XCTAssertEqual(moves[0].outline?.from, made.0)
        let after = try PathData.paired(PathData(parsing: state), PathData(parsing: later))
        XCTAssertEqual(moves[1].outline?.from, after.0)
        XCTAssertEqual(moves[1].outline?.to, after.1)
    }

    func testAStateRecolorsAShapeOfACastMembersUseByItsScopedId() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-states-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try "[[shape]]\nkind = \"rect\"\nid = \"screen\"\nat = [0, 0]\nsize = [40, 40]\ncolor = \"ink\"\n".write(to: folder.appendingPathComponent("props/my-badge.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("scene.toml")
        try """
        size = [400, 300]
        end = 3

        [state.lit]
        "my-badge/screen" = { color = "#00ff00" }

        [[go]]
        to = "lit"
        at = 0.5
        dur = 0.5

        [[shape]]
        cast-member = "my-badge"
        id = "my-badge"
        at = [200, 150]
        """.write(to: url, atomically: true, encoding: .utf8)
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let screen = try XCTUnwrap(s.actors.first { !$0.moves.isEmpty })
        let (p, _) = try XCTUnwrap(s.pose(screen, 2))
        XCTAssertEqual(p.tint?.color?.flat.map(Ink.components), [0, 1, 0, 1])
    }

    func testAThingAtNoOpacityAtRestFadesInAcrossTheGo() throws {
        let text = """
        [state.focus]
        card = { opacity = 1 }

        [[go]]
        to = "focus"
        at = 1
        dur = 1
        """ + rect("card", "opacity = 0\n")
        let s = try scene(text)
        XCTAssertEqual(try XCTUnwrap(s.pose(s.actors[0], 0.5)).0.alpha, 0)
        let mid = try XCTUnwrap(s.pose(s.actors[0], 1.5)).0.alpha
        XCTAssertGreaterThan(mid, 0)
        XCTAssertLessThan(mid, 1)
        XCTAssertEqual(try XCTUnwrap(s.pose(s.actors[0], 3)).0.alpha, 1)
    }

    func testAGoThatStartsWhileAnotherMoveRunsIsNotedAndDraws() throws {
        let text = """
        [state.focus]
        card = { at = [50, 60] }

        [[go]]
        to = "focus"
        at = 1.5
        """ + rect("card", "move = { at = 1, to = [300, 250], dur = 1 }\n")
        let s = try scene(text)
        XCTAssertEqual(s.goNotes.count, 1)
        XCTAssertTrue(s.goNotes[0].contains("`card`") && s.goNotes[0].contains("`go[0]`"), s.goNotes[0])
        XCTAssertTrue(s.summary.contains { $0.hasPrefix("note: things a `go` moves") })
        XCTAssertTrue(s.summary.contains { $0.contains("goes to focus 1.50") })
        XCTAssertNoThrow(try s.image(at: 1.7, panels: []))
    }

    func testAWrittenMoveThatStartsWhileAGoRunsIsNotedAsTheOneThatJumps() throws {
        let text = """
        [state.focus]
        card = { at = [50, 60] }

        [[go]]
        to = "focus"
        at = 1
        dur = 1
        """ + rect("card", "move = { at = 1.2, to = [300, 250], dur = 1 }\n")
        let s = try scene(text)
        XCTAssertEqual(s.goNotes.count, 1)
        XCTAssertTrue(s.goNotes[0].contains("its move `shape[0].move` starts at 1.20 while `go[0]` (to `focus`) runs from 1.00 to 2.00"), s.goNotes[0])
    }

    func testAShapesStateScaleIsItsAbsoluteTrueScaleAndAGroupsItsScale() throws {
        let text = """
        [group.rig]
        at = [200, 150]
        scale = 2

        [state.focus]
        rig = { scale = [1, 3] }
        card = { scale = 0.5 }

        [[go]]
        to = "focus"
        at = 0
        dur = 0.5
        """ + rect("card", "move = { at = 0.1, scale = [4, 4], dur = 0.1 }\n")
        let s = try scene(text)
        let (g, _) = try XCTUnwrap(s.pose(s.groups[0], 2))
        XCTAssertEqual([g.w, g.h], [1, 3])
        let (c, _) = try XCTUnwrap(s.pose(s.actors[0], 2))
        XCTAssertEqual([c.sx, c.sy], [2, 2], "the written stretch after the go multiplies the state's true scale")
    }

    // MARK: Pictures

    private func png(_ text: String, picture: String? = nil, at t: Double) throws -> Data {
        let d = try loadDrawing(text: "size = [400, 300]\nend = 6\n" + text, at: package.appendingPathComponent("Examples/hello.toml"), picture: picture)
        let image = try d.image(at: t, panels: [])
        let data = NSMutableData()
        let dest = try XCTUnwrap(CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
        return data as Data
    }

    func testAStatesPictureIsTheFrameAfterAGoToItHasFinished() throws {
        let states = """
        [state.focus]
        card = { at = [250, 120], size = [80, 30], tilt = 20, skew = [10, 0], opacity = 0.5, color = "#00ff00" }
        rig = { scale = [1.5, 0.5], tilt = -10 }

        [group.rig]
        at = [100, 200]
        """ + rect("card") + rect("chip", "in = \"rig\"\n")
        let gone = try png(states + "\n[[go]]\nto = \"focus\"\nat = 0.5\ndur = 0.5\n", at: 3)
        XCTAssertEqual(try png(states, picture: "focus", at: 0), gone)
        XCTAssertNotEqual(try png(states, picture: "rest", at: 0), gone)
    }

    func testRestIsTheSceneWithItsActsTakenAway() throws {
        let still = rect("card") + rect("chip", "opacity = 0.5\n")
        let acting = rect("card", "fly = { land = 1, from = [-300, 0] }\nmove = { at = 2, to = [300, 200] }\n") + rect("chip", "opacity = 0.5\nexit = { at = 1, by = [0, 400] }\n")
        XCTAssertEqual(try png(acting, picture: "rest", at: 0), try png(still, at: 0))
    }

    func testAPictureNamingNoStateListsTheStates() {
        XCTAssertThrowsError(try png("[state.focus]\ncard = { opacity = 0.5 }\n" + rect("card"), picture: "blur", at: 0)) { e in
            XCTAssertTrue("\(e)".contains("no state `blur` to draw (there are: focus, rest)"), "\(e)")
        }
    }

    func testTheWorkedExampleHasTheMadeMovesTheReferenceSays() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/states.toml")) as? Scene)
        func made(_ n: Int) -> [String] { s.actors[n].moves.compactMap { $0.state.map { "\($0.state) \($0.go)" } } }
        XCTAssertTrue(made(0).isEmpty, "the title is in no state")
        XCTAssertEqual(made(1), ["focus 0", "done 1", "rest 2"])
        XCTAssertEqual(made(2), ["focus 0", "done 1", "rest 2"])
        XCTAssertEqual(made(4), ["done 1", "rest 2"], "the caption is the same in `focus` as at rest")
        for (m, at) in zip(s.actors[2].moves, [0.66, 2, 3.66]) { XCTAssertEqual(m.at, at, accuracy: 1e-9) }
        XCTAssertEqual(s.goes.map(\.state), ["focus", "done", "rest"])
        XCTAssertNoThrow(try loadDrawing(scene: package.appendingPathComponent("Examples/states.toml"), picture: "done"))
    }

    // MARK: Refusals

    func testEveryStateRefusal() {
        refused("[state.rest]\n" + "card = { at = [1, 1] }\n" + rect("card"), "`rest` is the movie as written")
        refused("[state.\"fo-cus\"]\ncard = { at = [1, 1] }\n" + rect("card"), "a state's name is letters, digits and `_`")
        refused("[state.focus]\nnobody = { at = [1, 1] }\n" + rect("card"), "names `nobody`, which is no shape's `id` and no group's name (there are: card)")
        refused("[state.focus]\ncard = { radius = 4 }\n" + rect("card"), "`state.focus.card.radius`: a state changes what a move can")
        refused("[group.rig]\nat = [0, 0]\n[state.focus]\nrig = { color = \"ink\" }\n", "a group draws nothing; give `color` to the shapes in it")
        refused("[group.rig]\nat = [0, 0]\n[state.focus]\nrig = { size = [1, 1] }\n", "a group takes no `size`")
        refused("[state.focus]\ncard = { d = \"M 0 0 L 1 1\" }\n" + rect("card"), "only a `path` has an outline to morph; this is a `rect`")
        refused("[state.focus]\ncard = { scale = -1 }\n" + rect("card"), "a flip is two numbers")
        refused("[state.focus]\ncard = { opacity = 2 }\n" + rect("card"), "is from 0 (not there) to 1")
        refused("[state.focus]\ncard = { skew = [95, 0] }\n" + rect("card"), "each between -90 and 90")
        refused("[state.focus]\ncard = { stroke = \"ink\" }\n" + "\n[[shape]]\nkind = \"pill\"\nid = \"card\"\nword = \"hi\"\nat = [1, 1]\nsize = [40, 20]\n", "a `pill` has no stroke")
        refused("[state.focus]\ncard = { at = [1, 1] }\n[[go]]\nat = 1\n" + rect("card"), "`go[0]` needs `to`, the state it goes to (there are: focus, rest)")
        refused("[state.focus]\ncard = { at = [1, 1] }\n[[go]]\nto = \"blur\"\nat = 1\n" + rect("card"), "`go[0].to` names `blur`, which is no state (there are: focus, rest)")
        refused("[state.focus]\ncard = { at = [1, 1] }\n[[go]]\nto = \"focus\"\nat = 1\ndur = 0\n" + rect("card"), "`go[0].dur` is more than 0")
        refused("[state.focus]\ncard = { at = [1, 1] }\n[[go]]\nto = \"focus\"\nat = 1\nstagger = -1\n" + rect("card"), "`go[0].stagger` is 0 or more")
        refused("[state.focus]\ncard = { at = [1, 1] }\n[[go]]\nto = \"focus\"\n" + rect("card"), "`go[0].at` is missing")
        refused("""
        [state.focus]
        p = { d = "M 0 0 L 1 0 Z M 2 2 L 3 3 Z" }
        [[go]]
        to = "focus"
        at = 1
        [[shape]]
        kind = "path"
        id = "p"
        d = "M 0 0 L 10 0 L 10 10 Z"
        at = [1, 1]
        size = [10, 10]
        """, "`state.focus.p.d` has 2 subpaths, and the outline it morphs from has 1")
    }

    func testAMorphThatNoLongerPairsAfterAMadeMoveIsRefusedAtItsOwnKey() {
        refused("""
        [state.focus]
        p = { d = "M 0 0 L 1 0 Z M 2 2 L 3 3 Z" }
        [[go]]
        to = "focus"
        at = 1
        [[shape]]
        kind = "path"
        id = "p"
        d = "M 0 0 L 10 0 Z M 1 1 L 2 2 Z"
        at = [1, 1]
        size = [10, 10]
        move = { at = 3, d = "M 0 0 L 10 0 L 10 10 Z" }
        """, "`shape[0].move.d` has 1 subpath, and the outline it morphs from has 2")
    }
}
