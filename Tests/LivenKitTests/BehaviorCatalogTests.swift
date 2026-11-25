import XCTest
@testable import LivenKit

/// A behavior file read and checked, and the catalog that finds one by name: beside the scene, then a library.
final class BehaviorCatalogTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-behavior-catalog-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, _ path: String) throws {
        let url = scratch.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func refusal(_ text: String, line: UInt = #line) -> String {
        do {
            _ = try Behavior(name: "b", text: text, at: nil)
            XCTFail("read", line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    let orbit = """
        summary = "Circles a point or a thing."
        [params]
        around = { kind = "place" }
        radius = 120
        period = 4
        [frame]
        at = "= $around + polar($radius, turn(t / $period))"
        """

    func testAFileReadsItsParamsKinds() throws {
        let b = try Behavior(name: "orbit", text: orbit, at: nil)
        XCTAssertEqual(b.params["around"]?.kind, .place)
        XCTAssertNil(b.params["around"]?.default)
        XCTAssertEqual(b.params["radius"]?.kind, .number)
        XCTAssertEqual(b.frame["at"], "= $around + polar($radius, turn(t / $period))")
        let point = try Behavior(name: "p", text: "summary = \"s\"\n[params]\noffset = [0, 1]\n[frame]\nat = \"= pose + $offset\"\n", at: nil)
        XCTAssertEqual(point.params["offset"]?.kind, .point)
    }

    func testAFileIsRefused() {
        XCTAssertTrue(refusal("summary = \"s\"\ncolor = 1\n[frame]\nat = \"= pose\"\n").contains("color"))
        XCTAssertTrue(refusal("[frame]\nat = \"= pose\"\n").contains("summary"))
        XCTAssertTrue(refusal("summary = \"s\"\n").contains("writes none of `frame`, `physics` and `echo`"))
        XCTAssertTrue(refusal("summary = \"s\"\n[frame]\nat = \"= pose + $far\"\n").contains("asks for `$far`"))
        XCTAssertTrue(refusal("summary = \"s\"\n[frame]\nat = \"= pose + \"\n").contains("`behavior b.frame.at` is `= pose + `"))
        XCTAssertTrue(refusal("summary = \"s\"\n[params]\nside = \"left\"\n[frame]\nat = \"= pose\"\n").contains("`behavior b.params.side` is `left`"))
        XCTAssertTrue(refusal("summary = \"s\"\n[params]\nuse = 1\n[frame]\nat = \"= pose\"\n").contains("`use` names the behavior"))
        XCTAssertTrue(refusal("summary = \"s\"\n[params]\nk = { kind = \"color\" }\n[frame]\nat = \"= pose\"\n").contains("not `color`"))
        XCTAssertTrue(refusal("summary = \"s\"\n[frame]\nat = \"= pose\"\nwidth = \"= 1\"\n").contains("width"))
        XCTAssertTrue(refusal("summary = \"s\"\nbingo = \"fn f(x) = x +\"\n[frame]\nat = \"= pose\"\n").contains("behavior b"))
    }

    func testAChoiceParamNamesItsOptions() throws {
        let text = """
            summary = "Leans one way."
            [params]
            side = "left"
            [choices.side.left]
            lean = -10
            [choices.side.right]
            lean = 10
            [frame]
            tilt = "= pose + $lean"
            """
        let b = try Behavior(name: "lean", text: text, at: nil)
        XCTAssertEqual(b.params["side"]?.kind, .choice)
        XCTAssertEqual(b.listed("side"), "side (left: left, right)")
    }

    func testBesideWinsOverALibrary() throws {
        try write("summary = \"Beside.\"\n[frame]\nat = \"= pose\"\n", "beside/drift.toml")
        try write("summary = \"Library.\"\n[frame]\nat = \"= pose\"\n", "library/drift.toml")
        try write("summary = \"Only the library's.\"\n[frame]\nat = \"= pose\"\n", "library/bob.toml")
        let catalog = BehaviorCatalog(folders: [scratch.appendingPathComponent("beside"), scratch.appendingPathComponent("library")])
        XCTAssertEqual(try catalog.behavior(named: "drift")?.summary, "Beside.")
        XCTAssertEqual(try catalog.behavior(named: "bob")?.summary, "Only the library's.")
        XCTAssertNil(try catalog.behavior(named: "nothing"))
        // Each name is listed once, with the folder that gives it.
        let entries = catalog.entries
        XCTAssertEqual(entries.filter { $0.name == "drift" }.map { $0.behavior?.summary }, ["Beside."])
        XCTAssertEqual(entries.filter { $0.name == "bob" }.map { $0.behavior?.summary }, ["Only the library's."])
    }

    func testAFileThatDoesNotReadFailsOnlyTheSceneThatUsesIt() throws {
        try write("summary = \"Broken.\"\n", "behaviors/broken.toml")
        try write("summary = \"Fine.\"\n[frame]\nat = \"= pose + [5, 0]\"\n", "behaviors/fine.toml")
        let disc = "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [100, 100]\nsize = 40\n"
        try write("size = [400, 400]\nend = 1\n" + disc + "behave = \"fine\"\n", "uses-fine.liven")
        try write("size = [400, 400]\nend = 1\n" + disc + "behave = \"broken\"\n", "uses-broken.liven")
        XCTAssertNoThrow(try loadDrawing(scene: scratch.appendingPathComponent("uses-fine.liven")))
        XCTAssertThrowsError(try loadDrawing(scene: scratch.appendingPathComponent("uses-broken.liven"))) { error in
            XCTAssertTrue("\(error)".contains("behaviors/broken.toml"), "\(error)")
        }
    }

    func testTheListing() throws {
        try write(orbit, "behaviors/orbit.toml")
        let catalog = BehaviorCatalog(folders: [scratch.appendingPathComponent("behaviors")])
        try write("summary = \"Broken.\"\n", "behaviors/zz.toml")
        let lines = BehaviorCatalog.text(behaviors: catalog.entries)
        let first = try XCTUnwrap(lines.first { $0.hasPrefix("orbit ") })
        XCTAssertTrue(first.hasPrefix("orbit         Circles a point or a thing.  ("), first)
        XCTAssertTrue(lines.contains("              params: around (place, required), period (4), radius (120)"), "\(lines)")
        XCTAssertTrue(lines.contains { $0.hasPrefix("zz            does not read: ") }, "\(lines)")
        XCTAssertEqual(lines.last, "use: behave = \"wiggle\", or behave = { use = \"orbit\", around = \"sun\", radius = 80 }, or a list of them, applied in order")
    }

    func testTheBuiltInsListing() throws {
        let lines = BehaviorCatalog.text(behaviors: BehaviorCatalog(folders: []).entries)
        for b in BehaviorCatalog.builtIn {
            let first = try XCTUnwrap(lines.firstIndex { $0.hasPrefix(b.name + " ") }, b.name)
            XCTAssertEqual(lines[first], b.name.padding(toLength: 14, withPad: " ", startingAt: 0) + b.summary, "a built-in names no folder")
            XCTAssertTrue(lines[first + 1].hasPrefix("              params: "), b.name)
        }
        XCTAssertEqual(lines.filter { !$0.hasPrefix(" ") && !$0.hasPrefix("use:") }.count, 12)
        XCTAssertTrue(lines.contains("              params: around (place, required), period (4), phase (0), radius (120)"), "\(lines)")
        XCTAssertTrue(lines.contains("              params: from (time, 0), gravity ([0, 1500])"), "\(lines)")
        XCTAssertTrue(lines.contains("              params: face (no: no, yes), speed (0), start (0), thing (thing, required), turns (0.25)"), "\(lines)")
        XCTAssertTrue(lines.last!.hasPrefix("use: behave = \"wiggle\""))
    }
}
