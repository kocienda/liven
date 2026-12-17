import LivenKit
import XCTest
@testable import LivenAppCore

/// Export Shots…: the choices it offers and keeps, the one question it asks, the report's words, the refusals, and
/// `liven export-shots` run over the example shots, its folder listed and read.
final class ExportShotsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!
    var suite: String!
    var settings: Settings!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-export-shots-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        suite = "liven-export-shots-\(UUID().uuidString)"
        settings = Settings(try XCTUnwrap(UserDefaults(suiteName: suite)))
    }

    override func tearDownWithError() throws {
        settings.defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: scratch)
    }

    /// Four shots of a second each at 10 frames a second: a title, the speaker, a split and a scene that holds nothing.
    func four() throws -> URL {
        let url = scratch.appendingPathComponent("four.liven")
        try """
        size = [200, 200]
        fps = 10

        [shot.title]
        kind = "graphic"
        length = 1

          [[shot.title.shape]]
          kind = "disc"
          color = "#ff0000"
          at = [100, 100]
          size = 60

        [shot.hello]
        kind = "camera"
        length = 1

        [shot.numbers]
        kind = "split"
        length = 1

          [[shot.numbers.shape]]
          kind = "rect"
          color = "#00ff00"
          at = [100, 100]
          size = [40, 40]

        [shot.later]
        kind = "graphic"
        note = "The logo, to be drawn"
        length = 1
        """.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func export(_ scene: URL, choices: ShotsExport.Choices = ShotsExport.Choices()) throws -> ShotsExport {
        try ExportShots.export(text: try String(contentsOf: scene, encoding: .utf8), at: scene, into: scratch.appendingPathComponent("out"), choices: choices, options: OpenOptions())
    }

    func testTheChoicesAreKept() {
        XCTAssertEqual(settings.shotsChoices, ShotsExport.Choices(movies: true, list: true, animatic: true, format: .prores))
        settings.shotsChoices = ShotsExport.Choices(movies: false, list: true, animatic: false, format: .hevc)
        XCTAssertEqual(settings.shotsChoices, ShotsExport.Choices(movies: false, list: true, animatic: false, format: .hevc))
        XCTAssertEqual(ExportShots.folderName(scene: "four"), "four shots")
        XCTAssertEqual(ExportShots.title, "Export Shots…")
    }

    func testTheReportSaysWhatWasWrittenAndLeftOut() throws {
        let export = try export(try four())
        XCTAssertNil(ExportShots.question(export))
        XCTAssertEqual(export.outputs.map(\.lastPathComponent), ["shots.md", "shots.json", "01-title.mov", "03-numbers.mov", "animatic.mp4"])
        var told = 0
        let report = try export.run { done, total in
            XCTAssertEqual(total, export.frames)
            told = done
            return true
        }
        XCTAssertEqual(told, export.frames)
        XCTAssertEqual(report.summary, "Exported 2 videos, the shot list and the animatic")
        XCTAssertEqual(report.lines, [
            "2 videos in ProRes 4444 with alpha: 01-title.mov, 03-numbers.mov",
            "1 shot is the camera's and has no video: 2 `hello`",
            "left out shot 4 `later`: it holds nothing yet",
            "the shot list: shots.md and shots.json",
            "the animatic: animatic.mp4, with a slate before every shot",
            "the animatic is silent: the movie's `[narration]` names no take",
        ])
        let written = try FileManager.default.contentsOfDirectory(atPath: export.folder.path).sorted()
        XCTAssertEqual(written, ["01-title.mov", "03-numbers.mov", "animatic.mp4", "shots.json", "shots.md"])
        // Asked again, it names what it would replace.
        let again = try self.export(try four())
        let question = try XCTUnwrap(ExportShots.question(again))
        XCTAssertEqual(question.message, "Replace 5 files in “out”?")
        XCTAssertTrue(question.detail.hasSuffix("shots.md\nshots.json\n01-title.mov\n03-numbers.mov\nanimatic.mp4"), question.detail)
    }

    func testEachPartCanBeLeftOut() throws {
        let report = try export(try four(), choices: ShotsExport.Choices(movies: false, list: true, animatic: false)).run()
        XCTAssertEqual(report.summary, "Exported the shot list")
        XCTAssertEqual(report.lines, ["the shot list: shots.md and shots.json"])
        // With no movies written the list names none.
        let list = try JSONDecoder().decode(ShotList.self, from: Data(contentsOf: scratch.appendingPathComponent("out/shots.json")))
        XCTAssertEqual(list.rows.compactMap(\.movie), [])
    }

    func testTheRefusals() throws {
        XCTAssertThrowsError(try export(try four(), choices: ShotsExport.Choices(movies: false, list: false, animatic: false))) {
            XCTAssertEqual("\($0)", "nothing to export: choose the shots' videos, the shot list or the animatic")
        }
        XCTAssertThrowsError(try export(try four(), choices: ShotsExport.Choices(format: .h264))) {
            XCTAssertTrue("\($0)".hasPrefix("an H.264 movie has no alpha"), "\($0)")
        }
        let plain = scratch.appendingPathComponent("plain.liven")
        try "size = [200, 200]\n".write(to: plain, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try export(plain)) {
            XCTAssertEqual("\($0)", "the movie has no shots: it has no `[shot.<name>]` tables, so it has no shots to export")
        }
        // Nothing was written by any of them.
        XCTAssertFalse(FileManager.default.fileExists(atPath: scratch.appendingPathComponent("out").path))
    }

    func testACanceledExportLeavesNothing() throws {
        let export = try export(try four())
        XCTAssertThrowsError(try export.run { done, _ in done < 5 }) { XCTAssertTrue($0 is CancellationError) }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: export.folder.path), [])
    }

    func testTheCommandOverTheExample() throws {
        let tool = Bundle(for: ExportShotsTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven")
        try XCTSkipUnless(FileManager.default.isExecutableFile(atPath: tool.path), "no liven command is built beside the tests")
        let out = scratch.appendingPathComponent("shots shots")
        let process = Process()
        process.executableURL = tool
        process.environment = ProcessInfo.processInfo.environment.merging(["LIVEN_DISK_CACHE": "off"]) { $1 }
        process.arguments = ["export-shots", package.appendingPathComponent("Examples/shots.liven").path, "--out", out.path]
        let said = Pipe()
        process.standardOutput = said
        process.standardError = Pipe()
        try process.run()
        let text = String(decoding: said.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, text)
        let lines = text.split(separator: "\n").map(String.init)
        XCTAssertTrue(lines.first?.hasPrefix("Exported 4 videos, the shot list and the animatic of ") ?? false, text)
        XCTAssertEqual(Array(lines.dropFirst()), [
            "4 videos in ProRes 4444 with alpha: 01-open.mov, 03-numbers.mov, 04-quiet.mov, 06-close.mov",
            "2 shots are the camera's and have no video: 2 `hello`, 5 `back`",
            "the shot list: shots.md and shots.json",
            "the animatic: animatic.mp4, with a slate before every shot",
            "the animatic is silent: the movie's `[narration]` names no take",
            "the times are estimated from a speaking rate, not heard in a take: they move when a take is transcribed",
        ])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: out.path).sorted(),
                       ["01-open.mov", "03-numbers.mov", "04-quiet.mov", "06-close.mov", "animatic.mp4", "shots.json", "shots.md"])
        let list = try JSONDecoder().decode(ShotList.self, from: Data(contentsOf: out.appendingPathComponent("shots.json")))
        XCTAssertEqual(list.rows.map(\.name), ["open", "hello", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(list.rows.compactMap(\.movie), ["01-open.mov", "03-numbers.mov", "04-quiet.mov", "06-close.mov"])
        XCTAssertTrue(try String(contentsOf: out.appendingPathComponent("shots.md"), encoding: .utf8).hasPrefix("# Shot list: shots\n"))
        // Refused: a scene that has no shots, and --codec with no movies.
        for (arguments, said) in [
            (["export-shots", package.appendingPathComponent("Examples/hello.toml").path, "--out", scratch.appendingPathComponent("no").path], "has no shots"),
            (["export-shots", package.appendingPathComponent("Examples/shots.liven").path, "--out", out.path, "--no-movies", "--codec", "hevc"], "--codec is for the shots' videos"),
        ] {
            let refused = Process()
            refused.executableURL = tool
            refused.environment = ProcessInfo.processInfo.environment.merging(["LIVEN_DISK_CACHE": "off"]) { $1 }
            refused.arguments = arguments
            let error = Pipe()
            refused.standardOutput = Pipe()
            refused.standardError = error
            try refused.run()
            let complaint = String(decoding: error.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            refused.waitUntilExit()
            XCTAssertNotEqual(refused.terminationStatus, 0)
            XCTAssertTrue(complaint.contains(said), complaint)
        }
    }
}
