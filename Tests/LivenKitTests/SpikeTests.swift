import XCTest
@testable import LivenKit

/// A spike folder and its `spike.toml`, read from spikes written into a temporary folder; nothing here reads the
/// repository's own `spikes/`.
final class SpikeTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-spike-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    static let openSpike = """
        # The question this spike asks.
        question = "How must Neomod grow to carry a likeness?"
        opened = "2026-12-04"   # the day it opened
        state = "open"
        round = 1
        """

    @discardableResult
    func spike(_ name: String, _ toml: String?, files: [String: String] = [:]) throws -> URL {
        let folder = scratch.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let toml { try toml.write(to: folder.appendingPathComponent(Spike.file), atomically: true, encoding: .utf8) }
        for (path, text) in files {
            let url = folder.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        }
        return folder
    }

    func refusal(_ toml: String, file: StaticString = #filePath, line: UInt = #line) throws -> String {
        let folder = try spike("bad", toml)
        do {
            _ = try Spike(folder: folder)
            XCTFail("expected a refusal", file: file, line: line)
            return ""
        } catch {
            let message = "\(error)"
            XCTAssertTrue(message.contains(folder.appendingPathComponent(Spike.file).path), "names the file: \(message)", file: file, line: line)
            return message
        }
    }

    func testReadsASpike() throws {
        let s = try Spike(folder: spike("likeness", Self.openSpike))
        XCTAssertEqual(s.name, "likeness")
        XCTAssertEqual(s.question, "How must Neomod grow to carry a likeness?")
        XCTAssertEqual(s.opened, "2026-12-04")
        XCTAssertEqual(s.state, .open)
        XCTAssertEqual(s.round, 1)
        XCTAssertNil(s.findings)
        XCTAssertEqual(s.roundFolder().path, s.folder.appendingPathComponent("out/r1").path)
    }

    func testReadsAClosedSpike() throws {
        let s = try Spike(folder: spike("done", """
            question = "Which manner?"
            opened = "2026-11-01"
            state = "closed"
            round = 3
            findings = "docs/neomod.md"
            """))
        XCTAssertEqual(s.state, .closed)
        XCTAssertEqual(s.round, 3)
        XCTAssertEqual(s.findings, "docs/neomod.md")
    }

    func testRefusesEachBadKey() throws {
        XCTAssertTrue(try refusal("opened = \"2026-12-04\"\nstate = \"open\"\nround = 1").contains("`question` is missing"))
        XCTAssertTrue(try refusal("question = \"Q?\"\nstate = \"open\"\nround = 1").contains("`opened` is missing"))
        XCTAssertTrue(try refusal("question = \"Q?\"\nopened = \"2026-12-04\"\nround = 1").contains("`state` is missing"))
        XCTAssertTrue(try refusal("question = \"Q?\"\nopened = \"2026-12-04\"\nstate = \"open\"").contains("`round` is missing"))
        XCTAssertTrue(try refusal("question = \"Q?\"\nopened = \"2026-12-04\"\nstate = \"ajar\"\nround = 1").contains("`state` is \"open\" or \"closed\""))
        XCTAssertTrue(try refusal("question = \"Q?\"\nopened = \"2026-12-04\"\nstate = \"open\"\nround = 0").contains("`round` is a whole number from 1"))
        XCTAssertTrue(try refusal("question = \"Q?\"\nopened = \"2026-12-04\"\nstate = \"open\"\nround = 1.5").contains("`round` is a whole number from 1"))
        XCTAssertTrue(try refusal("question = \"Q?\"\nopened = \"2026-12-04\"\nstate = \"open\"\nround = \"one\"").contains("`round` is a whole number from 1"))
        XCTAssertTrue(try refusal("question = \"Q?\"\nopened = \"2026-02-30\"\nstate = \"open\"\nround = 1").contains("`opened` is a day"))
        XCTAssertTrue(try refusal("question = \"Q?\"\nopened = \"Dec 4\"\nstate = \"open\"\nround = 1").contains("`opened` is a day"))
        XCTAssertTrue(try refusal("question = \"\"\nopened = \"2026-12-04\"\nstate = \"open\"\nround = 1").contains("`question` is empty"))
        XCTAssertTrue(try refusal("question = 3\nopened = \"2026-12-04\"\nstate = \"open\"\nround = 1").contains("`question` is a string"))
        XCTAssertTrue(try refusal("question = \"Q?\"\nopened = \"2026-12-04\"\nstate = \"closed\"\nround = 1").contains("`findings` is missing"))
        XCTAssertTrue(try refusal(Self.openSpike + "\nowner = \"me\"").contains("`owner` is not a key of a spike"))
        XCTAssertTrue(try refusal("question = \"Q?\"\nopened = [").contains("TOML"))
    }

    func testAFolderWithNoSpikeFileIsNone() throws {
        let folder = try spike("loose", nil, files: ["notes.md": "# notes"])
        XCTAssertFalse(Spike.isSpike(folder))
        XCTAssertThrowsError(try Spike(folder: folder))
    }

    func testFindsTheMoviesAtTheTopLevelOnly() throws {
        let movie = "size = [100, 100]\nfps = 30\n"
        let s = try Spike(folder: spike("drawn", Self.openSpike, files: [
            "b-room.liven": movie,
            "a-face.toml": movie,
            "c-chart.json": "{}",
            "c-chart.bind.json": "{}",
            "notes.md": "# notes",
            "member.toml": "[params]\nskin = \"skin\"\n",
            "props/kid.toml": "[params]\n",
            "styles/look.toml": "[ground]\n",
            "reference/still.liven": movie,
            "out/r1/old.liven": movie,
            "nested/inner.liven": movie,
        ]))
        XCTAssertEqual(s.movies.map(\.lastPathComponent), ["a-face.toml", "b-room.liven", "c-chart.json"])
    }

    func testListsEverySpikeOneLineEach() throws {
        try spike("likeness", Self.openSpike)
        try spike("drawing-manner", """
            question = "Which manner should Liven draw in?"
            opened = "2026-11-20"
            state = "closed"
            round = 2
            findings = "docs/tooled.md"
            """)
        try spike("no-spike", nil, files: ["README.md": "#"])
        try spike("broken", "question = \"Q?\"\n")
        let entries = try Spikes.list(in: scratch)
        XCTAssertEqual(entries.map(\.name), ["broken", "drawing-manner", "likeness"])
        let lines = Spikes.listing(entries)
        XCTAssertEqual(lines.count, 3)
        XCTAssertTrue(lines[0].hasPrefix("broken          refused  "), lines[0])
        XCTAssertTrue(lines[0].contains("`opened` is missing"), lines[0])
        XCTAssertEqual(lines[1], "drawing-manner  closed  r2  Which manner should Liven draw in?")
        XCTAssertEqual(lines[2], "likeness        open    r1  How must Neomod grow to carry a likeness?")
    }

    func testListRefusesAFolderThatIsNotThere() {
        XCTAssertThrowsError(try Spikes.list(in: scratch.appendingPathComponent("nowhere")))
    }

    func testAdvancesTheRoundTouchingNothingElse() throws {
        let folder = try spike("likeness", Self.openSpike)
        let next = try Spike(folder: folder).nextRound()
        XCTAssertEqual(next.round, 2)
        let written = try String(contentsOf: folder.appendingPathComponent(Spike.file), encoding: .utf8)
        XCTAssertEqual(written, Self.openSpike.replacingOccurrences(of: "round = 1", with: "round = 2"))
        XCTAssertEqual(try Spike(folder: folder).round, 2)
    }

    func testAClosedSpikeStartsNoRound() throws {
        let folder = try spike("done", """
            question = "Q?"
            opened = "2026-11-01"
            state = "closed"
            round = 1
            findings = "docs/neomod.md"
            """)
        let before = try Data(contentsOf: folder.appendingPathComponent(Spike.file))
        XCTAssertThrowsError(try Spike(folder: folder).nextRound())
        XCTAssertEqual(try Data(contentsOf: folder.appendingPathComponent(Spike.file)), before)
    }
}
