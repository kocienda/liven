import LivenAppCore
import LivenKit
import XCTest

/// Make Breakdown for Script…: which scenes it refuses, when it asks how the video is shot, and the prepared prompt
/// in its two forms, the first proposal and proposing again.
final class BreakdownForScriptTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private let script = CastForScript.Script(text: "  One hundred hours. Forty shots.\n", source: .narration("talk.md"))

    private func example() throws -> (file: SceneFile, rows: [BreakdownList.Row], breakdown: Breakdown) {
        let scene = package.appendingPathComponent("Examples/breakdown.liven")
        let breakdown = try XCTUnwrap(try loadDrawing(scene: scene).breakdown)
        return (try SceneFile(contentsOf: scene), BreakdownList.rows(of: breakdown), breakdown)
    }

    /// A scene with sprites of its own and no shots is refused; an empty scene and a breakdown are not.
    func testASceneWithSpritesOfItsOwnIsRefused() throws {
        XCTAssertNil(BreakdownForScript.refusal(for: try SceneFile(text: "size = [1080, 1920]\n")))
        XCTAssertNil(BreakdownForScript.refusal(for: try example().file))
        let said = "This movie has sprites of its own. A breakdown holds every sprite in a shot: make the breakdown in a new movie."
        XCTAssertEqual(BreakdownForScript.refusal(for: try SceneFile(text: "[[shape]]\nkind = \"disc\"\n")), said)
        XCTAssertEqual(BreakdownForScript.refusal(for: try SceneFile(text: "[group.card]\nat = [10, 10]\n")), said)
    }

    /// The shoot is asked for only where the file does not say it.
    func testTheShootIsAskedWhereTheFileDoesNotSayIt() throws {
        let empty = try SceneFile(text: "size = [1080, 1920]\n")
        XCTAssertTrue(BreakdownForScript.needsShoot(empty))
        XCTAssertNil(BreakdownForScript.shoot(in: empty))
        let said = try SceneFile(text: "[breakdown]\nshoot = \"voice-over\"\n")
        XCTAssertFalse(BreakdownForScript.needsShoot(said))
        XCTAssertEqual(BreakdownForScript.shoot(in: said), .voiceOver)
    }

    /// The first proposal names the shoot, asks for the tables with each shot's kind, note and cue, says to draw
    /// nothing and to stop, and ends with the script.
    func testTheFirstProposalNamesTheShootDrawsNothingAndStops() {
        let told = BreakdownForScript.prompt(script: script, shoot: .camera)
        XCTAssertTrue(told.hasPrefix("Make the breakdown for a script."))
        XCTAssertTrue(told.contains("the movie's script, `talk.md`"))
        XCTAssertTrue(told.contains("Write `[breakdown]` with `shoot = \"camera\"` and one `[shot.<name>]` a shot in the script's order"))
        XCTAssertTrue(told.contains("each with its `kind`, a `note` saying what it shows and, after the first, a `cue`"))
        XCTAssertTrue(told.contains("Draw nothing: write no `[[shot.<name>.shape]]`"))
        XCTAssertTrue(told.contains("answer with one line a shot, its name, its kind and its note, and where there are scenes, one line a scene, its name and note, before its first shot's line, and stop."), told)
        XCTAssertTrue(told.hasSuffix("The script:\n\nOne hundred hours. Forty shots.\n\n" + Rungs.chain), "the script comes last, and the chain to the next rung after it")
        XCTAssertFalse(told.contains("own line"))
        // A voice-over has no camera, and the video's own line goes with the prompt where there is one.
        let voiced = BreakdownForScript.prompt(script: script, shoot: .voiceOver, about: " Mostly numbers. ")
        XCTAssertTrue(voiced.contains("`shoot = \"voice-over\"`"))
        XCTAssertTrue(voiced.contains("every shot is `full`"))
        XCTAssertTrue(voiced.contains("This video's own line, which comes before the house rules: Mostly numbers."))
    }

    /// A script with headings has each heading proposed as a scene opening on the first shot under it, and the
    /// answer lists the scenes with the shots; a script with none has its shots grouped into scenes past about twelve.
    /// Either way a scene is a table, never a comment in the movie file.
    func testTheScriptsHeadingsAreProposedAsScenes() {
        let headed = CastForScript.Script(text: "# The hook\nOne hundred hours.\n\n## The proof\nForty shots.\n", source: .narration("talk.md"))
        let told = BreakdownForScript.prompt(script: headed, shoot: .camera)
        XCTAssertTrue(told.contains("The script's headings open its scenes: write one `[scene.<name>]` a heading"), told)
        XCTAssertTrue(told.contains("with `from` the first shot under the heading and a `note` that is the heading's words"), told)
        XCTAssertTrue(told.contains("The headings, in order: “The hook”, “The proof”."), told)
        XCTAssertTrue(told.contains("answer with one line a scene, its name and note, before its first shot's line, and one line a shot"), told)
        XCTAssertTrue(told.contains("never write a section, a scene's name or a heading as a comment in the movie file."), told)
        let plain = BreakdownForScript.prompt(script: script, shoot: .camera)
        XCTAssertTrue(plain.contains("The script has no headings. Where it breaks into more than about 12 shots, group the shots into scenes"), plain)
        XCTAssertTrue(plain.contains("With 12 shots or fewer, write no scene."), plain)
        XCTAssertTrue(plain.contains("never write a section, a scene's name or a heading as a comment in the movie file."), plain)
        XCTAssertTrue(plain.contains("and where there are scenes, one line a scene"), plain)
    }

    /// Proposing again for a breakdown with no scenes over a script with no headings asks for scenes once it has more
    /// than twelve shots, and not before.
    func testManyShotsWithNoHeadingsAreGroupedIntoScenes() throws {
        let (_, rows, breakdown) = try example()
        let few = BreakdownForScript.prompt(script: script, shoot: breakdown.shoot, rows: rows)
        XCTAssertFalse(few.contains("[scene."), few)
        let many = Array((rows + rows + rows).enumerated().map { index, row in var row = row; row.number = index + 1; return row })
        let told = BreakdownForScript.prompt(script: script, shoot: breakdown.shoot, rows: many)
        XCTAssertTrue(told.contains("The movie has no scenes and the script no headings, and its 18 shots want grouping: group the shots into scenes"), told)
        XCTAssertTrue(told.contains("answer with one line a scene, its name and note, before its first shot's line, and one line a shot"), told)
    }

    /// Proposing again lists the breakdown's scenes with their shots and keeps them.
    func testProposingAgainListsTheScenesAndKeepsThem() throws {
        let (_, rows, breakdown) = try example()
        let told = BreakdownForScript.prompt(script: script, shoot: breakdown.shoot, rows: rows, scenes: BreakdownList.scenes(of: breakdown))
        XCTAssertTrue(told.contains("Its scenes, each running from its `from` shot to the shot before the next scene's:\n\n- `opening`, shots 1–2: The title, then hello\n- `story`, shots 3–4: The numbers and a thought\n- `wrap`, shots 5–6: Back to camera and the end card"), told)
        XCTAssertTrue(told.contains("Keep every scene as it stands, its name and note unchanged; where the shot a scene opens on is replaced, set its `from` to the shot that opens it now."), told)
        XCTAssertTrue(told.contains("answer with one line a scene"), told)
    }

    /// Proposing again lists every shot as it stands and says to keep them.
    func testProposingAgainListsEveryShotAndKeepsThem() throws {
        let (_, rows, breakdown) = try example()
        let told = BreakdownForScript.prompt(script: script, shoot: breakdown.shoot, rows: rows)
        XCTAssertTrue(told.hasPrefix("Make the breakdown for a script again."))
        for row in rows { XCTAssertTrue(told.contains("\(row.number). `\(row.name)` (\(row.kind.rawValue))"), row.name) }
        XCTAssertTrue(told.contains("Keep every shot as it stands, its name, kind, note and cue unchanged"))
        XCTAssertFalse(told.contains("Propose again for"))
        XCTAssertTrue(told.contains("Draw nothing"))
        XCTAssertTrue(told.hasSuffix("The script:\n\nOne hundred hours. Forty shots.\n\n" + Rungs.chain), "the script comes last, and the chain to the next rung after it")
    }

    /// With shots selected the prompt asks for their stretch alone, naming only those, in the shots' order.
    func testWithShotsSelectedOnlyTheirStretchIsProposedAgain() throws {
        let (_, rows, breakdown) = try example()
        let told = BreakdownForScript.prompt(script: script, shoot: breakdown.shoot, rows: rows, selected: ["quiet", "numbers", "gone"])
        XCTAssertTrue(told.contains("Propose again for the shots `numbers`, `quiet` alone"))
        XCTAssertTrue(told.contains("Keep a shot's name where the shot survives"))
        XCTAssertTrue(told.contains("keep every other shot as it stands"))
        XCTAssertFalse(told.contains("Keep every shot as it stands"))
        let one = BreakdownForScript.prompt(script: script, shoot: breakdown.shoot, rows: rows, selected: ["hello"])
        XCTAssertTrue(one.contains("Propose again for the shot `hello` alone: break the stretch of the script it covers down anew"))
    }

    /// The cast's prompt carries the shots' notes after the script, one line a shot that has one, and is as it was
    /// where there are no shots.
    func testTheCastPromptReadsTheShotsNotes() throws {
        let (_, rows, _) = try example()
        let plain = CastForScript.prompt(script)
        XCTAssertEqual(CastForScript.prompt(script, shots: []), plain)
        XCTAssertFalse(plain.contains("The shots' notes"))
        let noted = rows.filter { !$0.note.isEmpty }
        XCTAssertFalse(noted.isEmpty)
        let told = CastForScript.prompt(script, shots: rows)
        let chained = "\n\n" + Rungs.chain
        XCTAssertTrue(plain.hasSuffix(chained))
        XCTAssertTrue(told.hasPrefix(String(plain.dropLast(chained.count)) + "\n\nThe shots' notes:\n\n"), "the notes follow the script")
        XCTAssertTrue(told.hasSuffix(chained), "and the chain to the next rung follows the notes")
        XCTAssertTrue(told.contains("List what the notes name as you list what the script names."))
        for row in noted { XCTAssertTrue(told.contains("- `\(row.name)` (\(row.kind.rawValue)): \(row.note)"), row.name) }
        XCTAssertEqual(told.components(separatedBy: "\n- `").count - 1, noted.count)
        // Shots with no note add nothing.
        var bare = rows
        for index in bare.indices { bare[index].note = "" }
        XCTAssertEqual(CastForScript.prompt(script, shots: bare), plain)
    }
}
