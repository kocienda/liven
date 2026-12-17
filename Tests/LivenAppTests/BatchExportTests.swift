import LivenKit
import XCTest
@testable import LivenAppCore

/// Export Folder…: what it offers and remembers, the one question it asks, and its files held to `liven export`'s.
final class BatchExportTests: XCTestCase {
    var scratch: URL!
    var scenes: URL { scratch.appendingPathComponent("scenes") }
    var library: URL { scratch.appendingPathComponent("library") }
    var cells: URL { scratch.appendingPathComponent("elsewhere/cells.json") }
    var suite: String!
    var settings: Settings!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-batch-\(UUID().uuidString)")
        suite = "liven-batch-\(UUID().uuidString)"
        settings = Settings(try XCTUnwrap(UserDefaults(suiteName: suite)))
        // A scene that moves, in a style of the library, with two stills.
        try write("size = [64, 48]\nfps = 10\nend = 0.5\nstyle = { name = \"look\" }\n\n[stills]\nmid = 0.2\nlast = 0.5\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [32, 24]\nsize = [20, 20]\nfly = { land = 0.3, from = [-40, 0] }\n", scenes.appendingPathComponent("alpha.toml"))
        // A scene of one frame.
        try write("size = [64, 48]\n\n[[shape]]\nkind = \"disc\"\ncolor = \"green\"\nat = [32, 24]\nsize = 20\n", scenes.appendingPathComponent("beta.toml"))
        // A scene that draws strictly only with its bindings, which are not beside it here.
        try write("size = [64, 48]\nfps = 10\nend = 0.4\n\n[stills]\nheld = 0.3\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [32, 24]\nsize = [20, 20]\ntuck = { cell = \"slot\", at = 0.2 }\n", scenes.appendingPathComponent("needs.toml"))
        // A scene that fails either way, and a file that is no scene.
        try write("size = [64, 48]\nfps = 10\n\n[[shape]]\nprop = \"nothing\"\nat = [32, 24]\n", scenes.appendingPathComponent("stuck.toml"))
        try write("words = 3\n", scenes.appendingPathComponent("notes.toml"))
        try write("[ground]\ncolor = \"#102030\"\nline = \"#405060\"\n\n[palette]\nblue = \"#ff0000\"\n", library.appendingPathComponent("styles/look.toml"))
        try write(#"{"cells": {"slot": [4, 4, 20, 20]}}"#, cells)
        settings.libraryFolder = library
    }

    override func tearDownWithError() throws {
        settings.defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: scratch)
    }

    private func write(_ text: String, _ url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    /// Every file under `dir`, by its path within it.
    private func files(under dir: URL) throws -> [String] {
        (try FileManager.default.subpathsOfDirectory(atPath: dir.path)).filter { !dir.appendingPathComponent($0).hasDirectoryPath }.sorted()
    }

    /// Runs the built `liven` beside the tests, and gives what it printed and its exit status.
    private func liven(_ arguments: [String]) throws -> (lines: [String], status: Int32) {
        let tool = Bundle(for: BatchExportTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven")
        try XCTSkipUnless(FileManager.default.isExecutableFile(atPath: tool.path), "no liven command is built beside the tests")
        let process = Process()
        process.executableURL = tool
        process.environment = ProcessInfo.processInfo.environment.merging(["LIVEN_DISK_CACHE": "off"]) { $1 }
        process.arguments = arguments
        let said = Pipe()
        process.standardOutput = said
        process.standardError = Pipe()
        try process.run()
        let text = String(decoding: said.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (text.split(separator: "\n").map(String.init), process.terminationStatus)
    }

    func testWhatIsOfferedForEachScene() {
        XCTAssertEqual(BatchExport.Kind.allCases, [.movie(.prores), .movie(.h264), .movie(.hevc), .frames, .stills])
        XCTAssertEqual(BatchExport.Kind.allCases.map(\.title), ["Video: ProRes 4444 with alpha", "Video: H.264", "Video: HEVC with alpha", "Frames", "Stills"])
        XCTAssertEqual(BatchExport.what(.movie(.h264), .init()), .movie(.h264))
        XCTAssertEqual(BatchExport.what(.frames, .init(size: .two)), .frames)
        XCTAssertEqual(BatchExport.what(.stills, .init(size: .two, ground: false)), .stills(size: .scale(2), ground: false))
        XCTAssertEqual(BatchExport.what(.stills, .init(size: .custom, side: .height, pixels: 720)), .stills(size: .height(720), ground: true))
        // A custom size with no side typed is each scene's own, since there is no one frame to take it from.
        XCTAssertEqual(BatchExport.stillSize(.init(size: .custom)), .scale(1))
        XCTAssertEqual(BatchExport.label(.init()), "each movie at its own size")
        XCTAssertEqual(BatchExport.label(.init(size: .two)), "each movie at 2 times its size")
        XCTAssertEqual(BatchExport.label(.init(size: .custom, side: .width, pixels: 400)), "each movie 400 pixels wide")
        XCTAssertEqual(BatchExport.Kind.stills.noun, "still")
        XCTAssertEqual(BatchExport.Kind.movie(.hevc).noun, "frame")
    }

    func testTheFormatAndWhatToWriteAreRememberedBetweenExports() {
        XCTAssertEqual(settings.movieFormat, .prores)
        XCTAssertEqual(settings.batchKind, .movie(.prores))
        settings.movieFormat = .h264
        XCTAssertEqual(Settings(settings.defaults).movieFormat, .h264)
        // The batch's movie is in the format the last movie was, whichever export chose it.
        XCTAssertEqual(settings.batchKind, .movie(.h264))
        settings.batchKind = .stills
        XCTAssertEqual(Settings(settings.defaults).batchKind, .stills)
        XCTAssertEqual(settings.movieFormat, .h264)
        settings.batchKind = .movie(.hevc)
        XCTAssertEqual(Settings(settings.defaults).batchKind, .movie(.hevc))
        XCTAssertEqual(settings.movieFormat, .hevc)
        settings.defaults.set("gif", forKey: "MovieFormat")
        XCTAssertEqual(settings.movieFormat, .prores)
    }

    func testItAsksOnceSayingHowManyItWouldReplace() throws {
        let out = scratch.appendingPathComponent("out")
        let frames = try BatchExport.walk(scenes, out: out, kind: .frames, options: .init(), settings: settings)
        XCTAssertNil(BatchExport.question(frames))
        _ = frames.run()
        // `alpha/` is a folder of frames and `beta.png` a file; `needs` failed, so it is not there to replace.
        let again = try XCTUnwrap(BatchExport.question(try BatchExport.walk(scenes, out: out, kind: .frames, options: .init(), settings: settings)))
        XCTAssertEqual(again.message, "Replace 1 file and 1 folder in “out”?")
        XCTAssertEqual(again.detail, "They are there already under the names this export writes:\nalpha/\nbeta.png")
        // A movie of the one-frame scene is the same PNG; the moving scene's movie is a new name.
        let movie = try XCTUnwrap(BatchExport.question(try BatchExport.walk(scenes, out: out, kind: .movie(.prores), options: .init(), settings: settings)))
        XCTAssertEqual(movie.message, "Replace 1 file in “out”?")
        XCTAssertEqual(movie.detail, "It is there already under the names this export writes:\nbeta.png")
    }

    func testTheSheetAndTheReportSayWhatTheWalkDid() throws {
        let export = try BatchExport.walk(scenes, out: scratch.appendingPathComponent("out"), kind: .frames, options: .init(), settings: settings)
        var headings: [String] = []
        let result = export.run { progress in
            let heading = BatchExport.heading(progress)
            if headings.last != heading { headings.append(heading) }
            return true
        }
        XCTAssertEqual(headings, ["Exporting alpha.toml (1 of 2)", "Exporting beta.toml (2 of 2)"])
        XCTAssertEqual(BatchExport.summary(result), "2 scenes written, 1 skipped, 2 failed")
        let report = BatchExport.report(result)
        XCTAssertEqual(report.prefix(3), ["wrote alpha/", "wrote beta.png", "skipped notes.toml: it is not a movie: it has no `size` and no shapes"])
        XCTAssertEqual(report.count, 5)
        XCTAssertTrue(report[3].hasPrefix("failed needs.toml: "))
        XCTAssertTrue(report[4].hasPrefix("failed stuck.toml: "))
    }

    /// The app's batch and `liven export` over the same folder write the same files and say the same of them: the
    /// app with the library's styles, the command told it, and both reading the `.bind.json` beside a scene, which
    /// neither is told.
    func testTheAppsFolderExportIsTheCommands() throws {
        try FileManager.default.copyItem(at: cells, to: scenes.appendingPathComponent("needs.bind.json"))
        let told = ["--library", library.path]
        let cases: [(BatchExport.Kind, Exporting.Options, [String], Bool)] = [
            (.frames, .init(), ["--frames"], true),
            (.stills, .init(), ["--stills"], true),
            (.stills, .init(size: .custom, side: .width, pixels: 200, ground: false), ["--stills", "--width", "200", "--no-ground"], true),
            (.stills, .init(size: .two), ["--stills", "--scale", "2"], true),
            // A movie's bytes are the encoder's and are not promised twice: the names and the report are held.
            (.movie(.prores), .init(), ["--movie"], false),
            (.movie(.h264), .init(), ["--movie", "--codec", "h264"], false),
            (.movie(.hevc), .init(), ["--movie", "--codec", "hevc"], false),
        ]
        for (i, (kind, options, arguments, bytes)) in cases.enumerated() {
            let app = scratch.appendingPathComponent("app-\(i)"), command = scratch.appendingPathComponent("command-\(i)")
            let result = try BatchExport.walk(scenes, out: app, kind: kind, options: options, settings: settings).run()
            let said = try liven(["export", scenes.path, "--out", command.path] + arguments + told)
            let label = arguments.joined(separator: " ")
            XCTAssertEqual(result.lines, said.lines, label)
            XCTAssertEqual(said.status, 1, label)
            // `needs` drew with its bindings on both sides, and `stuck` failed on both.
            XCTAssertTrue(result.written.contains { $0.scene.lastPathComponent == "needs.toml" }, label)
            XCTAssertEqual(result.failed.map(\.file.lastPathComponent), ["stuck.toml"], label)
            let names = try files(under: app)
            XCTAssertFalse(names.isEmpty, label)
            XCTAssertEqual(names, try files(under: command), label)
            guard bytes else { continue }
            for name in names {
                XCTAssertEqual(try Data(contentsOf: app.appendingPathComponent(name)), try Data(contentsOf: command.appendingPathComponent(name)), "\(label): \(name)")
            }
        }
        // The library's style is the one drawn: without it the scene is drawn in the fallback look, and the app's
        // frames are not these.
        settings.libraryFolder = nil
        let plain = scratch.appendingPathComponent("plain")
        _ = try BatchExport.walk(scenes, out: plain, kind: .stills, options: .init(), settings: settings).run()
        let still = "alpha mid.png"
        XCTAssertNotEqual(try Data(contentsOf: plain.appendingPathComponent(still)), try Data(contentsOf: scratch.appendingPathComponent("app-1").appendingPathComponent(still)))
    }
}
