import XCTest
@testable import LivenKit

/// A scene's `refer`: the scene files it shares with, whose frame, rate, look, physics, templates, data, cells and
/// Bingo names are laid under its own.
final class ReferTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-refer-\(UUID().uuidString)").standardizedFileURL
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

    func load(_ path: String) throws -> Scene {
        guard let s = try loadDrawing(scene: scratch.appendingPathComponent(path)) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func refused(_ path: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        do {
            _ = try loadDrawing(scene: scratch.appendingPathComponent(path))
            XCTFail("expected a refusal", file: file, line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    let disc = "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 40\nat = [100, 100]\n"

    let show = """
    size = [640, 360]
    fps = 24

    [style]
    name = "default"

    [style.ground]
    color = "#112233"

    """

    func testASceneTakesSizeRateAndStyleFromTheFileItRefersTo() throws {
        try write(show, "show.liven")
        try write("refer = \"show.liven\"\n" + disc, "a.liven")
        let s = try load("a.liven")
        XCTAssertEqual(s.env.width, 640)
        XCTAssertEqual(s.env.height, 360)
        XCTAssertEqual(s.env.fps, 24)
        XCTAssertEqual(s.env.style.name, "default")

        try write("refer = \"show.liven\"\nsize = [200, 100]\n" + disc, "b.liven")
        let own = try load("b.liven")
        XCTAssertEqual(own.env.width, 200, "the scene's own size wins")
        XCTAssertEqual(own.env.fps, 24)
    }

    func testStyleOverridesMergeTableIntoTable() throws {
        try write(show, "show.liven")
        let text = "refer = \"show.liven\"\n[style.shadow]\nopacity = 0.5\n"
        let url = try write(text, "a.liven")
        let r = try Refer.resolve(try sceneValues(text, at: url), text: text, at: url)
        let style = try XCTUnwrap(r.values["style"] as? [String: Any])
        XCTAssertEqual(style["name"] as? String, "default")
        XCTAssertEqual((style["ground"] as? [String: Any])?["color"] as? String, "#112233")
        XCTAssertEqual((style["shadow"] as? [String: Any])?["opacity"] as? Double, 0.5)
        XCTAssertEqual(r.referral?.given["style.ground"], scratch.appendingPathComponent("show.liven"))
        XCTAssertNil(r.referral?.given["style.shadow"], "what the scene writes is not given")
    }

    func testTemplatesDataAndCellsAreGivenByName() throws {
        try write(show + """
        [template.dot]
        kind = "disc"
        color = "red"
        size = 30

        [template.box]
        kind = "rect"
        color = "red"
        size = [10, 10]

        [data]
        scores = [1, 2, 3]
        names = ["a", "b"]

        [cells]
        top = [0, 0, 640, 100]
        side = [0, 0, 10, 10]

        """, "show.liven")
        try write("""
        refer = "show.liven"

        [template.box]
        kind = "rect"
        color = "green"
        size = [20, 20]

        [data]
        names = ["x"]

        [cells]
        side = [1, 2, 3, 4]

        [[shape]]
        like = "dot"
        at = [50, 50]

        [[shape]]
        like = "box"
        at = [80, 80]

        """, "a.liven")
        let s = try load("a.liven")
        XCTAssertEqual(s.actors.count, 2)
        XCTAssertEqual(s.actors[0].kind, "disc", "a referred template is read")
        XCTAssertEqual(s.actors[1].w, 20, accuracy: 1e-9, "the scene's own template of a name wins whole")
        XCTAssertEqual(s.env.data.lists["scores"]?.count, 3)
        XCTAssertEqual(s.env.data.lists["names"]?.count, 1, "the scene's own list of a name wins whole")
        XCTAssertEqual(s.env.bindings.cells["top"], [0, 0, 640, 100])
        XCTAssertEqual(s.env.bindings.cells["side"], [1, 2, 3, 4])
        XCTAssertEqual(s.env.referral?.castings.count, 0)
    }

    func testABingoLetFromTheReferredFileIsOfferedBelowTheScenesOwn() throws {
        try write("bingo = \"let gap = 40\"\n" + show, "show.liven")
        let at = "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = \"= [gap, gap]\"\n"
        try write("refer = \"show.liven\"\n" + at, "a.liven")
        XCTAssertEqual(try load("a.liven").restFrame(try load("a.liven").actors[0]).x, 40, accuracy: 1e-9)

        try write("refer = \"show.liven\"\nbingo = \"let gap = 7\"\n" + at, "b.liven")
        let own = try load("b.liven")
        XCTAssertEqual(own.restFrame(own.actors[0]).x, 7, accuracy: 1e-9, "the scene's own `let` wins")

        try write("let gap = 99\n", "bingo/shared.bingo")
        let beside = try load("a.liven")
        XCTAssertEqual(beside.restFrame(beside.actors[0]).x, 40, accuracy: 1e-9, "a referred block is above `bingo/` beside the scene")
    }

    func testThePictureAndItsTimingAreNeverGiven() throws {
        try write("end = 9\n" + show + """

        [beats]
        hit = 1.5

        [[shape]]
        kind = "rect"
        color = "red"
        size = [10, 10]
        at = [5, 5]

        """, "show.liven")
        try write("refer = \"show.liven\"\n" + disc, "a.liven")
        let s = try load("a.liven")
        XCTAssertEqual(s.actors.count, 1)
        XCTAssertEqual(s.actors[0].kind, "disc")
        XCTAssertTrue(s.beats.isEmpty)
        XCTAssertTrue(s.isStill)
    }

    func testAChainResolvesNearerFirst() throws {
        try write("size = [100, 100]\nfps = 10\n[template.dot]\nkind = \"disc\"\ncolor = \"red\"\nsize = 5\n", "c.liven")
        try write("refer = \"c.liven\"\nfps = 20\n", "b.liven")
        try write("refer = \"b.liven\"\n" + disc, "a.liven")
        let s = try load("a.liven")
        XCTAssertEqual(s.env.fps, 20, "the nearer file wins")
        XCTAssertEqual(s.env.width, 100, "what the nearer file lacks comes from further down the chain")
        XCTAssertEqual(s.env.referral?.files.map(\.lastPathComponent), ["b.liven", "c.liven"])
        XCTAssertEqual(s.env.referral?.given["size"]?.lastPathComponent, "c.liven")
        XCTAssertEqual(s.env.referral?.given["fps"]?.lastPathComponent, "b.liven")
        XCTAssertNotNil(s.env.referral?.given["template.dot"])
    }

    func testAListResolvesEarlierFirst() throws {
        try write("size = [100, 100]\nfps = 10\n", "one.liven")
        try write("size = [300, 300]\nfps = 50\n[style]\nname = \"default\"\n", "two.liven")
        try write("refer = [\"one.liven\", \"two.liven\"]\n" + disc, "a.liven")
        let s = try load("a.liven")
        XCTAssertEqual(s.env.width, 100)
        XCTAssertEqual(s.env.fps, 10)
        XCTAssertEqual(s.env.style.name, "default", "what the earlier file lacks comes from the later one")
    }

    func testALoopIsRefusedNamingTheFiles() throws {
        try write("refer = \"b.liven\"\n" + disc, "a.liven")
        try write("refer = \"a.liven\"\nsize = [10, 10]\n", "b.liven")
        XCTAssertEqual(refused("a.liven"), "`refer` makes a loop: a.liven → b.liven → a.liven")
    }

    func testASelfReferenceIsALoop() throws {
        try write("refer = \"a.liven\"\n" + disc, "a.liven")
        XCTAssertEqual(refused("a.liven"), "`refer` makes a loop: a.liven → a.liven")
    }

    func testAFileReachedByTwoBranchesIsNotALoop() throws {
        try write("size = [100, 100]\n", "base.liven")
        try write("refer = \"base.liven\"\n", "b.liven")
        try write("refer = \"base.liven\"\n", "c.liven")
        try write("refer = [\"b.liven\", \"c.liven\"]\n" + disc, "a.liven")
        let s = try load("a.liven")
        XCTAssertEqual(s.env.width, 100)
        XCTAssertEqual(s.env.referral?.files.map(\.lastPathComponent), ["b.liven", "base.liven", "c.liven"])
    }

    func testAMissingFileIsRefusedNamingThePath() throws {
        try write("refer = \"show.liven\"\n" + disc, "a.liven")
        let why = refused("a.liven")
        XCTAssertTrue(why.hasPrefix("`refer` names `show.liven`: no such file (looked for "), why)
        XCTAssertTrue(why.contains(scratch.appendingPathComponent("show.liven").path), why)
    }

    func testACastMemberIsNotAScene() throws {
        try write("[params]\ncolor = \"red\"\n[[shape]]\nkind = \"disc\"\ncolor = \"$color\"\nsize = 10\n", "badge.toml")
        try write("refer = \"badge.toml\"\n" + disc, "a.liven")
        XCTAssertEqual(refused("a.liven"), "`refer` names `badge.toml`, a cast member, not a scene")
        try write("x", "notes.txt")
        try write("refer = \"notes.txt\"\n" + disc, "b.liven")
        XCTAssertTrue(refused("b.liven").contains("which is not a scene file"))
    }

    func testAReferredFileThatDoesNotParseIsNamed() throws {
        try write("size = [10, \n", "show.liven")
        try write("refer = \"show.liven\"\n" + disc, "a.liven")
        XCTAssertTrue(refused("a.liven").hasPrefix("`refer` `show.liven`: "))
    }

    func testReferMustBeAPathOrAList() throws {
        let shape = "`refer` is a scene file's path, or a list of them, each read from the scene's folder"
        try write("refer = 3\n" + disc, "a.liven")
        XCTAssertEqual(refused("a.liven"), shape)
        try write("refer = \"\"\n" + disc, "b.liven")
        XCTAssertEqual(refused("b.liven"), shape)
        try write("refer = [\"x.liven\", 2]\n" + disc, "c.liven")
        XCTAssertEqual(refused("c.liven"), shape)
    }

    func testAStylePathAndADataFileAreReadFromTheReferredFilesFolder() throws {
        try write("[ground]\ncolor = \"#445566\"\n", "series/look.toml")
        try write("player,score\nann,3\nbo,5\n", "series/team.csv")
        try write("""
        size = [400, 300]

        [style]
        name = "look.toml"

        [data]
        team = { file = "team.csv" }

        """, "series/show.liven")
        try write("refer = \"../series/show.liven\"\n" + disc, "shots/a.liven")
        let s = try load("shots/a.liven")
        XCTAssertEqual(s.env.style.file?.standardizedFileURL, scratch.appendingPathComponent("series/look.toml"))
        XCTAssertEqual(s.env.data.lists["team"]?.count, 2)
        XCTAssertEqual(s.env.data.lists["team"]?.fields, ["player", "score"])
        XCTAssertEqual(s.env.referral?.folders, [scratch.appendingPathComponent("series", isDirectory: true).standardizedFileURL])
    }

    func testAGivenInlineListKeepsItsFieldOrder() throws {
        try write(show + "[[data.team]]\nzed = 1\nalpha = 2\n", "show.liven")
        try write("refer = \"show.liven\"\n" + disc, "a.liven")
        XCTAssertEqual(try load("a.liven").env.data.lists["team"]?.fields, ["zed", "alpha"])
    }

    func testReferredFilesAreSources() throws {
        try write("size = [100, 100]\n", "c.liven")
        try write("refer = \"c.liven\"\n", "b.liven")
        try write("refer = \"b.liven\"\n" + disc, "a.liven")
        let names = try load("a.liven").env.sources.map(\.lastPathComponent)
        XCTAssertEqual(Array(names.prefix(3)), ["a.liven", "b.liven", "c.liven"])
    }

    func testProvenanceNamesTheFileEachValueCameFrom() throws {
        try write(show + "[template.maya]\ncast-member = \"neighbor-woman\"\nsize = 480\nwith = { skin = \"skin-gray\" }\n", "show.liven")
        try write("refer = \"show.liven\"\nfps = 30\n" + disc, "a.liven")
        let s = try load("a.liven")
        let referral = try XCTUnwrap(s.env.referral)
        let file = scratch.appendingPathComponent("show.liven")
        XCTAssertEqual(referral.given["size"], file)
        XCTAssertNil(referral.given["fps"], "the scene writes its own")
        XCTAssertEqual(referral.given["style.name"], file)
        XCTAssertEqual(referral.direct.map(\.written), ["show.liven"])
        XCTAssertEqual(referral.castings.map(\.name), ["maya"])
        XCTAssertEqual(referral.castings.first?.castMember, "neighbor-woman")
        XCTAssertEqual(referral.castings.first?.size, 480)
        XCTAssertEqual(referral.castings.first?.file, file)
        XCTAssertEqual(referral.resolved[file]?["size"] as? [Int] ?? (referral.resolved[file]?["size"] as? [Double])?.map { Int($0) }, [640, 360])
        XCTAssertTrue(s.summary.contains("refers to: show.liven (gives size, style, 1 template)"), "\(s.summary)")
    }

    func testASceneWithNoReferReadsAsBefore() throws {
        let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Examples")
        for name in ["hello.toml", "chirp.toml"] {
            let url = examples.appendingPathComponent(name)
            let text = try String(contentsOf: url, encoding: .utf8)
            let values = try sceneValues(text, at: url)
            let r = try Refer.resolve(values, text: text, at: url)
            XCTAssertEqual(NSDictionary(dictionary: r.values), NSDictionary(dictionary: values), name)
            XCTAssertNil(r.referral)
            XCTAssertTrue(r.dataOrder.isEmpty)
        }
    }

    func testAShapelessSharedFileLoadsAsAStill() throws {
        let url = try write(show + "[template.dot]\nkind = \"disc\"\ncolor = \"red\"\nsize = 5\n", "show.liven")
        let s = try load("show.liven")
        XCTAssertTrue(s.isStill)
        XCTAssertEqual(s.env.width, 640)
        XCTAssertNil(FolderExport.notAScene(url))
    }

    func testAReferringSceneWithNoSizeOfItsOwnIsExported() throws {
        try write(show, "series/show.liven")
        try write("refer = \"show.liven\"\n" + disc, "series/a.liven")
        let export = try FolderExport(folder: scratch.appendingPathComponent("series"), out: scratch.appendingPathComponent("out"), what: .frames)
        XCTAssertEqual(export.jobs.map { $0.scene.lastPathComponent }, ["a.liven", "show.liven"])
        XCTAssertTrue(export.skipped.isEmpty, "\(export.skipped.map(\.why))")
        XCTAssertTrue(export.failed.isEmpty, "\(export.failed.map(\.why))")
    }

    func testACastMemberDrawnBesideAReferringSceneTakesItsFrameAndLook() throws {
        try write("[params]\ncolor = \"red\"\n[[shape]]\nkind = \"disc\"\ncolor = \"$color\"\nsize = 40\nat = [0, 0]\n", "props/badge.toml")
        try write(show, "show.liven")
        try write("refer = \"show.liven\"\n[[shape]]\ncast-member = \"badge\"\nat = [100, 100]\n", "a.liven")
        let drawn = try loadDrawing(castMember: scratch.appendingPathComponent("props/badge.toml"), scene: scratch.appendingPathComponent("a.liven"))
        XCTAssertEqual(drawn.env.fps, 24)
        XCTAssertEqual(drawn.env.style.name, "default")
        XCTAssertNotNil(drawn.env.referral)
        XCTAssertTrue(drawn.env.sources.contains(scratch.appendingPathComponent("show.liven")))
    }

    /// `Examples/series`: a shared file one folder above its two shots, each checked, exported and drawn as written.
    func testTheSeriesExampleChecksAndExports() throws {
        let series = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples/series")
        let shots = series.appendingPathComponent("shots")
        func scene(_ url: URL) throws -> Scene {
            guard let s = try loadDrawing(scene: url, lenient: false) as? Scene else { throw LivenError("not a scene") }
            return s
        }
        let show = try scene(series.appendingPathComponent("show.liven"))
        XCTAssertNil(show.env.referral)
        XCTAssertEqual(show.env.width, 1920)

        // `FolderExport` lists one folder: the shared file in its own, both shots in theirs, none skipped.
        let top = try FolderExport(folder: series, out: scratch.appendingPathComponent("out"), what: .frames)
        XCTAssertEqual(top.jobs.map { $0.scene.lastPathComponent }, ["show.liven"])
        let down = try FolderExport(folder: shots, out: scratch.appendingPathComponent("out"), what: .frames)
        XCTAssertEqual(down.jobs.map { $0.scene.lastPathComponent }, ["closing.liven", "opening.liven"])
        XCTAssertTrue(down.skipped.isEmpty && down.failed.isEmpty, "\(down.skipped.map(\.why)) \(down.failed.map(\.why))")

        for name in ["opening", "closing"] {
            let s = try scene(shots.appendingPathComponent("\(name).liven"))
            XCTAssertEqual(s.env.fps, 30, name)
            XCTAssertEqual(s.env.style.name, "default", name)
            let maya = try XCTUnwrap(s.env.referral?.castings.first { $0.name == "maya" }, name)
            XCTAssertEqual(maya.castMember, "neighbor-woman")
            XCTAssertEqual(maya.with["skin"] as? String, "skin-gray")
            XCTAssertEqual(s.groups.first { $0.name == "maya" }?.castMember, "neighbor-woman", "\(name) places Maya by her casting")
        }
        let closing = try scene(shots.appendingPathComponent("closing.liven"))
        let title = try XCTUnwrap(closing.groups.firstIndex { $0.name == "title" }, "closing takes the series' title")
        XCTAssertEqual(closing.actors.filter { $0.parent == title }.map(\.kind).sorted(), ["rect", "text"])
        XCTAssertEqual(closing.restFrame(closing.groups[title]).x, 960, accuracy: 1e-9, "placed at the take's own `at`")
    }
}
