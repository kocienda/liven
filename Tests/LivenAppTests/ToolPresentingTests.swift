import AppKit
import Underling
@testable import LivenAppCore
import LivenKit
import XCTest

/// How Liven names the AI's tool calls and which of Underling's bodies each opens to.
@MainActor
final class ToolPresentingTests: XCTestCase {
    let scene = URL(fileURLWithPath: "/work/Scenes/hello.liven")
    let checker = URL(fileURLWithPath: "/Applications/Liven Beta.app/Contents/Resources/liven")
    var place: ToolPresenting.Place { ToolPresenting.Place(scene: scene, checker: checker, pictures: URL(fileURLWithPath: "/tmp/p")) }

    func present(_ name: String, _ input: [String: Any], result: String? = nil, failed: Bool = false, before: String? = nil,
                 after: String? = nil) -> ToolPresentation? {
        ToolPresenting.present(ToolPresenting.Call(name: name, input: input, result: result, failed: failed, before: before, after: after),
                               place: place)
    }

    /// Both connections' choices calls are named Choices, their question the target, and open to nothing that repeats
    /// the buttons drawn under them.
    func testBothChoicesCallsAreNamedChoices() {
        let api = present(Proposal.tool, ["question": "What next?", "choices": [["label": "A", "does": "a"]]], result: Proposal.shown)
        XCTAssertEqual(api?.title, "Choices")
        XCTAssertEqual(api?.target, "What next?")
        XCTAssertEqual(api?.body, ToolBody.none)
        let code = present(Proposal.questionTool, ["questions": [["question": "Which?", "options": []]]], result: "answered")
        XCTAssertEqual(code?.title, "Choices")
        XCTAssertEqual(code?.target, "Which?")
        XCTAssertEqual(code?.body, ToolBody.none)
    }

    func testAnEditOfTheSceneIsADiffOfTheSceneBeforeAndAfter() {
        let edit = present("Edit", ["file_path": scene.path, "old_string": "40", "new_string": "60"],
                           before: "a\nsize = 40\nb\n", after: "a\nsize = 60\nb\n")
        XCTAssertEqual(edit?.title, "Edit movie")
        XCTAssertEqual(edit?.target, "")
        XCTAssertEqual(edit?.body, .diff(old: "a\nsize = 40\nb\n", new: "a\nsize = 60\nb\n"))
        XCTAssertEqual(edit?.result, "+1 \u{2212}1")
        // Through the API it is the same, and a file it could not read falls back to the call's own two texts.
        let replace = present("replace_in_scene", ["old": "size = 40", "new": "size = 60\nend = 2"])
        XCTAssertEqual(replace?.title, "Edit movie")
        XCTAssertEqual(replace?.body, .diff(old: "size = 40", new: "size = 60\nend = 2"))
        XCTAssertEqual(replace?.result, "+2 \u{2212}1")
        // Another file is named; a failed edit opens to what it said.
        let other = present("Edit", ["file_path": "/work/Scenes/props/phone.toml"], before: "x", after: "x")
        XCTAssertEqual(other?.title, "Edit")
        XCTAssertEqual(other?.target, "phone.toml")
        XCTAssertEqual(other?.result, "no change")
        let failed = present("Edit", ["file_path": scene.path], result: "String to replace not found", failed: true)
        XCTAssertEqual(failed?.body, .text("String to replace not found"))
        XCTAssertNil(failed?.result)
    }

    /// In a cast member opened as a document, the file the calls change is the cast member and is named so, and a still of it is
    /// the cast member drawn rather than a frame at a moment.
    func testACastMemberDocumentsCallsNameTheCastMember() {
        let castMember = URL(fileURLWithPath: "/work/Scenes/props/lamp.toml")
        let place = ToolPresenting.Place(scene: castMember, checker: checker, pictures: URL(fileURLWithPath: "/tmp/p"), castMember: true)
        func present(_ name: String, _ input: [String: Any]) -> ToolPresentation? {
            ToolPresenting.present(ToolPresenting.Call(name: name, input: input, result: nil, failed: false, before: "a\n", after: "b\n"),
                                   place: place)
        }
        XCTAssertEqual(present("Read", ["file_path": castMember.path])?.title, "Read cast member")
        XCTAssertEqual(present("Edit", ["file_path": castMember.path])?.title, "Edit cast member")
        XCTAssertEqual(present("Write", ["file_path": castMember.path, "content": "b\n"])?.title, "Write cast member")
        let still = present("Bash", ["command": "\(checker.path) still \(castMember.path) --style tooled --size 240 --out /tmp/p/lamp.png"])
        XCTAssertEqual(still?.title, "Draw cast member")
        XCTAssertEqual(still?.body, .image(path: "/tmp/p/lamp.png"))
        // In a scene's conversation a still of a member beside it is the cast member drawn too, and names the member; a
        // still of the scene is a frame as it was.
        let beside = ToolPresenting.Place(scene: URL(fileURLWithPath: "/work/Scenes/card.liven"), checker: checker, pictures: URL(fileURLWithPath: "/tmp/p"))
        func drawn(_ command: String) -> ToolPresentation? {
            ToolPresenting.present(ToolPresenting.Call(name: "Bash", input: ["command": command], result: nil, failed: false), place: beside)
        }
        let member = drawn("\(checker.path) still \(castMember.path) --style tooled --size 240 --out /tmp/p/lamp-day.png")
        XCTAssertEqual(member?.title, "Draw cast member")
        XCTAssertEqual(member?.target, "lamp")
        XCTAssertEqual(member?.body, .image(path: "/tmp/p/lamp-day.png"))
        XCTAssertEqual(drawn("\(checker.path) still /work/Scenes/card.liven --at 1 --out /tmp/p/a.png")?.title, "Draw frame at 1 s")
    }

    func testAWholeFileWrittenIsADiffAgainstWhatWasThereOrItsTextWhenNew() {
        let over = present("Write", ["file_path": scene.path, "content": "b\n"], before: "a\n", after: "b\n")
        XCTAssertEqual(over?.title, "Write movie")
        XCTAssertEqual(over?.body, .diff(old: "a\n", new: "b\n"))
        let new = present("write_scene", ["text": "one\ntwo\nthree\n"], before: "", after: "one\ntwo\nthree\n")
        XCTAssertEqual(new?.body, .text("one\ntwo\nthree\n"))
        XCTAssertEqual(new?.result, "3 lines")
    }

    func testAReadIsAHeaderAloneAndAPictureReadIsThePicture() {
        let read = present("Read", ["file_path": "/u/liven.md"], result: "# Liven ...")
        XCTAssertEqual(read?.title, "Read")
        XCTAssertEqual(read?.target, "liven.md")
        XCTAssertEqual(read?.body, ToolBody.none)
        XCTAssertEqual(read?.result, "")
        XCTAssertEqual(present("Read", ["file_path": scene.path])?.title, "Read movie")
        let look = present("Read", ["file_path": "/tmp/p/pose.png"])
        XCTAssertEqual(look?.title, "Look at")
        XCTAssertEqual(look?.target, "pose.png")
        XCTAssertEqual(look?.body, .image(path: "/tmp/p/pose.png"))
    }

    func testACheckIsItsOutputWithPassedOrItsProblems() {
        let command = "\(checker.path) check \(scene.path)"
        let passed = present("Bash", ["command": command], result: "style tug, 1080 × 1920 ...")
        XCTAssertEqual(passed?.title, "Check")
        XCTAssertEqual(passed?.target, "", "the movie itself is not named")
        XCTAssertEqual(passed?.result, "passed")
        XCTAssertEqual(passed?.body, .text("style tug, 1080 × 1920 ..."))
        let failed = present("Bash", ["command": command], result: "Exit code 1\nerror: line 4: `kind` is missing", failed: true)
        XCTAssertEqual(failed?.result, "1 problem")
        XCTAssertEqual(ToolPresenting.problems("error: a\nerror: b\nmore"), "2 problems")
        // A `liven` named by its own path is read the same, and a check of another file names it.
        XCTAssertEqual(present("Bash", ["command": "/usr/local/bin/liven check '/work/Other File.liven'"])?.target, "Other File.liven")
    }

    func testATakeIsNamedForTheMemberThroughEitherConnection() {
        let command = "\(checker.path) take --library /lib \(scene.path) logo"
        let ran = present("Bash", ["command": command], result: "Took the picture `logo` from Shared")
        XCTAssertEqual(ran?.title, "Take from External Cast")
        XCTAssertEqual(ran?.target, "logo")
        XCTAssertEqual(ran?.body, .text("Took the picture `logo` from Shared"))
        let called = present("take_member", ["name": "lamp"], result: "Took the cast member `lamp` from Shared")
        XCTAssertEqual(called?.title, "Take from External Cast")
        XCTAssertEqual(called?.target, "lamp")
    }

    func testAListOfFontsIsNamedForTheWordItLooksFor() {
        let listed = present("list_fonts", ["matching": "garamond"], result: "this Mac\n  AppleGaramond  Apple Garamond")
        XCTAssertEqual(listed?.title, "List fonts")
        XCTAssertEqual(listed?.target, "garamond")
        XCTAssertEqual(listed?.body, .text("this Mac\n  AppleGaramond  Apple Garamond"))
        XCTAssertEqual(present("list_fonts", [:], result: "this Mac")?.target, "")
    }

    func testAFormulaAndATraceAreNamedForWhatTheyRead() {
        let ran = present("Bash", ["command": "\(checker.path) bingo --eval '= at(\"ball\", 2)' --scene \(scene.path) --at 1"], result: "[512, 478]")
        XCTAssertEqual(ran?.title, "Work out")
        XCTAssertEqual(ran?.target, "= at(\"ball\", 2)")
        XCTAssertEqual(ran?.body, .text("[512, 478]"))
        let traced = present("Bash", ["command": "\(checker.path) trace \(scene.path) ball-3 --key place --every 0.5"], result: "ball-3: place")
        XCTAssertEqual(traced?.title, "Trace")
        XCTAssertEqual(traced?.target, "ball-3")
        XCTAssertEqual(present("evaluate_formula", ["formula": "t * 2"], result: "4")?.title, "Work out")
        XCTAssertEqual(present("evaluate_formula", ["formula": "t * 2"], result: "4")?.target, "t * 2")
        XCTAssertEqual(present("trace_values", ["thing": "ball-3"], result: "ball-3")?.title, "Trace")
        XCTAssertEqual(present("trace_values", ["thing": "ball-3"], result: "ball-3")?.target, "ball-3")
        // The bare listing is no formula, and runs as any other command.
        XCTAssertEqual(present("Bash", ["command": "\(checker.path) bingo"], result: "Bingo")?.title, "Run")
    }

    func testReadingTheNarrationIsNamedForWhatItReads() {
        let whole = present("Bash", ["command": "\(checker.path) words \(scene.path)"], result: "s.words.json: 6 words in 2 lines")
        XCTAssertEqual(whole?.title, "Read narration")
        XCTAssertEqual(whole?.target, "")
        XCTAssertEqual(whole?.body, .text("s.words.json: 6 words in 2 lines"))
        let found = present("Bash", ["command": "\(checker.path) words \(scene.path) --find \"comes back as a picture\""], result: "   7.40 s")
        XCTAssertEqual(found?.title, "Find in narration")
        XCTAssertEqual(found?.target, "comes back as a picture")
        XCTAssertEqual(present("read_narration", [:], result: "s.words.json")?.title, "Read narration")
        let tool = present("read_narration", ["phrase": "a picture"], result: "   7.90 s")
        XCTAssertEqual(tool?.title, "Find in narration")
        XCTAssertEqual(tool?.target, "a picture")
    }

    func testAStillIsThePictureItDrewAtItsMoment() {
        let command = "\(checker.path) still \(scene.path) --at 3 --out /tmp/p/pose.png"
        let still = present("Bash", ["command": command], result: "/tmp/p/pose.png")
        XCTAssertEqual(still?.title, "Draw frame at 3 s")
        XCTAssertEqual(still?.body, .image(path: "/tmp/p/pose.png"))
        XCTAssertEqual(present("Bash", ["command": "\(checker.path) still \(scene.path) --still hero --out /tmp/p/h.png"])?.title,
                       "Draw frame at hero")
        XCTAssertEqual(present("Bash", ["command": "\(checker.path) still \(scene.path) --at 0.25 --out /tmp/p/q.png"])?.title,
                       "Draw frame at 0.25 s")
        let failed = present("Bash", ["command": command], result: "error: no such time", failed: true)
        XCTAssertEqual(failed?.body, .text("error: no such time"))
        XCTAssertEqual(present("draw_frame", ["at": 1.5])?.title, "Draw frame at 1.5 s")
        XCTAssertEqual(present("draw_frame", ["at": "settle"])?.title, "Draw frame at settle")
    }

    /// A call the permissions refused is one line in the caution tone, "not allowed", or "denied by you" when the
    /// user said no in Liven, with the command and the refusal folded under it; any other failure is still a failure.
    func testARefusedCallIsOneCautionedLineWithItsRefusalFoldedUnderIt() {
        let command = "cd /work; \(checker.path) shapes | head -40"
        let refusal = "This Bash command contains multiple operations. The following part requires approval: cd /work"
        let refused = present("Bash", ["command": command], result: refusal, failed: true)
        XCTAssertEqual(refused?.title, "Run")
        XCTAssertEqual(refused?.target, command)
        XCTAssertEqual(refused?.result, "not allowed")
        XCTAssertEqual(refused?.tone, .caution)
        XCTAssertEqual(refused?.body, .text(command + "\n\n" + refusal))

        let shapes = "\(checker.path) check \(scene.path)"
        let checked = present("Bash", ["command": shapes], result: "Permission for this tool use was denied.", failed: true)
        XCTAssertEqual(checked?.title, "Check")
        XCTAssertEqual(checked?.result, "not allowed")

        let denied = present("Edit", ["file_path": scene.path], result: ToolPresenting.Refusal.deniedMessage, failed: true)
        XCTAssertEqual(denied?.title, "Edit movie")
        XCTAssertEqual(denied?.result, "denied by you")
        XCTAssertEqual(denied?.tone, .caution)
        XCTAssertNil(denied?.body, "a refused tool that is not a command opens to Underling's own input and result")

        let other = present("WebFetch", ["url": "https://example.com"], result: "Claude requested permissions to use WebFetch, but you haven't granted it yet.", failed: true)
        XCTAssertEqual(other?.result, "not allowed")
        XCTAssertNil(other?.title)

        let failed = present("Bash", ["command": "ls /nowhere"], result: "Exit code 1\nls: /nowhere: No such file", failed: true)
        XCTAssertNil(failed?.tone)
        XCTAssertNil(ToolPresenting.Refusal("Exit code 1"))
        XCTAssertNil(present("Bash", ["command": "ls"], result: "requires approval", failed: false)?.tone, "only a failed call is refused")
    }

    func testAnyOtherCommandIsRunAndAnyOtherToolIsUnderlings() {
        let run = present("Bash", ["command": "ls -la"], result: "total 0")
        XCTAssertEqual(run?.title, "Run")
        XCTAssertEqual(run?.target, "ls -la")
        XCTAssertEqual(run?.body, .text("ls -la\n\ntotal 0"))
        XCTAssertNil(present("TodoWrite", [:]))
    }

    func testThePresenterNamesACallAsItStartsAndShowsTheChangeItMade() {
        var files = [scene.path: "a\nsize = 40\n"]
        let presenter = ToolPresenter(place: place, read: { files[$0.path] })
        var turn = Turn(prompt: "p", sent: Date())
        func take(_ event: TurnEvent) { presenter.take(event).forEach { turn.apply($0) } }
        take(.toolStarted(id: "t1", name: "Edit"))
        take(.toolInput(id: "t1", input: #"{"file_path":"\#(scene.path)","old_string":"40","new_string":"60"}"#, target: "hello.liven"))
        guard case .tool(let running) = turn.blocks.last?.kind else { return XCTFail("no call") }
        XCTAssertEqual(UnderlingToolText.header(running), "Edit movie")
        XCTAssertNil(running.presentation?.body, "while it runs it opens to its input")
        files[scene.path] = "a\nsize = 60\n"
        take(.toolFinished(id: "t1", result: "The file has been updated.", failed: false))
        // A second edit is shown against what the first left.
        take(.toolStarted(id: "t2", name: "Edit"))
        take(.toolInput(id: "t2", input: #"{"file_path":"\#(scene.path)"}"#, target: "hello.liven"))
        files[scene.path] = "a\nsize = 60\nend = 2\n"
        take(.toolFinished(id: "t2", result: "ok", failed: false))
        let calls = turn.blocks.compactMap { block -> ToolCall? in
            if case .tool(let call) = block.kind { return call } else { return nil }
        }
        XCTAssertEqual(calls.map { $0.presentation?.body }, [
            .diff(old: "a\nsize = 40\n", new: "a\nsize = 60\n"),
            .diff(old: "a\nsize = 60\n", new: "a\nsize = 60\nend = 2\n"),
        ])
        XCTAssertEqual(calls.map { UnderlingToolText.result($0) }, ["+1 \u{2212}1", "+1 \u{2212}0"])
    }
}

/// The API connection keeps each frame it draws where the presenter shows it from.
@MainActor
final class ToolPresentingAPITests: XCTestCase {
    func testAFrameTheAPIDrawsIsShownAsItsPicture() async throws {
        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/api")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-present-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let scene = folder.appendingPathComponent("s.toml")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let text = "size = [200, 100]\nend = 1\n\n# the block, which stays put\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [100, 50]\nsize = [40, 40]\n"
        try Data(text.utf8).write(to: scene)
        let pictures = folder.appendingPathComponent("pictures")
        func stream(_ name: String) throws -> [String] {
            try String(contentsOf: fixtures.appendingPathComponent(name + ".sse"), encoding: .utf8).components(separatedBy: "\n")
        }
        let recorded = AnthropicAPITests.Recorded([try stream("change"), try stream("draw"), try stream("done")])
        var tools = SceneTools(file: try SceneFile(contentsOf: scene), options: OpenOptions())
        var loop = ToolLoop(model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil))
        let presenter = ToolPresenter(place: ToolPresenting.Place(scene: scene, pictures: pictures))
        var turn = Turn(prompt: "p", sent: Date())
        var events: [TurnEvent] = []
        try await loop.run("bigger, and show me", scene: scene, tools: &tools, over: recorded, pictures: pictures) { events.append($0) }
        for event in events { presenter.take(event).forEach { turn.apply($0) } }
        let calls = turn.blocks.compactMap { block -> ToolCall? in
            if case .tool(let call) = block.kind { return call } else { return nil }
        }
        XCTAssertEqual(calls.map(UnderlingToolText.header), ["Edit movie", "Draw frame at 0.5 s"])
        guard case .diff(let old, let new)? = calls.first?.presentation?.body else { return XCTFail("no diff") }
        XCTAssertEqual(old, text)
        XCTAssertEqual(new, try String(contentsOf: scene, encoding: .utf8))
        let picture = AnthropicAPI.picture(callID: calls[1].id, in: pictures)
        XCTAssertEqual(calls[1].presentation?.body, .image(path: picture.path))
        XCTAssertNotNil(NSImage(contentsOf: picture))
    }
}
