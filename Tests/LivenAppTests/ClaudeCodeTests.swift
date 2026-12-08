import Underling
import LivenKit
import LivenAppCore
import XCTest

/// The Claude Code connection's plain logic: finding `claude`, the environment and arguments it runs with, its login
/// state, and its stream-json read back into a turn of Underling blocks with its tokens, and a closing message. The stream
/// and the login state are recorded from Claude Code 2.1.325; nothing here runs `claude`.
final class ClaudeCodeTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/claude")
    let home = URL(fileURLWithPath: "/Users/someone", isDirectory: true)

    func testClaudeIsTheNamedOneThenTheFirstOnThePathThenTheInstallersPlace() {
        let installed: Set<String> = ["/opt/tools/claude", "/usr/local/bin/claude", "/Users/someone/.local/bin/claude"]
        let runs = { (path: String) in installed.contains(path) }
        XCTAssertEqual(ClaudeCode.find(named: "/opt/tools/claude", path: "/usr/local/bin", home: home, isExecutable: runs)?.path, "/opt/tools/claude")
        XCTAssertEqual(ClaudeCode.find(named: nil, path: "/usr/bin:/usr/local/bin", home: home, isExecutable: runs)?.path, "/usr/local/bin/claude")
        // An app opened from the Finder has the short system PATH, which has no claude on it.
        XCTAssertEqual(ClaudeCode.find(named: nil, path: "/usr/bin:/bin", home: home, isExecutable: runs)?.path, "/Users/someone/.local/bin/claude")
        // A named path that does not run is passed over, not used.
        XCTAssertEqual(ClaudeCode.find(named: "/nowhere/claude", path: "/usr/local/bin", home: home, isExecutable: runs)?.path, "/usr/local/bin/claude")
        XCTAssertNil(ClaudeCode.find(named: nil, path: "/usr/bin", home: home, isExecutable: { _ in false }))
    }

    func testTheAnthropicAuthVariablesAreTakenOutOfItsEnvironment() {
        let environment = ["PATH": "/usr/bin", "HOME": "/Users/someone", "ANTHROPIC_API_KEY": "k", "ANTHROPIC_AUTH_TOKEN": "t", "CLAUDE_CODE_OAUTH_TOKEN": "o"]
        XCTAssertEqual(ClaudeCode.environment(environment), ["PATH": "/usr/bin", "HOME": "/Users/someone"])
    }

    /// A movie's run is offered the question tool, never allowed it outright, so each use asks over the control
    /// channel; a run that does not ask for it is not offered it.
    func testTheQuestionToolIsOfferedAndNeverAllowedOutright() throws {
        func list(_ arguments: [String], _ flag: String) throws -> [String] {
            let index = try XCTUnwrap(arguments.firstIndex(of: flag))
            return arguments[index + 1].components(separatedBy: ",")
        }
        let asking = ClaudeCode.arguments(session: UUID(), resuming: false, systemPrompt: "S", checker: nil, questions: true)
        XCTAssertTrue(try list(asking, "--tools").contains("AskUserQuestion"))
        XCTAssertFalse(try list(asking, "--allowedTools").contains("AskUserQuestion"))
        let plain = ClaudeCode.arguments(session: UUID(), resuming: false, systemPrompt: "S", checker: nil)
        XCTAssertFalse(try list(plain, "--tools").contains("AskUserQuestion"))
        XCTAssertFalse(try list(plain, "--allowedTools").contains("AskUserQuestion"))
    }

    func testThePromptsArgumentsStartTheSessionThenResumeIt() throws {
        let session = try XCTUnwrap(UUID(uuidString: "8F6DDE47-20E5-4BB6-BC62-05D36B72ADE4"))
        let first = ClaudeCode.arguments(session: session, resuming: false, systemPrompt: "S", checker: nil,
                                         room: URL(fileURLWithPath: "/Users/someone/Desktop"))
        XCTAssertEqual(first, [
            "-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose", "--include-partial-messages",
            "--permission-prompt-tool", "stdio", "--strict-mcp-config",
            // The thinking streamed as it goes, so a long think shows what it is doing.
            "--thinking-display", "summarized",
            // A run starts blank: no settings files, so no CLAUDE.md, hooks or rules of the user's or a project's, and
            // no memory; the scene's folder is added beside Liven's own working folder.
            "--setting-sources", "", "--settings", "{\"autoMemoryEnabled\":false}",
            "--add-dir", "/Users/someone/Desktop",
            "--tools", "Read,Edit,Write", "--allowedTools", "Read,Edit,Write",
            "--append-system-prompt", "S", "--session-id", "8f6dde47-20e5-4bb6-bc62-05d36b72ade4",
            "--permission-mode", "auto",
        ])
        let later = ClaudeCode.arguments(session: session, resuming: true, systemPrompt: "S", ai: AISettings(model: "opus", mode: .manual),
                                         checker: URL(fileURLWithPath: "/Applications/Liven.app/Contents/Resources/liven"))
        XCTAssertEqual(Array(later.suffix(6)), ["--resume", "8f6dde47-20e5-4bb6-bc62-05d36b72ade4", "--model", "opus", "--permission-mode", "manual"])
        XCTAssertEqual(later[later.firstIndex(of: "--tools")! + 1], "Read,Edit,Write,Bash")
        let liven = "/Applications/Liven.app/Contents/Resources/liven"
        XCTAssertEqual(later[later.firstIndex(of: "--allowedTools")! + 1], "Read,Edit,Write,Bash(\(liven) check *),Bash(\(liven) still *),Bash(\(liven) sheet *),Bash(\(liven) shapes),Bash(\(liven) bingo),Bash(\(liven) bingo *),Bash(\(liven) trace *),Bash(\(liven) moves),Bash(\(liven) moves *),Bash(\(liven) behaviors),Bash(\(liven) behaviors *),Bash(\(liven) curves),Bash(\(liven) materials),Bash(\(liven) materials *),Bash(\(liven) fonts),Bash(\(liven) fonts *),Bash(\(liven) style),Bash(\(liven) style *),Bash(\(liven) words *),Bash(\(liven) shots *)")
        // Another scene's session, copied by Save As…, is forked into this one's rather than resumed in place.
        let other = try XCTUnwrap(UUID(uuidString: "00000000-0000-4000-8000-000000000000"))
        let forked = ClaudeCode.arguments(session: session, resuming: false, forking: other, systemPrompt: "S", checker: nil)
        XCTAssertEqual(Array(forked.suffix(7).prefix(5)), ["--resume", "00000000-0000-4000-8000-000000000000", "--fork-session",
                                                 "--session-id", "8f6dde47-20e5-4bb6-bc62-05d36b72ade4"])
    }

    func testAConversationGoingOnAfterSaveAsIsKeptOffTheSceneItLeft() {
        let session = UUID(), scene = URL(fileURLWithPath: "/s/copy.liven"), left = URL(fileURLWithPath: "/s/hello.liven")
        XCTAssertFalse(ClaudeCode.arguments(session: session, resuming: true, systemPrompt: "S", checker: nil).contains("--disallowedTools"))
        let run = ClaudeCode.arguments(session: session, resuming: true, systemPrompt: "S", checker: nil, former: [left])
        // Refused outright, over the allow rules: the left file is never edited or written, however much of the
        // conversation names it.
        XCTAssertEqual(run[run.firstIndex(of: "--disallowedTools")! + 1], "Edit(//s/hello.liven)")
        let prompt = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil, former: [left])
        XCTAssertTrue(prompt.contains("The movie is now `/s/copy.liven`, and only that file. The file `/s/hello.liven`"))
        XCTAssertTrue(prompt.contains("never read, change, check or draw it again"))
        XCTAssertFalse(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil).contains("new name"))
        // Every prompt names the file too, since the conversation before the move names only the left one.
        XCTAssertEqual(ClaudeCode.moved(to: scene, from: [left]), "This window's movie is `/s/copy.liven`: read, change and check that file. "
            + "`/s/hello.liven` is the file it was saved from with Save As…; every write to it is refused, so do any work that names it on `/s/copy.liven`.")
        XCTAssertNil(ClaudeCode.moved(to: scene, from: []))
    }

    /// A run with a shell changes files with Edit and Write alone: the interpreters and stream editors are refused
    /// outright, over any permission mode, and the run is told so. A run with no shell has neither.
    func testARunWithAShellNeverEditsThroughIt() throws {
        let session = UUID(), scene = URL(fileURLWithPath: "/s/hello.liven"), liven = URL(fileURLWithPath: "/R/liven")
        let run = ClaudeCode.arguments(session: session, resuming: true, systemPrompt: "S", checker: liven)
        let denied = run[try XCTUnwrap(run.firstIndex(of: "--disallowedTools")) + 1].components(separatedBy: ",")
        for editor in ["python3", "python", "perl", "sed", "node"] {
            XCTAssertTrue(denied.contains("Bash(\(editor))") && denied.contains("Bash(\(editor) *)"), editor)
        }
        // With a scene left behind, both are refused in the one list.
        let left = ClaudeCode.arguments(session: session, resuming: true, systemPrompt: "S", checker: liven, former: [scene])
        XCTAssertEqual(left.filter { $0 == "--disallowedTools" }.count, 1)
        XCTAssertTrue(left[left.firstIndex(of: "--disallowedTools")! + 1].hasPrefix("Edit(//s/hello.liven),Bash(python)"))
        XCTAssertTrue(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: liven).contains(ClaudeCode.editing))
        XCTAssertFalse(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil).contains(ClaudeCode.editing))
    }

    func testTheSystemPromptNamesTheSceneAndWhatTheAppCarries() {
        let scene = URL(fileURLWithPath: "/tmp/s/hello.toml")
        let bare = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil)
        XCTAssertTrue(bare.contains("`/tmp/s/hello.toml`"))
        XCTAssertFalse(bare.contains("check"))
        let full = ClaudeCode.systemPrompt(scene: scene, reference: URL(fileURLWithPath: "/R/liven.md"), checker: URL(fileURLWithPath: "/R/liven"))
        XCTAssertTrue(full.contains("`/R/liven.md`"))
        XCTAssertTrue(full.contains("`/R/liven check /tmp/s/hello.toml`"))
        XCTAssertFalse(full.contains("liven still"))
    }

    /// With the reference's text, the run holds the part on writing a scene, the kinds of shape, the curves and the
    /// moves, and is told not to go and read them; the app's own pages are left in the file, which it is pointed at.
    func testTheSystemPromptHoldsTheReferenceForWritingAScene() throws {
        let scene = URL(fileURLWithPath: "/tmp/s/hello.toml")
        let text = "# Liven\n\nthe command's page\n\n## The three layers\n\na scene says\n\n## The app\n\nthe window\n"
        XCTAssertEqual(Reference.writing(text), "## The three layers\n\na scene says")
        XCTAssertEqual(Reference.writing("no headings"), "no headings")
        let prompt = ClaudeCode.systemPrompt(scene: scene, reference: URL(fileURLWithPath: "/R/liven.md"), checker: URL(fileURLWithPath: "/R/liven"), text: text)
        XCTAssertTrue(prompt.contains("a scene says"))
        XCTAssertFalse(prompt.contains("the window"))
        XCTAssertFalse(prompt.contains("the command's page"))
        XCTAssertTrue(prompt.contains("Never read the reference from a file"))
        XCTAssertFalse(prompt.contains("Read it before you write"))
        XCTAssertTrue(prompt.contains("`/R/liven.md`"))
        XCTAssertTrue(prompt.contains(ShapeKinds.listing))
        XCTAssertTrue(prompt.contains(MotionCatalog.text().joined(separator: "\n")))
        XCTAssertTrue(prompt.contains(MotionCatalog.text(moves: MotionCatalog(folders: []).moves).joined(separator: "\n")))
        // The reference as it stands has both headings, and the part between them is under two thirds of the file:
        // the part for writing a scene, never the app's manual or the command's pages, which follow it and are well
        // over a third of it, so a part that swept them in would be near the whole. (Bingo's words, `format`, color
        // `mix` and the helpers took the writing part past three fifths.)
        let docs = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("docs/liven.md")
        let whole = try String(contentsOf: docs, encoding: .utf8)
        let part = Reference.writing(whole)
        XCTAssertTrue(part.hasPrefix(Reference.begins))
        XCTAssertFalse(part.contains("\n" + Reference.ends + "\n"))
        XCTAssertLessThan(part.utf8.count, whole.utf8.count * 2 / 3)
        XCTAssertFalse(part.contains("## The app"))
        XCTAssertTrue(part.contains("### The shapes"))
        // Clocks, and the rule that what repeats in time loops, reach both connections.
        XCTAssertTrue(part.contains("### Clocks"))
        XCTAssertTrue(part.contains("never the same acts\nwritten out again"))
        // The narration's part, its quoted markers and a cued `end`, reaches both connections.
        XCTAssertTrue(part.contains("### Narration: markers on the words"))
        XCTAssertTrue(part.contains("`end = \"last+0.5\"`"))
        XCTAssertTrue(ClaudeCode.scripting.contains("`loop` clock"))
        // A scene drawn from data, and the rule that things differing only by their data are one thing over it, reach
        // both connections: the section, the listing's lines and the sentence in `scripting`.
        XCTAssertTrue(part.contains("### Data: each over rows"))
        XCTAssertTrue(part.contains("column(rows, 'field')"))
        XCTAssertTrue(ClaudeCode.scripting.contains("one thing with `each` over that data"))
        XCTAssertTrue(ClaudeCode.bingo.contains("each = \"team\" names a list"))
        XCTAssertTrue(ClaudeCode.bingo.contains("count(list)"))
        // A marker that quotes the narration, its keys and the commands that make its words reach both connections.
        XCTAssertTrue(part.contains("### Narration: markers on the words"))
        XCTAssertTrue(part.contains("`liven transcribe <movie>`"))
        // What a move may change beside its place reaches both connections.
        XCTAssertTrue(part.contains("#### Paint and opacity on a move"))
        XCTAssertTrue(part.contains("`opacity`, `color`, `stroke`, `stroke_width`"))
        // States, and how to draw one, reach both connections.
        XCTAssertTrue(part.contains("### States"))
        XCTAssertTrue(part.contains("[state.") && part.contains("[[go]]"))
        XCTAssertTrue(part.contains("--state <name>"))
        // Case, writing by hand and correcting a pen path, with its license gate, reach both connections.
        XCTAssertTrue(part.contains("`case` sets the letters"))
        XCTAssertTrue(part.contains("#### Writing by hand") && part.contains("pen = \"hand\""))
        XCTAssertTrue(part.contains("#### Correcting a pen path"))
        XCTAssertTrue(part.contains("A refusal is not to be worked round by writing the pen path"))
        // Bingo is taught in the part the run is given, and the line saying it was not designed is gone.
        XCTAssertTrue(part.contains("### Bingo"))
        XCTAssertFalse(whole.contains("is designed yet"))
        // So is physics, with its words and readers.
        XCTAssertTrue(part.contains("### Physics") && part.contains("pushed = false") && part.contains("hit('a', ka, 'b', kb)"))
    }

    /// The AI is told never to make a scene with a program, and is given Bingo as `liven bingo` prints it.
    func testTheSystemPromptTeachesBingoAndForbidsScripts() throws {
        let prompt = ClaudeCode.systemPrompt(scene: URL(fileURLWithPath: "/tmp/s/hello.toml"), reference: nil,
                                             checker: URL(fileURLWithPath: "/R/liven"), text: "## The three layers\n\nx\n\n## The app\n")
        XCTAssertTrue(prompt.contains(ClaudeCode.scripting))
        XCTAssertTrue(ClaudeCode.scripting.hasPrefix("Never produce a movie or a cast member with a script or a program of any kind."))
        XCTAssertTrue(prompt.contains(try XCTUnwrap(Bingo.listing.first)))
        XCTAssertTrue(prompt.contains("`/R/liven bingo`"))
    }

    /// The AI is given the behaviors as `liven behaviors` prints them, told to use one before writing its formulas
    /// out, and told how to list them, with the library's folders named as the app reads them.
    func testTheSystemPromptGivesTheBehaviorsAndTheRuleToUseOneFirst() {
        let scene = URL(fileURLWithPath: "/tmp/s/hello.toml")
        let prompt = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: URL(fileURLWithPath: "/R/liven"),
                                             behaviors: URL(fileURLWithPath: "/L/behaviors"), bingo: URL(fileURLWithPath: "/L/bingo"),
                                             text: "## The three layers\n\nx\n\n## The app\n")
        XCTAssertTrue(prompt.contains("# The behaviors"))
        XCTAssertTrue(prompt.contains("\norbit         Circles a point or a thing"))
        XCTAssertTrue(prompt.contains(ClaudeCode.behaving))
        XCTAssertTrue(ClaudeCode.behaving.hasPrefix("Where a named behavior does what a thing needs, use it with `behave` before writing a `frame` formula or a `physics` table out."))
        XCTAssertTrue(prompt.contains("`/R/liven behaviors /tmp/s/hello.toml --behaviors /L/behaviors --bingo /L/bingo`"))
        XCTAssertTrue(prompt.contains("`/R/liven check /tmp/s/hello.toml --behaviors /L/behaviors --bingo /L/bingo`"))
    }

    /// With the checker, the AI is told to run it alone and by its full path, since a chained command is refused, and
    /// what `shapes` and `style` are for; with the app's styles folder, each command names it.
    func testTheSystemPromptSaysToRunLivenAloneAndWhatShapesAndStyleAreFor() {
        let scene = URL(fileURLWithPath: "/tmp/s/hello.toml")
        let checker = URL(fileURLWithPath: "/R/liven")
        let prompt = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: checker, pictures: URL(fileURLWithPath: "/p"))
        XCTAssertTrue(prompt.contains("one command per call: never after `cd`, never piped"))
        XCTAssertTrue(prompt.contains("`/R/liven shapes` lists the kinds of shape"))
        XCTAssertTrue(prompt.contains("`/R/liven style /tmp/s/hello.toml` prints the values of the style the movie is drawn in"))
        XCTAssertTrue(prompt.contains("`/R/liven style <name>` prints a style by name"))
        XCTAssertTrue(prompt.contains("never the engine's source"))
        XCTAssertFalse(prompt.contains("--styles"))
        XCTAssertFalse(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil).contains("one command per call"))

        let library = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: checker, pictures: URL(fileURLWithPath: "/p"),
                                              styles: URL(fileURLWithPath: "/Lib/styles"))
        XCTAssertTrue(library.contains("`/R/liven check /tmp/s/hello.toml --styles /Lib/styles`"))
        XCTAssertTrue(library.contains("`/R/liven style /tmp/s/hello.toml --styles /Lib/styles`"))
        XCTAssertTrue(library.contains("--out /p/<name>.png --styles /Lib/styles`"))
    }

    /// The instruction for timing to a narration says each rule the user settled: a landing is a cued beat, never a
    /// typed time; a refused cue is mended by quoting more or `nth`; the words file is never written; the pacing
    /// defaults; and the one pass, the check by number, and the reply naming which beat stands on which word.
    func testThePacingInstructionSaysHowToLandOnAWord() {
        let said = ClaudeCode.pacing(words: "WORDS", find: "FIND", check: "CHECK", trace: "TRACE")
        for rule in [
            "to read them again, WORDS.",
            "give the movie a marker in `[beats]` that quotes the narration",
            "`at = \"picture\"` or `at = \"picture+0.2\"`",
            "Never write a word's time as digits",
            "Where a phrase is spoken more than once, FIND, and say which place you took.",
            "mended by quoting more of its line, or by `nth`",
            "never write or change it",
            "The first act starts at 0 s, whatever the first word's time.",
            "One thing arrives at a time",
            "lands on its word or just after it, never before",
            "at least as long as its line takes to speak",
            "`end = \"last+0.5\"`",
            "then CHECK, and read each landing back as a number, never by eye: where each marker's word is spoken, FIND, and when each thing arrives, TRACE.",
            "Finish by saying which marker stands on which word",
        ] {
            XCTAssertTrue(said.contains(rule), rule)
        }
    }

    /// The AI is told what lists the curves and the moves, and to look at every motion it writes as a strip; with the
    /// library's moves folder, every command names it.
    func testTheSystemPromptSaysWhereTheCurvesAndMovesAreAndToDrawAStripOfMotion() {
        let scene = URL(fileURLWithPath: "/tmp/s/hello.toml")
        let prompt = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: URL(fileURLWithPath: "/R/liven"), pictures: URL(fileURLWithPath: "/p"))
        XCTAssertTrue(prompt.contains("`/R/liven curves` lists the curves"))
        XCTAssertTrue(prompt.contains("`/R/liven moves /tmp/s/hello.toml` lists the named moves"))
        XCTAssertTrue(prompt.contains("`/R/liven still /tmp/s/hello.toml --strip <from>,<to>,8 --out /p/<name>.png`"))
        XCTAssertTrue(prompt.contains("`/R/liven still /tmp/s/hello.toml --out /p/<name>.png --state <name>`"))
        XCTAssertTrue(prompt.contains("whenever your change is motion, draw a strip of it"))
        // A path it writes is looked at with its guides.
        XCTAssertTrue(prompt.contains(ClaudeCode.guiding("add `--guides` to the still or the strip")))
        XCTAssertTrue(prompt.contains("Whenever you write or change a `path`'s `d`, or a move's `d` or `along`, draw it with its guides"))
        XCTAssertFalse(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil).contains("--guides"))
        // A landing is checked by reading a number: a formula worked out, or a thing traced, over this scene.
        XCTAssertTrue(prompt.contains(ClaudeCode.reading(formula: "`/R/liven bingo --eval '<formula>' --scene /tmp/s/hello.toml --at <seconds> [--thing <name>]`",
                                                         trace: "`/R/liven trace /tmp/s/hello.toml <name> [--key <key>] [--every <seconds>]`")))
        XCTAssertTrue(prompt.contains("check it by reading the number before you finish"))
        XCTAssertFalse(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil).contains("check it by reading the number"))
        // A landing on a word is a cued beat, paced by the Shorts' defaults and read back by number.
        XCTAssertTrue(prompt.contains(ClaudeCode.pacing(words: "run `/R/liven words /tmp/s/hello.toml`", find: "run `/R/liven words /tmp/s/hello.toml --find \"<phrase>\"`",
                                                        check: "run `/R/liven check /tmp/s/hello.toml`", trace: "run `/R/liven trace /tmp/s/hello.toml <name>`")))
        XCTAssertFalse(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil).contains("Never write a word's time as digits"))
        let library = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: URL(fileURLWithPath: "/R/liven"), pictures: URL(fileURLWithPath: "/p"),
                                              styles: URL(fileURLWithPath: "/Lib/styles"), moves: URL(fileURLWithPath: "/Lib/moves"))
        XCTAssertTrue(library.contains("`/R/liven moves /tmp/s/hello.toml --styles /Lib/styles --moves /Lib/moves`"))
        XCTAssertTrue(library.contains("`/R/liven check /tmp/s/hello.toml --styles /Lib/styles --moves /Lib/moves`"))
    }

    /// With the checker and the session's pictures folder, the AI is told to draw a still there and look at it before
    /// it finishes a change that is something to be seen.
    func testTheSystemPromptSaysToDrawAStillIntoThePicturesFolderAndReadIt() {
        let scene = URL(fileURLWithPath: "/tmp/s/hello.toml")
        let pictures = URL(fileURLWithPath: "/private/var/tmp/Liven/8f6dde47")
        let prompt = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: URL(fileURLWithPath: "/R/liven"), pictures: pictures)
        XCTAssertTrue(prompt.contains("`/R/liven still /tmp/s/hello.toml --at <seconds> --out /private/var/tmp/Liven/8f6dde47/<name>.png`"))
        XCTAssertTrue(prompt.contains("read the PNG"))
        XCTAssertTrue(prompt.contains("never beside the movie"))
        XCTAssertTrue(prompt.contains("draw a still of it and read it before you finish"))
        XCTAssertFalse(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil, pictures: pictures).contains("--out"))
    }

    /// Tooled's manner, the subject of these tests, named by its style rather than read as the fallback.
    var tooledManner: Manner? { Manner.of(style: "tooled", styles: TooledPreset.styles) }

    /// Tooled's manner, its text `text` in place of its `manner.md`.
    func tooled(_ text: String) throws -> Manner {
        let tooled = try XCTUnwrap(tooledManner)
        return Manner(name: tooled.name, rules: tooled.rules, shape: tooled.shape, text: text, folder: tooled.folder)
    }

    /// Every prompt says to draw in the scene's manner, by its rules, from a member before anew, and to check a face
    /// by eye; with the manner's text, its rules are given after the reference, cut before what the engine lacks.
    func testTheSystemPromptSaysHowAThingIsDrawnAndCarriesTheManner() throws {
        let scene = URL(fileURLWithPath: "/tmp/s/hello.toml")
        let bare = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil)
        XCTAssertTrue(bare.contains(ClaudeCode.drawing(nil, own: true)))
        let drawing = ClaudeCode.drawing(try XCTUnwrap(tooledManner), own: true)
        XCTAssertTrue(drawing.contains("Draw in the movie's manner"))
        // A scene in a style with its own manner is told it is in it; one in another style, that its cast falls back to it.
        XCTAssertTrue(drawing.contains("This movie is in Tooled, whose rules are given after the reference: follow them"))
        XCTAssertTrue(ClaudeCode.drawing(try XCTUnwrap(tooledManner), own: false).contains("The cast falls back to Tooled"))
        // The fallback itself is Neomod, whose folder holds the fallback cast.
        XCTAssertTrue(ClaudeCode.drawing(try XCTUnwrap(Manner.fallback), own: false).contains("The cast falls back to Neomod"))
        XCTAssertTrue(drawing.contains("Before drawing a thing anew, use a built-in or cast member"))
        XCTAssertTrue(drawing.contains("written as the built-in members are"))
        XCTAssertTrue(drawing.contains("Check every face by eye, drawn at the size it is used"))
        XCTAssertFalse(bare.contains("# Tooled, the drawing manner"))
        let manner = "# Tooled\n\n## The rules\n\nevery line is a cut\n\n## Known gaps in the engine\n\n- No `wobble`.\n"
        XCTAssertEqual(Reference.manner(manner), "# Tooled\n\n## The rules\n\nevery line is a cut")
        XCTAssertEqual(Reference.manner("no heading"), "no heading")
        let text = "# Liven\n\n## The three layers\n\na scene says\n\n## The app\n\nthe window\n"
        let carried = ClaudeCode.systemPrompt(scene: scene, reference: URL(fileURLWithPath: "/R/liven.md"), checker: nil, text: text, manner: try tooled(manner))
        XCTAssertTrue(carried.contains("# Tooled, the drawing manner\n\n# Tooled\n\n## The rules\n\nevery line is a cut\n\n# The kinds of shape"))
        XCTAssertFalse(carried.contains("No `wobble`"))
        // The manner as it stands has the heading, and what is cut is the one part a thing is not drawn from.
        let docs = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Presets/tooled/docs/tooled.md")
        let whole = try String(contentsOf: docs, encoding: .utf8)
        let part = Reference.manner(whole)
        XCTAssertTrue(whole.contains("\n" + Reference.gaps + "\n"))
        XCTAssertFalse(part.contains(Reference.gaps))
        XCTAssertTrue(part.contains("## The rules"))
        XCTAssertTrue(part.contains("## Glyphs and emoji"))
        XCTAssertTrue(part.contains("## What Tooled does not do"))
        // The lettering instruction says each style names its face, which `liven style` prints; it names no look.
        XCTAssertTrue(ClaudeCode.lettering.contains("each style sets its type in the face its `[type]` names, which `liven style <name>` prints"))
        XCTAssertFalse(ClaudeCode.lettering.contains("`tug`"))
    }

    /// Every prompt says what `font` takes and that a refused Convert to Paths is not worked round; one with the
    /// command names `fonts`, with the library's folder where there is one.
    func testTheSystemPromptSaysHowTypeIsSetAndThatARefusedConversionStands() {
        let scene = URL(fileURLWithPath: "/tmp/s/hello.toml"), liven = URL(fileURLWithPath: "/R/liven")
        let bare = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil)
        let carried = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: liven, library: URL(fileURLWithPath: "/L"))
        for prompt in [bare, carried] { XCTAssertTrue(prompt.contains(ClaudeCode.lettering)) }
        XCTAssertTrue(ClaudeCode.lettering.contains("it is refused for a font whose file restricts what may be done with its outlines"))
        XCTAssertTrue(ClaudeCode.lettering.contains("Never work round a refusal, or stand in for the conversion, by writing a font's letterforms as `path` data yourself."))
        XCTAssertTrue(ClaudeCode.lettering.contains("`case` takes `upper`, `lower` or `title`"))
        XCTAssertTrue(ClaudeCode.lettering.contains("`pen` takes only `hand`"))
        XCTAssertTrue(ClaudeCode.lettering.contains("When Convert to Pen Path is refused, say so and leave the text written by hand as it is. Never work round that refusal by writing the pen path as `path` data yourself."))
        XCTAssertTrue(carried.contains("`/R/liven fonts /tmp/s/hello.toml --fonts /L/fonts` lists the fonts a `text` shape's `font` can name"))
        XCTAssertTrue(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: liven).contains("`/R/liven fonts /tmp/s/hello.toml` lists the fonts"))
        XCTAssertFalse(bare.contains("liven fonts"))
        // The commands that draw the scene look in the library's fonts too, or a face of Shared's would be refused.
        let drawn = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: liven, pictures: URL(fileURLWithPath: "/p"), styles: URL(fileURLWithPath: "/L/styles"),
                                            moves: URL(fileURLWithPath: "/L/moves"), library: URL(fileURLWithPath: "/L"))
        XCTAssertTrue(drawn.contains("run `/R/liven check /tmp/s/hello.toml --styles /L/styles --moves /L/moves --fonts /L/fonts` and fix"))
        XCTAssertTrue(drawn.contains("--at <seconds> --out /p/<name>.png --styles /L/styles --moves /L/moves --fonts /L/fonts` and read the PNG"))
        XCTAssertTrue(drawn.contains("--strip <from>,<to>,8 --out /p/<name>.png --styles /L/styles --moves /L/moves --fonts /L/fonts` draws eight"))
        XCTAssertTrue(ClaudeCode.casting(nil).contains("a font with a `text` shape whose `font` is one of the faces its line names"))
        // The conversion itself is the user's: no rule allows the command.
        XCTAssertFalse(ClaudeCode.arguments(session: UUID(), resuming: false, systemPrompt: "S", checker: liven).joined(separator: " ").contains("outline"))
    }

    /// Every prompt, with or without what the app carries, tells the AI to give what it makes a name that says what it is.
    func testTheSystemPromptSaysToNameWhatItMakes() {
        let scene = URL(fileURLWithPath: "/tmp/s/hello.toml")
        for prompt in [ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil),
                       ClaudeCode.systemPrompt(scene: scene, reference: URL(fileURLWithPath: "/R/liven.md"), checker: URL(fileURLWithPath: "/R/liven"), pictures: URL(fileURLWithPath: "/p"))] {
            XCTAssertTrue(prompt.contains(ClaudeCode.naming))
        }
        XCTAssertTrue(ClaudeCode.naming.contains("`ivory-die`"))
        XCTAssertTrue(ClaudeCode.naming.contains("never a letter or a number alone"))
    }

    func testTheLoginStateReadsTheFourAnswers() throws {
        let signedIn = ClaudeCodeState(status: try Data(contentsOf: fixtures.appendingPathComponent("auth-status-signed-in.json")))
        XCTAssertEqual(signedIn, .signedIn(email: "someone@example.com", plan: "max"))
        XCTAssertEqual(signedIn.line, "Signed in as someone@example.com · Max")
        XCTAssertTrue(signedIn.isReady)
        XCTAssertEqual(ClaudeCodeState(status: Data(#"{"loggedIn": false}"#.utf8)), .signedOut)
        XCTAssertEqual(ClaudeCodeState(status: Data("not json at all".utf8)), .signedOut)
        XCTAssertEqual(ClaudeCodeState(status: Data(#"{"loggedIn": true}"#.utf8)).line, "Signed in")
        XCTAssertEqual([ClaudeCodeState.notInstalled, .signedOut, .noAnswer].map(\.line), ["Not installed", "Signed out", "No answer"])
        XCTAssertFalse(ClaudeCodeState.noAnswer.isReady)
    }

    func testARecordedEditReadsAsItsBlocksItsTokensAndItsClosingMessage() throws {
        let text = try String(contentsOf: fixtures.appendingPathComponent("edit-stream.jsonl"), encoding: .utf8)
        var reader = ClaudeStreamReader()
        let events = text.split(separator: "\n").flatMap { reader.read(String($0)) }
        let closing = "I changed `end` in `/private/tmp/liven-rec/hello.toml` from 4.2 to 3."
        XCTAssertEqual(events.first, .started(session: "8f6dde47-20e5-4bb6-bc62-05d36b72ade4", model: "claude-haiku-5-5"))
        XCTAssertEqual(events.last, .finished(closing))

        var turn = Turn(prompt: "make it 3 seconds", sent: Date(timeIntervalSinceReferenceDate: 0))
        for case .turn(let part) in events { turn.apply(part) }
        XCTAssertEqual(turn.model, "claude-haiku-5-5")
        // Thinking, then the two tools with their inputs and results, then the reply; the reply arrives a piece at a
        // time and is not repeated by the whole message that follows the pieces.
        let kinds = turn.blocks.map { block -> String in
            switch block.kind {
            case .thinking: return "thinking"
            case .text: return "text"
            case .tool(let call): return call.name
            case .compaction: return "compaction"
            }
        }
        XCTAssertEqual(kinds.filter { $0 != "thinking" }, ["Read", "Edit", "text"])
        XCTAssertEqual(kinds.first, "thinking")
        XCTAssertEqual(turn.replyText, closing)
        XCTAssertGreaterThan(events.filter { if case .turn(.text) = $0 { return true } else { return false } }.count, 1)
        let calls = turn.blocks.compactMap { block -> ToolCall? in
            if case .tool(let call) = block.kind { return call } else { return nil }
        }
        XCTAssertEqual(calls.map(\.target), ["hello.toml", "hello.toml"])
        XCTAssertEqual(calls.map(\.state), [.done, .done])
        XCTAssertEqual(calls[1].input, #"{"file_path":"/private/tmp/liven-rec/hello.toml","new_string":"end = 3","old_string":"end = 4.2","replace_all":false}"#)
        XCTAssertTrue(calls[0].result?.hasPrefix("1\t# hello") == true)
        XCTAssertTrue(calls[1].result?.contains("has been updated successfully") == true)
        // Each of its three requests counts once, from its closing message_delta: the sum is the result's total,
        // the last is what the conversation fills, and the result says the model's window.
        XCTAssertEqual(turn.tokens, 6 + 4292 + 13259 + 304)
        XCTAssertEqual(turn.context, 2 + 220 + 6090 + 39)
        XCTAssertEqual(turn.window, 1_000_000)
    }

    func testThinkingStreamedBeforeAnyTextIsNotRepeatedByItsWholeMessage() {
        var reader = ClaudeStreamReader()
        let lines = [
            #"{"type":"stream_event","event":{"type":"content_block_start","index":0,"content_block":{"type":"thinking","thinking":""}}}"#,
            #"{"type":"stream_event","event":{"type":"content_block_delta","index":0,"delta":{"type":"thinking_delta","thinking":"Read it first."}}}"#,
            #"{"type":"assistant","message":{"content":[{"type":"thinking","thinking":"Read it first."}]}}"#,
            #"{"type":"stream_event","event":{"type":"content_block_start","index":1,"content_block":{"type":"tool_use","id":"t1","name":"Read"}}}"#,
            #"{"type":"assistant","message":{"content":[{"type":"tool_use","id":"t1","name":"Read","input":{"file_path":"/s/a.toml"}}]}}"#,
        ]
        var turn = Turn(prompt: "look", sent: Date(timeIntervalSinceReferenceDate: 0))
        for line in lines { for case .turn(let part) in reader.read(line) { turn.apply(part) } }
        XCTAssertEqual(turn.blocks.count, 2)
        XCTAssertEqual(turn.blocks.first?.kind, .thinking("Read it first."))
    }

    func testAFailedResultIsAFailureInClaudeCodesWords() {
        var reader = ClaudeStreamReader()
        XCTAssertEqual(reader.read(#"{"type":"result","subtype":"success","is_error":true,"result":"Not logged in · Please run /login"}"#), [.failed("Not logged in · Please run /login")])
        XCTAssertEqual(reader.read(#"{"type":"result","subtype":"error_max_turns","is_error":true}"#), [.failed("Claude Code stopped after its limit of turns.")])
        XCTAssertEqual(reader.read("not a line of json"), [])
    }

    func testWholeMessagesAreTheReplyWhenNoPiecesArrive() {
        var reader = ClaudeStreamReader()
        XCTAssertEqual(reader.read(#"{"type":"assistant","message":{"content":[{"type":"text","text":"Made it blue."}]}}"#), [.turn(.text("Made it blue."))])
        XCTAssertEqual(reader.read(#"{"type":"assistant","message":{"content":[{"type":"tool_use","id":"t1","name":"Bash","input":{"command":"/R/liven check /tmp/s.toml"}}]}}"#),
                       [.turn(.toolStarted(id: "t1", name: "Bash")), .turn(.toolInput(id: "t1", input: #"{"command":"/R/liven check /tmp/s.toml"}"#, target: "/R/liven check /tmp/s.toml"))])
        XCTAssertEqual(reader.read(#"{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"t1","is_error":true,"content":[{"type":"text","text":"no such scene"}]}]}}"#),
                       [.turn(.toolFinished(id: "t1", result: "no such scene", failed: true))])
        XCTAssertEqual(reader.read(#"{"type":"assistant","message":{"content":[{"type":"text","text":"Fixed it."}]}}"#), [.turn(.text("Fixed it."))])
        // With no message_delta to count from, the result's own total is the turn's tokens.
        XCTAssertEqual(reader.read(#"{"type":"result","subtype":"success","is_error":false,"result":"","usage":{"input_tokens":3,"output_tokens":7}}"#),
                       [.turn(.usage(Usage(input: 3, output: 7))), .finished("")])
    }

    func testAClosingMessageThatDidNotStreamIsTheReply() {
        var reader = ClaudeStreamReader()
        XCTAssertEqual(reader.read(#"{"type":"result","subtype":"success","is_error":false,"result":"Made it blue."}"#),
                       [.turn(.text("Made it blue.")), .finished("Made it blue.")])
    }

    func testTheAppFindsTheReferenceAndTheCheckerItCarries() throws {
        let app = FileManager.default.temporaryDirectory.appendingPathComponent("liven-carried-\(UUID().uuidString)/Liven.app")
        let resources = app.appendingPathComponent("Contents/Resources")
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: app.deletingLastPathComponent()) }
        let empty = try XCTUnwrap(Bundle(url: app))
        XCTAssertNil(Carried.reference(in: empty))
        XCTAssertNil(Carried.checker(in: empty))
        try Data("# Liven\n".utf8).write(to: resources.appendingPathComponent("liven.md"))
        let checker = resources.appendingPathComponent("liven")
        try Data("#!/bin/sh\n".utf8).write(to: checker)
        // A checker that does not run is not offered to the AI.
        let unrunnable = try XCTUnwrap(Bundle(url: app))
        XCTAssertNil(Carried.checker(in: unrunnable))
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: checker.path)
        let carrying = try XCTUnwrap(Bundle(url: app))
        XCTAssertEqual(Carried.reference(in: carrying)?.lastPathComponent, "liven.md")
        XCTAssertEqual(Carried.checker(in: carrying)?.standardizedFileURL, checker.standardizedFileURL)
    }

    func testTheClaudeCodeSettingsKeepThePath() {
        let suite = "liven-claude-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = Settings(defaults)
        XCTAssertNil(settings.claudePath)
        settings.claudePath = "/opt/tools/claude"
        XCTAssertEqual(Settings(defaults).claudePath, "/opt/tools/claude")
        settings.claudePath = ""
        XCTAssertNil(Settings(defaults).claudePath)
    }

    /// The instructions say how a script is broken down, with the house rules for all six kinds and the lower third,
    /// and how a thing is drawn in a shot, by the checker's commands where there is one; and `liven shots` is a
    /// command a run may make.
    func testTheInstructionsSayHowToBreakAScriptDownAndWorkInAShot() {
        let liven = URL(fileURLWithPath: "/Applications/Liven.app/Contents/Resources/liven"), scene = URL(fileURLWithPath: "/work/talk.liven")
        for rule in ["A named thing, number or process gets a `graphic` shot.", "Opinion, story and transitions stay on `camera`.",
                     "A list or comparison talked through gets a `split`.", "A title or a name over the speaker gets an `overlay`.",
                     "No cut inside a sentence, and no shot under about three seconds."] + ["`pip`", "`footage`", "`top` or `bottom` half",
                     "A lower third is an `overlay` with `scrim = { opacity = 0 }`"] {
            XCTAssertTrue(ClaudeCode.breakingDown.contains(rule), rule)
        }
        XCTAssertTrue(ClaudeCode.breakingDown.contains("never a time typed in"))
        // A picture in a pause is a silent shot, written as the app writes one, and a shot comment can ask for one.
        XCTAssertTrue(ClaudeCode.breakingDown.contains("A picture in a pause between two spoken words is a silent shot"))
        XCTAssertTrue(ClaudeCode.breakingDown.contains("`edge = \"end\"` and a `length` beside them"))
        XCTAssertTrue(ClaudeCode.breakingDown.contains("`<!-- shot graphic delphi-card +3s: The oracle at Delphi -->`"))
        // A shot comment is a shot asked for, and one naming a shot the movie has is read by nothing.
        XCTAssertTrue(ClaudeCode.breakingDown.contains("`<!-- shot <name>: <note> -->`"))
        // A script's headings open its scenes.
        XCTAssertTrue(ClaudeCode.breakingDown.contains("Where the script has headings, each heading opens a scene: one `[scene.<name>]` a heading"))
        let working = ClaudeCode.shotWorking(listing: "LISTING", cards: "CARDS")
        XCTAssertTrue(working.contains("To see the shots, LISTING; to see a shot as it will sit with the speaker, CARDS."))
        XCTAssertTrue(working.contains("`[[shot.<name>.shape]]` and `[shot.<name>.group.<g>]`"))
        XCTAssertTrue(working.contains("`cut` is its end"))
        XCTAssertTrue(working.contains("`<shot>/<name>` from outside it"))
        XCTAssertTrue(working.contains("A `pip` shot's things are drawn on the full frame, kept clear of the speaker's window"))
        XCTAssertTrue(working.contains("half its height for a `top` or `bottom` one"))
        XCTAssertTrue(working.contains("a `footage` shot holds nothing"))
        XCTAssertTrue(ClaudeCode.shotWorking(listing: "LISTING", cards: nil).hasSuffix("To see the shots, LISTING."))
        // With no folder to draw a still into, no still is named.
        XCTAssertTrue(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: liven)
            .contains(ClaudeCode.shotWorking(listing: "`\(liven.path) shots /work/talk.liven` prints the shots", cards: nil)))
        let run = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: liven, pictures: URL(fileURLWithPath: "/work/pictures"))
        XCTAssertTrue(run.contains(ClaudeCode.breakingDown))
        XCTAssertTrue(run.contains(ClaudeCode.shotWorking(listing: "`\(liven.path) shots /work/talk.liven` prints the shots",
                                                          cards: "add `--cards` to `\(liven.path) still` to draw the camera's cards as the Stage does")))
        XCTAssertTrue(run.contains("`\(liven.path) shots /work/talk.liven` prints a movie's shots"))
        // With no checker to run, the shots are the list each message carries.
        let bare = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil)
        XCTAssertTrue(bare.contains(ClaudeCode.breakingDown))
        XCTAssertTrue(bare.contains(ClaudeCode.shotWorking(listing: ClaudeCode.shotsListed, cards: ClaudeCode.cardsDrawn)))
        let allowed = ClaudeCode.arguments(session: UUID(), resuming: true, systemPrompt: "S", checker: liven)
        XCTAssertTrue(allowed[allowed.firstIndex(of: "--allowedTools")! + 1].components(separatedBy: ",").contains("Bash(\(liven.path) shots *)"))
        XCTAssertFalse(ClaudeCode.arguments(session: UUID(), resuming: true, systemPrompt: "S", checker: nil).joined().contains("shots"))
    }

    func testTakeIsAllowedForTheLibraryAndTheSceneAlone() {
        let liven = URL(fileURLWithPath: "/Applications/Liven.app/Contents/Resources/liven")
        let library = URL(fileURLWithPath: "/Users/someone/Library Folder"), scene = URL(fileURLWithPath: "/work/card.liven")
        let rule = "Bash(\(liven.path) take --library /Users/someone/Library Folder /work/card.liven *)"
        XCTAssertEqual(ClaudeCode.takeRule(checker: liven, library: library, scene: scene), rule)
        let run = ClaudeCode.arguments(session: UUID(), resuming: true, systemPrompt: "S", checker: liven, take: (library, scene))
        XCTAssertEqual(run[run.firstIndex(of: "--allowedTools")! + 1].components(separatedBy: ",").last, rule)
        // No library, or no checker to run, allows no take; nothing reads the library folder.
        XCTAssertFalse(ClaudeCode.arguments(session: UUID(), resuming: true, systemPrompt: "S", checker: liven).joined().contains(" take "))
        XCTAssertFalse(ClaudeCode.arguments(session: UUID(), resuming: true, systemPrompt: "S", checker: nil, take: (library, scene)).joined().contains(" take "))
        XCTAssertFalse(run.joined().contains("Read(/\(library.path)"))
        let told = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: liven, library: library)
        XCTAssertTrue(told.contains("To take a member of the External Cast, run `\(liven.path) take --library /Users/someone/Library Folder /work/card.liven <name>`."))
        XCTAssertTrue(told.contains("take it before you use it"))
        XCTAssertFalse(ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: liven).contains("To take a member"))
    }

    /// A cast member's assistant is told it looks at a cast member, never a scene, and that its job is to draw the member and
    /// nothing else: the naming a cast member's parts take, Tooled, the lettering and scripting of a thing at rest, the loop
    /// of drawing alone on its manner's one ground with the commands as they run, and how it answers a request to animate. It is
    /// told nothing of motion, the cast or `take`.
    func testTheCastMemberBranchSaysToDrawTheMemberAndNothingElse() throws {
        let castMember = URL(fileURLWithPath: "/tmp/c/props/robin.toml")
        let liven = URL(fileURLWithPath: "/R/liven")
        let told = ClaudeCode.castMemberPrompt(castMember: castMember, reference: nil, checker: liven, pictures: URL(fileURLWithPath: "/p"),
                                         styles: URL(fileURLWithPath: "/L/styles"), library: URL(fileURLWithPath: "/L"), manner: tooledManner)
        XCTAssertTrue(told.contains("The user is looking at the cast member `/tmp/c/props/robin.toml` in the app: a member of the cast"))
        XCTAssertFalse(told.contains("the movie `/tmp/c/props/robin.toml`"))
        for part in [ClaudeCode.overStarter, ClaudeCode.stillness, ClaudeCode.castMemberNaming, ClaudeCode.castMemberDrawing(tooledManner), ClaudeCode.stillLettering, ClaudeCode.stillScripting, ClaudeCode.editing("the cast member")] {
            XCTAssertTrue(told.contains(part), part)
        }
        XCTAssertTrue(ClaudeCode.castMemberNaming.contains("`<use>/<id>`"))
        XCTAssertTrue(ClaudeCode.stillness.contains("say that a movie is where a member moves"))
        // A member drawn over New Cast Member…'s starter does not keep the comments that call it a tag on a cord.
        XCTAssertTrue(ClaudeCode.overStarter.contains("rewrite the comments that describe the starter"))
        XCTAssertTrue(NewCastMember.starter(named: "lamp", from: try XCTUnwrap(tooledManner?.starter)).contains("rewrite this comment and those beside the shapes"))
        XCTAssertTrue(ClaudeCode.castMemberDrawing(tooledManner).contains(try XCTUnwrap(tooledManner).rules))
        XCTAssertTrue(ClaudeCode.castMemberDrawing(tooledManner).contains("Draw and settle the full form first"))
        XCTAssertTrue(ClaudeCode.castMemberDrawing(tooledManner).contains("only when the user asks for one or says the member is meant to be used small"))
        // The loop, with the commands as `liven` runs them on a cast member file: its style and its height.
        XCTAssertTrue(told.contains("Work by a loop of write, draw alone, look and fix."))
        XCTAssertTrue(told.contains("draw the cast member standing alone on its ground, `/R/liven still /tmp/c/props/robin.toml --style tooled --size <px> --out /p/<name>.png --styles /L/styles --fonts /L/fonts`, and look at it before you report"))
        XCTAssertFalse(told.contains("night"), "Tooled has one look")
        XCTAssertTrue(told.contains("`/R/liven style tooled --styles /L/styles` prints Tooled's look, its palette's colors among them."))
        XCTAssertTrue(told.contains("`/R/liven check /tmp/c/props/robin.toml --style tooled --size <px> --styles /L/styles --fonts /L/fonts`"))
        XCTAssertTrue(told.contains("its list of what Tooled does not do"))
        XCTAssertTrue(told.contains("check every face by eye at the size it is used"))
        XCTAssertTrue(told.contains("draw each form at its own size as well"))
        XCTAssertTrue(told.contains(ClaudeCode.castMemberGuiding("add `--guides` to the still")))
        // Nothing of motion, the cast or taking: no acts, beats, narration, moves, behaviors, curves or pacing.
        for word in ["narration", "[beats]", "beat ", "behave", "behavior", "named move", "`enter", "`ease`", "curve", "Bingo", "`loop`", "pacing",
                     "Each message lists the cast", "`take`", "Shared", "External Cast", "marker", "Score", "write-on", "handwrite", "acts written out"] {
            XCTAssertFalse(told.contains(word), word)
        }
        // With the reference, the part a cast member is drawn from, Tooled, the kinds of shape and three members whole.
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let whole = try String(contentsOf: root.appendingPathComponent("docs/liven.md"), encoding: .utf8)
        let manner = try String(contentsOf: root.appendingPathComponent("Presets/tooled/docs/tooled.md"), encoding: .utf8)
        let full = ClaudeCode.castMemberPrompt(castMember: castMember, reference: URL(fileURLWithPath: "/R/liven.md"), checker: liven, pictures: URL(fileURLWithPath: "/p"), text: whole, manner: try tooled(manner))
        XCTAssertTrue(full.contains("# The reference for a cast member\n\n" + Reference.castMember(whole)))
        XCTAssertTrue(full.contains("# Tooled, the drawing manner\n\n" + Reference.manner(manner)))
        XCTAssertTrue(full.contains(ShapeKinds.listing))
        XCTAssertTrue(full.contains(ClaudeCode.members(tooledManner)))
        XCTAssertTrue(full.contains("Never read the reference from a file"))
        for heading in ["# The curves", "# The named moves", "# The behaviors", "# Bingo"] {
            XCTAssertFalse(full.contains("\n" + heading + "\n"), heading)
        }
    }

    /// The members a cast member is written from are an object, a person and an animal, each whole as the cast carries it,
    /// and the rest by name: Tooled's, the cast that has all three.
    func testTheCastMemberBranchCarriesThreeBuiltInMembersWhole() throws {
        let members = ClaudeCode.members(tooledManner)
        let tooled = try TooledPreset.folder
        for name in ClaudeCode.examples {
            let text = try String(contentsOf: try XCTUnwrap(tooled.member(name)), encoding: .utf8)
            XCTAssertTrue(members.contains(text.trimmingCharacters(in: .whitespacesAndNewlines)), name)
        }
        for name in StyleCast(folders: [tooled]).names where !ClaudeCode.examples.contains(name) {
            XCTAssertTrue(members.contains("`\(name)`"), name)
        }
        XCTAssertTrue(members.contains("an object, `folder`; a person, `boy`; and an animal, `cat`"))
    }

    /// The part of the reference a cast member is drawn from: names and cast members with their sizes and forms, then the shapes and
    /// their paint; never acts, narration, moves, behaviors, Bingo or physics, nor the app.
    func testTheCastMemberPartOfTheReference() throws {
        let text = "# Liven\n\n## The three layers\n\nacts\n\n### Names\n\nids\n\n### Cast members\n\nmembers\n\n### Clocks: a group's own time\n\nclocks\n\n### The shapes\n\nshapes\n\n#### Writing by hand\n\npen\n"
        XCTAssertEqual(Reference.castMember(text), "### Names\n\nids\n\n### Cast members\n\nmembers\n\n### The shapes\n\nshapes")
        XCTAssertEqual(Reference.castMember("no headings"), "no headings")
        let docs = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("docs/liven.md")
        let whole = try String(contentsOf: docs, encoding: .utf8)
        let part = Reference.castMember(whole)
        XCTAssertTrue(part.hasPrefix(Reference.castMemberBegins))
        for heading in ["### Cast members", "#### A cast member's sizes", "### The shapes", "#### A path", "#### Paint", "#### Lines, arcs, polygons and stars", "#### Text and fonts"] {
            XCTAssertTrue(part.contains("\n" + heading + "\n") || part.hasPrefix(heading), heading)
        }
        XCTAssertTrue(part.contains("shed_below") && part.contains("lines = \"scale\""))
        for heading in ["### The acts, in order", "#### Moves", "### Clocks", "### Bingo", "### Narration", "### Physics", "### Behaviors", "#### Writing by hand", "## The app"] {
            XCTAssertFalse(part.contains(heading), heading)
        }
        XCTAssertLessThan(part.utf8.count, Reference.writing(whole).utf8.count / 2)
    }
}
