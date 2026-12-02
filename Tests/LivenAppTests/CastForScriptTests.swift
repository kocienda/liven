import LivenAppCore
import LivenKit
import Underling
import XCTest

/// Make Cast for Script…: what the script is, and the prepared prompt it sends in the scene's own conversation.
final class CastForScriptTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("CastForScriptTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    private func scene(_ text: String) throws -> URL {
        let url = scratch.appendingPathComponent("show.liven")
        try Data(text.utf8).write(to: url)
        return url
    }

    /// The script is the file `[narration].script` names, read beside the scene.
    func testTheScriptIsTheNarrationsScriptFile() throws {
        let url = try scene("size = [1080, 1080]\nfps = 30\nend = 2\n\n[narration]\nscript = \"talk.md\"\n")
        try Data("# Talk\n\nA baker carries a crate past the lighthouse.\n".utf8).write(to: scratch.appendingPathComponent("talk.md"))
        let script = try XCTUnwrap(try CastForScript.script(for: url))
        XCTAssertEqual(script.source, .narration("talk.md"))
        XCTAssertTrue(script.text.contains("past the lighthouse"))
        XCTAssertEqual(script.source.named, "the movie's script, `talk.md`")
    }

    /// With no script named, the words file's lines are the script; with neither there is none, and a file is asked
    /// for. A script named but not there is refused, as `liven transcribe` refuses it.
    func testTheWordsFileStandsInAndWithNeitherAFileIsAskedFor() throws {
        let url = try scene("size = [1080, 1080]\nfps = 30\nend = 2\n")
        XCTAssertNil(try CastForScript.script(for: url))
        let words = [("The", 0.0, 0.2), ("owl", 0.2, 0.5), ("waits.", 0.5, 1.0), ("Dawn", 2.0, 2.3), ("comes.", 2.3, 2.8)]
            .map { "{\"text\": \"\($0.0)\", \"start\": \($0.1), \"end\": \($0.2)}" }.joined(separator: ", ")
        try Data("{\"words\": [\(words)]}".utf8).write(to: FolderExport.wordsFile(for: url))
        let script = try XCTUnwrap(try CastForScript.script(for: url))
        XCTAssertEqual(script.source, .words)
        XCTAssertEqual(script.text, "The owl waits.\nDawn comes.")
        let missing = try scene("size = [1080, 1080]\nfps = 30\nend = 2\n\n[narration]\nscript = \"gone.md\"\n")
        XCTAssertThrowsError(try CastForScript.script(for: missing))
    }

    /// A chosen file is read as text and marked as not the scene's narration.
    func testAChosenFileIsReadAsText() throws {
        let file = scratch.appendingPathComponent("other.txt")
        try Data("A robot and a rooster.".utf8).write(to: file)
        let script = try CastForScript.script(chosen: file)
        XCTAssertEqual(script.source, .chosen("other.txt"))
        XCTAssertTrue(script.source.named.contains("not the movie's narration"))
        XCTAssertThrowsError(try CastForScript.script(chosen: scratch.appendingPathComponent("none.txt")))
    }

    /// The prompt names the script's text, the three parts of the cast, the confirmation between the list and the
    /// drawing, the loop each member is drawn by, and the rule that the scene file is not changed.
    func testThePromptNamesTheScriptTheCastAndTheRule() {
        let told = CastForScript.prompt(CastForScript.Script(text: "  A baker carries a crate.\n", source: .narration("talk.md")))
        XCTAssertTrue(told.hasSuffix("The script:\n\nA baker carries a crate.\n\n" + Rungs.chain), "the script comes last, and the chain to the next rung after it")
        XCTAssertTrue(told.contains(Rungs.castList))
        XCTAssertTrue(told.contains(Rungs.castMaking))
        XCTAssertTrue(told.contains("the movie's script, `talk.md`"))
        for part in ["Internal Cast", "External Cast", "Built-In Cast"] { XCTAssertTrue(told.contains(part), part) }
        XCTAssertTrue(told.contains("Draw nothing yet"))
        XCTAssertTrue(told.contains("When I confirm the list"))
        XCTAssertTrue(told.contains("one at a time"))
        XCTAssertTrue(told.contains("draw it alone on the ground of the movie's manner, and on each where the manner has a day and a night"))
        XCTAssertTrue(told.contains("Never change the movie's own file in this job"))
        XCTAssertEqual(CastForScript.title, "Make Cast for Script…")
    }

    /// A cast with `crow` in two parts, `woman-2` built in and `post` in the External Cast.
    private let cast = CastList([
        .init(name: "crow", kind: .castMember, part: .builtIn),
        .init(name: "crow", kind: .castMember, part: .shared),
        .init(name: "woman-2", kind: .castMember, part: .builtIn),
        .init(name: "post", kind: .castMember, part: .shared),
    ])

    /// The five forms are read from a script's comments, each name looked up in the cast's parts in the order
    /// Internal, External, Built-In; other comments, and comments in a fence, are passed over.
    func testTheFiveFormsAreReadAndLookedUp() throws {
        let script = """
        # Morning <!-- cast only -->
        A crow lands on a post. <!-- cast: crow, post -->
        Maya rides by on her bike. <!-- cast: maya as woman-2 -->
        <!-- cast: red-bicycle = a child's bike, with a basket
        on the front -->
        The sun comes up over the hills. <!-- not cast: sun, hills -->
        <!-- a note to myself, not cast -->
        <!-- castle walls to come -->
        ```
        <!-- cast: in-a-fence -->
        ```
        The crow again. <!-- cast: crow -->
        """
        let annotations = try CastForScript.annotations(in: script, cast: cast)
        XCTAssertEqual(annotations.members, [
            .init(name: "crow", part: .shared, line: 2),
            .init(name: "post", part: .shared, line: 2),
            .init(name: "maya", uses: "woman-2", part: .builtIn, line: 3),
            .init(name: "red-bicycle", note: "a child's bike, with a basket\non the front", line: 4),
        ])
        XCTAssertEqual(annotations.leftOut, [.init(name: "sun", line: 6), .init(name: "hills", line: 6)])
        XCTAssertTrue(annotations.only)
        XCTAssertFalse(annotations.isEmpty)
    }

    /// A script with no annotation says nothing of its cast.
    func testAScriptWithNoAnnotationIsEmpty() throws {
        XCTAssertTrue(try CastForScript.annotations(in: "A crow. <!-- tighten this -->\nThe end.", cast: cast).isEmpty)
        XCTAssertTrue(try CastForScript.annotations(in: "The owl waits.\nDawn comes.", cast: cast).isEmpty)
    }

    /// Every problem is found in one pass, each with its line, and a name is refused rather than respelled.
    func testEveryProblemIsFoundWithItsLine() {
        let script = """
        <!-- cast crow -->
        <!-- cast: Red Bicycle -->
        <!-- cast: maya as nobody -->
        <!-- cast: dog --> and <!-- not cast: dog -->
        <!-- cast: bike = red --> <!-- cast: bike = blue -->
        <!-- cast: kid as woman-2 --> <!-- cast: kid as crow -->
        <!-- cast: , post -->
        <!-- not cast: sun = bright -->
        <!-- not castable -->
        <!-- cast: -->
        """
        XCTAssertThrowsError(try CastForScript.annotations(in: script, cast: cast)) { error in
            let problems = (error as? CastForScript.AnnotationProblems)?.problems ?? []
            XCTAssertEqual(problems.map(\.line), [1, 2, 3, 4, 5, 6, 7, 8, 10])
            XCTAssertTrue(problems[1].text.contains("`Red Bicycle` is not written as a member's name"))
            XCTAssertTrue(problems[2].text.contains("no part of the cast has a member `nobody`"))
            XCTAssertTrue(problems[3].text.contains("`dog` is both cast and not cast"))
            XCTAssertTrue(problems[4].text.contains("`bike` is given two notes"))
            XCTAssertTrue(problems[5].text.contains("`kid` is cast as both `woman-2` and `crow`"))
            let said = String(describing: error)
            XCTAssertTrue(said.hasPrefix("The script's cast annotations have 9 problems, so nothing was sent:"))
            XCTAssertTrue(said.contains("line 2: `Red Bicycle`"))
        }
    }

    /// An `as` naming a member no part has is reported on the line the `as` is written on, not the line the name was
    /// first cast on.
    func testAnUnknownAsIsReportedOnItsOwnLine() {
        let script = "Maya waves. <!-- cast: maya -->\nShe rides off. <!-- cast: maya as nobody -->"
        XCTAssertThrowsError(try CastForScript.annotations(in: script, cast: cast)) { error in
            XCTAssertEqual((error as? CastForScript.AnnotationProblems)?.problems.map(\.line), [2])
        }
    }

    /// A script that says its cast sends the fixed list beside the script, whole with its comments; the assistant
    /// keeps the list and adds what else it finds, or nothing under `cast only`.
    func testAnAnnotatedScriptSendsItsFixedList() throws {
        let text = """
        A crow lands. <!-- cast: crow, maya as woman-2 -->
        <!-- cast: red-bicycle = a child's bike,
        with a basket -->
        The sun rises. <!-- not cast: sun -->
        """
        let script = CastForScript.Script(text: text, source: .narration("talk.md"))
        let annotations = try CastForScript.annotations(in: text, cast: cast)
        let told = CastForScript.prompt(script, annotations: annotations)
        XCTAssertTrue(told.contains("Carry these members into your list unchanged"))
        XCTAssertTrue(told.contains("- `crow`: in the cast, External Cast\n- `maya`: drawn as `woman-2`, in the cast, Built-In Cast; nothing to draw\n- `red-bicycle`: missing; note: a child's bike, with a basket"))
        XCTAssertTrue(told.contains("list none of these: `sun`."))
        XCTAssertTrue(told.contains("Then add what else the script names"))
        XCTAssertFalse(told.contains("cast only"))
        XCTAssertTrue(told.hasSuffix("The script:\n\n" + text + "\n\n" + Rungs.chain))

        var only = annotations
        only.only = true
        let closed = CastForScript.prompt(script, annotations: only)
        XCTAssertTrue(closed.contains("The script says `cast only`: these members are the whole of the list. Add nothing to it."))
        XCTAssertFalse(closed.contains("Then add what else"))
    }

    /// A script with no annotation sends the prompt as it always was.
    func testAScriptWithNoAnnotationSendsTheSamePrompt() throws {
        let script = CastForScript.Script(text: "A baker. <!-- tighten -->", source: .words)
        let annotations = try CastForScript.annotations(in: script.text, cast: cast)
        XCTAssertEqual(CastForScript.prompt(script, annotations: annotations), CastForScript.prompt(script))
        XCTAssertFalse(CastForScript.prompt(script).contains("cast:"))
    }

    /// A problem is put on the line the ruler counts it on, over that line's text and not its break.
    func testAProblemIsPutOverItsLine() throws {
        let text = "First line.\r\nSecond line.\nA crow lands. <!-- cast crow -->\nLast."
        let line3 = try XCTUnwrap(ScriptAnnotating.range(ofLine: 3, in: text))
        XCTAssertEqual((text as NSString).substring(with: line3), "A crow lands. <!-- cast crow -->")
        let problems = ScriptAnnotating.problems(in: text, cast: cast)
        XCTAssertEqual(problems.count, 1)
        XCTAssertEqual(problems.first?.range, line3)
        XCTAssertTrue(problems.first?.text.contains("fits no annotation") == true)
        XCTAssertTrue(ScriptAnnotating.problems(in: "A crow. <!-- cast: crow -->", cast: cast).isEmpty)
        XCTAssertNil(ScriptAnnotating.range(ofLine: 5, in: text))
    }

    /// A name is completed inside a `cast:` or `not cast:` comment's list, and nowhere else: not in its note, not in
    /// an ordinary comment and not in the prose.
    func testANameIsCompletedInACastComment() {
        let completion = CastCompletion(scene: nil, library: nil)
        func token(_ text: String) -> String? {
            let caret = (text as NSString).range(of: "|").location
            let typed = (text as NSString).replacingCharacters(in: NSRange(location: caret, length: 1), with: "")
            return ScriptAnnotating.castToken(in: typed, caret: caret, comments: Narration.scriptPlaces(script: typed).comments,
                                              isName: completion.isNameCharacter)?.query
        }
        XCTAssertEqual(token("A crow. <!-- cast: cr| -->"), "cr")
        XCTAssertEqual(token("A crow. <!-- cast: crow, wo| -->"), "wo")
        XCTAssertEqual(token("A crow. <!-- not cast: po|"), "po")
        XCTAssertEqual(token("A crow. <!-- cast: |-->"), "")
        XCTAssertNil(token("A crow. <!-- cast: crow = a bl| -->"))
        XCTAssertNil(token("A crow. <!-- a no| -->"))
        XCTAssertNil(token("A cr|ow. <!-- cast: crow -->"))
    }
}
