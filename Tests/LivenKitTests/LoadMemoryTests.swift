import XCTest
@testable import LivenKit

/// A load handed the memory of the load before it draws exactly what a load with none draws, after an edit and after a
/// change to anything its kept work reads; the memory holds one load's work, and a load that throws leaves it as it was.
///
/// What one load keeps for the next is keyed by the load's context, every read of the movie's context an entry's kept
/// work makes: two loads that differ in any of them have unequal contexts, and two that differ in none have equal ones.
final class LoadMemoryTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    /// The movie at `url` loaded cold with a fresh memory, then edited as `liven timing --load` edits it and loaded
    /// warm with that memory and cold with none: the warm load and the cold one, and the memory.
    func warmAndCold(_ url: URL) throws -> (warm: Scene, cold: Scene, memory: LoadMemory) {
        let memory = LoadMemory()
        let text = try String(contentsOf: url, encoding: .utf8)
        _ = try loadDrawing(text: text, at: url, memory: memory)
        let edited = try LoadReading.edit(text).text
        let warm = try XCTUnwrap(try loadDrawing(text: edited, at: url, memory: memory) as? Scene)
        let cold = try XCTUnwrap(try loadDrawing(text: edited, at: url) as? Scene)
        return (warm, cold, memory)
    }

    func testEveryExampleWarmEqualsCold() throws {
        for name in ChangeSpanTests.sweep {
            let (warm, cold, _) = try warmAndCold(package.appendingPathComponent("Examples").appendingPathComponent(name))
            try assertSame(warm, cold, name)
        }
    }

    func testTargetWarmEqualsCold() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["LIVEN_TARGET_TESTS"] == "1", "the target movie is loaded three times; set LIVEN_TARGET_TESTS=1")
        let (warm, cold, memory) = try warmAndCold(package.appendingPathComponent("spikes/target-frames/individual.liven"))
        XCTAssertGreaterThan(memory.carried, 0)
        try assertSame(warm, cold, "individual", every: 30)
    }

    /// A member that reads a shared `let`, puts a behavior on its shape and enters by a move of the movie's folder.
    func writeMember() throws {
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("moves"), withIntermediateDirectories: true)
        try write("""
        bingo = \"\"\"
        let wide = lift * 2
        \"\"\"

        [params]
        size = 20

        [[shape]]
        kind = "disc"
        color = "red"
        size = "$size"
        at = ["= wide", 0]
        behave = "drift"
        enter = "rise"
        """, "props/dot.toml")
        try write("""
        role = "enter"
        summary = "Rises."
        dur = 0.5
        ease = "out-quad"

        [acts]
        appear = { at = "$at", dur = "$dur", scale = 1, ease = "$ease" }
        """, "moves/rise.toml")
        var movie = "size = [600, 400]\nfps = 10\nend = 2\n"
        for k in 0..<6 {
            movie += "\n[[shape]]\ncast-member = \"dot\"\nat = [\(50 + k * 90), 200]\nwith = { size = \(10 + k % 3 * 5) }\n"
        }
        try write(movie, "dots.liven")
    }

    func testWarmEqualsColdAfterEachContextChange() throws {
        let changes: [(String, String, String)] = [
            ("the member", "props/dot.toml", "[params]\nsize = 30\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nsize = [\"$size\", \"$size\"]\nat = [0, 0]\n"),
            ("a behavior", "behaviors/drift.toml", "summary = \"drifts down\"\n[frame]\nat = \"= [pose[0], pose[1] + 9]\"\n"),
            ("a shared Bingo file", "bingo/shared.bingo", "let lift = 11\n"),
            ("a move", "moves/rise.toml", "role = \"enter\"\nsummary = \"Rises slowly.\"\ndur = 1.5\nease = \"out-quad\"\n\n[acts]\nappear = { at = \"$at\", dur = \"$dur\", scale = 1, ease = \"$ease\" }\n"),
        ]
        for (what, path, text) in changes {
            try tearDownWithError()
            try setUpWithError()
            try writeMember()
            let url = scratch.appendingPathComponent("dots.liven")
            let memory = LoadMemory()
            let before = try XCTUnwrap(try loadDrawing(scene: url, memory: memory) as? Scene)
            try write(text, path)
            let warm = try XCTUnwrap(try loadDrawing(scene: url, memory: memory) as? Scene)
            let cold = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
            try assertSame(warm, cold, what, every: 3)
            // The change shows, so a warm load that kept the old work could not pass.
            let moved = try stride(from: 0, to: cold.frames, by: 3).contains { f in
                let t = Double(f) / cold.env.fps
                return try XCTUnwrap(before.image(at: t, panels: []).dataProvider?.data) as Data != XCTUnwrap(cold.image(at: t, panels: []).dataProvider?.data) as Data
            }
            XCTAssertTrue(moved, "\(what): the change draws a different movie")
        }
    }

    func testMemoryHoldsOnlyTheLastLoad() throws {
        try writeMember()
        let a = package.appendingPathComponent("Examples/fireworks.liven"), b = scratch.appendingPathComponent("dots.liven")
        let memory = LoadMemory()
        _ = try loadDrawing(scene: a, memory: memory)
        _ = try loadDrawing(scene: b, memory: memory)
        let alone = LoadMemory()
        _ = try loadDrawing(scene: b, memory: alone)
        XCTAssertGreaterThan(alone.count, 0)
        XCTAssertEqual(memory.count, alone.count)
    }

    func testAThrownLoadLeavesTheMemory() throws {
        try writeMember()
        let url = scratch.appendingPathComponent("dots.liven")
        let memory = LoadMemory()
        _ = try loadDrawing(scene: url, memory: memory)
        let count = memory.count
        let good = try String(contentsOf: url, encoding: .utf8)
        try write(good + "\n[[shape]]\ncast-member = \"dot\"\nat = [0, 0]\nwith = { girth = 3 }\n", "dots.liven")
        XCTAssertThrowsError(try loadDrawing(scene: url, memory: memory))
        XCTAssertEqual(memory.count, count)
        try write(good, "dots.liven")
        _ = try loadDrawing(scene: url, memory: memory)
        XCTAssertEqual(memory.carried, count, "the load after the refusal still takes the first load's work")
    }

    func testWarmLoadTakesKeptWork() throws {
        let (_, _, memory) = try warmAndCold(package.appendingPathComponent("Examples/fireworks.liven"))
        XCTAssertGreaterThan(memory.carried, 0, "the warm load took entries from the cold one")
    }

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-memory-\(UUID().uuidString)")
        for folder in ["props", "behaviors", "bingo"] {
            try FileManager.default.createDirectory(at: scratch.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        try write("let lift = 3\n", "bingo/shared.bingo")
        try write("""
        summary = "drifts"
        [frame]
        at = "= [pose[0] + 1, pose[1]]"
        """, "behaviors/drift.toml")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, _ path: String) throws {
        try Data(text.utf8).write(to: scratch.appendingPathComponent(path))
    }

    /// The movie, its style, frame and shot length as given, loaded from the scratch folder, and its context.
    func context(style: String = "tooled", size: Int = 400, shot: Double = 2) throws -> LoadContext {
        let text = """
        size = [\(size), 400]
        style = { name = "\(style)" }

        [shot.a]
        kind = "graphic"
        length = \(shot)
          [[shot.a.shape]]
          kind = "disc"
          at = [200, 200]
          size = 40
          color = "#ff0000"
        """
        let url = scratch.appendingPathComponent("movie.liven")
        try write(text, "movie.liven")
        let scene = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        return LoadContext(env: scene.env)
    }

    func testContextChangesWithEachRead() throws {
        let base = try context()
        XCTAssertEqual(base, try context(), "the same setup gives the same context")
        XCTAssertNotEqual(base, try context(style: "neomod"), "style")
        XCTAssertNotEqual(base, try context(size: 500), "frame size")
        XCTAssertNotEqual(base, try context(shot: 3), "a shot's length")

        try write("let lift = 4\n", "bingo/shared.bingo")
        let bingo = try context()
        XCTAssertNotEqual(base, bingo, "a shared Bingo file's text")

        try write("""
        summary = "drifts further"
        [frame]
        at = "= [pose[0] + 2, pose[1]]"
        """, "behaviors/drift.toml")
        XCTAssertNotEqual(bingo, try context(), "a behavior file's text")
    }

    /// Equal texts take one id, and a text changed by a byte another.
    func testTextIDsCompareTextsWhole() {
        var ids = TextIDs()
        let a = ids.id("height = 240\n"), b = ids.id("height = 240\n"), c = ids.id("height = 241\n")
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, c)
    }
}
