import XCTest
@testable import LivenKit

/// The upgrade step: a file written in names Liven no longer writes is read as the same file in today's names.
/// These tests write the old key on purpose; it is the step's whole subject.
final class UpgradeTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-upgrade-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// `old` upgraded in place, with what was renamed.
    func upgraded(_ old: String) throws -> (text: String, report: Upgrade.Report) {
        var file = try SceneFile(text: old)
        let report = try Upgrade.apply(&file)
        return (file.text, report)
    }

    /// Each way a file may write the old key, with the same text in the new name and the table that holds it.
    let forms: [(old: String, new: String, address: String)] = [
        ("[[shape]]\nprop = \"phone\"\nat = [1, 2]\n", "[[shape]]\ncast-member = \"phone\"\nat = [1, 2]\n", "shape[0]"),
        ("shape = [{kind = \"disc\"}, {prop = \"phone\", at = [1, 2]}]\n", "shape = [{kind = \"disc\"}, {cast-member = \"phone\", at = [1, 2]}]\n", "shape[1]"),
        ("[template.x]\nprop = \"phone\"\n", "[template.x]\ncast-member = \"phone\"\n", "template.x"),
        ("template.x.prop = \"phone\"\n", "template.x.cast-member = \"phone\"\n", "template.x"),
        ("[template]\nx = {prop = \"phone\", size = 90}\n", "[template]\nx = {cast-member = \"phone\", size = 90}\n", "template.x"),
        ("[shot.a]\nkind = \"graphic\"\n\n[[shot.a.shape]]\nprop = \"phone\"\n", "[shot.a]\nkind = \"graphic\"\n\n[[shot.a.shape]]\ncast-member = \"phone\"\n", "shot.a.shape[0]"),
        ("[[form.small.shape]]\nprop = \"phone\"\n", "[[form.small.shape]]\ncast-member = \"phone\"\n", "form.small.shape[0]"),
    ]

    func testEachFormOfTheOldKeyIsRenamed() throws {
        for form in forms {
            let made = try upgraded(form.old)
            XCTAssertEqual(made.text, form.new)
            XCTAssertEqual(made.report, Upgrade.Report(renamed: [.init(address: form.address, old: "prop", new: "cast-member")]), form.old)
        }
    }

    /// The lossless path and the values path find the same keys: the values of the upgraded file are the upgraded
    /// values of the file as written, and the two report the same.
    func testTheTwoPathsAgree() throws {
        for form in forms {
            let written = try SceneFile(text: form.old)
            let made = try upgraded(form.old)
            let viaValues = try Upgrade.values(written.values)
            XCTAssertEqual(viaValues as NSDictionary, try SceneFile(text: made.text).values as NSDictionary, form.old)
            XCTAssertEqual(try Upgrade.values(of: written) as NSDictionary, viaValues as NSDictionary)
            XCTAssertEqual(try Upgrade.report(written.values), made.report)
            XCTAssertEqual(written.text, form.old, "reading a file's upgraded values leaves the file as it is")
        }
    }

    func testNotesAndSpacingSurvive() throws {
        let old = """
        # A scene.
        size = [1080, 1920]   # tall

        [[shape]]
        # The phone.
        prop   =   "phone"   # from props/
        at = [1, 2]

        [[shape]]
        kind = "disc"
        """
        XCTAssertEqual(try upgraded(old).text, old.replacingOccurrences(of: "prop   =", with: "cast-member   ="))
    }

    func testAFileWithNoOldKeyIsUntouched() throws {
        let text = "size = [100, 100]\n\n[[shape]]\ncast-member = \"phone\"   # current\n\n[[shape]]\nkind = \"disc\"\n"
        let made = try upgraded(text)
        XCTAssertEqual(made.text, text)
        XCTAssertTrue(made.report.isEmpty)
        let values = try SceneFile(text: text).values
        XCTAssertEqual(try Upgrade.values(values) as NSDictionary, values as NSDictionary)
    }

    func testAMixInOneEntryIsRefusedWithBothNamed() throws {
        let text = "[[shape]]\nkind = \"disc\"\n\n[[shape]]\nprop = \"phone\"\ncast-member = \"phone\"\n"
        let refusal = "`shape[1]` writes both `prop`, the old name, and `cast-member`; keep `cast-member`"
        var file = try SceneFile(text: text)
        XCTAssertThrowsError(try Upgrade.apply(&file)) { XCTAssertEqual("\($0)", refusal) }
        XCTAssertEqual(file.text, text)
        XCTAssertThrowsError(try Upgrade.values(file.values)) { XCTAssertEqual("\($0)", refusal) }
        XCTAssertThrowsError(try Upgrade.report(file.values)) { XCTAssertEqual("\($0)", refusal) }
    }

    func testOldAndNewKeysInSeparateEntriesUpgrade() throws {
        let made = try upgraded("[[shape]]\nprop = \"phone\"\n\n[[shape]]\ncast-member = \"lamp\"\n")
        XCTAssertEqual(made.text, "[[shape]]\ncast-member = \"phone\"\n\n[[shape]]\ncast-member = \"lamp\"\n")
        XCTAssertEqual(made.report.renamed.map(\.address), ["shape[0]"])
    }

    /// The step is scoped by address: a param, a `with` value and a data row's field spelled as the old key are a
    /// file's own names, and stay.
    func testTheSameSpellingElsewhereIsLeftAlone() throws {
        let text = """
        [params]
        prop = "ink"

        [[data.team]]
        prop = "red"

        [[shape]]
        cast-member = "phone"
        with.prop = "blue"

        [group.prop]
        at = [1, 2]
        """
        let made = try upgraded(text)
        XCTAssertEqual(made.text, text)
        XCTAssertTrue(made.report.isEmpty)
    }

    func testAJSONScenesValuesAreUpgraded() throws {
        let json = #"{"size": [100, 100], "shape": [{"kind": "disc"}, {"prop": "phone", "with": {"prop": 1}}], "template": {"x": {"prop": "lamp"}}}"#
        let values = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        let made = try Upgrade.values(values)
        let shapes = try XCTUnwrap(made["shape"] as? [[String: Any]])
        XCTAssertEqual(shapes[1]["cast-member"] as? String, "phone")
        XCTAssertNil(shapes[1]["prop"])
        XCTAssertEqual((shapes[1]["with"] as? [String: Any])?["prop"] as? Int, 1)
        XCTAssertEqual(((made["template"] as? [String: Any])?["x"] as? [String: Any])?["cast-member"] as? String, "lamp")
        XCTAssertEqual(try Upgrade.report(values).renamed.map(\.address), ["shape[1]", "template.x"])
    }

    func testAFileReadUpgradedSavesOverTheBytesRead() throws {
        let url = scratch.appendingPathComponent("old.liven")
        let old = "[[shape]]\nprop = \"phone\"\n"
        try old.write(to: url, atomically: true, encoding: .utf8)
        var (file, report) = try SceneFile.upgraded(contentsOf: url)
        XCTAssertEqual(report.renamed.count, 1)
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), old, "reading writes nothing")
        try file.save()
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "[[shape]]\ncast-member = \"phone\"\n")
    }

    // MARK: Values

    /// Each way a file may write an old value, with the same text in the new value and what the report says.
    let valueForms: [(old: String, new: String, renamed: Upgrade.Report.Renamed)] = [
        // A trailing note keeps its column, as every edit of `SceneFile` keeps it.
        ("[shot.a]\nkind = \"scene\"   # whole frame\nnote = \"x\"\n", "[shot.a]\nkind = \"graphic\" # whole frame\nnote = \"x\"\n",
         .init(address: "shot.a", old: "kind = \"scene\"", new: "kind = \"graphic\"")),
        ("shot.a.kind = \"scene\"\n", "shot.a.kind = \"graphic\"\n", .init(address: "shot.a", old: "kind = \"scene\"", new: "kind = \"graphic\"")),
        ("[shot]\na = {kind = \"scene\", length = 2}\n", "[shot]\na = {kind = \"graphic\", length = 2}\n", .init(address: "shot.a", old: "kind = \"scene\"", new: "kind = \"graphic\"")),
        ("[shot.a]\nkind = \"full\"    # whole frame\nnote = \"x\"\n", "[shot.a]\nkind = \"graphic\" # whole frame\nnote = \"x\"\n",
         .init(address: "shot.a", old: "kind = \"full\"", new: "kind = \"graphic\"")),
        ("shot.a.kind = \"full\"\n", "shot.a.kind = \"graphic\"\n", .init(address: "shot.a", old: "kind = \"full\"", new: "kind = \"graphic\"")),
        ("[shot]\na = {kind = \"full\", length = 2}\n", "[shot]\na = {kind = \"graphic\", length = 2}\n", .init(address: "shot.a", old: "kind = \"full\"", new: "kind = \"graphic\"")),
        ("# A scene.\nchoreography = \"scene\"\nsize = [10, 10]\n", "# A scene.\nchoreography = \"movie\"\nsize = [10, 10]\n", .init(address: "", old: "choreography = \"scene\"", new: "choreography = \"movie\"")),
    ]

    func testEachFormOfAnOldValueIsRewrittenAndNothingElse() throws {
        for form in valueForms {
            let made = try upgraded(form.old)
            XCTAssertEqual(made.text, form.new, form.old)
            XCTAssertEqual(made.report, Upgrade.Report(renamed: [form.renamed]), form.old)
            let written = try SceneFile(text: form.old)
            XCTAssertEqual(try Upgrade.values(written.values) as NSDictionary, try SceneFile(text: form.new).values as NSDictionary, form.old)
            XCTAssertEqual(try Upgrade.report(written.values), made.report)
        }
    }

    func testAKeyAndAValueInOneFileAreBothUpgraded() throws {
        let old = "choreography = \"scene\"\n\n[shot.b]\nkind = \"scene\"\n\n[shot.a]\nkind = \"split\"\n\n[[shot.b.shape]]\nprop = \"phone\"\n"
        let made = try upgraded(old)
        XCTAssertEqual(made.text, "choreography = \"movie\"\n\n[shot.b]\nkind = \"graphic\"\n\n[shot.a]\nkind = \"split\"\n\n[[shot.b.shape]]\ncast-member = \"phone\"\n")
        XCTAssertEqual(made.report.renamed.map(\.address), ["shot.b.shape[0]", "shot.b", ""])
    }

    /// The whole-frame shot was written `scene`, then `full`: a file written either way, or both ways in its shots,
    /// arrives at `graphic` in one pass, each old word going straight to today's.
    func testBothOldWordsForTheWholeFrameShotArriveAtGraphic() throws {
        let old = "[shot.a]\nkind = \"scene\"\nlength = 1\n\n[shot.b]\nkind = \"full\"\nlength = 1\n\n[shot.c]\nkind = \"camera\"\nlength = 1\n"
        let made = try upgraded(old)
        XCTAssertEqual(made.text, old.replacingOccurrences(of: "\"scene\"", with: "\"graphic\"").replacingOccurrences(of: "\"full\"", with: "\"graphic\""))
        XCTAssertEqual(made.report.renamed.map(\.old), ["kind = \"scene\"", "kind = \"full\""])
        XCTAssertEqual(made.report.renamed.map(\.new), ["kind = \"graphic\"", "kind = \"graphic\""])
        // The engine reads either word as the one kind, and today's word needs no upgrade.
        let read = try Upgrade.values(SceneFile(text: old).values)
        XCTAssertEqual(((read["shot"] as? [String: Any])?["a"] as? [String: Any])?["kind"] as? String, "graphic")
        XCTAssertEqual(((read["shot"] as? [String: Any])?["b"] as? [String: Any])?["kind"] as? String, "graphic")
        XCTAssertTrue(try Upgrade.report(SceneFile(text: made.text).values).isEmpty)
    }

    /// The table of a movie's shots had an old name and is `[shots]`: written as a header or as dotted keys, it is
    /// renamed where it stands, and the engine reads the movie's shots from it unsaved; a file that writes both is
    /// refused.
    func testTheShotsTableIsRenamedFromItsOldName() throws {
        let header = "size = [200, 200]\n\n[breakdown]\nshoot = \"camera\"\nscrim = { opacity = 0.4 }\n\n[shot.a]\nkind = \"camera\"\nlength = 1\n"
        let made = try upgraded(header)
        XCTAssertEqual(made.text, header.replacingOccurrences(of: "[breakdown]", with: "[shots]"))
        XCTAssertEqual(made.report, Upgrade.Report(renamed: [.init(address: "", old: "breakdown", new: "shots")]))
        let dotted = "size = [200, 200]\nbreakdown.shoot = \"voice-over\"\nbreakdown.scrim.opacity = 0.4\n\n[shot.a]\nkind = \"graphic\"\nlength = 1\n"
        XCTAssertEqual(try upgraded(dotted).text, dotted.replacingOccurrences(of: "breakdown.", with: "shots."))
        let drawing = try loadDrawing(text: dotted, at: scratch.appendingPathComponent("old.liven"))
        XCTAssertEqual(drawing.shots?.shoot, .voiceOver)
        XCTAssertTrue(try Upgrade.report(SceneFile(text: try upgraded(dotted).text).values).isEmpty)
        // Both tables at once is a mistake to name, not a choice to make.
        let both = "[breakdown]\nshoot = \"camera\"\n\n[shots]\nshoot = \"camera\"\n\n[shot.a]\nkind = \"camera\"\nlength = 1\n"
        var file = try SceneFile(text: both)
        XCTAssertThrowsError(try Upgrade.apply(&file)) {
            XCTAssertEqual("\($0)", "the file writes both `breakdown`, the old name, and `shots`; keep `shots`")
        }
        XCTAssertEqual(file.text, both)
    }

    /// A value is renamed only in the tables its row names: the same word under the same key anywhere else is the
    /// file's own, and stays.
    func testTheSameValueElsewhereIsLeftAlone() throws {
        let text = """
        choreography = "pile"

        [params]
        kind = "scene"

        [[data.team]]
        kind = "scene"
        choreography = "scene"

        [[shape]]
        cast-member = "phone"
        with.kind = "scene"

        [group.g]
        choreography = "scene"

        [shot.a]
        kind = "overlay"
        note = "scene"
        """
        let made = try upgraded(text)
        XCTAssertEqual(made.text, text)
        XCTAssertTrue(made.report.isEmpty)
    }

    /// The behavior `wiggle` is `jitter`: a thing that puts it on itself by name, as a table's `use` or in a list,
    /// in a shape, a group, a shot's shape or a template, reads it as `jitter`, a row a rename, and the file written
    /// says `jitter` there and nothing else changes; the accent move `wiggle` keeps its name.
    func testTheBehaviorWiggleIsReadAsJitter() throws {
        let old = """
        size = [200, 200]

        [[shape]]
        kind = "disc"
        behave = "wiggle"
        accent = "wiggle"

        [[shape]]
        kind = "disc"
        behave = { use = "wiggle" }
        accent = { move = "wiggle", at = 1 }

        [group.g]
        behave = ["wiggle", { use = "wiggle", amount = 4 }, "bob"]

        [shot.a]
        kind = "graphic"
        length = 1

        [[shot.a.shape]]
        kind = "rect"
        behave = ["bob", "wiggle"]

        [template.t]
        kind = "disc"
        behave = { use = "wiggle", seed = 2 }
        """
        let made = try upgraded(old)
        XCTAssertEqual(made.text, old
            .replacingOccurrences(of: "behave = \"wiggle\"", with: "behave = \"jitter\"")
            .replacingOccurrences(of: "use = \"wiggle\"", with: "use = \"jitter\"")
            .replacingOccurrences(of: "[\"wiggle\", {", with: "[\"jitter\", {")
            .replacingOccurrences(of: "[\"bob\", \"wiggle\"]", with: "[\"bob\", \"jitter\"]"))
        XCTAssertTrue(made.text.contains("accent = \"wiggle\""))
        XCTAssertTrue(made.text.contains("accent = { move = \"wiggle\", at = 1 }"))
        XCTAssertEqual(Set(made.report.renamed.map(\.address)), [
            "shape[0]", "shape[1].behave", "group.g.behave[0]", "group.g.behave[1]", "shot.a.shape[0].behave[1]", "template.t.behave",
        ])
        XCTAssertEqual(Set(made.report.renamed.map(\.new)), ["behave = \"jitter\"", "use = \"jitter\""])
        // The parsed values come out the same, and the file written needs nothing more.
        let written = try SceneFile(text: old)
        XCTAssertEqual(try Upgrade.values(written.values) as NSDictionary, try SceneFile(text: made.text).values as NSDictionary)
        XCTAssertEqual(try Upgrade.report(written.values), made.report)
        XCTAssertTrue(try Upgrade.report(SceneFile(text: made.text).values).isEmpty)
    }

    /// A value has one spelling in one place: one address written twice, a dotted key and a header, is refused by
    /// the reader before the step sees it, so there is no mix of an old value and a new one to refuse.
    func testOneAddressCannotHoldTheOldValueAndTheNew() throws {
        XCTAssertThrowsError(try SceneFile(text: "shot.x.kind = \"scene\"\n\n[shot.x]\nkind = \"graphic\"\n"))
        XCTAssertThrowsError(try SceneFile(text: "[shot.x]\nkind = \"full\"\nkind = \"graphic\"\n"))
    }

    func testTheCommandSaysTheValuesItRewrites() throws {
        let url = scratch.appendingPathComponent("talk.liven")
        let old = "choreography = \"scene\"\n\n[shot.a]\nkind = \"scene\"\n\n[shot.b]\nkind = \"scene\"\n"
        try old.write(to: url, atomically: true, encoding: .utf8)
        let dry = Upgrade.run([url.path], dryRun: true)
        XCTAssertEqual(dry.lines, ["\(url.path): would rename kind = \"scene\" → kind = \"graphic\" ×2, choreography = \"scene\" → choreography = \"movie\" ×1"])
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), old)
        XCTAssertEqual(Upgrade.run([url.path]).summary, "1 files upgraded, 0 refused, 0 already current")
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "choreography = \"movie\"\n\n[shot.a]\nkind = \"graphic\"\n\n[shot.b]\nkind = \"graphic\"\n")
    }

    // MARK: Through the engine's reads

    /// `text` with every use written in the old key, and in the new, whichever it says today.
    func spellings(_ text: String) -> (old: String, new: String) {
        let new = text.replacingOccurrences(of: "\nprop = ", with: "\ncast-member = ")
        return (new.replacingOccurrences(of: "\ncast-member = ", with: "\nprop = "), new)
    }

    func pixels(_ drawing: Drawing, at t: Double) throws -> Data {
        try XCTUnwrap(try drawing.image(at: t, panels: []).dataProvider?.data as Data?)
    }

    func testAnOldSceneDrawsAsTheSameSceneInTheNewName() throws {
        let url = package.appendingPathComponent("Examples/chirp.toml")
        let (old, new) = spellings(try String(contentsOf: url, encoding: .utf8))
        XCTAssertTrue(old.contains("\nprop = \"phone\""))
        XCTAssertTrue(new.contains("\ncast-member = \"phone\""))
        let a = try loadDrawing(text: old, at: url), b = try loadDrawing(text: new, at: url)
        for t in [0.5, 3.0, 6.5] {
            try autoreleasepool { XCTAssertEqual(try pixels(a, at: t), try pixels(b, at: t), "t = \(t)") }
        }
    }

    /// A copy of `Examples/series/` in the scratch folder, its files written in the old key or the new.
    func series(old: Bool) throws -> URL {
        let folder = scratch.appendingPathComponent(old ? "series-old" : "series-new")
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/series"), to: folder)
        for name in ["show.liven", "shots/opening.liven", "shots/closing.liven"] {
            let file = folder.appendingPathComponent(name)
            let both = spellings(try String(contentsOf: file, encoding: .utf8))
            try (old ? both.old : both.new).write(to: file, atomically: true, encoding: .utf8)
        }
        return folder
    }

    func testAnOldReferredFileIsRead() throws {
        let oldFolder = try series(old: true), newFolder = try series(old: false)
        XCTAssertTrue(try String(contentsOf: oldFolder.appendingPathComponent("show.liven"), encoding: .utf8).contains("\nprop = "))
        for shot in ["shots/opening.liven", "shots/closing.liven"] {
            let a = try loadDrawing(scene: oldFolder.appendingPathComponent(shot)), b = try loadDrawing(scene: newFolder.appendingPathComponent(shot))
            XCTAssertEqual(try pixels(a, at: 1), try pixels(b, at: 1), shot)
        }
    }

    func testAnOldHostSceneOfACastMemberDrawnAloneIsRead() throws {
        let member = package.appendingPathComponent("Examples/props/phone.toml")
        let text = spellings(try String(contentsOf: package.appendingPathComponent("Examples/chirp.toml"), encoding: .utf8))
        let oldHost = scratch.appendingPathComponent("old.toml"), newHost = scratch.appendingPathComponent("new.toml")
        try text.old.write(to: oldHost, atomically: true, encoding: .utf8)
        try text.new.write(to: newHost, atomically: true, encoding: .utf8)
        let shapes = try XCTUnwrap(try SceneFile(text: text.new).values["shape"] as? [[String: Any]])
        let n = try XCTUnwrap(shapes.firstIndex { $0["cast-member"] as? String == "phone" })
        let use = SceneFile.Address([.key("shape"), .index(n)])
        let a = try loadDrawing(castMember: member, scene: oldHost, use: use), b = try loadDrawing(castMember: member, scene: newHost, use: use)
        XCTAssertEqual(try pixels(a, at: 0), try pixels(b, at: 0))
    }

    func testAnOldJSONSceneIsRead() throws {
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        try "[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = 80\ncolor = \"#ff0000\"\n".write(to: scratch.appendingPathComponent("props/dot.toml"), atomically: true, encoding: .utf8)
        func scene(_ key: String) -> String { #"{"size": [200, 200], "end": 1, "shape": [{"\#(key)": "dot", "at": [100, 100]}]}"# }
        let url = scratch.appendingPathComponent("scene.json")
        let a = try loadDrawing(text: scene("prop"), at: url), b = try loadDrawing(text: scene("cast-member"), at: url)
        XCTAssertEqual(try pixels(a, at: 0), try pixels(b, at: 0))
    }

    func testASceneThatMixesTheKeysIsRefusedWithItsPath() throws {
        let url = scratch.appendingPathComponent("mix.liven")
        let text = "size = [200, 200]\n\n[[shape]]\nprop = \"dot\"\ncast-member = \"dot\"\n"
        XCTAssertThrowsError(try loadDrawing(text: text, at: url)) {
            XCTAssertEqual("\($0)", "\(url.path): `shape[0]` writes both `prop`, the old name, and `cast-member`; keep `cast-member`")
        }
    }

    func testACastMemberThatMixesTheKeysIsRefusedWithItsName() throws {
        let text = "[template.x]\nprop = \"dot\"\ncast-member = \"dot\"\n\n[[shape]]\nkind = \"disc\"\n"
        XCTAssertThrowsError(try CastMemberFile(name: "pair", text: text)) {
            XCTAssertEqual("\($0)", "cast member `pair` (pair.toml): `template.x` writes both `prop`, the old name, and `cast-member`; keep `cast-member`")
        }
    }

    /// The step upgrades values the reader has parsed, so a file that does not read is refused by the reader, in
    /// the reader's own words.
    func testASceneThatDoesNotReadIsRefusedInTheReadersWords() throws {
        let text = "size = [200, 200\n\n[[shape]]\nprop = \"dot\"\n"
        var readers = ""
        XCTAssertThrowsError(try TOML.parse(text)) { readers = "\($0)" }
        XCTAssertFalse(readers.isEmpty)
        XCTAssertThrowsError(try loadDrawing(text: text, at: scratch.appendingPathComponent("broken.liven"))) { XCTAssertEqual("\($0)", readers) }
    }

    // MARK: `liven upgrade`

    /// A folder of one file of each kind the command meets, and what each holds.
    func folder(mix: Bool) throws -> [String: String] {
        var files = [
            "a-old.liven": "size = [100, 100]\n\n[[shape]]\nprop = \"phone\"   # the phone\nat = [1, 2]\n\n[template.x]\nprop = \"phone\"\n",
            "c-old.json": #"{"size": [100, 100], "shape": [{"prop": "phone", "at": [1, 2]}]}"#,
            "d.words.json": #"{"words": [{"text": "prop", "start": 0, "end": 1}]}"#,
            "e-current.toml": "[[shape]]\ncast-member = \"phone\"\nat = [1, 2]\n",
            ".build/skipped.liven": "[[shape]]\nprop = \"phone\"\n",
        ]
        if mix { files["b-mix.liven"] = "[[shape]]\nprop = \"phone\"\ncast-member = \"phone\"\n" }
        for (name, text) in files {
            let url = scratch.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        }
        return files
    }

    func bytes(_ files: [String: String]) throws -> [String: Data] {
        try files.reduce(into: [:]) { $0[$1.key] = try Data(contentsOf: scratch.appendingPathComponent($1.key)) }
    }

    func testTheCommandSaysALineForEachFileThatNeededOrRefusedAnything() throws {
        let files = try folder(mix: true)
        let before = try bytes(files)
        let at = scratch.path

        let dry = Upgrade.run([at], dryRun: true)
        XCTAssertEqual(dry.lines, [
            "\(at)/a-old.liven: would rename prop → cast-member ×2",
            "\(at)/b-mix.liven: refused: `shape[0]` writes both `prop`, the old name, and `cast-member`; keep `cast-member`",
            "\(at)/c-old.json: upgraded as it is read; a .json file is not rewritten",
        ])
        XCTAssertEqual(dry.summary, "2 files upgraded, 1 refused, 1 already current")
        XCTAssertEqual(dry.status, 1)
        XCTAssertEqual(try bytes(files), before, "a dry run writes nothing")

        let run = Upgrade.run([at])
        XCTAssertEqual(run.lines, [dry.lines[0].replacingOccurrences(of: "would rename ", with: ""), dry.lines[1], dry.lines[2]])
        XCTAssertEqual(run.summary, dry.summary)
        XCTAssertEqual(run.status, 1)
        var after = before
        after["a-old.liven"] = Data(files["a-old.liven"]!.replacingOccurrences(of: "\nprop = ", with: "\ncast-member = ").utf8)
        XCTAssertEqual(try bytes(files), after, "only the old scene is written, and only its keys")
    }

    func testTheCommandRunTwiceFindsEveryFileCurrent() throws {
        _ = try folder(mix: false)
        let first = Upgrade.run([scratch.path])
        XCTAssertEqual(first.summary, "2 files upgraded, 0 refused, 1 already current")
        XCTAssertEqual(first.status, 0)
        // The `.json` scene still holds the old key, since it is never written, and says so again.
        let second = Upgrade.run([scratch.path])
        XCTAssertEqual(second.lines, ["\(scratch.path)/c-old.json: upgraded as it is read; a .json file is not rewritten"])
        XCTAssertEqual(second.summary, "1 files upgraded, 0 refused, 2 already current")
        XCTAssertEqual(second.status, 0)
    }

    func testTheCommandTakesAFileByNameAndRefusesWhatItCannotRead() throws {
        _ = try folder(mix: false)
        let old = scratch.appendingPathComponent("a-old.liven").path, gone = scratch.appendingPathComponent("gone.liven").path
        let broken = scratch.appendingPathComponent("broken.toml")
        try "[[shape]\n".write(to: broken, atomically: true, encoding: .utf8)
        let run = Upgrade.run([old, gone, broken.path], dryRun: true)
        XCTAssertEqual(run.lines.count, 3)
        XCTAssertEqual(run.lines[0], "\(old): would rename prop → cast-member ×2")
        XCTAssertEqual(run.lines[1], "\(gone): refused: no such file or folder")
        XCTAssertTrue(run.lines[2].hasPrefix("\(broken.path): refused: "), run.lines[2])
        XCTAssertEqual(run.status, 1)
    }
}
