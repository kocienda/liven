import XCTest
@testable import LivenKit

final class LivenKitTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A scene written to a temporary file, loaded.
    func drawing(_ toml: String, bindings: Bindings = Bindings(), lenient: Bool = false) throws -> Drawing {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-test-\(UUID().uuidString).toml")
        try toml.write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        return try loadDrawing(scene: url, bindings: bindings, lenient: lenient)
    }

    func message(_ body: () throws -> Void) -> String {
        do { try body() } catch { return "\(error)" }
        return ""
    }

    func testTOMLReadsWhatAScenesIsWrittenIn() throws {
        let t = try TOML.parse("""
        # a comment
        size = [1080, 1920]   # trailing
        end = 4.2
        name = "a \\"quoted\\" word"
        literal = 'C:\\path'
        on = true

        [beats]
        snap = 5
        late = 1_000

        [template.block]
        fly = { land = 0.3, from = [-10, 2.5] }
        list = [
          1,
          2,   # with a comment
        ]

        [[shape]]
        kind = "rect"
        [[shape]]
        kind = "disc"
        tuck.cell = "a.b"
        """)
        XCTAssertEqual(t["size"] as? [Int], [1080, 1920])
        XCTAssertEqual(t["end"] as? Double, 4.2)
        XCTAssertEqual(t["name"] as? String, "a \"quoted\" word")
        XCTAssertEqual(t["literal"] as? String, "C:\\path")
        XCTAssertEqual(t["on"] as? Bool, true)
        XCTAssertEqual((t["beats"] as? [String: Any])?["late"] as? Int, 1000)
        let block = (t["template"] as? [String: Any])?["block"] as? [String: Any]
        XCTAssertEqual((block?["fly"] as? [String: Any])?["land"] as? Double, 0.3)
        XCTAssertEqual((block?["list"] as? [Any])?.count, 2)
        let shapes = t["shape"] as? [[String: Any]]
        XCTAssertEqual(shapes?.map { $0["kind"] as? String }, ["rect", "disc"])
        XCTAssertEqual((shapes?[1]["tuck"] as? [String: Any])?["cell"] as? String, "a.b")
    }

    func testTOMLSaysWhichLineIsWrong() {
        XCTAssertTrue(message { _ = try TOML.parse("a = 1\nb = nonsense\n") }.contains("line 2"))
        XCTAssertTrue(message { _ = try TOML.parse("a = 1\na = 2\n") }.contains("set twice"))
    }

    func testAJSONZeroIsANumberNotABoolean() throws {
        let any = try JSONSerialization.jsonObject(with: Data("[0, 1, 2.5, true]".utf8)) as! [Any]
        XCTAssertEqual(any.map { Table.double($0) }, [0, 1, 2.5, nil])
    }

    func testTheExampleSceneLoadsAndDraws() throws {
        let d = try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml"))
        XCTAssertEqual(d.until, 4.2)
        XCTAssertEqual(d.frames, 127)
        XCTAssertNil(d.fadeOut)
        let image = try d.image(at: 2.7, panels: [])
        XCTAssertEqual(image.width, 1080)
        XCTAssertEqual(image.height, 1920)
    }

    func testAShapeFliesRestsMovesAndTucks() throws {
        var bindings = Bindings()
        bindings.cells["row"] = [100, 200, 300, 40]
        let d = try drawing("""
        [beats]
        part = 2.0
        snap = 4.0
        [[shape]]
        kind = "page"
        at = [500, 600]
        size = [360, 460]
        tilt = -9
        fly = { land = 1.0, from_at = [-360, 200] }
        move = { at = "part", dur = 0.5, to = [540, 266], size = [820, 132], morph = true }
        tuck = { cell = "row" }
        """, bindings: bindings) as! Scene
        let a = d.actors[0]
        XCTAssertNil(d.pose(a, 0.5))                              // not yet in flight (flight is 0.4 s)
        let flying = try XCTUnwrap(d.pose(a, 0.8))
        XCTAssertNil(flying.1)                                    // in flight: no time at rest
        XCTAssertLessThan(flying.0.x, 500)
        let resting = try XCTUnwrap(d.pose(a, 1.5))
        XCTAssertEqual(resting.0.x, 500)
        XCTAssertEqual(resting.0.tilt, -9)
        XCTAssertEqual(resting.1, 0.5)
        let sorted = try XCTUnwrap(d.pose(a, 3.0))
        XCTAssertEqual([sorted.0.x, sorted.0.y, sorted.0.w, sorted.0.h, sorted.0.tilt, sorted.0.morph], [540, 266, 820, 132, 0, 1])
        let tucking = try XCTUnwrap(d.pose(a, 4.49))
        XCTAssertEqual(tucking.0.x, 250, accuracy: 1)            // nearly on the cell's centre
        XCTAssertEqual(tucking.0.w, 300, accuracy: 1)
        XCTAssertLessThan(tucking.0.alpha, 0.1)                  // and fading onto it
        XCTAssertNil(d.pose(a, 4.5))                              // gone when the tuck (0.5 s) is over
        XCTAssertEqual(d.until, 4.5)
        XCTAssertEqual(d.groundAlpha(3.9), 1)
        XCTAssertEqual(d.groundAlpha(4.2), 0.5, accuracy: 1e-9)   // the ground clears from the snap over 0.4 s
    }

    func testStaggerCountsFromTheShapesPlaceInTheFile() throws {
        let d = try drawing("""
        end = 3
        [template.b]
        kind = "rect"
        size = [10, 10]
        at = [0, 0]
        move = { at = 1.0, stagger = 0.25, to = [5, 5], gone = true }
        [[shape]]
        like = "b"
        [[shape]]
        like = "b"
        [[shape]]
        like = "b"
        """) as! Scene
        XCTAssertEqual(d.actors.map { Scene.gone($0) }, [1.3, 1.55, 1.8])
    }

    func testASceneOverridesItsStyleAndAStyleNamesItsColours() throws {
        let d = try drawing("""
        end = 1
        [style.palette]
        amber = "#f5b400"
        [style.shadow]
        alpha = 0.5
        [[shape]]
        kind = "disc"
        color = "amber"
        at = [0, 0]
        size = 10
        """)
        XCTAssertEqual(try d.env.style.hex("amber"), "#f5b400")
        XCTAssertEqual(try d.env.style.hex("blue"), "#3b82f6")     // the rest of the look is untouched
        XCTAssertEqual(d.env.style.shadow.alpha, 0.5)
        XCTAssertEqual(d.env.style.shadow.blur, 30)
        XCTAssertEqual(try d.env.style.hex("#123456"), "#123456")
        XCTAssertTrue(message { _ = try d.env.style.hex("mauve") }.contains("no colour `mauve`"))
    }

    func testAMistakeInASceneIsNamed() {
        let shape = "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n"
        XCTAssertTrue(message { _ = try self.drawing("end = 1\n" + shape + "colour = \"blue\"\n") }.contains("`shape[0].colour` is not a key here"))
        XCTAssertTrue(message { _ = try self.drawing("end = 1\n[[shape]]\nkind = \"blob\"\n") }.contains("no shape kind `blob`"))
        XCTAssertTrue(message { _ = try self.drawing(shape) }.contains("never leaves"))
        XCTAssertTrue(message { _ = try self.drawing("end = 1\n" + shape + "exit = { at = \"later\" }\n") }.contains("names the beat `later`"))
        XCTAssertTrue(message { _ = try self.drawing("[beats]\nsnap = 1\n" + shape + "tuck = { cell = \"a.b\" }\n") }.contains("names `a.b`, which the bindings do not have"))
    }

    func testCheckNotesTheCellsASceneNeeds() throws {
        let d = try drawing("[beats]\nsnap = 1\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\ntuck = { cell = \"a.b\" }\n", lenient: true)
        XCTAssertEqual(d.env.needs, ["a.b"])
        XCTAssertTrue(d.report.contains("\"needs\":[\"a.b\"]"))
    }

    func testThePileReportsTheFadeItsComposerApplies() throws {
        var bindings = Bindings()
        for i in 0..<4 { bindings.cells["slots.\(i)"] = [Double(i) * 260 + 20, 470, 250, 520] }
        bindings.cells["tray"] = [0, 430, 1080, 607.5]
        let d = try drawing("choreography = \"pile\"\nlands = [0.35, 1.0, 1.6, 2.1, 2.75, 3.25]\nsnap = 3.96\nuntil = 6.4\nfade = 0.35\n", bindings: bindings)
        XCTAssertEqual(d.frames, 204)
        XCTAssertEqual(d.fadeOut?.at, 6.4)
        XCTAssertEqual(d.fadeOut?.dur, 0.35)
        XCTAssertEqual(try d.image(at: 5, panels: []).width, 1080)
    }
}
