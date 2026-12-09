import XCTest
@testable import LivenAppCore

/// How to animate is told through both connections in the same words, just before the pacing, restraint first; the
/// cast member and audition branches, where a member does not move, are told none of it; and the pacing is as it was.
final class MovingInstructionTests: XCTestCase {
    let scene = URL(fileURLWithPath: "/tmp/s/hello.liven")

    /// The pacing as it stood before the moving instruction was written, kept here to hold it unchanged.
    func pacingAsItWas(words: String, find: String, check: String, trace: String) -> String {
        """
        A movie with a narration is timed to its words, which each request lists with the time each line starts; to read them again, \(words). A phrase the user quotes means those words of the narration, and words selected in it come with the request as the Stage's selection does. To put something on a word, give the movie a marker in `[beats]` that quotes the narration, such as `picture = { cue = "comes back as a picture", on = "picture" }`, and time the act to that marker by name, with an offset where it should come a little after: `at = "picture"` or `at = "picture+0.2"`. Never write a word's time as digits: a new take moves the words, and a marker that quotes them moves with them, while a typed number is left behind. Where a phrase is spoken more than once, \(find), and say which place you took. A cue the movie refuses is mended by quoting more of its line, or by `nth` where the quote is spoken more than once. The words file is the user's, corrected by them in the app: never write or change it, and never change a cue to match a word you think was misheard; say so instead.

        Unless the user asks otherwise, pace to the voice by these defaults. The first act starts at 0 s, whatever the first word's time. One thing arrives at a time, never several together. A thing lands on its word or just after it, never before. A thing that must be read stays on screen at least as long as its line takes to speak. The movie's `end` is a marker cued to the last word's end, plus 0.5 s: `end = "last+0.5"`, with `last = { cue = "<the last words>", on = "<the last word>", edge = "end" }`.

        Asked to pace a movie to its narration, work in one pass, then check. Read the lines; give each idea a marker cued to its key word; time the things already in the movie to those markers; then \(check), and read each landing back as a number, never by eye: where each marker's word is spoken, \(find), and when each thing arrives, \(trace). Finish by saying which marker stands on which word, such as "`picture` on 'picture', 7.90 s", so the user can answer by selecting either.
        """
    }

    func testTheMovingTextSaysRestraintFirstAndNamesNoStudio() {
        let text = ClaudeCode.moving
        XCTAssertTrue(text.contains("A little goes a long way"))
        XCTAssertTrue(text.contains("`docs/motion.md`"))
        XCTAssertTrue(text.contains("`stretch`") && text.contains("`trail`"))
        let restraint = text.range(of: "A little goes a long way")
        let tests = text.range(of: "three tests")
        XCTAssertNotNil(tests)
        if let restraint, let tests { XCTAssertLessThan(restraint.lowerBound, tests.lowerBound, "restraint comes first") }
        for studio in ["Disney", "Pixar", "DreamWorks", "Ghibli", "Warner", "Looney", "Hanna-Barbera", "Fleischer", "Aardman"] {
            XCTAssertNil(text.range(of: studio, options: .caseInsensitive), studio)
        }
    }

    func testBothConnectionsSayItJustBeforeThePacing() throws {
        let code = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: URL(fileURLWithPath: "/R/liven"), pictures: URL(fileURLWithPath: "/p"))
        let codePacing = ClaudeCode.pacing(words: "run `/R/liven words /tmp/s/hello.liven`", find: "run `/R/liven words /tmp/s/hello.liven --find \"<phrase>\"`",
                                           check: "run `/R/liven check /tmp/s/hello.liven`", trace: "run `/R/liven trace /tmp/s/hello.liven <name>`")
        XCTAssertTrue(code.contains(ClaudeCode.moving + "\n\n" + codePacing))
        let api = AnthropicAPI.system(reference: nil).compactMap { $0["text"] as? String }.joined(separator: "\n")
        let apiPacing = ClaudeCode.pacing(words: "call read_narration", find: "call read_narration with the phrase",
                                          check: "read the checker's summary each change answers with, its markers among it", trace: "call trace_values with the thing's name")
        XCTAssertTrue(api.contains(ClaudeCode.moving + "\n\n" + apiPacing))
    }

    func testAMemberAloneIsToldNothingOfMoving() throws {
        let member = ClaudeCode.castMemberPrompt(castMember: URL(fileURLWithPath: "/tmp/c/props/robin.toml"), reference: nil, checker: URL(fileURLWithPath: "/R/liven"))
        XCTAssertFalse(member.contains("A little goes a long way"))
        let api = AnthropicAPI.castMemberSystem(reference: nil).compactMap { $0["text"] as? String }.joined(separator: "\n")
        XCTAssertFalse(api.contains("A little goes a long way"))
    }

    func testThePacingIsAsItWas() {
        XCTAssertEqual(ClaudeCode.pacing(words: "W", find: "F", check: "C", trace: "T"), pacingAsItWas(words: "W", find: "F", check: "C", trace: "T"))
    }
}
