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
                                              breakdown: drawing.breakdown, words: words, map: TakeMap(drawing.breakdown), cast: cast,
                                              storyboard: drawing.storyboard)
    }

    /// What a prompt carries over a script with no narration and no breakdown, so no span is said.
    func unspoken(_ prompt: String, script: String) throws -> [String] {
        try ScriptMentions.definitions(in: prompt, script: script, scriptName: nil, breakdown: nil, words: nil, map: TakeMap(nil))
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

    /// A scene carries its name, note and stretch, then each of its shots as the shot's own mention does.
    func testASceneCarriesItsShots() throws {
        let scene = try XCTUnwrap(try definitions("tighten #story").first)
        let numbers = try XCTUnwrap(try definitions("#numbers").first), quiet = try XCTUnwrap(try definitions("#quiet").first)
        XCTAssertTrue(scene.hasPrefix("The scene `story`: The numbers and a thought. It runs over shots 3–4 of the video, from "), scene)
        XCTAssertTrue(scene.hasSuffix(":\n" + numbers + "\n" + quiet), scene)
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
                       ["`#script:3` names lines past the script's last, line 2", "`#nowhere` names no member of the cast and no shot or scene of the breakdown"])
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
        XCTAssertEqual(try problems("#nothing", cast: cast), ["`#nothing` names no member of the cast and no shot or scene of the breakdown"])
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
        XCTAssertTrue(completion.knows("story"))
        XCTAssertEqual(completion.items().map(\.name), ["script", "opening", "story", "wrap", "open", "hello", "numbers", "quiet", "back", "close"])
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
        // Mention Selection writes the kept form, which names the same words after an edit.
        XCTAssertEqual(ScriptMentions.mention(of: NSRange(location: 2, length: 3), in: lines), "#\u{27E8}script:2-3:b%0Ac\u{27E9}")
        XCTAssertEqual(ScriptMentions.mention(of: NSRange(location: 0, length: 1), in: lines), "#\u{27E8}script:1:a\u{27E9}")
    }

    /// A heading's slug is markdown's anchor; a second of one slug is `-2`, and an empty slug or one that reads as lines
    /// names no section.
    func testSlugsAndSections() {
        XCTAssertEqual(ScriptMentions.slug("The Numbers, again!"), "the-numbers-again")
        XCTAssertEqual(ScriptMentions.slug("  !! "), "")
        let script = "# Lede\nx\n# Lede\ny\n# 12\n# !!\n## The end"
        XCTAssertEqual(ScriptMentions.sections(of: script).map(\.slug), ["lede", "lede-2", "the-end"])
    }

    /// A section carries its heading, its lines and the lines themselves; an unknown one is refused.
    func testASectionCarriesItsLines() throws {
        let text = "# Lede\nFirst line here.\n# Close\nLast line here."
        XCTAssertEqual(try unspoken("tighten #script:lede.", script: text),
                       ["The section \"Lede\" of the script, lines 1–2:\n1: # Lede\n2: First line here."])
        XCTAssertEqual(try problems("#script:middle", script: text), ["`#script:middle` names no heading of the script"])
    }

    /// A quote never closes on a `#` that opens a mention of its own.
    func testAQuoteDoesNotRunIntoTheNextMention() throws {
        XCTAssertEqual(ScriptMentions.mentions(in: "#script:lede, as in #open"), [.section("lede"), .shot("open")])
        XCTAssertEqual(ScriptMentions.mentions(in: "#script:lede# now"), [.quote("lede")])
        let kept = ScriptMentions.KeptLines(hint: 1...1, text: "a")
        XCTAssertEqual(ScriptMentions.mentions(in: "#script:x \(kept.written)"), [.section("x"), .kept(kept)])
    }

    /// Kept lines are found by their words after lines move above them, through a reflow, and not once a word changes.
    func testKeptLinesAreFoundByTheirWords() throws {
        let before = "Alpha one.\nBeta two.\nGamma three."
        let kept = try XCTUnwrap(ScriptMentions.KeptLines.make(lines: 2...3, in: before))
        XCTAssertEqual(ScriptMentions.KeptLines.read(kept.written), kept)
        XCTAssertEqual(ScriptMentions.KeptLines.read(String(kept.written.dropFirst())), kept)
        XCTAssertNil(ScriptMentions.KeptLines.read("#\u{27E8}script:x:a\u{27E9}"))
        XCTAssertEqual(kept.locate(in: before), 2...3)
        XCTAssertEqual(kept.locate(in: "New.\n" + before), 3...4)
        XCTAssertEqual(kept.locate(in: "Beta two.\nGamma three."), 1...2)
        XCTAssertEqual(kept.locate(in: "Alpha one.\nBeta\nTWO! Gamma three."), 2...3)
        XCTAssertNil(kept.locate(in: "Alpha one.\nBeta four.\nGamma three."))
        // Of two runs that say the words, the one nearest where it was made.
        let refrain = "Refrain here.\nx y.\nRefrain here."
        XCTAssertEqual(try XCTUnwrap(ScriptMentions.KeptLines.make(lines: 3...3, in: refrain)).locate(in: refrain), 3...3)
        XCTAssertEqual(try XCTUnwrap(ScriptMentions.KeptLines.make(lines: 1...1, in: refrain)).locate(in: refrain), 1...1)
        // A blank line beside the run is the kept text's only where it kept one.
        let blank = "One.\n\nTwo."
        XCTAssertEqual(try XCTUnwrap(ScriptMentions.KeptLines.make(lines: 1...1, in: blank)).locate(in: blank), 1...1)
        XCTAssertEqual(try XCTUnwrap(ScriptMentions.KeptLines.make(lines: 1...2, in: blank)).locate(in: blank), 1...2)
        XCTAssertEqual(try XCTUnwrap(ScriptMentions.KeptLines.make(lines: 2...3, in: blank)).locate(in: blank), 2...3)
        XCTAssertEqual(try XCTUnwrap(ScriptMentions.KeptLines.make(lines: 2...2, in: blank)).locate(in: "x\n" + blank), 3...3)
    }

    /// Kept lines carry the lines they name now, the model reads their title, and words gone refuse the prompt.
    func testKeptLinesCarryTheirLinesNowAndRefuseWhenGone() throws {
        let before = "Alpha one.\nBeta two.\nGamma three."
        let after = "New.\n" + before
        let kept = try XCTUnwrap(ScriptMentions.KeptLines.make(lines: 2...3, in: before))
        XCTAssertEqual(try unspoken("see \(kept.written) now", script: after),
                       ["Lines 3–4 of the script:\n3: Beta two.\n4: Gamma three."])
        XCTAssertEqual(ScriptMentions.plain("see \(kept.written) now", script: after), "see #script:3-4 now")
        XCTAssertEqual(kept.title(in: nil), "#script:2-3")
        let gone = ScriptMentions.KeptLines(hint: 1...2, text: "Gone words one two\nthree four five six")
        XCTAssertEqual(try problems(gone.written, script: before),
                       ["`#script:1-2` names lines whose words are no longer in the script: \"Gone words one two three …\""])
    }

    /// A run is every shot between its ends in the video's order, written either way.
    func testARunCarriesEveryShotBetweenItsEnds() throws {
        let forward = try definitions("#open..numbers")
        XCTAssertEqual(forward, try definitions("#numbers..open"))
        XCTAssertEqual(forward.count, 1)
        let run = try XCTUnwrap(forward.first)
        XCTAssertTrue(run.hasPrefix("Shots 1–3 of the video, `open` to `numbers`, from 0.00 s to "), run)
        let lines = run.split(separator: "\n")
        XCTAssertEqual(lines.count, 4)
        XCTAssertTrue(lines[1].hasPrefix("Shot 1, `open`"), String(lines[1]))
        XCTAssertTrue(lines[3].hasPrefix("Shot 3, `numbers`"), String(lines[3]))
        XCTAssertEqual(try definitions("#hello..hello"), try definitions("#hello"))
    }

    /// A shot's words, note and markers each alone, an empty part said rather than refused.
    func testAShotsPartsCarryThatPartAlone() throws {
        XCTAssertEqual(try definitions("#open:note"), ["The note of shot 1, `open`: The title over a held beat"])
        XCTAssertEqual(try definitions("#open:words"), ["No words are spoken in shot 1, `open`."])
        let words = try XCTUnwrap(try definitions("#numbers:words").first)
        XCTAssertTrue(words.hasPrefix("The words of shot 3, `numbers`, spoken from 13.90 s to "), words)
        let markers = try XCTUnwrap(try definitions("#numbers:markers").first)
        XCTAssertTrue(markers.hasPrefix("The markers of shot 3, `numbers`, in its own time: `"), markers)
        XCTAssertEqual(try definitions("#hello:markers"), ["Shot 2, `hello`, has no markers."])
        XCTAssertEqual(try problems("#open:colors and #open..nowhere"),
                       ["`#open:colors` names no part of shot `open`: write `:words`, `:note` or `:markers`",
                        "`#open..nowhere` names no shot `nowhere`"])
    }

    /// The shots whose boards go with a prompt: each named whole, in order, once.
    func testThePicturedShotsAreThoseNamedWhole() throws {
        let breakdown = try loadDrawing(scene: examples.appendingPathComponent("breakdown.liven")).breakdown
        XCTAssertEqual(ScriptMentions.pictured(in: "#numbers then #open..hello, #numbers:words and #hello", breakdown: breakdown),
                       ["numbers", "open", "hello"])
        XCTAssertEqual(ScriptMentions.pictured(in: "#close..open #nowhere", breakdown: breakdown).count, ScriptMentions.pictureLimit)
        XCTAssertEqual(ScriptMentions.pictured(in: "#open", breakdown: nil), [])
        // A scene pictures each of its shots.
        XCTAssertEqual(ScriptMentions.pictured(in: "#story and #close", breakdown: breakdown), ["numbers", "quiet", "close"])
    }

    /// Where a click on each kind of mention goes, as the script and the shots stand, and what is said where what it
    /// named is gone.
    func testEachMentionsTargetAsTheScriptAndShotsStand() throws {
        let breakdown = try loadDrawing(scene: examples.appendingPathComponent("breakdown.liven")).breakdown
        let script = "# Lede\nFirst line here.\nSecond line here.\n# Close\nLast words of all."
        let cast = CastList([CastList.Entry(name: "lamp", kind: .castMember, part: .scene),
                             CastList.Entry(name: "hello", kind: .castMember, part: .scene)])
        func target(_ written: String, script given: String? = script) -> ScriptMentions.Target? {
            ScriptMentions.target(of: written, script: given, breakdown: breakdown, cast: cast)
        }
        XCTAssertEqual(target("#script"), .script)
        XCTAssertEqual(target("#script:2-3"), .lines(2...3))
        XCTAssertEqual(target("#script:9"), .gone("Those lines are not in the script."))
        XCTAssertEqual(target("#script:lede"), .lines(1...3))
        XCTAssertEqual(target("#script:close"), .lines(4...5))
        XCTAssertEqual(target("#script:middle"), .gone("That section is no longer in the script."))
        XCTAssertEqual(target("#script:second line#"), .lines(3...3))
        XCTAssertEqual(target("#script:line here#"), .gone("Those words are said more than once in the script."))
        XCTAssertEqual(target("#script:nowhere at all#"), .gone("Those words are not said in the script."))
        // Kept lines go where their words are now, and are gone once the words are.
        let kept = try XCTUnwrap(ScriptMentions.KeptLines.make(lines: 2...3, in: script))
        XCTAssertEqual(target(kept.written, script: "New first line.\n" + script), .lines(3...4))
        XCTAssertEqual(target(kept.written, script: "Nothing of them."), .gone("These lines are no longer in the script."))
        XCTAssertEqual(target("#script", script: nil), .gone("The movie's narration names no script."))
        // Shots, runs in the video's order, and parts; a shot's name before a member's of the same.
        XCTAssertEqual(target("#numbers"), .shots(["numbers"]))
        XCTAssertEqual(target("#numbers..open"), .shots(["open", "hello", "numbers"]))
        XCTAssertEqual(target("#numbers:words"), .shots(["numbers"]))
        XCTAssertEqual(target("#hello"), .shots(["hello"]))
        XCTAssertEqual(target("#wrap"), .shots(["back", "close"]))
        XCTAssertEqual(target("#nowhere"), .gone("There is no shot `nowhere` in the breakdown."))
        XCTAssertEqual(target("#open..nowhere"), .gone("Those shots are no longer in the breakdown."))
        // The cast.
        XCTAssertEqual(target("#lamp"), .member("lamp"))
        XCTAssertEqual(target("#cast:hello"), .member("hello"))
        XCTAssertEqual(target("#cast:ghost"), .gone("There is no `ghost` in the cast."))
        XCTAssertNil(ScriptMentions.target(of: "#nowhere", script: nil, breakdown: nil, cast: cast), "no shots: nothing to go to")
    }
}
