import ImageIO
import XCTest
@testable import LivenKit

/// The walk over a folder of scenes (`FolderExport`): which files it takes, what it names what it writes, and what
/// it does with a file that is no scene, a scene that fails, names already taken, and a stop.
final class FolderExportTests: XCTestCase {
    var scratch: URL!
    var folder: URL { scratch.appendingPathComponent("scenes") }
    var out: URL { scratch.appendingPathComponent("out") }

    let moving = """
    size = [64, 48]
    fps = 10
    end = 0.5

    [stills]
    mid = 0.2
    last = 0.5

    [[shape]]
    kind = "rect"
    color = "blue"
    at = [32, 24]
    size = [20, 20]
    fly = { land = 0.3, from = [-40, 0] }
    """

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-folder-\(UUID().uuidString)")
        try write(moving, "alpha.toml")
        // One frame: nothing in it moves, and it says no `end`.
        try write("size = [64, 48]\n\n[[shape]]\nkind = \"disc\"\ncolor = \"green\"\nat = [32, 24]\nsize = 20\n", "beta.toml")
        try write(#"{"size": [64, 48], "fps": 10, "end": 0.3, "shape": [{"kind": "rect", "color": "amber", "at": [32, 24], "size": [20, 20], "appear": {"at": 0.1}}]}"#, "gamma.json")
        // A scene that uses a cast member of `props/` beside it.
        try write("size = [64, 48]\nfps = 10\nend = 0.2\n\n[[shape]]\ncast-member = \"tile\"\nat = [32, 24]\nfly = { land = 0.1, from = [0, -30] }\n", "delta.toml")
        try write("[[shape]]\nkind = \"rect\"\ncolor = \"orange\"\nat = [0, 0]\nsize = [16, 16]\n", "props/tile.toml")
        // A scene that fails drawn strictly: it tucks onto a cell no bindings give.
        try write("size = [64, 48]\nfps = 10\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [32, 24]\nsize = [20, 20]\ntuck = { cell = \"slot\", at = 0.2 }\n", "needs.toml")
        // Files that are no scene, a file of another kind, and a folder that is not entered.
        try write("name = \"look\"\n\n[ground]\npattern = \"plain\"\n", "look.toml")
        try write(#"{"cells": {"slot": [4, 4, 20, 20]}}"#, "other.bind.json")
        try write("= = =\n", "torn.toml")
        try write("words\n", "notes.txt")
        try write(moving, "within/inner.toml")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, _ name: String) throws {
        let url = folder.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func names(in dir: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted()
    }

    func pixels(_ url: URL) throws -> (width: Int, height: Int) {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        return (image.width, image.height)
    }

    func testItTakesTheScenesDirectlyInTheFolderByNameAndSaysWhatItPassesOver() throws {
        let export = try FolderExport(folder: folder, out: out, what: .movie(.h264))
        XCTAssertEqual(export.jobs.map(\.scene.lastPathComponent), ["alpha.toml", "beta.toml", "delta.toml", "gamma.json"])
        // A moving scene is a movie; the scene of one frame is a PNG.
        XCTAssertEqual(export.jobs.map { $0.outputs.map(\.lastPathComponent) }, [["alpha.mp4"], ["beta.png"], ["delta.mp4"], ["gamma.mp4"]])
        XCTAssertEqual(export.skipped.map(\.file.lastPathComponent), ["look.toml", "other.bind.json", "torn.toml"])
        XCTAssertEqual(export.skipped[0].why, "it is not a scene: it has no `size` and no shapes")
        XCTAssertEqual(export.skipped[1].why, "it is a scene's bindings")
        XCTAssertTrue(export.skipped[2].why.hasPrefix("it does not read: "), export.skipped[2].why)
        // Drawn strictly, in the engine's words.
        XCTAssertEqual(export.failed.map(\.file.lastPathComponent), ["needs.toml"])
        XCTAssertTrue(export.failed[0].why.contains("names `slot`, which the bindings do not have"), export.failed[0].why)
        XCTAssertEqual(export.existing, [])
        // Reading wrote nothing.
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.path))
        XCTAssertEqual(FolderExport.notAScene(folder.appendingPathComponent("props/tile.toml")), nil, "a cast member of bare shapes is a scene too")
    }

    func testAScenesDataAndAFileOfDataArePassedOverAndASceneIsReadWithItsDataBeside() throws {
        try write("size = [64, 48]\n\n[data]\nscores = [1, 2]\n\n[[shape]]\nkind = \"disc\"\ncolor = \"green\"\nat = [32, 24]\nsize = 20\n", "charted.toml")
        try write(#"{"scores": [5, 6, 7]}"#, "charted.data.json")
        try write("[1, 2, 3]", "numbers.json")
        try write(#"{"source": "take.wav", "duration": 1, "locale": "en-US", "words": []}"#, "charted.words.json")
        let export = try FolderExport(folder: folder, out: out, what: .movie(.h264))
        let skipped = Dictionary(uniqueKeysWithValues: export.skipped.map { ($0.file.lastPathComponent, $0.why) })
        XCTAssertEqual(skipped["charted.data.json"], "it is a scene's data")
        XCTAssertEqual(skipped["charted.words.json"], "it is a scene's words")
        XCTAssertEqual(skipped["numbers.json"], "it is data")
        let job = try XCTUnwrap(export.jobs.first { $0.scene.lastPathComponent == "charted.toml" })
        XCTAssertEqual((job.drawing as? Scene)?.env.data.lists["scores"]?.count, 3)
        XCTAssertFalse(SceneFiles.isScene(folder.appendingPathComponent("charted.data.json")))
        XCTAssertFalse(SceneFiles.isScene(folder.appendingPathComponent("charted.words.json")))
    }

    func testDataHandedToAFolderPassesOverAScenesWithoutTheName() throws {
        try write("size = [64, 48]\n\n[data]\nteam = [{ name = \"a\" }]\n\n[[shape]]\nkind = \"disc\"\ncolor = \"green\"\nat = [32, 24]\nsize = 20\n", "teamed.toml")
        let csv = scratch.appendingPathComponent("handed.csv")
        try Data("name\nHanded\nTwo\n".utf8).write(to: csv)
        let export = try FolderExport(folder: folder, out: out, what: .movie(.h264), reading: .init(data: GivenData(files: ["team": csv])))
        XCTAssertEqual(export.failed.map(\.file.lastPathComponent), ["needs.toml"], "a scene with no `team` is read as it is")
        let job = try XCTUnwrap(export.jobs.first { $0.scene.lastPathComponent == "teamed.toml" })
        XCTAssertEqual((job.drawing as? Scene)?.env.data.lists["team"]?.count, 2)
    }

    func testMoviesAreWrittenInEachFormatAndTheRestGoOnPastAFailure() throws {
        for format in MovieFormat.allCases {
            let to = out.appendingPathComponent(format.rawValue)
            let export = try FolderExport(folder: folder, out: to, what: .movie(format))
            var seen: [String: [Int]] = [:]
            var counts: Set<Int> = []
            let result = export.run { p in
                seen[p.scene.lastPathComponent, default: []].append(p.done)
                counts.insert(p.count)
                XCTAssertEqual(export.jobs[p.index].scene, p.scene)
                return true
            }
            let ext = format.fileExtension
            XCTAssertEqual(try names(in: to), ["alpha.\(ext)", "beta.png", "delta.\(ext)", "gamma.\(ext)"], "\(format)")
            XCTAssertEqual(result.written.map(\.scene.lastPathComponent), ["alpha.toml", "beta.toml", "delta.toml", "gamma.json"])
            XCTAssertEqual(result.failed.map(\.file.lastPathComponent), ["needs.toml"])
            XCTAssertEqual(result.skipped.count, 3)
            XCTAssertFalse(result.canceled)
            XCTAssertEqual(seen["alpha.toml"], Array(1...6))
            XCTAssertEqual(seen["beta.toml"], [1])
            XCTAssertEqual(counts, [4])
            XCTAssertEqual(result.lines.first, "wrote alpha.\(ext)")
            XCTAssertEqual(result.lines.last, "4 scenes written, 3 skipped, 1 failed")
            XCTAssertTrue(result.lines.contains { $0.hasPrefix("failed needs.toml: ") })
            XCTAssertTrue(result.lines.contains("skipped other.bind.json: it is a scene's bindings"))
        }
    }

    func testFramesAreAFolderForEachSceneAndReplaceWhatWasThere() throws {
        // A longer export left a frame behind, and a file stands where the still's PNG goes.
        let stale = out.appendingPathComponent("alpha/frame-0099.png")
        try FileManager.default.createDirectory(at: stale.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("old".utf8).write(to: stale)
        try Data("old".utf8).write(to: out.appendingPathComponent("beta.png"))
        try Data("keep".utf8).write(to: out.appendingPathComponent("mine.txt"))

        let export = try FolderExport(folder: folder, out: out, what: .frames)
        XCTAssertEqual(export.existing.map(\.lastPathComponent), ["alpha", "beta.png"])
        let result = export.run()
        XCTAssertEqual(try names(in: out), ["alpha", "beta.png", "delta", "gamma", "mine.txt"])
        XCTAssertEqual(try names(in: out.appendingPathComponent("alpha")), (0..<6).map { String(format: "frame-%04d.png", $0) })
        XCTAssertEqual(try names(in: out.appendingPathComponent("gamma")).count, 4)
        XCTAssertEqual(try pixels(out.appendingPathComponent("beta.png")).width, 64)
        XCTAssertEqual(result.lines.first, "wrote alpha/")

        // Each frame is the one `writeFrames` writes for the scene alone.
        let alone = scratch.appendingPathComponent("alone")
        try writeFrames(try loadDrawing(scene: folder.appendingPathComponent("alpha.toml")), to: alone)
        for name in try names(in: alone) {
            XCTAssertEqual(try Data(contentsOf: out.appendingPathComponent("alpha/\(name)")), try Data(contentsOf: alone.appendingPathComponent(name)), name)
        }
    }

    func testStillsAreNamedForTheSceneAndTheStillAtTheSizeAsked() throws {
        let export = try FolderExport(folder: folder, out: out, what: .stills(size: .scale(2), ground: false))
        XCTAssertEqual(export.jobs.map(\.scene.lastPathComponent), ["alpha.toml"])
        XCTAssertEqual(export.skipped.filter { $0.why == "the scene has no stills" }.map(\.file.lastPathComponent), ["beta.toml", "delta.toml", "gamma.json"])
        let result = export.run()
        XCTAssertEqual(try names(in: out), ["alpha last.png", "alpha mid.png"])
        XCTAssertEqual(result.written.first?.files.map(\.lastPathComponent), ["alpha mid.png", "alpha last.png"], "earliest first")
        let px = try pixels(out.appendingPathComponent("alpha mid.png"))
        XCTAssertEqual(px.width, 128)
        XCTAssertEqual(px.height, 96)
        // The file is the one a still of the scene alone is.
        let one = scratch.appendingPathComponent("one.png")
        let alpha = try loadDrawing(scene: folder.appendingPathComponent("alpha.toml"))
        try alpha.writeFrame(at: 0.2, scale: 2, ground: false, to: one)
        XCTAssertEqual(try Data(contentsOf: out.appendingPathComponent("alpha mid.png")), try Data(contentsOf: one))

        // A size that is none fails the scene, and nothing is written for it.
        let huge = try FolderExport(folder: folder, out: scratch.appendingPathComponent("huge"), what: .stills(size: .width(StillSize.largest + 1), ground: true))
        XCTAssertEqual(huge.jobs.count, 0)
        XCTAssertTrue(huge.failed.contains { $0.file.lastPathComponent == "alpha.toml" && $0.why.contains("at most") })
    }

    func testAStopRemovesTheFileUnderWayAndKeepsTheScenesFinished() throws {
        for what in [FolderExport.What.movie(.prores), .frames] {
            let to = out.appendingPathComponent(what == .frames ? "frames" : "movie")
            let export = try FolderExport(folder: folder, out: to, what: what)
            // Stopped on the second frame of the third scene.
            let result = export.run { p in !(p.index == 2 && p.done == 2) }
            XCTAssertTrue(result.canceled)
            XCTAssertEqual(result.written.map(\.scene.lastPathComponent), ["alpha.toml", "beta.toml"])
            XCTAssertEqual(result.unstarted.map(\.lastPathComponent), ["delta.toml", "gamma.json"])
            XCTAssertEqual(try names(in: to), what == .frames ? ["alpha", "beta.png"] : ["alpha.mov", "beta.png"])
            XCTAssertEqual(result.lines.last, "2 scenes written, 3 skipped, 1 failed, stopped")
        }
        // Stills: the scene under way leaves none of its own.
        let to = out.appendingPathComponent("stills")
        let result = try FolderExport(folder: folder, out: to, what: .stills(size: .scale(1), ground: true)).run { p in p.done < 2 }
        XCTAssertTrue(result.canceled)
        XCTAssertEqual(try names(in: to), [])
    }

    func testBindingsBesideASceneAreItsOwnAndACallerMayGiveThem() throws {
        try write(#"{"cells": {"slot": [4, 4, 20, 20]}}"#, "needs.bind.json")
        let beside = try FolderExport(folder: folder, out: out, what: .frames)
        XCTAssertTrue(beside.jobs.contains { $0.scene.lastPathComponent == "needs.toml" })
        XCTAssertEqual(beside.failed.count, 0)
        XCTAssertTrue(beside.skipped.contains { $0.file.lastPathComponent == "needs.bind.json" })

        try FileManager.default.removeItem(at: folder.appendingPathComponent("needs.bind.json"))
        var asked: [String] = []
        let given = try FolderExport(folder: folder, out: out, what: .frames, reading: FolderExport.Reading(bindings: { scene in
            asked.append(scene.lastPathComponent)
            var b = Bindings()
            b.cells["slot"] = [4, 4, 20, 20]
            return b
        }))
        XCTAssertEqual(given.failed.count, 0)
        XCTAssertEqual(asked, ["alpha.toml", "beta.toml", "delta.toml", "gamma.json", "needs.toml"])
    }

    func testTwoScenesOfOneNameAreNotWrittenOverEachOther() throws {
        try write(moving, "gamma.toml")
        let export = try FolderExport(folder: folder, out: out, what: .movie(.prores))
        XCTAssertEqual(export.jobs.map(\.scene.lastPathComponent), ["alpha.toml", "beta.toml", "delta.toml", "gamma.json"])
        XCTAssertEqual(export.failed.first { $0.file.lastPathComponent == "gamma.toml" }?.why, "it would be written as gamma.mov, which gamma.json is")
    }
}
