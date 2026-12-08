import LivenAppCore
import LivenKit
import XCTest

/// The Arrange pane's behaviors: a thing's uses read in order, and each edit that adds, removes, reorders, changes or
/// sets one, written into the scene file as the engine reads it.
final class BehavingTests: XCTestCase {
    let builtIns = BehaviorCatalog(folders: [])
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-behaving-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    let text = """
        size = [800, 600]
        end = 2

        [[shape]]
        kind = "disc"
        id = "sun"
        at = [400, 300]
        size = 60

        [[shape]]
        kind = "disc"
        id = "moon"
        at = [400, 300]
        size = 20

        """

    let moon: SceneFile.Address = "shape[1]"

    func apply(_ edit: Edit, _ file: inout SceneFile) throws {
        try edit.make(&file)
        // Every edit leaves a file the engine reads.
        XCTAssertNoThrow(try loadDrawing(text: file.text, at: scratch.appendingPathComponent("scene.liven")))
    }

    func names(_ file: SceneFile) -> [String] { Behaving.uses(of: moon, file: file).map(\.name) }

    func testAddingReorderingAndRemovingUses() throws {
        var file = try SceneFile(text: text)
        XCTAssertEqual(names(file), [])
        try apply(Behaving.add("jitter", to: moon), &file)
        XCTAssertTrue(file.text.contains("behave = { use = \"jitter\" }"), file.text)
        try apply(Behaving.add("bob", to: moon), &file)
        XCTAssertTrue(file.text.contains("behave = [{ use = \"jitter\" }, { use = \"bob\" }]"), file.text)
        try apply(Behaving.add("drift", to: moon), &file)
        XCTAssertEqual(names(file), ["jitter", "bob", "drift"])
        try apply(Behaving.move(2, by: -2, of: moon), &file)
        XCTAssertEqual(names(file), ["drift", "jitter", "bob"])
        XCTAssertThrowsError(try Behaving.move(0, by: -1, of: moon).make(&file))
        try apply(Behaving.remove(1, of: moon), &file)
        XCTAssertEqual(names(file), ["drift", "bob"])
        try apply(Behaving.remove(0, of: moon), &file)
        XCTAssertEqual(names(file), ["bob"])
        XCTAssertTrue(file.text.contains("behave = { use = \"bob\" }"), "a list of one goes back to a lone table: \(file.text)")
        try apply(Behaving.remove(0, of: moon), &file)
        XCTAssertNil(file.value(at: "shape[1].behave"))
        XCTAssertEqual(file.text, text)
    }

    /// The app refuses an edit that leaves a scene that does not read, so Add writes what the behavior requires: a
    /// thing or a place names another thing, and a place with none stands at the frame's center.
    func testAddingWritesWhatTheBehaviorRequires() throws {
        var file = try SceneFile(text: text)
        try apply(Behaving.add("orbit", to: moon, catalog: builtIns), &file)
        XCTAssertTrue(file.text.contains("behave = { use = \"orbit\", around = \"sun\" }"), file.text)
        try apply(Behaving.add("follow", to: moon, catalog: builtIns), &file)
        XCTAssertEqual(file.value(at: "shape[1].behave[1].of") as? String, "sun")
        let alone = try SceneFile(text: "size = [800, 600]\nend = 2\n\n[[shape]]\nkind = \"disc\"\nid = \"moon\"\nat = [0, 0]\nsize = 20\n")
        let orbit = try XCTUnwrap(try builtIns.behavior(named: "orbit"))
        XCTAssertEqual(Behaving.required(by: orbit, on: "shape[0]", in: alone)["around"] as? [Double], [400, 300])
    }

    func testABareNameBecomesAListWhenASecondIsAdded() throws {
        var file = try SceneFile(text: text.replacingOccurrences(of: "size = 20\n", with: "size = 20\nbehave = \"jitter\"\n"))
        XCTAssertEqual(names(file), ["jitter"])
        try apply(Behaving.add("bob", to: moon), &file)
        XCTAssertEqual(names(file), ["jitter", "bob"])
    }

    func testSettingEachKindOfParam() throws {
        var file = try SceneFile(text: text)
        // An orbit needs `around` before the scene reads.
        try Behaving.add("orbit", to: moon).make(&file)
        func set(_ param: String, _ typed: String, _ index: Int = 0) throws {
            try apply(try Behaving.set(param, typed: typed, in: index, of: moon, file: file, catalog: builtIns).get(), &file)
        }
        try set("around", "sun")
        try set("radius", "90")
        try set("period", "= 1 + 2")
        XCTAssertEqual(file.value(at: "shape[1].behave.around") as? String, "sun")
        XCTAssertEqual(file.value(at: "shape[1].behave.radius") as? Int, 90)
        XCTAssertEqual(file.value(at: "shape[1].behave.period") as? String, "= 1 + 2")
        // A place takes a point as well as a name.
        try set("around", "[400, 250]")
        XCTAssertEqual(file.value(at: "shape[1].behave.around") as? [Int], [400, 250])
        // Empty text takes the param away.
        try set("period", "")
        XCTAssertNil(file.value(at: "shape[1].behave.period"))

        try Behaving.add("follow", to: moon).make(&file)
        try set("of", "sun", 1)
        try set("offset", "10, -5", 1)
        XCTAssertEqual(file.value(at: "shape[1].behave[1].of") as? String, "sun")
        XCTAssertEqual(file.value(at: "shape[1].behave[1].offset") as? [Int], [10, -5])

        let fields = Behaving.fields(of: Behaving.uses(of: moon, file: file)[1], catalog: builtIns)
        let offset = try XCTUnwrap(fields.first { $0.param == "offset" })
        XCTAssertEqual(offset.kind, .point)
        XCTAssertEqual(offset.text, "10, -5")
        XCTAssertEqual(fields.first { $0.param == "of" }?.kind, .thing)
        XCTAssertEqual(fields.first { $0.param == "lag" }?.text, "")
        XCTAssertNotEqual(fields.first { $0.param == "lag" }?.placeholder, "", "the default is the placeholder")
        XCTAssertEqual(Behaving.things(in: file), ["moon", "sun"])
    }

    func testAChoiceParam() throws {
        let behaviors = scratch.appendingPathComponent("behaviors", isDirectory: true)
        try FileManager.default.createDirectory(at: behaviors, withIntermediateDirectories: true)
        try Data("summary = \"Leans.\"\n[params]\nside = \"left\"\n[choices.side.left]\nlean = -10\n[choices.side.right]\nlean = 10\n[frame]\ntilt = \"= pose + $lean\"\n".utf8)
            .write(to: behaviors.appendingPathComponent("lean.toml"))
        let catalog = BehaviorCatalog(folders: [behaviors])
        var file = try SceneFile(text: text)
        try Behaving.add("lean", to: moon).make(&file)
        let side = try XCTUnwrap(Behaving.fields(of: Behaving.uses(of: moon, file: file)[0], catalog: catalog).first)
        XCTAssertEqual(side.kind, .choice)
        XCTAssertEqual(side.options, ["left", "right"])
        try Behaving.set("side", typed: "right", in: 0, of: moon, file: file, catalog: catalog).get().make(&file)
        XCTAssertEqual(file.value(at: "shape[1].behave.side") as? String, "right")
        guard case .failure(let refusal) = Behaving.set("side", typed: "up", in: 0, of: moon, file: file, catalog: catalog) else { return XCTFail("not refused") }
        XCTAssertEqual(refusal.message, "`side` is one of left, right")
    }

    func testABadValueIsRefusedSayingWhy() throws {
        var file = try SceneFile(text: text)
        try Behaving.add("follow", to: moon).make(&file)
        func refusal(_ param: String, _ typed: String) -> String? {
            guard case .failure(let r) = Behaving.set(param, typed: typed, in: 0, of: moon, file: file, catalog: builtIns) else { return nil }
            return r.message
        }
        XCTAssertEqual(refusal("lag", "soon"), "`lag` is a number")
        XCTAssertEqual(refusal("offset", "1, 2, 3"), "`offset` is a point, two numbers: x, y")
        XCTAssertNotNil(refusal("lag", "= 1 +"), "a formula that does not read")
        XCTAssertEqual(refusal("color", "red"), "There is no `color` to set")
    }

    func testChangingTheBehaviorKeepsTheParamsItShares() throws {
        var file = try SceneFile(text: text)
        try Behaving.add("orbit", to: moon).make(&file)
        try Behaving.set("around", typed: "sun", in: 0, of: moon, file: file, catalog: builtIns).get().make(&file)
        try Behaving.set("period", typed: "3", in: 0, of: moon, file: file, catalog: builtIns).get().make(&file)
        try apply(Behaving.setBehavior(0, to: "bob", of: moon, catalog: builtIns), &file)
        let use = try XCTUnwrap(Behaving.uses(of: moon, file: file).first)
        XCTAssertEqual(use.name, "bob")
        XCTAssertEqual(use.params.keys.sorted(), ["period"], "bob has a period and no `around`")
    }

    /// Changing to a behavior that requires a param the use does not give writes it as Add does, so the scene reads.
    func testChangingTheBehaviorWritesWhatTheNewOneRequires() throws {
        var file = try SceneFile(text: text)
        try apply(Behaving.add("jitter", to: moon, catalog: builtIns), &file)
        try apply(Behaving.setBehavior(0, to: "follow", of: moon, catalog: builtIns), &file)
        XCTAssertEqual(file.value(at: "shape[1].behave.of") as? String, "sun")
        try Behaving.set("of", typed: "moon", in: 0, of: moon, file: file, catalog: builtIns).get().make(&file)
        try Behaving.setBehavior(0, to: "orbit", of: moon, catalog: builtIns).make(&file)
        XCTAssertNil(file.value(at: "shape[1].behave.of"), "orbit has no `of`")
        XCTAssertEqual(file.value(at: "shape[1].behave.around") as? String, "sun")
    }

    func testOnlyALibrarysBehaviorIsCopied() throws {
        let library = scratch.appendingPathComponent("library/behaviors", isDirectory: true)
        try FileManager.default.createDirectory(at: library, withIntermediateDirectories: true)
        try Data("summary = \"Steps.\"\n[frame]\nat = \"= pose + [5, 0]\"\n".utf8).write(to: library.appendingPathComponent("step.toml"))
        let scene = scratch.appendingPathComponent("scene.liven")
        let catalog = BehaviorCatalog(folders: [Library.behaviorsFolder(of: scene), library])
        let copy = try XCTUnwrap(Behaving.copy(for: "step", scene: scene, catalog: catalog))
        XCTAssertEqual(copy.to.standardizedFileURL, scratch.appendingPathComponent("behaviors/step.toml").standardizedFileURL)
        XCTAssertNil(Behaving.copy(for: "orbit", scene: scene, catalog: catalog), "a built-in")
        XCTAssertNil(Behaving.copy(for: "nothing", scene: scene, catalog: catalog))
    }
}
