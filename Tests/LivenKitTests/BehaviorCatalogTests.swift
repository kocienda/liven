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
        XCTAssertTrue(refusal("summary = \"s\"\n[frame]\nat = \"= pose\"\ndeep = \"= 1\"\n").contains("deep"))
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
        XCTAssertEqual(lines.last, "use: behave = \"jitter\", or behave = { use = \"orbit\", around = \"sun\", radius = 80 }, or a list of them, applied in order")
    }

    func testTheBuiltInsListing() throws {
        let lines = BehaviorCatalog.text(behaviors: BehaviorCatalog(folders: []).entries)
        for b in BehaviorCatalog.builtIn {
            let first = try XCTUnwrap(lines.firstIndex { $0.hasPrefix(b.name + " ") }, b.name)
            XCTAssertEqual(lines[first], b.name.padding(toLength: 14, withPad: " ", startingAt: 0) + b.summary, "a built-in names no folder")
            XCTAssertTrue(lines[first + 1].hasPrefix("              params: "), b.name)
        }
        XCTAssertEqual(lines.filter { !$0.hasPrefix(" ") && !$0.hasPrefix("use:") }.count, BehaviorCatalog.builtIn.count + 3, "each built-in and three headings")
        XCTAssertTrue(lines.contains("              params: amount (1)"), "a carriage behavior takes one param")
        XCTAssertTrue(lines.contains("              params: around (place, required), period (4), phase (0), radius (120)"), "\(lines)")
        XCTAssertTrue(lines.contains("              params: from (time, 0), gravity ([0, 1500])"), "\(lines)")
        XCTAssertTrue(lines.contains("              params: face (no: no, yes), speed (0), start (0), thing (thing, required), turns (0.25)"), "\(lines)")
        XCTAssertTrue(lines.last!.hasPrefix("use: behave = \"jitter\""))
    }

    /// The listing is by family: a heading for each, in order, each built-in under its own, and a folder's file that
    /// says no family under "Other", last.
    func testTheListingIsByFamily() throws {
        try write(orbit, "behaviors/wander.toml")
        let lines = BehaviorCatalog.text(behaviors: BehaviorCatalog(folders: [scratch.appendingPathComponent("behaviors")]).entries)
        let headings = BehaviorCatalog.families.map(\.heading)
        let at = try headings.map { h in try XCTUnwrap(lines.firstIndex(of: h), h) }
        XCTAssertEqual(at, at.sorted(), "the headings in order")
        XCTAssertEqual(headings, ["Carriage: how a thing answers its own motion", "Life: what a thing does standing", "Relation and force", "Other"])
        func under(_ k: Int) -> [String] {
            let end = k + 1 < at.count ? at[k + 1] : lines.count - 1
            return lines[(at[k] + 1)..<end].filter { !$0.hasPrefix(" ") }.map { String($0.prefix { $0 != " " }) }
        }
        let byFamily = ["carriage", "life", "relation"].map { f in BehaviorCatalog.builtIn.filter { $0.family == f }.map(\.name) }
        XCTAssertEqual(byFamily.map(\.count), [6, 9, 12])
        for k in 0..<3 { XCTAssertEqual(under(k), byFamily[k], headings[k]) }
        XCTAssertEqual(under(3), ["wander"])
    }

    // MARK: A file's `family`, `during`, `parts` and a param's `material`

    func testTheNewKeysAreRefused() {
        let frame = "[frame]\nat = \"= pose\"\n"
        XCTAssertTrue(refusal("summary = \"s\"\nfamily = \"motion\"\n" + frame).contains("`behavior b.family` is one of carriage, life, relation, not `motion`"))
        XCTAssertTrue(refusal("summary = \"s\"\nduring = [0]\n" + frame).contains("is two times"))
        XCTAssertTrue(refusal("summary = \"s\"\nduring = [\"$from\", 2]\n[params]\nfrom = 1\n" + frame).contains("`behavior b.during[0]` is `$from`: a time is a number or a `time` param's `$name`"))
        XCTAssertTrue(refusal("summary = \"s\"\nduring = [0, \"$until\"]\n" + frame).contains("`behavior b.during[1]`"))
        XCTAssertTrue(refusal("summary = \"s\"\nduring = [0, 2]\n[physics]\nfrom = 0\n").contains("writes none"))
        XCTAssertTrue(refusal("summary = \"s\"\nparts = true\n[physics]\nfrom = 0\n").contains("beside `physics`"))
        XCTAssertTrue(refusal("summary = \"s\"\nparts = true\n[echo]\ncount = 2\n" + frame).contains("beside `echo`"))
        let collide = "[physics]\ncollide = { bounce = \"$b\" }\n"
        XCTAssertTrue(refusal("summary = \"s\"\n[params]\nb = { kind = \"number\", default = 0.7, material = \"give\" }\n" + collide).contains("one of bounce, friction and weight, not `give`"))
        XCTAssertTrue(refusal("summary = \"s\"\n[params]\nb = { kind = \"number\", material = \"bounce\" }\n" + collide).contains("needs a `default`"))
        XCTAssertTrue(refusal("summary = \"s\"\n[params]\nb = { kind = \"time\", default = 0, material = \"bounce\" }\n" + collide).contains("on a number param"))
        XCTAssertTrue(refusal("summary = \"s\"\n[params]\nb = { kind = \"number\", default = 0.7, material = \"friction\" }\n" + collide).contains("write it whole as `physics.collide.friction`"))
        XCTAssertTrue(refusal("summary = \"s\"\n[params]\nb = { kind = \"number\", default = 0.7, material = \"bounce\" }\n" + collide + "[frame]\nat = \"= pose + [$b, 0]\"\n").contains("and nowhere else"))
        XCTAssertTrue(refusal("summary = \"s\"\n[params]\nb = { kind = \"number\", default = 0.7, material = \"bounce\" }\n[physics]\ncollide = { bounce = \"= $b * 2\" }\n").contains("write it whole"))
    }

    func testTheNewKeysRead() throws {
        let b = try Behavior(name: "b", text: """
            summary = "s"
            family = "life"
            during = ["$from", "$until"]
            [params]
            from = { kind = "time", default = 0 }
            until = { kind = "time", default = "never" }
            [frame]
            at = "= pose + [10 * (t - $from), 0]"
            """, at: nil)
        XCTAssertEqual(b.family, "life")
        XCTAssertEqual(b.listed("until"), "until (time, never)")
        let bounce = try Behavior(name: "b", text: "summary = \"s\"\n[params]\nbounce = { kind = \"number\", default = 0.7, material = \"bounce\" }\n[physics]\ncollide = { bounce = \"$bounce\" }\n", at: nil)
        XCTAssertEqual(bounce.listed("bounce"), "bounce (its material's, else 0.7)")
    }

    let head = "size = [1000, 1000]\nfps = 30\nend = 4\n"

    func disc(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"mover\"\ncolor = \"blue\"\nat = [400, 400]\nsize = 40\n\(keys)\n"
    }

    /// A behavior with a `during` window, beside the same with none.
    let windowed = """
        summary = "Moves right as time runs."
        during = ["$from", "$until"]
        [params]
        from = { kind = "time", default = 0 }
        until = { kind = "time", default = "never" }
        [frame]
        at = "= pose + [100 * t, 0]"
        """
    let unwindowed = """
        summary = "Moves right as time runs."
        [params]
        from = { kind = "time", default = 0 }
        until = { kind = "time", default = "never" }
        [frame]
        at = "= pose + [100 * t, 0]"
        """

    func xs(_ d: Drawing, _ name: String = "mover") throws -> [Double] {
        let run = try XCTUnwrap(d.run(of: .named(name), key: "at"))
        return try run.values.map { v in
            guard case .point(let x, _)? = v else { throw LivenError("no point") }
            return x
        }
    }

    func testADuringWindowHoldsTheTime() throws {
        try write(windowed, "behaviors/rightward.toml")
        let folder = scratch.appendingPathComponent("behaviors")
        let url = scratch.appendingPathComponent("m.liven")
        let held = try xs(try loadDrawing(text: head + disc("behave = { use = \"rightward\", from = 1, until = 2 }"), at: url, behaviors: folder))
        XCTAssertEqual(held.count, 121)
        for (k, x) in held.enumerated() {
            let t = Double(k) / 30
            XCTAssertEqual(x, 400 + 100 * min(max(t, 1), 2), accuracy: 1e-9, "frame \(k)")
        }
        // At its defaults the window is not there: the link is worked out as one with no window.
        let atDefaults = try xs(try loadDrawing(text: head + disc("behave = \"rightward\""), at: url, behaviors: folder))
        try write(unwindowed, "behaviors/rightward.toml")
        let plain = try xs(try loadDrawing(text: head + disc("behave = \"rightward\""), at: url, behaviors: folder))
        XCTAssertEqual(atDefaults, plain)
    }

    func testAWindowBoundsTheQuietSpans() throws {
        try write(windowed, "behaviors/rightward.toml")
        let d = try loadDrawing(text: head + disc("behave = { use = \"rightward\", until = 2 }"), at: scratch.appendingPathComponent("m.liven"),
                                behaviors: scratch.appendingPathComponent("behaviors"))
        let keys = d.frameKeys
        XCTAssertEqual(keys.count, 121)
        XCTAssertEqual(Set(keys[61...]).count, 1, "every frame after 2 s is one quiet span")
        XCTAssertGreaterThan(Set(keys[...60]).count, 30, "it moves before")
    }

    func testNeverIsATimeOnlyDuringReads() throws {
        try write("summary = \"s\"\n[params]\nuntil = { kind = \"time\", default = \"never\" }\n[frame]\nat = \"= pose + [$until, 0]\"\n", "behaviors/bad.toml")
        XCTAssertThrowsError(try loadDrawing(text: head + disc("behave = \"bad\""), at: scratch.appendingPathComponent("m.liven"),
                                             behaviors: scratch.appendingPathComponent("behaviors"))) { error in
            XCTAssertTrue("\(error)".contains("`$until` is `never`, a time only `during` reads"), "\(error)")
        }
    }

    func testAMaterialParamFallsBackToTheThingsMaterial() throws {
        try write("summary = \"s\"\n[params]\nbounce = { kind = \"number\", default = 0.7, material = \"bounce\" }\n[physics]\ncollide = { bounce = \"$bounce\" }\n", "behaviors/springy.toml")
        func bounce(_ keys: String) throws -> Double? {
            let d = try loadDrawing(text: head + disc(keys), at: scratch.appendingPathComponent("m.liven"), behaviors: scratch.appendingPathComponent("behaviors"))
            let s = try XCTUnwrap(d as? Scene)
            return s.actors.first { $0.target == .shape(0) || $0.physics != nil }?.physics?.collide?.bounce
        }
        XCTAssertEqual(try bounce("material = \"rubber\"\nbehave = \"springy\""), 0.85, "a rubber thing bounces as rubber")
        XCTAssertEqual(try bounce("behave = \"springy\""), 0.7, "a thing with no material takes the default")
        XCTAssertEqual(try bounce("material = \"rubber\"\nbehave = { use = \"springy\", bounce = 0.3 }"), 0.3, "a given param wins")
        XCTAssertEqual(try bounce("material = \"rubber\"\nbehave = \"springy\"\nphysics = { collide = { bounce = 0.2 } }"), 0.2, "the thing's own physics wins")
    }

    let lean = "summary = \"Tips each part.\"\nparts = true\n[frame]\ntilt = \"= pose + 10\"\n"

    func testAPartsBehaviorMovesEachPartOfASprite() throws {
        try write(lean, "behaviors/lean.toml")
        let folder = scratch.appendingPathComponent("behaviors")
        let url = scratch.appendingPathComponent("m.liven")
        let sprite = "\n[[shape]]\ncast-member = \"gal\"\nid = \"gal\"\nat = [500, 600]\nsize = 400\n"
        let leaning = try loadDrawing(text: head + sprite + "behave = \"lean\"\n", at: url, behaviors: folder)
        let standing = try loadDrawing(text: head + sprite, at: url, behaviors: folder)
        for part in ["head", "arm-left", "arm-right", "leg-left", "hand-right"] {
            let a = try XCTUnwrap(leaning.run(of: .named("gal/\(part)"), key: "tilt"), part)
            let b = try XCTUnwrap(standing.run(of: .named("gal/\(part)"), key: "tilt"), part)
            for (x, y) in zip(a.values, b.values) {
                guard case .number(let tipped)? = x, case .number(let rest)? = y else { return XCTFail("\(part) has a tilt") }
                XCTAssertEqual(tipped, rest + 10, accuracy: 1e-9, part)
            }
        }
        // The sprite itself is not tipped: the behavior went to its parts.
        if let whole = leaning.run(of: .named("gal"), key: "tilt"), let rest = standing.run(of: .named("gal"), key: "tilt") {
            XCTAssertEqual(whole.values, rest.values)
        }
        XCTAssertThrowsError(try loadDrawing(text: head + disc("behave = \"lean\""), at: url, behaviors: folder)) { error in
            XCTAssertTrue("\(error)".contains("moves a sprite's parts: put it on a sprite"), "\(error)")
        }
    }

    func testTwoUsesThatDifferInTheirPartsBehaviorsDoNotShareParts() throws {
        try write(lean, "behaviors/lean.toml")
        try write("summary = \"Tips each part back.\"\nparts = true\n[frame]\ntilt = \"= pose - 10\"\n", "behaviors/back.toml")
        let text = head + "\n[[shape]]\ncast-member = \"gal\"\nid = \"a\"\nat = [300, 600]\nsize = 300\nbehave = \"lean\"\n"
            + "\n[[shape]]\ncast-member = \"gal\"\nid = \"b\"\nat = [700, 600]\nsize = 300\nbehave = \"back\"\n"
        let d = try loadDrawing(text: text, at: scratch.appendingPathComponent("m.liven"), behaviors: scratch.appendingPathComponent("behaviors"))
        guard case .number(let a)? = d.run(of: .named("a/head"), key: "tilt")?.values.first,
              case .number(let b)? = d.run(of: .named("b/head"), key: "tilt")?.values.first else { return XCTFail("both heads tilt") }
        XCTAssertEqual(a - b, 20, accuracy: 1e-9)
    }
}
