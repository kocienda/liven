import XCTest
@testable import LivenKit

/// A scene taking a group or a named shape of a file it refers to, by name, with `take`.
final class TakeTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-take-\(UUID().uuidString)").standardizedFileURL
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    @discardableResult
    func write(_ text: String, _ path: String) throws -> URL {
        let url = scratch.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func load(_ path: String = "a.liven") throws -> Scene {
        guard let s = try loadDrawing(scene: scratch.appendingPathComponent(path)) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func refused(_ path: String = "a.liven", _ check: (String) -> Void) {
        XCTAssertThrowsError(try load(path)) { check("\($0)") }
    }

    /// A shared file with a title group of two shapes, standing at its own place, and a badge shape with an id.
    let show = """
    size = [800, 800]

    [group.title]
    at = [50, 60]
    scale = 2

    [[shape]]
    id = "bar"
    kind = "rect"
    color = "red"
    size = [100, 20]
    at = [0, 0]
    in = "title"

    [[shape]]
    id = "dot"
    kind = "disc"
    color = "blue"
    size = 10
    at = [30, 40]
    in = "title"

    [[shape]]
    id = "badge"
    kind = "disc"
    color = "green"
    size = 24
    at = [700, 700]

    """

    func scene(_ body: String, top: String = "") throws {
        try write(show, "show.liven")
        try write("refer = \"show.liven\"\n" + top + "\n" + body, "a.liven")
    }

    func testATakenGroupDrawsItsShapesAtTheEntrysPlace() throws {
        try scene("[[shape]]\ntake = \"title\"\nat = [300, 400]\n")
        let s = try load()
        XCTAssertEqual(s.actors.count, 2)
        let bar = try XCTUnwrap(s.actors.first { $0.kind == "rect" })
        let dot = try XCTUnwrap(s.actors.first { $0.kind == "disc" })
        XCTAssertEqual(s.restFrame(bar).x, 300, accuracy: 1e-9, "the entry's place, not the group's own")
        XCTAssertEqual(s.restFrame(bar).y, 400, accuracy: 1e-9)
        XCTAssertEqual(s.restFrame(dot).x, 330, accuracy: 1e-9, "the referred group's scale is not carried")
        XCTAssertEqual(s.restFrame(dot).y, 440, accuracy: 1e-9)
    }

    func testATakenShapeStandsAtTheEntrysPlace() throws {
        try scene("[[shape]]\ntake = \"badge\"\nat = [100, 200]\n")
        let s = try load()
        XCTAssertEqual(s.actors.count, 1)
        XCTAssertEqual(s.restFrame(s.actors[0]).x, 100, accuracy: 1e-9)
        XCTAssertEqual(s.restFrame(s.actors[0]).y, 200, accuracy: 1e-9)
        XCTAssertEqual(s.actors[0].w, 24, accuracy: 1e-9)
    }

    func testTakenShapesKeepTheirActsAndReadTheScenesMarkers() throws {
        try write("size = [800, 800]\n\n[group.title]\nat = [0, 0]\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [0, 0]\nin = \"title\"\nappear = { at = \"hello\", dur = 0.5 }\n", "show.liven")
        try write("refer = \"show.liven\"\nend = 4\n\n[beats]\nhello = 1.5\n\n[[shape]]\ntake = \"title\"\nat = [100, 100]\n", "a.liven")
        let s = try load()
        guard case .appear(let a) = try XCTUnwrap(s.actors.first).enter else { return XCTFail("no appear") }
        XCTAssertEqual(a.at, 1.5, accuracy: 1e-9, "the act reads the taking scene's marker")
    }

    func testAMarkerTheSceneLacksIsRefusedNamingTheTake() throws {
        try write("size = [800, 800]\n\n[group.title]\nat = [0, 0]\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [0, 0]\nin = \"title\"\nappear = { at = \"hello\", dur = 0.5 }\n", "show.liven")
        try write("refer = \"show.liven\"\nend = 4\n\n[[shape]]\ntake = \"title\"\nat = [100, 100]\n", "a.liven")
        refused { error in
            XCTAssertTrue(error.contains("hello"), error)
            XCTAssertTrue(error.contains("take title"), error)
        }
    }

    func testACastMemberInsideATakenGroupIsExpanded() throws {
        try write("[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = 40\nat = [0, 0]\n", "props/badge.toml")
        try write("size = [800, 800]\n\n[group.title]\nat = [0, 0]\n\n[[shape]]\ncast-member = \"badge\"\nat = [10, 0]\nin = \"title\"\n", "show.liven")
        try write("refer = \"show.liven\"\n\n[[shape]]\ntake = \"title\"\nat = [100, 100]\n", "a.liven")
        let s = try load()
        XCTAssertEqual(s.actors.count, 1)
        XCTAssertEqual(s.restFrame(s.actors[0]).x, 110, accuracy: 1e-9)
        XCTAssertNil(s.actors[0].address)
    }

    func testNestedGroupsAndIdsAreScoped() throws {
        try write("""
        size = [800, 800]

        [group.title]
        at = [0, 0]

        [group.inner]
        at = [10, 10]
        in = "title"

        [[shape]]
        id = "mask"
        kind = "rect"
        color = "red"
        size = [50, 50]
        at = [0, 0]
        in = "inner"
        hide = true

        [[shape]]
        kind = "disc"
        color = "blue"
        size = 30
        at = [5, 0]
        in = "inner"
        clip = "mask"

        """, "show.liven")
        // The scene has a `mask` of its own, which the taken clip must not land on.
        try write("refer = \"show.liven\"\n\n[[shape]]\nid = \"mask\"\nkind = \"rect\"\ncolor = \"green\"\nsize = [5, 5]\nat = [700, 700]\n\n[[shape]]\nid = \"t\"\ntake = \"title\"\nat = [100, 100]\n", "a.liven")
        let s = try load()
        XCTAssertTrue(s.groups.contains { $0.name == "t/inner" }, "\(s.groups.map(\.name))")
        let disc = try XCTUnwrap(s.actors.first { $0.kind == "disc" })
        XCTAssertEqual(s.restFrame(disc).x, 115, accuracy: 1e-9)
        let mask = try XCTUnwrap(disc.clip.map { s.actors[$0] })
        XCTAssertNil(mask.address, "the taken clip names its own mask, not the scene's")
        XCTAssertEqual(mask.w, 50, accuracy: 1e-9)
    }

    func testTakeWithoutReferIsRefused() throws {
        try write("size = [400, 400]\n\n[[shape]]\ntake = \"title\"\nat = [0, 0]\n", "a.liven")
        refused { XCTAssertEqual($0, "`shape[0].take` needs `refer`: it takes from a referred file") }
    }

    func testANameFoundNowhereListsWhatIsOffered() throws {
        try scene("[[shape]]\ntake = \"logo\"\nat = [0, 0]\n")
        refused { XCTAssertEqual($0, "`shape[0].take` names `logo`, which no referred file has (they have: groups `title`; shapes `badge`, `bar`, `dot`)") }
    }

    func testAFormulaOrEachInATakenThingIsRefused() throws {
        try write("size = [800, 800]\n\n[[shape]]\nid = \"spin\"\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [0, 0]\ntilt = \"= t * 90\"\n", "show.liven")
        try write("refer = \"show.liven\"\n\n[[shape]]\ntake = \"spin\"\nat = [0, 0]\n", "a.liven")
        refused { error in
            XCTAssertTrue(error.contains("take spin"), error)
            XCTAssertTrue(error.contains("formula"), error)
        }
        try write("size = [800, 800]\n\n[[shape]]\nid = \"many\"\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [0, 0]\neach = 3\n", "show.liven")
        try write("refer = \"show.liven\"\n\n[[shape]]\ntake = \"many\"\nat = [0, 0]\n", "a.liven")
        refused { XCTAssertTrue($0.contains("cannot have `each`"), $0) }
        try write(show, "show.liven")
        try write("refer = \"show.liven\"\n\n[[shape]]\ntake = \"title\"\nat = [0, 0]\nkind = \"disc\"\n", "a.liven")
        refused { XCTAssertEqual($0, "`shape[0]`: a take holds `take`, `id` and a group's keys; `kind` is not one of them") }
    }

    func testATakenClipNamingAThingOutsideTheTakeIsRefused() throws {
        try write("size = [800, 800]\n\n[group.title]\nat = [0, 0]\n\n[[shape]]\nid = \"mask\"\nkind = \"rect\"\ncolor = \"red\"\nsize = [50, 50]\nat = [0, 0]\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 30\nat = [0, 0]\nin = \"title\"\nclip = \"mask\"\n", "show.liven")
        try write("refer = \"show.liven\"\n\n[[shape]]\ntake = \"title\"\nat = [0, 0]\n", "a.liven")
        refused { error in
            XCTAssertTrue(error.contains("clip"), error)
            XCTAssertTrue(error.contains("`mask`"), error)
            XCTAssertTrue(error.contains("not among what `title` takes"), error)
        }
    }

    func testATakeEntryCopiedByEachMakesOneGroupACopy() throws {
        try scene("[[shape]]\ntake = \"title\"\neach = 3\nat = \"= [100 + i * 200, 400]\"\n", top: "bingo = \"let k = 1\"\n")
        let s = try load()
        let takes = s.groups.filter { $0.name.hasPrefix("title#") }
        XCTAssertEqual(takes.count, 3)
        XCTAssertEqual(takes.map(\.x).sorted(), [100, 300, 500])
        XCTAssertEqual(s.actors.count, 6)

        try scene("[[shape]]\ntake = \"= 'title'\"\nat = [0, 0]\n", top: "bingo = \"let k = 1\"\n")
        refused { XCTAssertTrue($0.contains("`take` names a thing"), $0) }
    }

    func testTheTakeIsAddressedByItsEntryAndItsShapesByNothing() throws {
        try scene("[[shape]]\nkind = \"rect\"\ncolor = \"red\"\nsize = [10, 10]\nat = [5, 5]\n\n[[shape]]\ntake = \"title\"\nat = [300, 400]\n")
        let s = try load()
        let layout = s.layout(at: 0)
        XCTAssertTrue(layout.items.contains { $0.address == SceneFile.Address([.key("shape"), .index(1)]) }, "the take's group is its entry")
        XCTAssertEqual(s.actors.count, 3)
        XCTAssertEqual(s.actors.filter { $0.address != nil }.count, 1, "only the scene's own rect")
    }
}
