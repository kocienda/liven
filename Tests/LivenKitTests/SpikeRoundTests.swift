import XCTest
@testable import LivenKit

/// A spike's round drawn as sheets, over spikes written into a temporary folder; nothing here reads the repository's
/// own `spikes/`.
final class SpikeRoundTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-spike-round-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    static let spikeFile = """
        question = "How does a block land?"
        opened = "2026-12-04"
        state = "open"
        round = 1
        """

    /// A small movie: a block that flies in, with or without two named stills.
    static func movie(stills: Bool) -> String {
        """
        size = [320, 180]
        fps = 10
        end = 2
        style = { name = "neomod" }

        [[shape]]
        kind = "rect"
        color = "blue"
        size = [120, 60]
        at = [160, 90]
        fly = { land = 1, from = [-300, 0] }
        \(stills ? "\n[stills]\nstart = 0.2\nlanded = 1.5\n" : "")
        """
    }

    func spike(_ files: [String: String]) throws -> Spike {
        let folder = scratch.appendingPathComponent("landing")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Self.spikeFile.write(to: folder.appendingPathComponent(Spike.file), atomically: true, encoding: .utf8)
        for (name, text) in files { try text.write(to: folder.appendingPathComponent(name), atomically: true, encoding: .utf8) }
        return try Spike(folder: folder)
    }

    func names(_ folder: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { !$0.hasPrefix(".") }.sorted()
    }

    func png(_ url: URL) throws -> CGImage {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        return try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
    }

    func testWritesASheetAMovieAndTheIndex() throws {
        let s = try spike(["posed.liven": Self.movie(stills: true), "strip.liven": Self.movie(stills: false)])
        let report = try SpikeRound(s).run()
        XCTAssertEqual(try names(s.roundFolder()), ["index.png", "posed.png", "strip.png"])
        XCTAssertEqual(report.written.map(\.lastPathComponent), ["posed.png", "strip.png"])
        XCTAssertTrue(report.broken.isEmpty)
        XCTAssertEqual(report.index?.path, s.roundFolder().appendingPathComponent("index.png").path)
        XCTAssertEqual(report.lines.last, s.roundFolder().appendingPathComponent("index.png").path)
        XCTAssertEqual(report.lines.first, "landing, round 1")
    }

    func testStillsAreDrawnByNameAndAStripOtherwise() throws {
        let s = try spike(["posed.liven": Self.movie(stills: true), "strip.liven": Self.movie(stills: false)])
        let round = try SpikeRound(s)
        let posed = try XCTUnwrap(round.movies.first { $0.name == "posed" })
        XCTAssertTrue(posed.stills)
        XCTAssertEqual(posed.moments.map(\.label), ["start", "landed"])
        XCTAssertEqual(posed.moments.map(\.time), [0.2, 1.5])
        let strip = try XCTUnwrap(round.movies.first { $0.name == "strip" })
        XCTAssertFalse(strip.stills)
        XCTAssertEqual(strip.moments.count, SpikeRound.stripCount)
        XCTAssertEqual(strip.moments.first?.time, 0)
        XCTAssertEqual(try XCTUnwrap(strip.moments.last?.time), try XCTUnwrap(strip.drawing?.until), accuracy: 1e-9)
        _ = try round.run()
        // Two stills of a wide frame make one row of two cells; eight strip frames of it make three rows of three.
        let cell = StripSheet.cell(width: 320, height: 180)
        let posedSheet = try png(posed.output), stripSheet = try png(strip.output)
        XCTAssertEqual(posedSheet.width, 2 * cell.width + 3 * 8)
        XCTAssertEqual(stripSheet.width, 3 * cell.width + 4 * 8)
        XCTAssertEqual(stripSheet.height, 3 * (cell.height + 24) + 4 * 8)
        XCTAssertGreaterThan(try png(round.index).height, 0)
    }

    func testDrawingAgainReplacesTheRound() throws {
        let s = try spike(["posed.liven": Self.movie(stills: true), "strip.liven": Self.movie(stills: false)])
        _ = try SpikeRound(s).run()
        try "stale".write(to: s.roundFolder().appendingPathComponent("left-over.png"), atomically: true, encoding: .utf8)
        try FileManager.default.removeItem(at: s.folder.appendingPathComponent("strip.liven"))
        let report = try SpikeRound(s).run()
        XCTAssertEqual(try names(s.roundFolder()), ["index.png", "posed.png"])
        XCTAssertEqual(report.written.map(\.lastPathComponent), ["posed.png"])
    }

    func testTheNextRoundLeavesTheLastOneAlone() throws {
        let s = try spike(["posed.liven": Self.movie(stills: true)])
        _ = try SpikeRound(s).run()
        let first = s.roundFolder(1)
        let before = try names(first).map { try Data(contentsOf: first.appendingPathComponent($0)) }
        let next = try s.nextRound()
        XCTAssertEqual(next.round, 2)
        let report = try SpikeRound(next).run()
        XCTAssertEqual(report.index?.path, s.folder.appendingPathComponent("out/r2/index.png").path)
        XCTAssertEqual(try names(next.roundFolder()), ["index.png", "posed.png"])
        XCTAssertEqual(try names(first).map { try Data(contentsOf: first.appendingPathComponent($0)) }, before)
        XCTAssertEqual(report.lines.first, "landing, round 2")
    }

    func testABrokenMovieIsReportedAndTheRestDrawn() throws {
        let s = try spike(["posed.liven": Self.movie(stills: true), "broken.liven": "size = [320, 180]\n[[shape]]\nkind = \"nonesuch\"\n"])
        let round = try SpikeRound(s)
        let broken = try XCTUnwrap(round.movies.first { $0.name == "broken" })
        XCTAssertNotNil(broken.broken)
        let report = try round.run()
        XCTAssertEqual(report.written.map(\.lastPathComponent), ["posed.png"])
        XCTAssertEqual(report.broken.map(\.file.lastPathComponent), ["broken.liven"])
        XCTAssertTrue(report.lines.contains { $0.hasPrefix("broken broken.liven: ") }, "\(report.lines)")
        XCTAssertTrue(report.lines.contains("1 movie drawn, 1 broken"), "\(report.lines)")
        XCTAssertEqual(try names(s.roundFolder()), ["index.png", "posed.png"])
    }

    func testASpikeWithNoMovieWritesNothing() throws {
        let s = try spike(["notes.md": "# notes"])
        let report = try SpikeRound(s).run()
        XCTAssertNil(report.index)
        XCTAssertTrue(report.written.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: s.folder.appendingPathComponent("out").path))
        XCTAssertEqual(report.lines.count, 1)
        XCTAssertTrue(report.lines[0].contains("nothing to draw"), report.lines[0])
    }

    func testTwoMoviesOfOneNameAreRefusedBeforeAnythingIsWritten() throws {
        let s = try spike(["posed.liven": Self.movie(stills: true), "posed.toml": Self.movie(stills: false)])
        XCTAssertThrowsError(try SpikeRound(s))
        let index = try spike(["index.liven": Self.movie(stills: true)])
        XCTAssertThrowsError(try SpikeRound(index))
        XCTAssertFalse(FileManager.default.fileExists(atPath: s.folder.appendingPathComponent("out").path))
    }

    func testAMovieReadsTheSpikesOwnStyles() throws {
        let s = try spike(["posed.liven": Self.movie(stills: true).replacingOccurrences(of: "\"neomod\"", with: "\"spiky\"")])
        let styles = s.folder.appendingPathComponent("styles")
        try FileManager.default.createDirectory(at: styles, withIntermediateDirectories: true)
        try Style.resolve("neomod", styles: nil).toml.write(to: styles.appendingPathComponent("spiky.toml"), atomically: true, encoding: .utf8)
        let round = try SpikeRound(s)
        let drawing = try XCTUnwrap(round.movies[0].drawing, round.movies[0].broken ?? "")
        XCTAssertNil(drawing.env.style.missingNote, drawing.env.style.missingNote ?? "")
        XCTAssertTrue(try round.run().broken.isEmpty)
    }
}
