import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// `#` in the prompt: what each mention of the script and its shots carries, and the mentions that name nothing,
/// which stop the prompt before it is sent.
final class ScriptMentionsTests: XCTestCase {
    let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Examples")

    var script: String { get throws { try String(contentsOf: examples.appendingPathComponent("breakdown.txt"), encoding: .utf8) } }

    func definitions(_ prompt: String, script given: String? = nil, cast: CastList = CastList()) throws -> [String] {
        let drawing = try loadDrawing(scene: examples.appendingPathComponent("breakdown.liven"))
        let words = Transcribing.present(at: examples.appendingPathComponent("breakdown.words.json"))
        return try ScriptMentions.definitions(in: prompt, script: try given ?? script, scriptName: "breakdown.txt",
                                              breakdown: drawing.breakdown, words: words, map: TakeMap(drawing.breakdown), cast: cast)
    }

    func problems(_ prompt: String, script given: String? = nil, cast: CastList = CastList()) throws -> [String] {
        do {
            _ = try definitions(prompt, script: given, cast: cast)
            return []
        } catch let found as ScriptMentions.Problems {
            return found.problems.map(\.description)
        }
    }

    func testScriptCarriesTheWholeText() throws {
        let said = try definitions("tighten #script please")
        XCTAssertEqual(said, ["The script, `breakdown.txt`, whole, comments and all:\n```\n\(try script)\n```"])
    }

    func testAShotCarriesItsNumberKindNoteSpanAndWords() throws {
        let said = try definitions("make #numbers busier")
        XCTAssertEqual(said.count, 1)
        let line = try XCTUnwrap(said.first)
        XCTAssertTrue(line.hasPrefix("Shot 3, `numbers` (split): The three numbers beside the speaker"), line)
        XCTAssertTrue(line.contains(" From 13.90 s to 24.35 s of the video."), line)
        XCTAssertTrue(line.contains("Its words: \"three numbers tell the story:"), line)
    }

    func testLinesCarryEachLineAfterItsNumber() throws {
        let text = "First line here.\nSecond line here.\nThird line here."
        XCTAssertEqual(try definitions("see #script:2", script: text), ["Line 2 of the script:\n2: Second line here."])
        XCTAssertEqual(try definitions("see #script:1-3", script: text),
                       ["Lines 1–3 of the script:\n1: First line here.\n2: Second line here.\n3: Third line here."])
    }

    func testAQuotedStretchCarriesItsLinesAndSpan() throws {
        let said = try definitions("put a card on #script:a hundred words, forty seconds# now")
        XCTAssertEqual(said.count, 1)
        let line = try XCTUnwrap(said.first)
        XCTAssertTrue(line.hasPrefix("The stretch \"a hundred words, forty seconds\" of the script, on line 1, spoken from "), line)
        XCTAssertTrue(line.contains(" of the video:\n1: Every video starts"), line)
    }

    func testAStretchSaidTwiceOrNotAtAllIsRefused() throws {
        let text = "The cat sat.\nThe cat ran."
        XCTAssertEqual(try problems("#script:the cat#", script: text),
                       ["`#script:the cat#` is said 2 times in the script, on line 1, line 2: quote more of it"])
        XCTAssertEqual(try problems("#script:a purple horse#"),
                       ["`#script:a purple horse#` is not said in the script, as whole words in order"])
    }

    func testALinePastTheEndAndAnUnknownShotAreRefusedTogether() throws {
        // The script ends in a line break, so the ruler counts an empty second line.
        XCTAssertEqual(try problems("#script:3 and #nowhere"),
                       ["`#script:3` names lines past the script's last, line 2", "`#nowhere` names no member of the cast and no shot of the breakdown"])
    }

    func testAHexColorIsNoMentionUnlessAShotHasItsName() throws {
        // A color in a prompt is the prompt's own text, not a shot that is missing.
        XCTAssertEqual(try problems("make the ground #ff8800 and the title #FFF"), [])
        XCTAssertEqual(try definitions("make the ground #ff8800"), [])
        // A name that is no color is still refused.
        XCTAssertEqual(try problems("make #nowhere busier").count, 1)
    }

    func testTwoMentionsOfOneThingAreCarriedOnce() throws {
        XCTAssertEqual(try definitions("#hello then #hello, and #script:1 and #script:1-1").count, 2)
        XCTAssertEqual(try definitions("#script:A hundred words# and #script:a  hundred, words#").count, 1)
    }

    func testAHeadingIsNoMentionAndNoScriptMeansNoMentions() throws {
        XCTAssertEqual(try definitions("# A heading\n## Another"), [])
        XCTAssertEqual(try ScriptMentions.definitions(in: "#anything", script: nil, scriptName: nil, breakdown: nil, words: nil, map: TakeMap(nil)), [])
    }

    /// A member's name may hold a `.`, and a trailing one is the sentence's.
    func testAMentionHoldsAFullStopButNotATrailingOne() {
        XCTAssertEqual(ScriptMentions.mentions(in: "#lamp.png"), [.shot("lamp.png")])
        XCTAssertEqual(ScriptMentions.mentions(in: "see #intro."), [.shot("intro")])
        XCTAssertEqual(ScriptMentions.mentions(in: "#cast:hello please"), [.cast("hello")])
    }

    /// A `#name` is the shot of that name, else the cast's member, else a color, else a problem.
    func testAMentionThatNamesAMemberIsLeftToTheCast() throws {
        let cast = CastList([
            CastList.Entry(name: "lamp", kind: .castMember, part: .scene),
            CastList.Entry(name: "hello", kind: .castMember, part: .scene),
            CastList.Entry(name: "fade", kind: .castMember, part: .shared),
        ])
        XCTAssertEqual(try definitions("put #lamp here", cast: cast), [], "the member, which the cast's lines carry")
        let shot = try definitions("#hello", cast: cast)
        XCTAssertEqual(shot.count, 1)
        XCTAssertTrue(shot[0].hasPrefix("Shot 2, `hello`"), shot[0])
        XCTAssertEqual(try definitions("#cast:hello", cast: cast), [], "the member, written so")
        XCTAssertEqual(try problems("#cast:ghost", cast: cast), ["`#cast:ghost` names no member of the cast"])
        XCTAssertEqual(try problems("#nothing", cast: cast), ["`#nothing` names no member of the cast and no shot of the breakdown"])
        XCTAssertEqual(try problems("#fff and #fade", cast: cast), [], "a color is left as written, and a member that looks like one is the member")
        // A script and no breakdown: only the cast is missing.
        XCTAssertThrowsError(try ScriptMentions.definitions(in: "#nothing", script: "one", scriptName: nil, breakdown: nil, words: nil,
                                                             map: TakeMap(nil), cast: cast)) { error in
            XCTAssertEqual((error as? ScriptMentions.Problems)?.problems.map(\.description), ["`#nothing` names no member of the cast"])
        }
        // Neither: `#` names the cast alone, and nothing is refused.
        XCTAssertEqual(try ScriptMentions.definitions(in: "#nothing", script: nil, scriptName: nil, breakdown: nil, words: nil,
                                                      map: TakeMap(nil), cast: cast), [])
    }

    /// The provider knows the script, its lines within range and the shots, and draws a quoted stretch as a chip.
    func testTheProviderKnowsTheScriptItsLinesAndTheShots() throws {
        let drawing = try loadDrawing(scene: examples.appendingPathComponent("breakdown.liven"))
        let completion = ScriptCompletion(scene: nil, script: "one\ntwo\nthree", breakdown: drawing.breakdown)
        XCTAssertTrue(completion.knows("script"))
        XCTAssertTrue(completion.knows("script:3"))
        XCTAssertTrue(completion.knows("script:1-3"))
        XCTAssertFalse(completion.knows("script:4"))
        XCTAssertFalse(completion.knows("script:3-1"))
        XCTAssertTrue(completion.knows("hello"))
        XCTAssertFalse(completion.knows("nowhere"))
        XCTAssertEqual(completion.items().map(\.name), ["script", "open", "hello", "numbers", "quiet", "back", "close"])
        let text = "see #script:two words# and #hello"
        XCTAssertEqual(completion.chipRanges(in: text), [NSRange(location: 4, length: 18), NSRange(location: 27, length: 6)])
    }

    /// The Script's selection goes as its lines and text, with its span, and Mention Selection writes its lines.
    func testTheSelectionGoesAsItsLinesTextAndSpan() throws {
        let text = try script
        let drawing = try loadDrawing(scene: examples.appendingPathComponent("breakdown.liven"))
        let words = Transcribing.present(at: examples.appendingPathComponent("breakdown.words.json"))
        let place = ScriptPlace(places: Narration.scriptPlaces(script: text), words: words, breakdown: drawing.breakdown)
        let range = (text as NSString).range(of: "forty seconds")
        let said = try XCTUnwrap(ScriptMentions.selected(range, in: text, place: place, words: words, map: TakeMap(drawing.breakdown)))
        XCTAssertTrue(said.hasPrefix("Selected in the script: line 1, \"forty seconds\", spoken from "), said)
        XCTAssertTrue(said.hasSuffix("\"This\" or \"here\" in the request may mean it."), said)
        XCTAssertNil(ScriptMentions.selected(NSRange(location: 3, length: 0), in: text, place: place, words: words, map: TakeMap(nil)))
        let lines = "a\nb\nc"
        XCTAssertEqual(ScriptMentions.mention(of: NSRange(location: 2, length: 3), in: lines), "#script:2-3")
        XCTAssertEqual(ScriptMentions.mention(of: NSRange(location: 0, length: 1), in: lines), "#script:1")
    }
}
