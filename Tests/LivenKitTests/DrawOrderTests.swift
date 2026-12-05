import XCTest
@testable import LivenKit

/// A shape's `z` is its place among its own group's shapes, worked out when the movie is read: larger in front, none
/// counting as 0 and equal ones in the file's order, each group's shapes keeping the places they held among the rest.
final class DrawOrderTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-z-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    let head = "size = [400, 400]\nfps = 30\nend = 2\n"
    let groups = "\n[group.a]\nat = [0, 0]\n\n[group.b]\nat = [0, 0]\n"

    func scene(_ text: String, props: [String: String] = [:]) throws -> Scene {
        for (name, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(name).toml"))
        }
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ text: String) -> String {
        do {
            _ = try scene(text)
            XCTFail("not refused")
        } catch { return "\(error)" }
        return ""
    }

    func disc(_ id: String, _ more: String = "") -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"\(id)\"\ncolor = \"blue\"\nsize = 10\nat = [100, 100]\n\(more)\n"
    }

    /// The names of the shapes in the order they are drawn.
    func order(_ s: Scene, _ names: [String]) -> [String] {
        func place(_ name: String) -> Int {
            if case .shape(let n)? = s.named[name] { return n }
            return -1
        }
        XCTAssertFalse(names.contains { place($0) < 0 })
        return names.sorted { place($0) < place($1) }
    }

    func testZSortsAmongItsGroup() throws {
        let s = try scene(head + groups + disc("two", "in = \"a\"\nz = 2") + disc("none", "in = \"a\"") + disc("back", "in = \"a\"\nz = -1"))
        XCTAssertEqual(order(s, ["two", "none", "back"]), ["back", "none", "two"])
        let drawn = s.layout(at: 1).items.filter { $0.kind == .shape("disc") }.map(\.address)
        XCTAssertEqual(drawn.count, 3)
    }

    func testZKeepsTheOtherShapesPlaces() throws {
        let s = try scene(head + groups
            + disc("a1", "in = \"a\"\nz = 3") + disc("b1", "in = \"b\"")
            + disc("a2", "in = \"a\"\nz = 1") + disc("b2", "in = \"b\"")
            + disc("a3", "in = \"a\"\nz = 2") + disc("loose"))
        let all = ["a1", "b1", "a2", "b2", "a3", "loose"]
        XCTAssertEqual(order(s, all), ["a2", "b1", "a3", "b2", "a1", "loose"])
    }

    func testEqualZKeepsTheFilesOrder() throws {
        let s = try scene(head + groups + disc("x", "in = \"a\"\nz = 1") + disc("y", "in = \"a\"\nz = 1") + disc("w", "in = \"a\""))
        XCTAssertEqual(order(s, ["x", "y", "w"]), ["w", "x", "y"])
    }

    func testNoZChangesNothing() throws {
        let s = try scene(head + groups + disc("p", "in = \"b\"") + disc("q", "in = \"a\"") + disc("r") + disc("t", "in = \"a\""))
        XCTAssertEqual(order(s, ["t", "r", "q", "p"]), ["p", "q", "r", "t"])
        XCTAssertEqual(s.actors.map(\.index), [0, 1, 2, 3])
    }

    func testZIsWorkedOutFromAParam() throws {
        let member = """
        [params]
        thumb_front = 0

        [[shape]]
        kind = "disc"
        id = "palm"
        color = "blue"
        size = 20
        at = [0, 0]

        [[shape]]
        kind = "disc"
        id = "thumb"
        color = "red"
        size = 8
        at = [10, 0]
        z = "= $thumb_front * 2 - 1"
        """
        let s = try scene(head + """

        [[shape]]
        cast-member = "hand"
        id = "behind"
        at = [100, 100]

        [[shape]]
        cast-member = "hand"
        id = "front"
        at = [300, 100]
        with = { thumb_front = 1 }
        """, props: ["hand": member])
        XCTAssertEqual(order(s, ["behind/palm", "behind/thumb"]), ["behind/thumb", "behind/palm"])
        XCTAssertEqual(order(s, ["front/palm", "front/thumb"]), ["front/palm", "front/thumb"])
    }

    func testAMovedShapeKeepsItsStagger() throws {
        let s = try scene(head + groups
            + disc("first", "in = \"a\"\nz = 1\nstroke = \"red\"\ndraw = { at = 0.2, stagger = 0.1, dur = 0.2 }")
            + disc("second", "in = \"a\"\nstroke = \"red\"\ndraw = { at = 0.2, stagger = 0.1, dur = 0.2 }"))
        XCTAssertEqual(order(s, ["first", "second"]), ["second", "first"])
        func actor(_ name: String) -> Scene.Actor? {
            guard case .shape(let n)? = s.named[name] else { return nil }
            return s.actors[n]
        }
        // A stagger is the shape's `index` times its `stagger`: each keeps the index its place in the file gave.
        XCTAssertEqual(actor("first")?.index, 0, "the place it had in the file")
        XCTAssertEqual(actor("second")?.index, 1)
    }

    func testZMustBeANumber() {
        let word = refusal(head + disc("x", "z = \"front\""))
        XCTAssertTrue(word.contains("`shape[0].z` is a shape's place among its group's shapes, a number: larger is drawn in front"), word)
        let framed = refusal(head + disc("x", "frame = { z = \"= t\" }"))
        XCTAssertTrue(framed.contains("`shape[0].frame.z` is not a key of `frame`"), framed)
    }
}
