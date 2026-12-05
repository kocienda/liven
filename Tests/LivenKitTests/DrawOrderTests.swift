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

    /// A rigged member: a body and an arm, the arm's hand a slot, the two parts' shapes written in turn.
    func figure(body: String = "", arm: String = "", fore: String = "") -> String {
        """
        [params]
        front = 1

        [group.body]
        joint = [0, 0]
        \(body)

        [group.arm]
        joint = [0, 0]
        \(arm)

        [slot.hand]
        at = [0, 0]
        size = [10, 10]
        in = "arm"

        [[shape]]
        kind = "disc"
        id = "torso"
        in = "body"
        color = "blue"
        size = 20
        at = [0, 0]

        [[shape]]
        kind = "disc"
        id = "upper"
        in = "arm"
        color = "red"
        size = 8
        at = [0, 0]

        [[shape]]
        kind = "disc"
        id = "belly"
        in = "body"
        color = "blue"
        size = 20
        at = [0, 0]

        [[shape]]
        kind = "disc"
        id = "fore"
        in = "arm"
        color = "red"
        size = 8
        at = [0, 0]
        \(fore)
        """
    }

    let use = "\n[[shape]]\ncast-member = \"fig\"\nid = \"f\"\nat = [200, 200]\n"
    let figureShapes = ["f/torso", "f/upper", "f/belly", "f/fore"]

    func testAUsesShapesSortAcrossItsParts() throws {
        let s = try scene(head + use, props: ["fig": figure(fore: "z = -1")])
        XCTAssertEqual(order(s, figureShapes), ["f/fore", "f/torso", "f/upper", "f/belly"])
    }

    func testAShapeInASlotSortsWithItsSprite() throws {
        let s = try scene(head + use + disc("cup", "in = \"f/hand\"\nz = -2"), props: ["fig": figure()])
        XCTAssertEqual(order(s, figureShapes + ["cup"]), ["cup"] + figureShapes)
    }

    func testAUsesZPlacesItWhole() throws {
        let behind = try scene(head + disc("table") + use + "z = -1\n", props: ["fig": figure()])
        XCTAssertEqual(order(behind, ["table"] + figureShapes), figureShapes + ["table"])
        let none = try scene(head + disc("table") + use, props: ["fig": figure()])
        XCTAssertEqual(order(none, ["table"] + figureShapes), ["table"] + figureShapes)
    }

    func testAGroupWithZIsDrawnAsOneRun() throws {
        let s = try scene(head + "\n[group.g]\nat = [0, 0]\nz = 1\n" + disc("g1", "in = \"g\"") + disc("loose") + disc("g2", "in = \"g\""))
        XCTAssertEqual(order(s, ["g1", "loose", "g2"]), ["loose", "g1", "g2"])
    }

    func testAPartWithZIsDrawnAsOneRunWithWhatItHolds() throws {
        let front = try scene(head + use + disc("cup", "in = \"f/hand\""), props: ["fig": figure(arm: "z = 1")])
        XCTAssertEqual(order(front, figureShapes + ["cup"]), ["f/torso", "f/belly", "f/upper", "f/fore", "cup"])
        let param = "\n[[shape]]\ncast-member = \"fig\"\nid = \"f\"\nat = [200, 200]\nwith = { front = -1 }\n"
        let back = try scene(head + param + disc("cup", "in = \"f/hand\""), props: ["fig": figure(arm: "z = \"= $front\"")])
        XCTAssertEqual(order(back, figureShapes + ["cup"]), ["f/upper", "f/fore", "cup", "f/torso", "f/belly"])
    }

    func testATemplatesZSortsItsShapes() throws {
        let s = try scene(head + "\n[template.back]\nz = -1\n" + disc("n1") + disc("n2", "like = \"back\""))
        XCTAssertEqual(order(s, ["n1", "n2"]), ["n2", "n1"])
    }

    func testAGroupsZMustBeANumber() {
        let word = refusal(head + "\n[group.a]\nat = [0, 0]\nz = \"front\"\n" + disc("x", "in = \"a\""))
        XCTAssertTrue(word.contains("`group.a.z` is a group's place among the things beside it, a number: larger is drawn in front"), word)
    }

    func testTheOrderByItself() {
        typealias S = DrawOrder.ShapeInput
        typealias G = DrawOrder.GroupInput
        // Nothing gives a `z`: nothing moves.
        XCTAssertNil(DrawOrder(shapes: (0..<3).map { S(group: nil, writtenZ: nil, framed: false, rank: $0) }, groups: []).loadOrder())
        // Equal `z` keeps the ranks' order.
        let tied = DrawOrder(shapes: [S(group: nil, writtenZ: 1, framed: false, rank: 0), S(group: nil, writtenZ: 1, framed: false, rank: 1),
                                      S(group: nil, writtenZ: nil, framed: false, rank: 2)], groups: [])
        XCTAssertEqual(tied.loadOrder(), [2, 0, 1])
        // A movie group that gives no `z` keeps its places at the top level while the loose shapes sort round it.
        let unit = DrawOrder(shapes: [S(group: nil, writtenZ: 2, framed: false, rank: 0), S(group: 0, writtenZ: nil, framed: false, rank: 1),
                                      S(group: nil, writtenZ: 1, framed: false, rank: 2)],
                             groups: [G(parent: nil, role: .movie, writtenZ: nil, framed: false)])
        XCTAssertEqual(unit.loadOrder(), [2, 1, 0])
        // Over shapes already in their load order, a frame that gives each member its written `z` changes nothing,
        // and one that sends the framed shape behind moves it.
        let framed = DrawOrder(shapes: [S(group: nil, writtenZ: nil, framed: false, rank: 1), S(group: nil, writtenZ: 2, framed: true, rank: 0)], groups: [])
        XCTAssertNil(framed.loadOrder())
        XCTAssertNil(framed.frameOrder { _ in 2 })
        XCTAssertNil(framed.frameOrder { _ in nil }, "no value counts as the written z")
        XCTAssertEqual(framed.frameOrder { _ in -1 }, [1, 0])
    }

    func testZMustBeANumber() {
        let word = refusal(head + disc("x", "z = \"front\""))
        XCTAssertTrue(word.contains("`shape[0].z` is a shape's place among its group's shapes, a number: larger is drawn in front"), word)
        // `z` is a `frame` key now: a formula that gives a word in its place is refused as no number.
        let framed = refusal(head + disc("x", "frame = { z = \"= 'front'\" }"))
        XCTAssertTrue(framed.contains("frame.z"), framed)
        XCTAssertTrue(framed.contains("number"), framed)
    }
}
