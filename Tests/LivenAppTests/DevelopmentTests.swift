import LivenKit
import XCTest
@testable import LivenAppCore

/// Where a movie stands, read with no model: its treatment, script, take and words, its shots by stage, the sprites
/// outside any shot and what the script's cast comments name that the cast lacks, and the lines that say it.
final class DevelopmentTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var folder: URL!
    var scene: URL { folder.appendingPathComponent("talk.liven") }

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-development-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    func write(_ text: String, _ name: String) throws {
        try Data(text.utf8).write(to: folder.appendingPathComponent(name))
    }

    /// The movie written as `text`, read as it stands with no breakdown.
    func read(_ text: String, cast: CastList = CastList()) throws -> Development {
        try write(text, "talk.liven")
        return Development.read(scene: scene, file: try SceneFile(text: text), breakdown: nil, cast: cast)
    }

    func words(_ texts: [(String, Bool)], estimated: Bool) -> String {
        let list = texts.enumerated().map { i, word in
            #"{"text": "\#(word.0)", "start": \#(Double(i) * 0.4), "end": \#(Double(i) * 0.4 + 0.3)\#(word.1 ? #", "estimated": true"# : "")}"#
        }
        return #"{\#(estimated ? #""estimated": true, "# : "")"words": [\#(list.joined(separator: ", "))]}"#
    }

    func testABlankMovieIsBlankAndItsLinesSayEachThingIsAbsent() throws {
        let blank = try read("size = [200, 100]\nend = 1\n")
        XCTAssertTrue(blank.isBlank)
        XCTAssertEqual(blank, Development())
        XCTAssertEqual(blank.lines, [
            "No treatment.",
            "No script.",
            "No take.",
            "No words.",
            "Nothing says how the video is shot.",
            "No shots.",
            "No sprites stand outside any shot.",
            "The script's cast comments name no members.",
        ])
    }

    func testATreatmentBesideTheMovieIsSeen() throws {
        try write("# Treatment\n", "talk.treatment.md")
        let read = try read("size = [200, 100]\nend = 1\n")
        XCTAssertTrue(read.treatment)
        XCTAssertFalse(read.isBlank)
        XCTAssertEqual(read.lines.first, "There is a treatment.")
    }

    func testAScriptWithEstimatedWordsThenHeardWordsWithOneRewrittenRun() throws {
        let movie = "size = [200, 100]\nend = 1\n\n[narration]\nscript = \"talk.script.md\"\n"
        try write("One two three four.\n", "talk.script.md")
        try write(words([("One", false), ("two", false), ("three", false), ("four", false)], estimated: true), "talk.words.json")
        let estimated = try read(movie)
        XCTAssertEqual(estimated.script, "talk.script.md")
        XCTAssertNil(estimated.take)
        XCTAssertEqual(estimated.words, .estimated(4))
        XCTAssertEqual(Array(estimated.lines[1...3]), ["The script is `talk.script.md`.", "No take.", "Words: 4, estimated from the script."])

        try write(words([("One", false), ("two", true), ("three", true), ("four", false)], estimated: false), "talk.words.json")
        let heard = try read("size = [200, 100]\nend = 1\n\n[narration]\nscript = \"talk.script.md\"\naudio = \"take.m4a\"\n")
        XCTAssertEqual(heard.take, "take.m4a")
        XCTAssertEqual(heard.words, .heard(4, rewritten: 1))
        XCTAssertEqual(Array(heard.lines[2...3]), ["The take is `take.m4a`.", "Words: 4, heard from the take; 1 stretch was rewritten after it."])
    }

    func testTheExamplesBreakdownGivesItsSixShotsWithTheirStages() throws {
        let example = package.appendingPathComponent("Examples/breakdown.liven")
        let breakdown = try XCTUnwrap(try loadDrawing(scene: example).breakdown)
        let read = Development.read(scene: example, file: try SceneFile(contentsOf: example), breakdown: breakdown, cast: CastList())
        XCTAssertEqual(read.shots.map(\.name), ["open", "hello", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(read.shots.map(\.kind), ["full", "camera", "split", "overlay", "camera", "full"])
        XCTAssertEqual(read.shots.map(\.stage), [.drawn, .proposed, .drawn, .drawn, .proposed, .drawn])
        XCTAssertEqual(read.shots.map(\.broken), Array(repeating: false, count: 6))
        XCTAssertEqual(read.shoot, "camera")
        XCTAssertEqual(read.script, "breakdown.txt")
        XCTAssertEqual(read.sprites, 0)
        XCTAssertTrue(read.lines.contains("The video is shot `camera`."))
        XCTAssertTrue(read.lines.contains("6 shots: 2 proposed, 4 drawn."))
    }

    func testABrokenShotIsSaidOnALineOfItsOwn() {
        let read = Development(shots: [.init(name: "intro", kind: "full", stage: .drawn, broken: true), .init(name: "end", kind: "camera", stage: .proposed)])
        XCTAssertFalse(read.isBlank)
        XCTAssertEqual(Array(read.lines[5...6]), ["2 shots: 1 proposed, 1 drawn.", "Shot `intro` is broken: its cue lands on no word."])
    }

    func testShapesAndGroupsOutsideAnyShotAreCountedAsSprites() throws {
        let two = try read("size = [200, 100]\nend = 1\n\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n\n[[shape]]\nkind = \"disc\"\nat = [50, 50]\nsize = 10\n")
        XCTAssertEqual(two.sprites, 2)
        XCTAssertTrue(two.shots.isEmpty)
        XCTAssertTrue(two.lines.contains("2 sprites stand outside any shot."))
        let grouped = try read("size = [200, 100]\nend = 1\n\n[group.card]\nat = [10, 10]\n\n[[shape]]\nkind = \"rect\"\nin = \"card\"\nat = [0, 0]\nsize = [10, 10]\n")
        XCTAssertEqual(grouped.sprites, 2)
    }

    func testTheScriptsCastCommentsAreReadAgainstTheCast() throws {
        let movie = "size = [200, 100]\nend = 1\n\n[narration]\nscript = \"talk.script.md\"\n"
        try write("<!-- cast: delivery-van = a van -->\nThe van pulls up.\n", "talk.script.md")
        let missing = try read(movie)
        XCTAssertEqual(missing.cast, .missing(["delivery-van"]))
        XCTAssertEqual(missing.lines.last, "The script's cast comments name 1 member the cast lacks: `delivery-van`.")

        let van = CastList([.init(name: "delivery-van", kind: .castMember, part: .scene)])
        XCTAssertEqual(try read(movie, cast: van).cast, .complete)

        try write("The van pulls up.\n<!-- cast delivery-van -->\n", "talk.script.md")
        guard case .problems(let problems) = try read(movie).cast else { return XCTFail("a wrong annotation is a problem") }
        XCTAssertEqual(problems.count, 1)
        XCTAssertTrue(problems[0].hasPrefix("line 2: "), problems[0])

        try write("The van pulls up.\n", "talk.script.md")
        XCTAssertEqual(try read(movie).cast, .unsaid)
    }

    func testAScriptNamedButNotThereReadsAsNoScript() throws {
        let read = try read("size = [200, 100]\nend = 1\n\n[narration]\nscript = \"gone.script.md\"\n")
        XCTAssertNil(read.script)
        XCTAssertEqual(read.cast, .unsaid)
        XCTAssertEqual(read.lines[1], "No script.")
    }
}
