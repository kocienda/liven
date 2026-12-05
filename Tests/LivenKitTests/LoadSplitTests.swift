import XCTest
@testable import LivenKit

/// A movie's load split across the cores gives what one core gives: the cast member uses expanded on many workers
/// and merged in order make the same drawing, read the same sources in the same order and refuse a broken movie with
/// the same words.
final class LoadSplitTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-split-\(UUID().uuidString)")
        for folder in ["props", "behaviors", "bingo"] {
            try FileManager.default.createDirectory(at: scratch.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, _ path: String) throws {
        try Data(text.utf8).write(to: scratch.appendingPathComponent(path))
    }

    /// The movie at `url` loaded with one worker, and with eight splitting whatever there is to split.
    func both(_ url: URL) throws -> (one: Scene, many: Scene) {
        let one = try Cores.splitting(workers: 1) { try loadDrawing(scene: url) }
        let many = try Cores.splitting(workers: 8, ignoringFloors: true) { try loadDrawing(scene: url) }
        return (try XCTUnwrap(one as? Scene), try XCTUnwrap(many as? Scene))
    }

    /// The refusal of the movie at `url` with one worker and with eight, which must be the same.
    func refusals(_ url: URL, line: UInt = #line) -> (one: String, many: String) {
        func refusal(_ workers: Int) -> String {
            do {
                _ = try Cores.splitting(workers: workers, ignoringFloors: true) { try loadDrawing(scene: url) }
                XCTFail("not refused", line: line)
                return ""
            } catch {
                return "\(error)"
            }
        }
        return (refusal(1), refusal(8))
    }

    func assertSame(_ one: Scene, _ many: Scene, _ name: String, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(one.env.sources, many.env.sources, "\(name): sources", file: file, line: line)
        XCTAssertEqual(one.rigNotes, many.rigNotes, "\(name): rig notes", file: file, line: line)
        XCTAssertEqual(one.namingNotes, many.namingNotes, "\(name): naming notes", file: file, line: line)
        XCTAssertEqual(one.frames, many.frames, "\(name): frames", file: file, line: line)
        let fps = one.env.fps
        for f in stride(from: 0, to: one.frames, by: 12) {
            let t = Double(f) / fps
            let a = one.layout(at: t), b = many.layout(at: t)
            XCTAssertEqual(a.items.count, b.items.count, "\(name): frame \(f)", file: file, line: line)
            for (x, y) in zip(a.items, b.items) {
                XCTAssertEqual(x.address, y.address, "\(name): frame \(f)", file: file, line: line)
                XCTAssertEqual(x.outline, y.outline, "\(name): frame \(f)", file: file, line: line)
                XCTAssertEqual(x.drawn, y.drawn, "\(name): frame \(f)", file: file, line: line)
            }
            let ia = try XCTUnwrap(one.image(at: t, panels: []).dataProvider?.data) as Data
            let ib = try XCTUnwrap(many.image(at: t, panels: []).dataProvider?.data) as Data
            XCTAssertEqual(ia, ib, "\(name): frame \(f)", file: file, line: line)
        }
    }

    func testEveryExampleLoadsTheSameWithOneWorkerAndMany() throws {
        for name in ChangeSpanTests.sweep {
            let (one, many) = try both(package.appendingPathComponent("Examples").appendingPathComponent(name))
            try assertSame(one, many, name)
        }
    }

    func testManyUsesWithTheirOwnParams() throws {
        try write("""
        bingo = \"\"\"
        let side = $reach * 2
        fn tint(k) = if '$way' == 'up' then k else k + 10
        \"\"\"

        [params]
        reach = 10
        way = "side"
        color = "red"

        [[shape]]
        kind = "rect"
        color = "$color"
        shadow = false
        at = [0, "= tint(0)"]
        size = ["= side", "= side"]

        [[shape]]
        kind = "disc"
        color = "blue"
        size = "= side / 2"
        at = ["= side", 0]
        """, "props/tile.toml")
        let colors = ["red", "blue", "green", "orange"]
        var movie = "size = [800, 800]\nfps = 10\nend = 2\n"
        for k in 0..<40 {
            movie += "\n[[shape]]\ncast-member = \"tile\"\nat = [\(20 + (k % 8) * 90), \(20 + (k / 8) * 90)]\n"
            movie += "with = { reach = \(5 + k % 5), way = \"\(k % 3 == 0 ? "up" : "side")\", color = \"\(colors[k % 4])\" }\n"
        }
        try write(movie, "tiles.liven")
        let (one, many) = try both(scratch.appendingPathComponent("tiles.liven"))
        try assertSame(one, many, "tiles")
        XCTAssertEqual(one.actors.count, 80)
    }

    func testPartsLeftOutByTheirParamsAreTheSame() throws {
        // Each use's hat is on or off by its own param, and the brim in it names no param, so the uses on eight
        // workers share its work through the memos while each keeps its own hat.
        try write("""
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
        at = [0, 0]
        """, "props/person.toml")
        var movie = "size = [800, 800]\nfps = 10\nend = 1\n"
        for k in 0..<24 {
            movie += "\n[[shape]]\ncast-member = \"person\"\nid = \"p\(k)\"\nat = [\(40 + (k % 6) * 120), \(60 + (k / 6) * 160)]\n"
            movie += "with = { hat = \"\(k % 3 == 0 ? "none" : "cap")\" }\n"
        }
        try write(movie, "people.liven")
        let (one, many) = try both(scratch.appendingPathComponent("people.liven"))
        try assertSame(one, many, "people")
        XCTAssertEqual(one.leftOut, many.leftOut)
        XCTAssertEqual(Set(one.leftOut.keys), Set((0..<24).filter { $0 % 3 == 0 }.flatMap { ["p\($0)/hat", "p\($0)/brim"] }))
    }

    func testSourcesKeepTheirOrder() throws {
        try write("summary = \"Moves five to the right.\"\n[frame]\nat = \"= pose + [5, 0]\"\n", "behaviors/nudge.toml")
        try write("summary = \"Moves five down.\"\n[frame]\nat = \"= pose + [0, 5]\"\n", "behaviors/drop.toml")
        try write("let lift = 3\n", "bingo/house.bingo")
        try write("[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = 20\nat = [0, 0]\nbehave = \"nudge\"\n", "props/left.toml")
        try write("[group.arm]\njoint = [0, 0]\nbehave = \"drop\"\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 20\nat = [\"= lift\", 0]\nin = \"arm\"\n", "props/right.toml")
        var movie = "size = [800, 800]\nfps = 10\nend = 1\n"
        for k in 0..<12 {
            movie += "\n[[shape]]\ncast-member = \"\(k % 2 == 0 ? "left" : "right")\"\nat = [\(30 + k * 60), 400]\n"
        }
        try write(movie, "sources.liven")
        let (one, many) = try both(scratch.appendingPathComponent("sources.liven"))
        try assertSame(one, many, "sources")
        let names = one.env.sources.map(\.lastPathComponent)
        for file in ["nudge.toml", "drop.toml", "house.bingo", "left.toml", "right.toml"] {
            XCTAssertEqual(names.filter { $0 == file }.count, 1, "\(file) in \(names)")
        }
    }

    func testRefusalsAreTheSame() throws {
        try write("[params]\nreach = 10\n\n[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = \"$reach\"\nat = [0, 0]\n", "props/dot.toml")
        try write("[group.arm]\njoint = [0, 0]\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 20\nat = [0, 0]\nin = \"arm\"\n", "props/armed.toml")
        try write("bingo = \"\"\"\nlet side = $reach + $missing\n\"\"\"\n[params]\nreach = 10\n\n[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = \"= side\"\nat = [0, 0]\n", "props/owned.toml")
        try write("bingo = \"\"\"\nlet side = $reach * 2\n\"\"\"\n[params]\nreach = 10\n\n[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = \"= side\"\nat = [0, 0]\n", "props/own.toml")
        try write("bingo = \"\"\"\nlet side = 20\n\"\"\"\n\n[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = \"= side\"\nat = [0, 0]\n", "props/block.toml")
        try write("summary = \"Moves five to the right.\"\n[frame]\nat = \"= pose + [5, 0]\"\n", "behaviors/nudge.toml")
        try write("[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = 20\nat = [0, 0]\nbehave = \"nudge\"\n", "props/nudged.toml")
        let head = "size = [800, 800]\nfps = 10\nend = 1\n"
        func use(_ member: String, _ keys: String = "") -> String { "\n[[shape]]\ncast-member = \"\(member)\"\nat = [100, 100]\n\(keys)\n" }
        func movie(_ uses: [String], _ name: String) throws -> URL {
            try write(head + uses.joined(), "\(name).liven")
            return scratch.appendingPathComponent("\(name).liven")
        }
        func assertSameRefusal(_ url: URL, saying said: String, line: UInt = #line) {
            let (one, many) = refusals(url)
            XCTAssertTrue(one.contains(said), "\(url.lastPathComponent): \(one)", line: line)
            XCTAssertEqual(one, many, url.lastPathComponent, line: line)
        }
        assertSameRefusal(try movie((0..<10).map { $0 == 4 ? use("gone") : use("dot") }, "missing"), saying: "no cast member `gone`")
        assertSameRefusal(try movie((0..<10).map { k in
            k == 1 ? use("dot", "id = \"twin\"") : k == 2 ? use("dot", "id = \"twin\"\nwith = { rech = 3 }") : use("dot")
        }, "with"), saying: "is not a param of the cast member `dot`")
        assertSameRefusal(try movie((0..<10).map { $0 == 6 ? use("armed", "id = \"armed#1/arm\"") : use("armed") }, "part"),
                          saying: "`armed#1/arm` is already a group's name")
        assertSameRefusal(try movie((0..<10).map { _ in use("owned") }, "owned"), saying: "`$missing`")
        // A broken shared file: read first by a member with its own block, by one whose block is the member's, or
        // through a shape's `behave`.
        try write("let = \n", "bingo/broken.bingo")
        assertSameRefusal(try movie((0..<10).map { $0 % 2 == 0 ? use("own") : use("block") }, "shared-own"), saying: "broken.bingo")
        assertSameRefusal(try movie((0..<10).map { $0 % 2 == 0 ? use("block") : use("own") }, "shared-block"), saying: "broken.bingo")
        assertSameRefusal(try movie((0..<10).map { $0 == 3 ? use("nudged") : use("dot") }, "shared-behave"), saying: "broken.bingo")
    }

    func testSweptPosesAreTheSame() throws {
        let ladder = try FrameKeepingTests.writeLadder(into: scratch)
        let readers = scratch.appendingPathComponent("readers.liven")
        try Data(FrameKeepingTests.readersMovie.utf8).write(to: readers)
        for (name, url) in ["nudge.liven", "ride.liven", "frame-keys.liven", "behaviors.liven"].map({ ($0, package.appendingPathComponent("Examples").appendingPathComponent($0)) })
            + [("a member whose time-reading lets are kept for a moment", ladder), ("many readers of a few things", readers)] {
            let (one, many) = try both(url)
            let (ones, manys) = (one.sweptPoseView(), many.sweptPoseView())
            XCTAssertFalse(ones.isEmpty, name)
            XCTAssertEqual(Set(ones.keys), Set(manys.keys), name)
            for (x, a) in ones {
                let b = manys[x] ?? []
                XCTAssertEqual(a.count, b.count, "\(name): \(x)")
                for (k, (p, q)) in zip(a, b).enumerated() {
                    XCTAssertEqual(p.map { [$0.x, $0.y, $0.w, $0.h, $0.tilt, $0.alpha] }, q.map { [$0.x, $0.y, $0.w, $0.h, $0.tilt, $0.alpha] },
                                   "\(name): \(x) at frame \(k)")
                    XCTAssertEqual(p.map { "\($0.framed.sorted { $0.key < $1.key })" }, q.map { "\($0.framed.sorted { $0.key < $1.key })" },
                                   "\(name): \(x) at frame \(k)")
                }
            }
        }
    }

    func testALateFormulaFailureNamesTheSameFrame() throws {
        var movie = "size = [800, 800]\nfps = 10\nend = 6\n"
        for k in 0..<12 {
            movie += "\n[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = 20\nat = [\(30 + k * 60), 400]\n"
            movie += k == 7 ? "frame.at = \"= if t > 3 then item('nolist', 0) else pose\"\n" : "frame.at = \"= pose + [0, t]\"\n"
        }
        try write(movie, "late.liven")
        let (one, many) = refusals(scratch.appendingPathComponent("late.liven"))
        XCTAssertTrue(one.contains("(frame 31)"), one)
        XCTAssertEqual(one, many)
    }
}
