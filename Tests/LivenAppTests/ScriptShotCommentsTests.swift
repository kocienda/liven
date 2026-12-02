import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// A script's shot comments: those naming a shot the movie has read by nothing, the rest pending shots, and Make Shot
/// and Make All Shots from Comments, which make them in the movie and take them out of the script as one change.
final class ScriptShotCommentsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private var folder: URL!
    private var scene: URL!
    private var scriptFile: URL { folder.appendingPathComponent("breakdown.txt") }

    /// The example's words in three paragraphs, with a comment naming a shot it has, one asking for a split and one for
    /// a full shot.
    private let script = """
    Every video starts with a script. You read it to camera, and in it are the moments a picture says more than you can.

    <!-- shot hello: the speaker, as written -->
    <!-- shot split figures: the three numbers,
    one by one -->
    Here, three numbers tell the story: a hundred words, forty seconds, six shots. Each number lands on the word that says it.

    <!-- shot reflect -->
    Then a thought worth stopping on comes up over your face. Back to camera to wrap it up: one file holds the whole plan, every shot on its words. Write the script, mark the shots, and the video draws itself around you.

    """

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("shot-comments-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("breakdown.liven")
        for name in ["breakdown.liven", "breakdown.txt", "breakdown.words.json"] {
            try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/\(name)"), to: folder.appendingPathComponent(name))
        }
        try script.write(to: scriptFile, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func read(_ text: String) -> Breakdown? { try? loadDrawing(text: text, at: scene, lenient: true).breakdown }

    private func pending() throws -> [ScriptShotComments.Pending] {
        ScriptShotComments.pending(in: script, shots: Set(BreakdownEditing.names(in: try SceneFile(contentsOf: scene))))
    }

    private func make(_ pending: [ScriptShotComments.Pending], name: String = ScriptShotComments.makeTitle)
        throws -> Result<ScriptShotComments.Made, Placing.Refusal> {
        let sceneText = try String(contentsOf: scene, encoding: .utf8)
        let words = Transcribing.present(at: FolderExport.wordsFile(for: scene))
        let lane = NarrationLane.read(scene: scene, file: try SceneFile(text: sceneText), map: TakeMap(read(sceneText)))
        return ScriptShotComments.make(pending, name: name, scene: scene, sceneText: sceneText, scriptFile: scriptFile, script: script,
                                       words: words, lane: lane, rate: 150, read: read)
    }

    func testAShotCommentIsShotThenANameOrAKindAndAName() {
        XCTAssertEqual(ScriptShotComments.read(" shot ai-pin: the hero photo ")?.name, "ai-pin")
        XCTAssertNil(ScriptShotComments.read(" shot ai-pin: the hero photo ")?.kind)
        XCTAssertEqual(ScriptShotComments.read("shot pip corner")?.kind, "pip")
        XCTAssertEqual(ScriptShotComments.read("shot pip corner")?.note, "")
        XCTAssertNil(ScriptShotComments.read("shot of the city at night: wide"))
        XCTAssertNil(ScriptShotComments.read("cast: maya"))
        XCTAssertNil(ScriptShotComments.read("shots wrap"))
    }

    func testACommentNamingAShotTheMovieHasIsReadByNothing() throws {
        let pending = try pending()
        XCTAssertEqual(pending.map(\.name), ["figures", "reflect"])
        XCTAssertEqual(pending[0].kind, "split")
        XCTAssertEqual(pending[0].shotKind, .split)
        XCTAssertEqual(pending[0].note, "the three numbers, one by one")
        XCTAssertEqual(pending[0].line, 4)
        XCTAssertEqual((script as NSString).substring(with: pending[0].range).prefix(14), "<!-- shot spli")
        XCTAssertEqual(pending[1].shotKind, .scene)
        XCTAssertNil(ScriptShotComments.Pending(name: "x", kind: "wide", note: "", line: 1, range: NSRange()).shotKind)
    }

    func testMakeShotCoversTheParagraphAfterItsCommentAndTakesTheCommentOut() throws {
        let figures = try XCTUnwrap(try pending().first)
        guard case .success(let made) = try make([figures]) else { return XCTFail("Make Shot was refused") }
        XCTAssertEqual(made.made, ["figures"])
        XCTAssertEqual(made.change.name, "Make Shot")
        // The script loses that comment alone, its two lines with it.
        let after = try XCTUnwrap(made.change.script.after)
        XCTAssertFalse(after.contains("figures"))
        XCTAssertFalse(after.contains("one by one"))
        XCTAssertTrue(after.contains("<!-- shot hello: the speaker, as written -->\nHere, three"))
        XCTAssertTrue(after.contains("<!-- shot reflect -->"))
        XCTAssertEqual(Narration.spoken(script: after).words, Narration.spoken(script: script).words)

        try made.change.apply()
        let breakdown = try XCTUnwrap(read(try String(contentsOf: scene, encoding: .utf8)))
        let shot = try XCTUnwrap(breakdown.shots.first { $0.name == "figures" })
        XCTAssertEqual(shot.kind, .split)
        let file = try SceneFile(contentsOf: scene)
        XCTAssertEqual(file.value(at: BreakdownEditing.address("figures") + "note") as? String, "the three numbers, one by one")
        // Cued on "Here,", the first word after the comment; `numbers` inside it stays, and a tail cut at "Then", the next
        // paragraph's first word, takes the divided shot's kind.
        let places = Narration.scriptPlaces(script: after)
        let here = try XCTUnwrap(places.words.firstIndex { $0.text == "Here," })
        let then = try XCTUnwrap(places.words.firstIndex { $0.text == "Then" })
        XCTAssertEqual(shot.words?.lowerBound, here)
        let order = breakdown.shots.map(\.name)
        XCTAssertEqual(Array(order[order.firstIndex(of: "figures")!...].prefix(2)), ["figures", "numbers"])
        let tail = try XCTUnwrap(breakdown.shots.first { $0.words?.lowerBound == then })
        XCTAssertEqual(tail.kind, .split)
    }

    func testMakeShotIsUndoneAsOneAcrossBothFiles() throws {
        let sceneBefore = try String(contentsOf: scene, encoding: .utf8)
        guard case .success(let made) = try make([try XCTUnwrap(try pending().first)]) else { return XCTFail("refused") }
        try made.change.apply()
        XCTAssertNotEqual(try String(contentsOf: scene, encoding: .utf8), sceneBefore)
        try made.change.reversed.apply()
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), sceneBefore)
        XCTAssertEqual(try String(contentsOf: scriptFile, encoding: .utf8), script)
    }

    func testMakeAllMakesEveryPendingShotAsOneChange() throws {
        guard case .success(let made) = try make(try pending(), name: ScriptShotComments.makeAllTitle) else { return XCTFail("refused") }
        XCTAssertEqual(made.made, ["figures", "reflect"])
        XCTAssertTrue(made.refused.isEmpty, "\(made.refused)")
        XCTAssertEqual(made.change.name, "Make All Shots from Comments")
        let after = try XCTUnwrap(made.change.script.after)
        XCTAssertTrue(ScriptShotComments.pending(in: after, shots: []).map(\.name) == ["hello"])
        try made.change.apply()
        let breakdown = try XCTUnwrap(read(try String(contentsOf: scene, encoding: .utf8)))
        let wrap = try XCTUnwrap(breakdown.shots.first { $0.name == "reflect" })
        XCTAssertEqual(wrap.kind, .scene)
        XCTAssertEqual(wrap.words?.lowerBound, Narration.scriptPlaces(script: after).words.firstIndex { $0.text == "Then" })
    }

    func testAPendingShotThatCannotBeMadeIsRefusedWithWhy() throws {
        var bad = try XCTUnwrap(try pending().first)
        bad.kind = "wide"
        guard case .failure(let refusal) = try make([bad]) else { return XCTFail("a kind that is no kind was made") }
        XCTAssertTrue(refusal.message.contains("`wide` is no kind of shot"), refusal.message)
        var cut = try XCTUnwrap(try pending().first)
        cut.name = "cut"
        guard case .failure(let named) = try make([cut]) else { return XCTFail("a shot named `cut` was made") }
        XCTAssertTrue(named.message.contains("`cut` is a shot's end"), named.message)
        // Make All makes what it can and names the rest.
        guard case .success(let made) = try make([bad, try pending()[1]]) else { return XCTFail("refused") }
        XCTAssertEqual(made.made, ["reflect"])
        XCTAssertEqual(made.refused.map(\.name), ["figures"])
    }

    func testJustInsideACommentItsOpenerIsCompleted() {
        let text = "Words. <!-- sh"
        let comments = Narration.scriptPlaces(script: text).comments
        let token = ScriptShotComments.openerToken(in: text, caret: (text as NSString).length, comments: comments)
        XCTAssertEqual(token?.query, "sh")
        XCTAssertEqual(token?.range, NSRange(location: 12, length: 2))
        XCTAssertEqual(UnderlingCompletion.rank(ScriptShotComments.openers, query: "sh").first?.name, "shot ")
        XCTAssertEqual(UnderlingCompletion.rank(ScriptShotComments.openers, query: "").map(\.name), ["shot ", "cast: "])
        // Past the opener, and outside a comment, nothing is.
        let past = "Words. <!-- shot fi"
        XCTAssertNil(ScriptShotComments.openerToken(in: past, caret: (past as NSString).length,
                                                    comments: Narration.scriptPlaces(script: past).comments))
        XCTAssertNil(ScriptShotComments.openerToken(in: text, caret: 3, comments: comments))
    }

    func testInsertShotNoteTypesTheFrameOnTheCaretsLineWithTheNameSelected() {
        let text = "One line.\nTwo words here.\n"
        let frame = ScriptShotComments.noteFrame(at: 14, in: text)
        XCTAssertEqual(frame.location, 10)
        let after = (text as NSString).replacingCharacters(in: NSRange(location: frame.location, length: 0), with: frame.text)
        XCTAssertEqual(after, "One line.\n<!-- shot name: what it shows -->\nTwo words here.\n")
        XCTAssertEqual((after as NSString).substring(with: frame.name), "name")
        XCTAssertEqual(ScriptShotComments.read(frame.text.replacingOccurrences(of: "<!--", with: "").replacingOccurrences(of: "-->", with: ""))?.name, "name")
    }

    func testAPendingCommentsBadNameOrKindIsAProblemOnItsLine() throws {
        let text = "Words.\n<!-- shot wide intro: x -->\nMore.\n<!-- shot cut -->\n<!-- shot fine: y -->\n<!-- shot hello -->\n"
        let problems = ScriptShotComments.problems(in: text, file: try SceneFile(contentsOf: scene))
        let lines = problems.map { (text as NSString).substring(with: $0.range) }
        XCTAssertEqual(lines, ["<!-- shot wide intro: x -->", "<!-- shot cut -->"])
        XCTAssertTrue(problems[0].text.contains("`wide` is no kind of shot"))
        XCTAssertTrue(problems[1].text.contains("`cut` is a shot's end"))
    }

    func testTheBreakdownPromptListsThePendingShotsAsFixed() throws {
        let source = CastForScript.Script(text: script, source: .narration("breakdown.txt"))
        let told = BreakdownForScript.prompt(script: source, shoot: .camera)
        XCTAssertTrue(told.contains("The script asks for these shots in its comments."))
        XCTAssertTrue(told.contains("- `figures` (split): the three numbers, one by one"))
        XCTAssertTrue(told.contains("- `reflect` (full)"))
        // A shot the movie has is no request.
        let breakdown = try XCTUnwrap(read(try String(contentsOf: scene, encoding: .utf8)))
        let again = BreakdownForScript.prompt(script: source, shoot: breakdown.shoot, rows: BreakdownList.rows(of: breakdown))
        XCTAssertTrue(again.contains("- `figures` (split)"))
        XCTAssertFalse(again.contains("- `hello`"))
    }

    func testTheCaretInACommentFindsItsPendingShot() throws {
        let pending = try pending()
        XCTAssertEqual(ScriptShotComments.pending(at: pending[1].range.location + 5, in: pending)?.name, "reflect")
        XCTAssertNil(ScriptShotComments.pending(at: 0, in: pending))
    }
}
