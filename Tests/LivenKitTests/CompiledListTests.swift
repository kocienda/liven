import XCTest
@testable import LivenKit

/// A `let` that reads a list is kept, and everything that reads it with it: a list is fixed for its scope, as a beat
/// is. Keeping it changes no value, two uses with different lists keep their own, and a member that takes a route as
/// one list costs about what its twin written with point params does.
final class CompiledListTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var fixtures: URL { package.appendingPathComponent("Tests/LivenKitTests/Fixtures/compiled") }
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-compiled-list-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func load(_ url: URL, memory: LoadMemory? = nil) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: url, memory: memory) as? Scene)
    }

    func write(_ text: String, _ path: String) throws {
        try Data(text.utf8).write(to: scratch.appendingPathComponent(path))
    }

    /// Every swept pose of `a` equals `b`'s bit for bit: the six numbers and what the formulas gave.
    func assertSameSweep(_ a: Scene, _ b: Scene, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let (one, other) = (a.sweptPoseView(), b.sweptPoseView())
        XCTAssertFalse(one.isEmpty, name, file: file, line: line)
        XCTAssertEqual(Set(one.keys), Set(other.keys), name, file: file, line: line)
        for (x, p) in one {
            XCTAssertEqual(Self.bits(p), Self.bits(other[x] ?? []), "\(name): \(x)", file: file, line: line)
        }
    }

    /// A thing's swept poses as text, exact.
    static func bits(_ poses: [SweptPose?]) -> [String] {
        poses.map { p in
            guard let p else { return "-" }
            return "\([p.x, p.y, p.w, p.h, p.tilt, p.alpha].map(\.bitPattern)) \(p.framed.sorted { $0.key < $1.key })"
        }
    }

    func testAListLetIsKeepable() throws {
        let program = try Bingo.Program(parsing: """
        let first = item(route, 1)
        let twice = first * 2
        let many = count(route)
        let highest = most(column(rows, 'score'))
        let scores = column(rows, 'score')
        let through = total(scores)
        let copy = item(route, i)
        let moving = item(route, t)
        fn nth(k) = item(route, k)
        let third = nth(2)
        fn of(route) = count(route)
        """, reserved: [], source: nil)
        let names = Set(program.keepable(beats: [], frame: true))
        for kept in ["first", "twice", "many", "highest", "through", "third"] {
            XCTAssertTrue(names.contains(kept), kept)
        }
        XCTAssertFalse(names.contains("copy"), "each copy's own")
        XCTAssertFalse(names.contains("moving"), "the moment's")
        XCTAssertFalse(names.contains("scores"), "a list is no value")
        let order = program.keepable(beats: [], frame: true)
        XCTAssertLessThan(try XCTUnwrap(order.firstIndex(of: "first")), try XCTUnwrap(order.firstIndex(of: "twice")))
        XCTAssertEqual(program.frameKeepable(beats: [], frame: true), ["moving"])
    }

    func testAKeptListLetGivesWhatItsBodyGives() throws {
        let program = try Bingo.Program(parsing: "let first = item(route, 1)\nlet twice = first * 2\nlet far = item(route, 9)\n", reserved: [], source: nil)
        let route = DataList(items: [.point(1, 2), .point(3, 4)])
        var scope = Bingo.Scope(program: program, lists: ["route": route]).keepingLets()
        XCTAssertEqual(scope.kept[Bingo.Symbol("first")], .point(3, 4))
        XCTAssertEqual(scope.kept[Bingo.Symbol("twice")], .point(6, 8))
        XCTAssertNil(scope.kept[Bingo.Symbol("far")], "a read that fails is left to where it is read")
        // Another list is another scope's: what was kept of the first is dropped.
        scope.lists = ["route": DataList(items: [.point(5, 6), .point(7, 8)])]
        XCTAssertTrue(scope.kept.isEmpty)
        XCTAssertEqual(try Bingo.evaluate("= twice", in: scope), try Bingo.evaluate("= [14, 16]", in: scope))
    }

    func testAListsMarkIsItsWholeText() {
        let a = DataList(items: [.point(1, 2), .point(3, 4)])
        XCTAssertEqual(a.mark, DataList(items: [.point(1, 2), .point(3, 4)]).mark)
        XCTAssertNotEqual(a.mark, DataList(items: [.point(1, 2), .point(3, 4.000000000000001)]).mark)
        XCTAssertNotEqual(a.mark, DataList(items: [.point(1, 2)]).mark)
        XCTAssertNotEqual(DataList(items: [.word("a|w1:b")]).mark, DataList(items: [.word("a"), .word("b")]).mark)
        let rows = DataList(fields: ["n", "s"], rows: [["n": .word("x"), "s": .number(1)]])
        XCTAssertNotEqual(rows.mark, DataList(fields: ["s", "n"], rows: [["n": .word("x"), "s": .number(1)]]).mark)
        XCTAssertNotEqual(rows.mark, DataList(fields: ["n", "s"], rows: [["n": .word("x"), "s": .number(2)]]).mark)
    }

    func testListAndPointRoutesSweepTheSame() throws {
        let list = try load(fixtures.appendingPathComponent("list-route.liven"))
        let point = try load(fixtures.appendingPathComponent("point-route.liven"))
        XCTAssertEqual(list.sweptPoseView().count, 60)
        assertSameSweep(list, point, "the list route against the point route")
    }

    func testKeptEqualsWorkedOut() throws {
        let url = fixtures.appendingPathComponent("list-route.liven")
        let kept = try load(url)
        let worked = try FrameKeeping.withheld { try load(url) }
        XCTAssertTrue(kept.keepsFrames)
        XCTAssertFalse(worked.keepsFrames)
        assertSameSweep(kept, worked, "kept against worked out")
    }

    func testUsesWithDifferentListsKeepTheirOwn() throws {
        let scene = try load(fixtures.appendingPathComponent("list-route.liven"))
        let view = scene.sweptPoseView()
        // The uses' beads in the file's order: `one`'s, `two`'s, `three`'s, twenty each.
        let beads = scene.actors.indices.filter { scene.actors[$0].frame["at"] != nil }
        XCTAssertEqual(beads.count, 60)
        func poses(_ use: Int, _ k: Int) throws -> [String] { Self.bits(try XCTUnwrap(view[.shape(beads[use * 20 + k])])) }
        // `one` and `three` move `u` alike and differ in their route's last point alone, which every bead but the
        // first is strung toward.
        XCTAssertEqual(try poses(0, 0).first, try poses(2, 0).first, "the first bead stands at the route's start")
        for k in 1..<20 {
            XCTAssertNotEqual(try poses(0, k), try poses(2, k), "bead \(k)")
        }
        // `one` and `two` share a route and so a kept table, and still move `u` their own way.
        XCTAssertEqual(try poses(0, 10).first, try poses(1, 10).first)
        XCTAssertNotEqual(try poses(0, 10), try poses(1, 10))
    }

    /// The list route's movie with its route taken from the movie's data by name, the last point's x as given.
    func dataMovie(last x: Int) throws -> String {
        let text = try String(contentsOf: fixtures.appendingPathComponent("list-route.liven"), encoding: .utf8)
        let inline = "with = { route = [[0, 0], [40, 10], [80, -10], [120, 20], [160, 0], [200, 15], [240, -5], [300, 60]] }"
        XCTAssertTrue(text.contains(inline))
        let named = text.replacingOccurrences(of: inline, with: "with = { route = \"walk\" }")
            .replacingOccurrences(of: "id = \"one\"\n", with: "id = \"one\"\nwith = { route = \"walk\" }\n")
        return named + "\n[data]\nwalk = [[0, 0], [40, 10], [80, -10], [120, 20], [160, 0], [200, 15], [240, -5], [\(x), 60]]\n"
    }

    func testAWarmLoadAfterAListChangedEqualsCold() throws {
        try FileManager.default.copyItem(at: fixtures.appendingPathComponent("props/route.toml"), to: scratch.appendingPathComponent("props/route.toml"))
        let url = scratch.appendingPathComponent("walk.liven")
        try write(try dataMovie(last: 300), "walk.liven")
        let memory = LoadMemory()
        let before = try load(url, memory: memory)
        try write(try dataMovie(last: 360), "walk.liven")
        let warm = try load(url, memory: memory)
        let cold = try load(url)
        assertSameSweep(warm, cold, "warm against cold")
        try assertSame(warm, cold, "warm against cold", every: 15)
        // The change shows, so a warm load that took the old list's kept table could not pass.
        let (was, now) = (before.sweptPoseView(), cold.sweptPoseView())
        XCTAssertTrue(now.contains { Self.bits($0.value) != Self.bits(was[$0.key] ?? []) }, "the changed point moves the beads")
    }

    func testAListRouteCostsNoMoreThanThreePointRoutes() throws {
        func least(_ name: String) throws -> Double {
            let url = fixtures.appendingPathComponent(name)
            _ = try load(url)
            return try (0..<3).map { _ in try cpuSeconds { try load(url) }.seconds }.min()!
        }
        let (list, point) = (try least("list-route.liven"), try least("point-route.liven"))
        XCTAssertLessThan(list, point * 3, "the list route loads in \(list) s of processor time, the point route in \(point) s")
    }

    func testARefusedListReadKeepsItsWords() throws {
        try write("""
        bingo = \"\"\"
        let far = item(route, 99)
        let twice = far * 2
        \"\"\"

        [params]
        route = [[0, 0], [40, 10], [80, -10]]

        [[shape]]
        kind = "disc"
        color = "blue"
        size = 8
        at = [0, 0]
        frame = { at = "= twice + [t, 0]" }
        """, "props/far.toml")
        try write("size = [400, 400]\nfps = 30\nend = 1\n\n[[shape]]\ncast-member = \"far\"\nat = [100, 100]\n", "far.liven")
        XCTAssertThrowsError(try loadDrawing(scene: scratch.appendingPathComponent("far.liven"))) { error in
            XCTAssertEqual("\(error)", "`cast member far: shape[0].frame.at` is `= twice + [t, 0]`: in `let twice` (the `bingo` block's line 2): in `let far` (the `bingo` block's line 1): `item(list, k)` takes a whole number from 0 to 2, not 99 at offset 22 at offset 12 at offset 2 at t = 0.00 s (frame 0)")
        }
    }
}
