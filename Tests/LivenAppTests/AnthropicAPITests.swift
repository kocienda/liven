import AppKit
import Underling
import LivenAppCore
import LivenKit
import XCTest

/// The API connection's plain logic, with no network: the request body, the event-stream reader, and the tool loop,
/// run over event streams in the API's documented shape (`Fixtures/api/`) against a real scene file on disk.
final class AnthropicAPITests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/api")
    let original = "size = [200, 100]\nend = 1\n\n# the block, which stays put\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [100, 50]\nsize = [40, 40]\n"
    var scene: URL!

    override func setUpWithError() throws {
        scene = FileManager.default.temporaryDirectory.appendingPathComponent("liven-api-\(UUID().uuidString).toml")
        try Data(original.utf8).write(to: scene)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scene)
    }

    func stream(_ name: String) throws -> [String] {
        try String(contentsOf: fixtures.appendingPathComponent(name + ".sse"), encoding: .utf8).components(separatedBy: "\n")
    }

    /// Answers each request with the next stream, and keeps the bodies it was sent.
    final class Recorded: MessageStream {
        var streams: [[String]]
        var bodies: [[String: Any]] = []
        init(_ streams: [[String]]) { self.streams = streams }
        func lines(_ body: [String: Any]) async throws -> AsyncThrowingStream<String, Error> {
            bodies.append(body)
            let next = streams.isEmpty ? [] : streams.removeFirst()
            return AsyncThrowingStream { continuation in
                for line in next { continuation.yield(line) }
                continuation.finish()
            }
        }
    }

    func tools() throws -> SceneTools {
        SceneTools(file: try SceneFile(contentsOf: scene), options: OpenOptions())
    }

    /// A turn for a prompt, to take the loop's report.
    func turn() -> Turn { Turn(prompt: "p", sent: Date(timeIntervalSinceReferenceDate: 0)) }

    /// The tool calls a turn made.
    func calls(_ turn: Turn) -> [ToolCall] {
        turn.blocks.compactMap { block in
            if case .tool(let call) = block.kind { return call } else { return nil }
        }
    }

    /// Tooled's manner, named by its style rather than read as the fallback, its text `text` in place of its
    /// `manner.md`.
    func tooled(_ text: String) throws -> Manner {
        let tooled = try XCTUnwrap(Manner.of(style: "tooled", styles: nil))
        return Manner(name: tooled.name, rules: tooled.rules, shape: tooled.shape, text: text, folder: tooled.folder)
    }

    /// The manner's rules for drawing a thing follow the reference in its cached block, cut before what the engine
    /// lacks; with none, the block ends on the reference as before.
    func testTheMannerFollowsTheReferenceInItsBlock() throws {
        let manner = try tooled("# Tooled\n\n## The rules\n\nevery line is a cut\n\n## Known gaps in the engine\n\n- No `wobble`.\n")
        let system = AnthropicAPI.system(reference: "# Liven", manner: manner)
        XCTAssertEqual(system.count, 3)
        let first = try XCTUnwrap(system[0]["text"] as? String)
        XCTAssertTrue(first.hasPrefix("The reference for Liven's movie and style files:\n\n# Liven\n\nTooled, the drawing manner of the movie's style:"))
        XCTAssertTrue((AnthropicAPI.system(reference: "# Liven", manner: manner, own: false)[0]["text"] as? String)?.contains("\n\nTooled, the drawing manner the cast falls back to:") == true)
        XCTAssertTrue(first.hasSuffix("## The rules\n\nevery line is a cut"))
        XCTAssertFalse(first.contains("No `wobble`"))
        XCTAssertTrue((AnthropicAPI.system(reference: "# Liven")[0]["text"] as? String)?.hasSuffix("# Liven") == true)
        XCTAssertTrue((AnthropicAPI.system(reference: nil, manner: manner).first?["text"] as? String)?.contains("Tooled") == false)
    }

    /// A cast member's request is told the part of the reference a cast member is drawn from, Tooled, the kinds of shape and three
    /// members whole, then that its job is to draw the member and nothing else, by the loop of drawing alone on both
    /// grounds with its own tools; nothing of motion, the cast or taking. The scene's request is unchanged by it.
    func testTheCastMemberSystemSaysToDrawTheMemberAndNothingElse() throws {
        let manner = try tooled("# Tooled\n\n## The rules\n\nevery line is a cut\n\n## Known gaps in the engine\n\n- No `wobble`.\n")
        let reference = "# Liven\n\n### Names\n\nids\n\n### Cast members\n\nmembers\n\n### Clocks: a group's own time\n\nclocks\n\n### The shapes\n\nshapes\n\n#### Writing by hand\n\npen\n"
        let system = AnthropicAPI.castMemberSystem(reference: reference, manner: manner, withheld: ["pill"])
        XCTAssertEqual(system.count, 3)
        let first = try XCTUnwrap(system[0]["text"] as? String)
        XCTAssertTrue(first.contains(Reference.castMember(reference)))
        XCTAssertFalse(first.contains("clocks") || first.contains("pen\n"))
        XCTAssertTrue(first.hasSuffix("## The rules\n\nevery line is a cut"))
        let second = try XCTUnwrap(system[1]["text"] as? String)
        XCTAssertTrue(second.contains(ShapeKinds.listing) && second.contains(ClaudeCode.members(manner)))
        let told = try XCTUnwrap(system[2]["text"] as? String)
        XCTAssertNotNil(system[2]["cache_control"])
        XCTAssertTrue(told.contains("The user is looking at a cast member in the app: a member of the cast"))
        XCTAssertTrue(told.contains("gives the member's file's path"))
        for part in [ClaudeCode.overStarter, ClaudeCode.stillness, ClaudeCode.castMemberNaming, ClaudeCode.castMemberDrawing(manner), ClaudeCode.stillLettering, ClaudeCode.stillScripting,
                     ClaudeCode.castMemberGuiding("give draw_cast_member `guides: true`"), try XCTUnwrap(ClaudeCode.withholding(["pill"]))] {
            XCTAssertTrue(told.contains(part), part)
        }
        XCTAssertTrue(told.contains("replace_in_cast_member") && told.contains("write_cast_member"))
        XCTAssertTrue(told.contains("Work by a loop of write, draw alone, look and fix."))
        // Tooled has one look, so the loop draws the cast member on its one ground.
        XCTAssertTrue(told.contains("draw the cast member standing alone on its ground, call draw_cast_member with `ground` `day`, and look at it before you report"))
        XCTAssertFalse(told.contains("call it again with `ground` `night`"))
        XCTAssertTrue(told.contains("call draw_cast_member with `form` `small` or `mark`"))
        for word in ["scene file", "replace_in_scene", "write_scene", "draw_frame", "narration", "[beats]", "behave", "behavior", "named move", "`enter",
                     "curve", "Bingo", "pacing", "Each message lists the cast", "take_member", "Shared", "External Cast", "marker", "Score", "write-on", "handwrite", "evaluate_formula", "trace_values"] {
            XCTAssertFalse(told.contains(word), word)
        }
        // The scene's request says none of it.
        let scene = try XCTUnwrap(AnthropicAPI.system(reference: nil).last?["text"] as? String)
        XCTAssertFalse(scene.contains(ClaudeCode.stillness))
        XCTAssertTrue(scene.contains(ClaudeCode.lettering) && scene.contains(ClaudeCode.drawing(nil, own: true)) && scene.contains(ClaudeCode.scripting))
    }

    /// A cast member beside a scene in a `props/` folder, with a small form, for the cast member's tools.
    func castMemberFile() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-api-cast-member-\(UUID().uuidString)/props")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let castMember = folder.appendingPathComponent("box.toml")
        try Data("""
            about = "a box"
            height = 100
            lines = "scale"

            [[shape]]
            id = "box"
            kind = "rect"
            color = "cobalt"
            at = [0, 0]
            size = [80, 80]

            [form.small]
            height = 30
            under = 50

            [[form.small.shape]]
            kind = "rect"
            color = "cobalt"
            at = [0, 0]
            size = [24, 24]

            """.utf8).write(to: castMember)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        return castMember
    }

    /// A cast member's request is sent with the cast member's tools alone, and its turn names the cast member file as a cast member.
    func testACastMembersRequestCarriesTheCastMembersToolsAndNamesItACastMember() async throws {
        let castMember = try castMemberFile()
        var tools = SceneTools(file: try SceneFile(contentsOf: castMember), options: OpenOptions(), castMember: true)
        XCTAssertEqual(tools.offered.map { $0["name"] as? String }, ["replace_in_cast_member", "write_cast_member", "draw_cast_member", "list_fonts"])
        let recorded = Recorded([try stream("done")])
        var loop = ToolLoop(model: "claude-opus-5-5", system: AnthropicAPI.castMemberSystem(reference: nil))
        var turn = turn()
        try await loop.run("draw a box", scene: castMember, tools: &tools, over: recorded) { turn.apply($0) }
        let body = try XCTUnwrap(recorded.bodies.first)
        XCTAssertEqual((body["tools"] as? [[String: Any]])?.map { $0["name"] as? String }, ["replace_in_cast_member", "write_cast_member", "draw_cast_member", "list_fonts"])
        let messages = try XCTUnwrap(body["messages"] as? [[String: Any]])
        let asked = try XCTUnwrap((messages[0]["content"] as? [[String: Any]])?.first?["text"] as? String)
        XCTAssertTrue(asked.hasPrefix("The member's file is `\(castMember.path)`."))
        XCTAssertTrue(((body["system"] as? [[String: Any]])?.last?["text"] as? String)?.contains(ClaudeCode.stillness) == true)
        // A scene's request is as it was.
        XCTAssertTrue((AnthropicAPI.userTurn(prompt: "p", scene: scene, text: "") ["content"] as? [[String: Any]])?.last?["text"] as? String == "The movie file is `\(scene.path)`. It holds:\n\n(The file is empty.)\n\nNothing is selected on the Stage.\n\np")
    }

    /// draw_cast_member draws a person in an expression of its face set, and says what the engine refuses: an
    /// expression the set lacks, and one asked of a member with no face.
    func testDrawCastMemberDrawsAPersonInAnExpression() throws {
        let neomod = try XCTUnwrap(StyleFolder.carried.first { $0.name == "neomod" })
        var tools = SceneTools(file: try SceneFile(contentsOf: try XCTUnwrap(neomod.member("adult"))), options: OpenOptions(), castMember: true)
        let rest = tools.run("draw_cast_member", [:])
        XCTAssertFalse(rest.isError, rest.answer)
        let worried = tools.run("draw_cast_member", ["expression": "worried"])
        XCTAssertFalse(worried.isError, worried.answer)
        XCTAssertTrue(worried.answer.hasSuffix("at its own height, in the expression `worried`:"), worried.answer)
        XCTAssertNotNil(worried.picture)
        XCTAssertNotEqual(worried.picture, rest.picture)
        let unknown = tools.run("draw_cast_member", ["expression": "wrried"])
        XCTAssertTrue(unknown.isError)
        XCTAssertTrue(unknown.answer.hasPrefix("Not drawn: the engine refuses the cast member:"), unknown.answer)
        XCTAssertTrue(unknown.answer.contains("is no expression"), unknown.answer)
        XCTAssertEqual(tools.run("draw_cast_member", ["expression": 3]).answer, "draw_cast_member takes `expression`, an expression's name.")
        var lamp = SceneTools(file: try SceneFile(contentsOf: try castMemberFile()), options: OpenOptions(), castMember: true)
        let faceless = lamp.run("draw_cast_member", ["expression": "worried"])
        XCTAssertTrue(faceless.isError)
        XCTAssertTrue(faceless.answer.contains("has no `[face]`"), faceless.answer)
        for tools in [AnthropicAPI.tools, AnthropicAPI.castMemberTools] {
            let draw = try XCTUnwrap(tools.first { $0["name"] as? String == "draw_cast_member" })
            let properties = try XCTUnwrap((draw["input_schema"] as? [String: Any])?["properties"] as? [String: Any])
            XCTAssertNotNil(properties["expression"])
        }
    }

    /// The cast member's tools draw it alone on its manner's ground and in each form, write it and check it, and refuse the
    /// scene's. Tooled has one look, so a night asked for is its one ground.
    func testTheCastMembersToolsDrawWriteAndRefuseTheScenes() throws {
        let castMember = try castMemberFile()
        var tools = SceneTools(file: try SceneFile(contentsOf: castMember), options: OpenOptions(), castMember: true)
        let day = tools.run("draw_cast_member", [:])
        XCTAssertFalse(day.isError, day.answer)
        XCTAssertEqual(day.answer, "The cast member on its manner's one ground, at its own height:")
        let night = tools.run("draw_cast_member", ["ground": "night"])
        XCTAssertFalse(night.isError, night.answer)
        XCTAssertNotNil(day.picture)
        XCTAssertEqual(day.picture, night.picture)
        let small = tools.run("draw_cast_member", ["form": "small"])
        XCTAssertEqual(small.answer, "The cast member on its manner's one ground, in its `small` form, 30 px tall:")
        XCTAssertNotEqual(small.picture, day.picture)
        XCTAssertEqual(tools.run("draw_cast_member", ["form": "full"]).answer, "The cast member on its manner's one ground, in its full form, 100 px tall:")
        XCTAssertEqual(tools.run("draw_cast_member", ["form": "mark"]).answer, "The cast member has no form `mark`; its forms are `full`, `small`.")
        XCTAssertTrue(tools.run("draw_cast_member", ["form": "small", "size": 40]).isError)
        XCTAssertTrue(tools.run("draw_cast_member", ["ground": "dusk"]).isError)
        XCTAssertEqual(tools.run("draw_cast_member", ["size": 60]).answer, "The cast member on its manner's one ground, 60 px tall:")
        // A scene's tools are not the cast member's.
        for name in ["replace_in_scene", "write_scene", "draw_frame", "take_member", "read_narration", "write_member"] {
            XCTAssertEqual(tools.run(name, [:]).answer, "There is no tool `\(name)`.", name)
        }
        // A change is checked as the cast member drawn alone and saved; one the engine refuses is not.
        let changed = tools.run("replace_in_cast_member", ["old": "size = [80, 80]", "new": "size = [90, 80]"])
        XCTAssertFalse(changed.isError, changed.answer)
        XCTAssertTrue(changed.answer.hasPrefix("Saved. The checker reads it as:"))
        XCTAssertTrue(try String(contentsOf: castMember, encoding: .utf8).contains("size = [90, 80]"))
        let refused = tools.run("write_cast_member", ["text": "height = -1\n"])
        XCTAssertTrue(refused.isError)
        XCTAssertTrue(refused.answer.hasPrefix("Not saved"), refused.answer)
        XCTAssertTrue(try String(contentsOf: castMember, encoding: .utf8).contains("size = [90, 80]"))
    }

    /// A scene's assistant makes a missing member as a cast member beside the scene: write_member writes `props/<name>.toml`
    /// once it reads alone and refuses any name that would reach outside that folder, and draw_cast_member draws it alone.
    func testASceneWritesAMemberBesideItAndDrawsItAlone() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-member-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let scene = folder.appendingPathComponent("card.liven")
        let sceneText = "size = [400, 300]\n"
        try Data(sceneText.utf8).write(to: scene)
        var tools = SceneTools(file: try SceneFile(contentsOf: scene), options: OpenOptions())
        // Tooled's folder, a member whose small form is drawn 48 px tall.
        let member = try String(contentsOf: try XCTUnwrap(StyleFolder.carried.first { $0.name == "tooled" }?.member("folder")), encoding: .utf8)

        XCTAssertTrue(tools.run("draw_cast_member", ["name": "crate"]).answer.hasPrefix("Not drawn: there is no cast member `crate` beside the movie"))
        let written = tools.run("write_member", ["name": "crate", "text": member])
        XCTAssertFalse(written.isError, written.answer)
        XCTAssertTrue(written.answer.hasPrefix("Saved `props/crate.toml` beside the movie. The checker reads it as:"), written.answer)
        let file = folder.appendingPathComponent("props/crate.toml")
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), member)
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), sceneText, "the movie file is not changed")

        let day = tools.run("draw_cast_member", ["name": "crate"])
        XCTAssertEqual(day.answer, "The cast member `crate` on its manner's one ground, at its own height:")
        let night = tools.run("draw_cast_member", ["name": "crate", "ground": "night", "form": "small"])
        XCTAssertEqual(night.answer, "The cast member `crate` on its manner's one ground, in its `small` form, 72 px tall:")
        XCTAssertNotNil(day.picture)
        XCTAssertNotEqual(day.picture, night.picture)

        // A name that reaches outside `props/` is refused and nothing is written; nor is one the engine refuses.
        for name in ["../card", "a/b", "x.toml"] {
            let refused = tools.run("write_member", ["name": name, "text": member])
            XCTAssertTrue(refused.isError, name)
            XCTAssertTrue(refused.answer.hasSuffix("It is written into `props/` beside the movie and nowhere else."), refused.answer)
        }
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), sceneText)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent("props").path), ["crate.toml"])
        let broken = tools.run("write_member", ["name": "crate", "text": "height = -1\n"])
        XCTAssertTrue(broken.isError)
        XCTAssertTrue(broken.answer.hasPrefix("Not saved: the engine refuses it"), broken.answer)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), member)
    }

    func testTheRequestAsksForHighEffortWithFallbacksAndCachesTheReference() throws {
        let system = AnthropicAPI.system(reference: "# Liven")
        let body = AnthropicAPI.body(model: "claude-opus-5-5", system: system, messages: [])
        XCTAssertEqual(body["model"] as? String, "claude-opus-5-5")
        XCTAssertEqual(body["stream"] as? Bool, true)
        XCTAssertEqual((body["output_config"] as? [String: Any])?["effort"] as? String, "high")
        XCTAssertEqual(body["fallbacks"] as? String, "default")
        XCTAssertNil(body["thinking"])
        let tools = try XCTUnwrap(body["tools"] as? [[String: Any]])
        XCTAssertEqual(tools.map { $0["name"] as? String }, ["replace_in_scene", "write_scene", "draw_frame", "take_member", "list_fonts", "evaluate_formula", "trace_values", "read_narration", "write_member", "draw_cast_member", "write_treatment", "write_script", "propose_choices"])
        XCTAssertTrue(tools.allSatisfy { $0["eager_input_streaming"] as? Bool == true })
        // The reference comes first, then the curves and moves, and the breakpoint is on the last system block, so
        // all are cached.
        XCTAssertEqual(system.count, 3)
        XCTAssertTrue((system[0]["text"] as? String)?.hasSuffix("# Liven") == true)
        // Bingo is given with the motion, and the rule against scripts with the instructions.
        let said = system.compactMap { $0["text"] as? String }.joined(separator: "\n")
        XCTAssertTrue((system[1]["text"] as? String)?.contains(try XCTUnwrap(Bingo.listing.first)) == true)
        XCTAssertTrue(said.contains(ClaudeCode.scripting))
        // The behaviors are given with the motion, and the rule to use one first with the instructions.
        XCTAssertTrue(said.contains(ClaudeCode.behaving))
        // And how a script is broken down and a thing drawn in a shot, in the API's own words: no command is named.
        XCTAssertTrue(said.contains(ClaudeCode.breakingDown))
        let working = ClaudeCode.shotWorking(listing: ClaudeCode.shotsListed, cards: ClaudeCode.cardsDrawn)
        XCTAssertTrue(said.contains(working))
        XCTAssertTrue(working.contains("the shots are listed with each message") && working.contains("`draw_frame` draws the camera's cards"))
        XCTAssertFalse(working.contains("liven"))
        // The new kinds are told through the API in the very words Claude Code is told them.
        XCTAssertTrue(said.contains("A lower third is an `overlay` with `scrim = { opacity = 0 }`"))
        XCTAssertTrue(working.contains("A `pip` shot's things are drawn on the full frame") && working.contains("a `footage` shot holds nothing"))
        // So is the instruction for timing to a narration, asking through the API's tools.
        XCTAssertTrue(said.contains(ClaudeCode.pacing(words: "call read_narration", find: "call read_narration with the phrase",
                                                      check: "read the checker's summary each change answers with, its markers among it", trace: "call trace_values with the thing's name")))
        XCTAssertTrue((system[1]["text"] as? String)?.contains("\norbit         Circles a point or a thing") == true)
        XCTAssertTrue((system[1]["text"] as? String)?.contains("The behaviors a shape, sprite or group can `behave` by:") == true)
        XCTAssertNil(system[0]["cache_control"])
        let motion = try XCTUnwrap(system[1]["text"] as? String)
        XCTAssertTrue(motion.contains("spring-snappy"))
        XCTAssertTrue(motion.contains("  pulse"))
        XCTAssertNil(system[1]["cache_control"])
        XCTAssertEqual((system[2]["cache_control"] as? [String: String])?["type"], "ephemeral")
        // The model is told to name what it makes, and to draw a frame and look at it.
        let told = try XCTUnwrap(system[2]["text"] as? String)
        XCTAssertTrue(told.contains(ClaudeCode.naming))
        XCTAssertTrue(told.contains(ClaudeCode.lettering))
        XCTAssertTrue(told.contains(ClaudeCode.drawing(nil, own: true)))
        XCTAssertTrue(told.contains("call draw_frame"))
        XCTAssertTrue(told.contains("call take_member with its name"))
        XCTAssertTrue(told.contains("To find a face the user has not named, call list_fonts"))
        XCTAssertTrue(told.contains("draw a frame of it and look before you finish"))
        XCTAssertTrue(told.contains(ClaudeCode.guiding("give draw_frame `guides: true`")))
        XCTAssertTrue(told.contains("call evaluate_formula with the formula"))
        XCTAssertTrue(told.contains("check it by reading the number before you finish"))
        let drawFrame = try XCTUnwrap(tools.first { $0["name"] as? String == "draw_frame" })
        let properties = try XCTUnwrap((drawFrame["input_schema"] as? [String: Any])?["properties"] as? [String: Any])
        XCTAssertEqual((properties["guides"] as? [String: Any])?["type"] as? String, "boolean")
        XCTAssertEqual((properties["state"] as? [String: Any])?["type"] as? String, "string")
        XCTAssertTrue(told.contains("give draw_frame `state`"))
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: body))

        let headers = AnthropicAPI.headers(key: "k", model: "claude-opus-5-5")
        XCTAssertEqual(headers["x-api-key"], "k")
        XCTAssertEqual(headers["anthropic-version"], "2026-10-21")
        XCTAssertEqual(headers["anthropic-beta"], "server-side-fallback-2026-07-01")
        // A model without server-side fallbacks is asked without them.
        XCTAssertNil(AnthropicAPI.headers(key: "k", model: "claude-haiku-5-5")["anthropic-beta"])
        XCTAssertNil(AnthropicAPI.body(model: "claude-haiku-5-5", system: system, messages: [])["fallbacks"])
    }

    func testTheReaderKeepsEveryBlockAsSentAndReadsTheToolCall() throws {
        var reader = MessageReader(scene: "hello.toml")
        let events = try stream("change").flatMap { reader.read($0) }
        XCTAssertEqual(events, [
            .model("claude-opus-5-5"),
            .thinking(""),
            .text("I'll make "),
            .text("the block bigger."),
            .toolStarted(id: "toolu_01", name: "replace_in_scene"),
            .toolInput(id: "toolu_01", input: #"{"new":"size = [60, 60]","old":"size = [40, 40]"}"#, target: "hello.toml"),
            // The input counts from message_start, with message_delta's output over its first token.
            .usage(Usage(input: 120, cacheWrite: 8880, cacheRead: 0, output: 80)),
        ])
        XCTAssertEqual(reader.stopReason, "tool_use")
        XCTAssertEqual(reader.calls.count, 1)
        XCTAssertEqual(reader.calls.first?.name, "replace_in_scene")
        XCTAssertEqual(reader.calls.first?.input?["old"] as? String, "size = [40, 40]")
        let content = try XCTUnwrap(reader.turn["content"] as? [[String: Any]])
        XCTAssertEqual(content.map { $0["type"] as? String }, ["thinking", "text", "tool_use"])
        XCTAssertEqual(content[0]["signature"] as? String, "EqQBCkgIARABGAIi")
        XCTAssertEqual(content[2]["input"] as? [String: String], ["old": "size = [40, 40]", "new": "size = [60, 60]"])
    }

    func testTheReaderKeepsAnOnDemandCompactionBlockExactlyAsItCame() throws {
        var reader = MessageReader(scene: "hello.toml")
        let events = try stream("compact").flatMap { reader.read($0) }
        // The block says nothing in the reply as it arrives; the zero usage is the response's own.
        XCTAssertEqual(events, [.model("claude-opus-5-5"), .usage(Usage(input: 0, cacheWrite: 0, cacheRead: 0, output: 0))])
        XCTAssertEqual(reader.stopReason, "compaction")
        let block = try XCTUnwrap(reader.compaction)
        XCTAssertEqual(block as NSDictionary, [
            "type": "compaction",
            "content": "Summary of the conversation: the movie is hello.liven; the user made the block 60 pixels square.",
            "signature": "EuYBCkQYcompact",
        ] as NSDictionary)
        // Sent back as it came: the turn holds the block and nothing added to it.
        let content = try XCTUnwrap(reader.turn["content"] as? [[String: Any]])
        XCTAssertEqual(content.count, 1)
        XCTAssertEqual(content[0] as NSDictionary, block as NSDictionary)
        XCTAssertTrue(reader.text.isEmpty)
    }

    func testTheReaderFillsAThresholdCompactionFromItsDeltaAndPassesOverAnUnwrittenOne() throws {
        var reader = MessageReader()
        let events = try stream("compact-threshold").flatMap { reader.read($0) }
        XCTAssertTrue(events.contains(.text("Carrying on.")))
        XCTAssertEqual(reader.compaction as NSDictionary?, ["type": "compaction", "content": "Summary of the conversation so far."] as NSDictionary)
        let content = try XCTUnwrap(reader.turn["content"] as? [[String: Any]])
        XCTAssertEqual(content.map { $0["type"] as? String }, ["compaction", "text"])
        // A block whose summary was never written is no compaction to take up.
        var unwritten = MessageReader()
        _ = try stream("compact-threshold").filter { !$0.contains("compaction_delta") }.flatMap { unwritten.read($0) }
        XCTAssertNil(unwritten.compaction)
    }

    /// A conversation of one prompt and its answer, as the loop leaves it.
    let conversation: [[String: Any]] = [
        ["role": "user", "content": [["type": "text", "text": "make the block bigger"]]],
        ["role": "assistant", "content": [["type": "text", "text": "The block is now 60 pixels square."]]],
    ]

    /// A compaction's request is the history as last sent, with the same system, tools and effort, the compaction
    /// asked for with Liven's instructions and the user's focus after them, and the beta beside any other.
    func testACompactionRequestCarriesTheHistoryWithLivensInstructions() async throws {
        let system = AnthropicAPI.system(reference: nil)
        for (model, focus) in [("claude-opus-5-5", nil), ("claude-haiku-4-5", "the dog's walk"), ("claude-sonnet-5-5", "  ")] as [(String, String?)] {
            let recorded = Recorded([try stream("compact")])
            var loop = ToolLoop(history: conversation, model: model, effort: "high", system: system)
            _ = try await loop.compact(focus: focus, tools: AnthropicAPI.tools, over: recorded)
            let body = try XCTUnwrap(recorded.bodies.first)
            XCTAssertEqual(body["model"] as? String, model)
            XCTAssertEqual((body["messages"] as? [[String: Any]]).map { $0 as NSArray }, conversation as NSArray)
            XCTAssertEqual((body["system"] as? [[String: Any]]).map { $0 as NSArray }, system as NSArray)
            XCTAssertEqual((body["tools"] as? [[String: Any]])?.map { $0["name"] as? String }, AnthropicAPI.tools.map { $0["name"] as? String })
            XCTAssertEqual((body["output_config"] as? [String: Any])?["effort"] as? String, "high")
            XCTAssertNil(body["context_management"])
            let compaction = try XCTUnwrap(body["compaction"] as? [String: Any])
            XCTAssertEqual(compaction["type"] as? String, "summarize")
            let instructions = try XCTUnwrap(compaction["instructions"] as? String)
            XCTAssertLessThanOrEqual(instructions.count, 16_384)
            XCTAssertTrue(instructions.hasPrefix(AnthropicAPI.compactionInstructions()))
            XCTAssertTrue(instructions.contains("the movie file's path") && instructions.contains("call no tool"))
            XCTAssertEqual(instructions.hasSuffix("keep in particular: the dog's walk"), focus == "the dog's walk")
            XCTAssertEqual(instructions == AnthropicAPI.compactionInstructions(), focus != "the dog's walk")
            XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: body))
            XCTAssertTrue(AnthropicAPI.carriesCompaction(body))
        }
        // The beta goes beside the fallbacks' where the model takes them, and alone where it does not.
        XCTAssertEqual(AnthropicAPI.headers(key: "k", model: "claude-opus-5-5", compaction: true)["anthropic-beta"], "server-side-fallback-2026-07-01,compact-2026-09-04")
        XCTAssertEqual(AnthropicAPI.headers(key: "k", model: "claude-haiku-4-5", compaction: true)["anthropic-beta"], "compact-2026-09-04")
        // An ordinary request with no block asks for no beta of compaction.
        XCTAssertFalse(AnthropicAPI.carriesCompaction(AnthropicAPI.body(model: "claude-opus-5-5", system: system, messages: conversation)))
    }

    /// The summary's block becomes the whole history, an assistant message of its own sent back exactly as it came,
    /// and every later request carries it and so the beta.
    func testACompactionsBlockBecomesTheWholeHistory() async throws {
        var tools = try tools()
        let recorded = Recorded([try stream("compact"), try stream("done")])
        var loop = ToolLoop(history: conversation, model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil), lastUsage: Usage(input: 10, cacheWrite: 400, cacheRead: 9000, output: 50))
        let outcome = try await loop.compact(tools: tools.offered, over: recorded)
        XCTAssertEqual(outcome, .compacted(before: 9460, summary: 40))
        XCTAssertNil(loop.lastUsage)
        let block: [String: Any] = ["type": "compaction", "content": "Summary of the conversation: the movie is hello.liven; the user made the block 60 pixels square.", "signature": "EuYBCkQYcompact"]
        XCTAssertEqual(loop.history as NSArray, [["role": "assistant", "content": [block]]] as NSArray)
        try await loop.run("now make it red", scene: scene, tools: &tools, over: recorded) { _ in }
        let next = try XCTUnwrap(recorded.bodies.last)
        let messages = try XCTUnwrap(next["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.map { $0["role"] as? String }, ["assistant", "user"])
        XCTAssertEqual(messages[0] as NSDictionary, ["role": "assistant", "content": [block]] as NSDictionary)
        XCTAssertNil(next["compaction"])
        XCTAssertTrue(AnthropicAPI.carriesCompaction(next))
        XCTAssertEqual(loop.history.map { $0["role"] as? String }, ["assistant", "user", "assistant"])
    }

    /// A response with no summary leaves the history as it was and says why, from its stop reason; nothing is asked
    /// of an empty conversation or one ending in a call with no answer.
    func testACompactionWithNoSummaryLeavesTheHistory() async throws {
        let unwritten = [
            "data: {\"type\":\"message_start\",\"message\":{\"model\":\"claude-opus-5-5\",\"usage\":{\"input_tokens\":0,\"output_tokens\":0}}}",
            "data: {\"type\":\"content_block_start\",\"index\":0,\"content_block\":{\"type\":\"compaction\",\"content\":\"\",\"signature\":\"\"}}",
            "data: {\"type\":\"content_block_stop\",\"index\":0}",
            "data: {\"type\":\"message_delta\",\"delta\":{\"stop_reason\":\"max_tokens\"},\"usage\":{\"output_tokens\":0}}",
        ]
        let recorded = Recorded([unwritten])
        var loop = ToolLoop(history: conversation, model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil), lastUsage: Usage(input: 700_000))
        let kept = try await loop.compact(tools: nil, over: recorded)
        // An empty summary is no compaction to take up.
        XCTAssertEqual(kept, .kept("the summary ran past its length"))
        XCTAssertEqual(loop.history as NSArray, conversation as NSArray)
        XCTAssertEqual(loop.lastUsage, Usage(input: 700_000))
        XCTAssertEqual(AnthropicAPI.noSummary(stopReason: "model_context_window_exceeded"), "the conversation is too long for the model to summarize")
        XCTAssertEqual(AnthropicAPI.noSummary(stopReason: "end_turn"), "the API sent back no summary")

        var empty = ToolLoop(model: "claude-opus-5-5", system: [])
        let none = Recorded([])
        let nothing = try await empty.compact(tools: nil, over: none)
        XCTAssertEqual(nothing, .kept("there is no conversation yet"))
        var pending = ToolLoop(history: conversation + [["role": "assistant", "content": [["type": "tool_use", "id": "t1", "name": "draw_frame", "input": [:] as [String: Any]]]]], model: "claude-opus-5-5", system: [])
        let unanswered = try await pending.compact(tools: nil, over: none)
        XCTAssertEqual(unanswered, .kept("the last turn has a tool call with no answer yet"))
        XCTAssertTrue(none.bodies.isEmpty)
    }

    /// The trigger is 60% of the model's window, read from the last request's tokens, input, cache and output alike;
    /// a model whose window is unknown is never compacted by it.
    func testTheTriggerIsSixtyPercentOfTheModelsWindow() async throws {
        XCTAssertFalse(AnthropicAPI.wantsCompaction(Usage(input: 1, cacheWrite: 99_999, cacheRead: 400_000, output: 99_999), model: "claude-opus-5-5"))
        XCTAssertTrue(AnthropicAPI.wantsCompaction(Usage(input: 1, cacheWrite: 99_999, cacheRead: 400_000, output: 100_000), model: "claude-opus-5-5"))
        XCTAssertTrue(AnthropicAPI.wantsCompaction(Usage(cacheRead: 120_000), model: "claude-haiku-4-5-20251001"))
        XCTAssertFalse(AnthropicAPI.wantsCompaction(Usage(cacheRead: 119_999), model: "claude-haiku-4-5"))
        XCTAssertFalse(AnthropicAPI.wantsCompaction(Usage(cacheRead: 900_000), model: "claude-unknown"))
        XCTAssertFalse(AnthropicAPI.wantsCompaction(nil, model: "claude-opus-5-5"))

        // Past it, the next prompt compacts first and goes on the summary; its own tokens are the last usage after.
        var tools = try tools()
        let recorded = Recorded([try stream("compact"), try stream("done")])
        var loop = ToolLoop(history: conversation, model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil), lastUsage: Usage(cacheRead: 650_000))
        var turn = turn()
        try await loop.run("now make it red", scene: scene, tools: &tools, over: recorded) { turn.apply($0) }
        XCTAssertEqual(recorded.bodies.count, 2)
        XCTAssertNotNil(recorded.bodies[0]["compaction"])
        XCTAssertEqual((recorded.bodies[1]["messages"] as? [[String: Any]])?.first?["role"] as? String, "assistant")
        XCTAssertEqual(loop.history.count, 3)
        XCTAssertNotNil(loop.lastUsage)
        XCTAssertFalse(turn.replyText.contains("not compacted"))

        // Under it, the prompt goes on the history as it is.
        let plain = Recorded([try stream("done")])
        var under = ToolLoop(history: conversation, model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil), lastUsage: Usage(cacheRead: 10_000))
        try await under.run("now make it red", scene: scene, tools: &tools, over: plain) { _ in }
        XCTAssertEqual(plain.bodies.count, 1)
        XCTAssertNil(plain.bodies[0]["compaction"])
        XCTAssertEqual(under.history.count, 4)

        // A compaction with no summary says so, and the prompt goes all the same.
        let failing = Recorded([[], try stream("done")])
        var refused = ToolLoop(history: conversation, model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil), lastUsage: Usage(cacheRead: 650_000))
        var said = self.turn()
        try await refused.run("now make it red", scene: scene, tools: &tools, over: failing) { said.apply($0) }
        XCTAssertTrue(said.replyText.hasPrefix("The conversation was not compacted: the API sent back no summary."))
        XCTAssertEqual(refused.history.count, 4)
    }

    func testAPromptChangesTheSceneThroughAToolAndSaysWhatItDid() async throws {
        var tools = try tools()
        let recorded = Recorded([try stream("change"), try stream("done")])
        var loop = ToolLoop(model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil))
        var turn = turn()
        try await loop.run("make the block bigger", scene: scene, tools: &tools, over: recorded) { turn.apply($0) }
        // What it said, the call with its scene, its input and the tool's answer, and the two requests' tokens.
        XCTAssertEqual(turn.model, "claude-opus-5-5")
        XCTAssertEqual(turn.replyText, "I'll make the block bigger.\n\nThe block is now 60 pixels square.")
        let call = try XCTUnwrap(calls(turn).first)
        XCTAssertEqual(call.name, "replace_in_scene")
        XCTAssertEqual(call.target, scene.lastPathComponent)
        XCTAssertEqual(call.state, .done)
        XCTAssertTrue(call.result?.hasPrefix("Saved. The checker reads it as:") == true)
        XCTAssertEqual(turn.tokens, (120 + 8880 + 80) + (200 + 9000 + 12))
        XCTAssertEqual(turn.context, 200 + 9000 + 12)
        // Saved at once, only the line the change names moved, the comment kept.
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), original.replacingOccurrences(of: "size = [40, 40]", with: "size = [60, 60]"))

        XCTAssertEqual(recorded.bodies.count, 2)
        let first = try XCTUnwrap(recorded.bodies[0]["messages"] as? [[String: Any]])
        let asked = try XCTUnwrap((first[0]["content"] as? [[String: Any]])?.first?["text"] as? String)
        XCTAssertTrue(asked.contains("`\(scene.path)`"))
        XCTAssertTrue(asked.contains("# the block, which stays put"))
        XCTAssertTrue(asked.hasSuffix("make the block bigger"))
        // The second request sends the turn back as it came, thinking and all, and the tool's answer after it.
        let second = try XCTUnwrap(recorded.bodies[1]["messages"] as? [[String: Any]])
        XCTAssertEqual(second.map { $0["role"] as? String }, ["user", "assistant", "user"])
        XCTAssertEqual(((second[1]["content"] as? [[String: Any]])?.first)?["signature"] as? String, "EqQBCkgIARABGAIi")
        let result = try XCTUnwrap((second[2]["content"] as? [[String: Any]])?.first)
        XCTAssertEqual(result["tool_use_id"] as? String, "toolu_01")
        XCTAssertNil(result["is_error"])
        XCTAssertTrue((result["content"] as? String)?.hasPrefix("Saved. The checker reads it as:") == true)
        // The conversation is kept for the document's next prompt.
        XCTAssertEqual(loop.history.count, 4)
    }

    func testAChangeThatDoesNotFitOrDoesNotReadIsAnsweredAndNotSaved() throws {
        var tools = try tools()
        let missing = tools.run("replace_in_scene", ["old": "size = [41, 41]", "new": "x"])
        XCTAssertTrue(missing.isError)
        XCTAssertTrue(missing.answer.contains("not in the file"))
        let twice = tools.run("replace_in_scene", ["old": "size = [", "new": "size = ["])
        XCTAssertTrue(twice.isError)
        XCTAssertTrue(twice.answer.contains("2 times"))
        let broken = tools.run("replace_in_scene", ["old": "end = 1", "new": "end = "])
        XCTAssertTrue(broken.isError)
        XCTAssertTrue(broken.answer.contains("TOML, line 2"), broken.answer)
        let refused = tools.run("write_scene", ["text": "size = [200, 100]\nend = 1\nwobble = 3\n"])
        XCTAssertTrue(refused.isError)
        XCTAssertTrue(refused.answer.contains("engine refuses"), refused.answer)
        XCTAssertTrue(tools.run("replace_in_scene", nil).answer.hasPrefix("INVALID_JSON"))
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), original)
        XCTAssertEqual(tools.file.text, original)
    }

    func testTheToolsSaveACastMemberFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-cast-member-tools-\(UUID().uuidString)/props")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let castMember = folder.appendingPathComponent("phone.toml")
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/props/phone.toml"), to: castMember)
        var tools = SceneTools(file: try SceneFile(contentsOf: castMember), options: OpenOptions())
        let saved = tools.run("replace_in_scene", ["old": "water = \"blue\"", "new": "water = \"teal\""])
        XCTAssertFalse(saved.isError, saved.answer)
        XCTAssertTrue(saved.answer.hasPrefix("Saved. The checker reads it as:"), saved.answer)
        XCTAssertTrue(try String(contentsOf: castMember, encoding: .utf8).contains("water = \"teal\""))
        let broken = tools.run("replace_in_scene", ["old": "[params]", "new": "wobble = 3\n\n[params]"])
        XCTAssertTrue(broken.isError)
        XCTAssertTrue(broken.answer.hasPrefix("Not saved: the engine refuses it"), broken.answer)
        XCTAssertFalse(try String(contentsOf: castMember, encoding: .utf8).contains("wobble"))
    }

    /// A frame is drawn from the scene as the loop holds it, at a time in seconds or a beat's name, and changes nothing.
    func testDrawFrameDrawsByTimeAndByBeat() throws {
        var tools = try tools()
        let beaten = original.replacingOccurrences(of: "end = 1\n", with: "end = 1\n\n[beats]\nsettle = 0.75\n")
        XCTAssertFalse(tools.run("write_scene", ["text": beaten]).isError)
        let saved = try String(contentsOf: scene, encoding: .utf8)

        let byTime = tools.run("draw_frame", ["at": 0.5])
        XCTAssertFalse(byTime.isError, byTime.answer)
        XCTAssertEqual(byTime.answer, "The frame at 0.5 s:")
        let png = try XCTUnwrap(byTime.picture)
        XCTAssertEqual(Array(png.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
        let image = try XCTUnwrap(NSBitmapImageRep(data: png))
        XCTAssertEqual(image.pixelsWide * 100, image.pixelsHigh * 200)

        let asText = tools.run("draw_frame", ["at": "0.25"])
        XCTAssertFalse(asText.isError, asText.answer)
        XCTAssertEqual(asText.answer, "The frame at 0.25 s:")

        let byBeat = tools.run("draw_frame", ["at": "settle"])
        XCTAssertFalse(byBeat.isError, byBeat.answer)
        XCTAssertEqual(byBeat.answer, "The frame at the marker `settle`, 0.75 s:")
        XCTAssertNotNil(byBeat.picture)

        // With `through`, a strip of the stretch: a wide frame is 360 × 180 a cell, three to a row.
        let strip = tools.run("draw_frame", ["at": 0.25, "through": "settle"])
        XCTAssertFalse(strip.isError, strip.answer)
        XCTAssertEqual(strip.answer, "Frames from 0.25 s to the marker `settle`, 0.75 s:")
        let sheet = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(strip.picture)))
        XCTAssertEqual([sheet.pixelsWide, sheet.pixelsHigh], [3 * 360 + 4 * 8, 3 * (180 + 24) + 4 * 8])
        XCTAssertTrue(tools.run("draw_frame", ["at": 0.5, "through": 0.25]).isError)
        XCTAssertTrue(tools.run("draw_frame", ["at": 0, "through": 1, "count": 25]).isError)

        // Drawing changes nothing.
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), saved)
        XCTAssertEqual(tools.file.text, saved)
    }

    /// With `guides`, a frame and a strip have a path's points drawn over them; without, they are as they were.
    func testDrawFrameDrawsAPathsGuidesWhenAsked() throws {
        var tools = try tools()
        let path = original + "\n[[shape]]\nkind = \"path\"\nd = \"M 0 50 C 25 0 75 100 100 50\"\nbox = [100, 100]\nat = [100, 50]\nsize = [120, 60]\n"
        XCTAssertFalse(tools.run("write_scene", ["text": path]).isError)
        let plain = try XCTUnwrap(tools.run("draw_frame", ["at": 0.5]).picture)
        XCTAssertEqual(tools.run("draw_frame", ["at": 0.5, "guides": false]).picture, plain)
        let guided = tools.run("draw_frame", ["at": 0.5, "guides": true])
        XCTAssertFalse(guided.isError, guided.answer)
        XCTAssertEqual(guided.answer, "The frame at 0.5 s:")
        XCTAssertNotEqual(try XCTUnwrap(guided.picture), plain)
        let strip = try XCTUnwrap(tools.run("draw_frame", ["at": 0, "through": 1, "count": 2]).picture)
        XCTAssertNotEqual(try XCTUnwrap(tools.run("draw_frame", ["at": 0, "through": 1, "count": 2, "guides": true]).picture), strip)
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), path)
        XCTAssertEqual(tools.file.text, path)
    }

    /// What `draw_frame` cannot draw is answered, with no picture.
    func testDrawFrameRefusesAnUnknownBeatAndAMomentOutsideTheScene() throws {
        var tools = try tools()
        let unknown = tools.run("draw_frame", ["at": "landing"])
        XCTAssertTrue(unknown.isError)
        XCTAssertNil(unknown.picture)
        XCTAssertEqual(unknown.answer, "There is no marker `landing`; the movie has no `[beats]`. Give a time in seconds.")
        XCTAssertTrue(tools.run("draw_frame", ["at": "nan"]).answer.hasPrefix("There is no marker `nan`"))
        let late = tools.run("draw_frame", ["at": 3])
        XCTAssertTrue(late.isError)
        XCTAssertEqual(late.answer, "3 s is outside the movie, which runs from 0 to 1 s.")
        XCTAssertTrue(tools.run("draw_frame", ["at": -1]).isError)
        let missing = tools.run("draw_frame", [:])
        XCTAssertTrue(missing.isError)
        XCTAssertEqual(missing.answer, "draw_frame takes `at`, a time in seconds or the name of a marker.")
        XCTAssertTrue(tools.run("draw_frame", ["at": true]).isError)
        XCTAssertTrue(tools.run("draw_frame", ["at": ["x"]]).isError)
    }

    /// With `state`, the scene is drawn as it stands in that state, with no timing; beside `through` it is refused.
    func testDrawFrameDrawsAStateAndRefusesItBesideThrough() throws {
        var tools = try tools()
        let stated = original + "\n[state.lit]\nlamp = { color = \"#00ff00\" }\n\n[[shape]]\nkind = \"rect\"\nid = \"lamp\"\nat = [100, 50]\nsize = [40, 40]\n"
        XCTAssertFalse(tools.run("write_scene", ["text": stated]).isError)
        let lit = tools.run("draw_frame", ["state": "lit"])
        XCTAssertFalse(lit.isError, lit.answer)
        XCTAssertEqual(lit.answer, "The movie in the state `lit`:")
        let rest = try XCTUnwrap(tools.run("draw_frame", ["state": "rest"]).picture)
        XCTAssertNotEqual(try XCTUnwrap(lit.picture), rest)
        let beside = tools.run("draw_frame", ["state": "lit", "at": 0, "through": 1])
        XCTAssertTrue(beside.isError)
        XCTAssertNil(beside.picture)
        let unknown = tools.run("draw_frame", ["state": "dim"])
        XCTAssertTrue(unknown.isError)
        XCTAssertTrue(unknown.answer.contains("no state `dim` to draw (there are: lit, rest)"), unknown.answer)
        XCTAssertEqual(tools.file.text, stated)
    }

    /// The loop answers a `draw_frame` call with the frame as an image block beside the answer's text.
    func testTheLoopAnswersDrawFrameWithAnImage() async throws {
        var tools = try tools()
        let recorded = Recorded([try stream("draw"), try stream("done")])
        var loop = ToolLoop(model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil))
        var turn = turn()
        try await loop.run("how does it look", scene: scene, tools: &tools, over: recorded) { turn.apply($0) }
        XCTAssertEqual(calls(turn).map(\.target), ["0.5 s"])
        XCTAssertEqual(calls(turn).first?.result, "The frame at 0.5 s:")
        let second = try XCTUnwrap(recorded.bodies[1]["messages"] as? [[String: Any]])
        let result = try XCTUnwrap((second[2]["content"] as? [[String: Any]])?.first)
        XCTAssertEqual(result["tool_use_id"] as? String, "toolu_03")
        XCTAssertNil(result["is_error"])
        let content = try XCTUnwrap(result["content"] as? [[String: Any]])
        XCTAssertEqual(content.map { $0["type"] as? String }, ["text", "image"])
        XCTAssertEqual(content[0]["text"] as? String, "The frame at 0.5 s:")
        let source = try XCTUnwrap(content[1]["source"] as? [String: String])
        XCTAssertEqual(source["media_type"], "image/png")
        XCTAssertNotNil(Data(base64Encoded: source["data"] ?? ""))
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), original)
        XCTAssertNoThrow(try JSONSerialization.data(withJSONObject: recorded.bodies[1]))
    }

    /// The choices tool is a movie's and never a cast member's; a call of it that reads is answered, shown as
    /// choices under the reply, and ends the loop with no further request.
    func testProposedChoicesEndTheLoopWithTheirAsk() async throws {
        XCTAssertTrue(AnthropicAPI.tools.contains { $0["name"] as? String == Proposal.tool })
        XCTAssertFalse(AnthropicAPI.castMemberTools.contains { $0["name"] as? String == Proposal.tool })
        var tools = try tools()
        let recorded = Recorded([try stream("propose"), try stream("done")])
        var loop = ToolLoop(model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil))
        var turn = turn()
        var events: [TurnEvent] = []
        var context = PromptContext()
        context.imported = [URL(fileURLWithPath: "/work/in/talk.md")]
        try await loop.run("import this", scene: scene, context: context, tools: &tools, over: recorded) { event in
            events.append(event)
            turn.apply(event)
        }
        XCTAssertEqual(recorded.bodies.count, 1, "no request after the choices")
        let finished = try XCTUnwrap(events.firstIndex(of: .toolFinished(id: "toolu_05", result: Proposal.shown, failed: false)))
        let asked = try XCTUnwrap(events.firstIndex { if case .toolAsked(id: "toolu_05", _) = $0 { return true } else { return false } })
        XCTAssertLessThan(finished, asked)
        let call = try XCTUnwrap(calls(turn).first)
        XCTAssertEqual(call.target, "What should the script become?")
        XCTAssertEqual(call.ask?.kind, .choices)
        XCTAssertEqual(call.ask?.choices.map(\.id), ["choice-0-narration", "choice-1"])
        XCTAssertEqual(call.ask?.choices.first?.detail, "Copies it beside the movie.")
        // The answer is in the conversation, so the next prompt carries on from it.
        let last = try XCTUnwrap((loop.history.last?["content"] as? [[String: Any]])?.first)
        XCTAssertEqual(last["content"] as? String, Proposal.shown)
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), original)
    }

    /// Choices that do not read are answered as an error, nothing is shown, and the loop goes on.
    func testUnreadableChoicesAreAnErrorAndTheLoopGoesOn() async throws {
        var tools = try tools()
        let recorded = Recorded([try stream("propose-bad"), try stream("done")])
        var loop = ToolLoop(model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil))
        var turn = turn()
        try await loop.run("what next", scene: scene, tools: &tools, over: recorded) { turn.apply($0) }
        XCTAssertEqual(recorded.bodies.count, 2)
        let call = try XCTUnwrap(calls(turn).first)
        XCTAssertNil(call.ask)
        XCTAssertEqual(call.result, Proposal.unreadable)
        XCTAssertEqual(call.state, .failed)
    }

    func testAChangeIsNotSavedOverAFileSomebodyElseChanged() throws {
        var tools = try tools()
        let theirs = original.replacingOccurrences(of: "end = 1", with: "end = 2")
        try Data(theirs.utf8).write(to: scene)
        let answer = tools.run("write_scene", ["text": original.replacingOccurrences(of: "blue", with: "red")])
        XCTAssertTrue(answer.isError)
        XCTAssertTrue(answer.answer.contains("changed by somebody else"))
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), theirs)
        // The model is shown the file as it now is, and works on that.
        XCTAssertEqual(tools.file.text, theirs)
    }

    func testARefusalIsTheAIDecliningAndLeavesTheConversationAsItWas() async throws {
        var tools = try tools()
        var loop = ToolLoop(model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil))
        var turn = turn()
        try await loop.run("something", scene: scene, tools: &tools, over: Recorded([try stream("refusal")])) { turn.apply($0) }
        XCTAssertEqual(turn.replyText, "The AI declined this request (cyber).")
        XCTAssertTrue(loop.history.isEmpty)
    }

    func testTheLoopStopsAfterItsRoundsAndSaysSo() async throws {
        var tools = try tools()
        let calling = try stream("change")
        var loop = ToolLoop(model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil))
        let recorded = Recorded(Array(repeating: calling, count: AnthropicAPI.rounds + 1))
        var turn = turn()
        try await loop.run("again and again", scene: scene, tools: &tools, over: recorded) { turn.apply($0) }
        XCTAssertEqual(recorded.bodies.count, AnthropicAPI.rounds)
        XCTAssertTrue(turn.replyText.hasSuffix("Stopped after \(AnthropicAPI.rounds) rounds of changes; the movie holds the last change that read."), turn.replyText)
    }

    func testATurnCutOffInACallLeavesTheCallAnsweredForTheNextPrompt() async throws {
        var tools = try tools()
        var loop = ToolLoop(model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil))
        let cut = [
            #"data: {"type":"message_start","message":{"id":"msg_04","type":"message","role":"assistant","model":"claude-opus-5-5","content":[],"stop_reason":null,"usage":{"input_tokens":9000,"output_tokens":1}}}"#,
            #"data: {"type":"content_block_start","index":0,"content_block":{"type":"tool_use","id":"toolu_09","name":"write_scene","input":{}}}"#,
            #"data: {"type":"content_block_delta","index":0,"delta":{"type":"input_json_delta","partial_json":"{\"text\": \"size = [2"}}"#,
            #"data: {"type":"message_delta","delta":{"stop_reason":"max_tokens","stop_sequence":null},"usage":{"output_tokens":64000}}"#,
        ]
        var turn = turn()
        try await loop.run("a big scene", scene: scene, tools: &tools, over: Recorded([cut])) { turn.apply($0) }
        XCTAssertTrue(turn.replyText.contains("cut off"), turn.replyText)
        XCTAssertEqual(calls(turn).map(\.state), [.failed])
        XCTAssertEqual(turn.tokens, 9000 + 64000)
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), original)
        // The unfinished call is answered in the turn after it, so the next prompt's request is one the API takes.
        XCTAssertEqual(loop.history.map { $0["role"] as? String }, ["user", "assistant", "user"])
        let result = try XCTUnwrap((loop.history[2]["content"] as? [[String: Any]])?.first)
        XCTAssertEqual(result["tool_use_id"] as? String, "toolu_09")
        XCTAssertEqual(result["is_error"] as? Bool, true)
    }

    func testAnErrorInTheStreamIsAFailureInTheAPIsWords() async throws {
        var tools = try tools()
        var loop = ToolLoop(model: "claude-opus-5-5", system: AnthropicAPI.system(reference: nil))
        let overloaded = [#"event: error"#, #"data: {"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}"#]
        do {
            try await loop.run("x", scene: scene, tools: &tools, over: Recorded([overloaded])) { _ in }
            XCTFail("an error event finished")
        } catch let failure as ConnectionFailure {
            XCTAssertEqual(failure.description, "Overloaded")
        }
        XCTAssertTrue(loop.history.isEmpty)
    }

    func testAfterAFallbackTheThinkingAndCallsBeforeItAreLeftOutOfTheTurn() {
        var reader = MessageReader()
        let lines = [
            #"data: {"type":"content_block_start","index":0,"content_block":{"type":"thinking","thinking":"","signature":"a"}}"#,
            #"data: {"type":"content_block_stop","index":0}"#,
            #"data: {"type":"content_block_start","index":1,"content_block":{"type":"text","text":"Partly"}}"#,
            #"data: {"type":"content_block_stop","index":1}"#,
            #"data: {"type":"content_block_start","index":2,"content_block":{"type":"fallback","from":{"model":"claude-opus-5-5"},"to":{"model":"claude-opus-5"}}}"#,
            #"data: {"type":"content_block_stop","index":2}"#,
            #"data: {"type":"content_block_start","index":3,"content_block":{"type":"thinking","thinking":"","signature":"b"}}"#,
            #"data: {"type":"content_block_stop","index":3}"#,
        ]
        for line in lines { _ = reader.read(line) }
        let content = reader.turn["content"] as? [[String: Any]] ?? []
        XCTAssertEqual(content.map { $0["type"] as? String }, ["text", "fallback", "thinking"])
        XCTAssertEqual(content.last?["signature"] as? String, "b")
    }

    func testTheModelListAndErrorBodiesRead() {
        let list = Data(#"{"data":[{"type":"model","id":"claude-opus-5-5","display_name":"Claude Opus 5.5"},{"type":"model","id":"claude-sonnet-5-5","display_name":"Claude Sonnet 5.5"}],"has_more":false}"#.utf8)
        XCTAssertEqual(AnthropicAPI.models(list).map(\.value), ["claude-opus-5-5", "claude-sonnet-5-5"])
        XCTAssertEqual(AnthropicAPI.models(list).first?.displayName, "Claude Opus 5.5")
        XCTAssertEqual(AnthropicAPI.models(list).first?.title, "Claude Opus 5.5")
        XCTAssertEqual(AnthropicAPI.models(list).first?.effortLevels, [], "a model the list says nothing of effort for takes none")
        XCTAssertEqual(AnthropicAPI.errorMessage(Data(#"{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}"#.utf8)), "invalid x-api-key")
        XCTAssertNil(AnthropicAPI.errorMessage(Data("<html>".utf8)))
    }

    func testTheModelSettingDefaultsToOpus() {
        let suite = "liven-api-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(Settings(defaults).apiModel, "claude-opus-5-5")
        Settings(defaults).apiModel = "claude-sonnet-5-5"
        XCTAssertEqual(Settings(defaults).apiModel, "claude-sonnet-5-5")
        Settings(defaults).apiModel = "claude-opus-5-5"
        XCTAssertNil(defaults.string(forKey: "AnthropicModel"))
    }

    /// `list_fonts` answers as `liven fonts` does for the scene: its own `fonts/` first, then the library's, then the
    /// Mac's, and with `matching` only the faces whose name holds the word.
    func testListFontsListsTheFacesTheSceneMayNameNearestFirst() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-api-fonts-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let terminal = FontCastTests.terminal
        guard FileManager.default.fileExists(atPath: terminal.appendingPathComponent("SF-Mono-Bold.otf").path) else { throw XCTSkip("this Mac has no \(terminal.path)") }
        let scene = folder.appendingPathComponent("project/card.toml")
        let library = Library(folder.appendingPathComponent("library", isDirectory: true))
        for (file, into) in [("SF-Mono-Bold.otf", Cast.fontsFolder(of: scene)), ("SF-Mono-Regular.otf", library.folder(.fonts))] {
            try FileManager.default.createDirectory(at: into, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: terminal.appendingPathComponent(file), to: into.appendingPathComponent(file))
        }
        try Data(original.utf8).write(to: scene)

        var tools = SceneTools(file: try SceneFile(contentsOf: scene), options: OpenOptions(fonts: library.folder(.fonts)), library: library)
        let all = tools.run("list_fonts", [:])
        XCTAssertFalse(all.isError)
        XCTAssertNil(all.picture)
        let lines = all.answer.components(separatedBy: "\n")
        XCTAssertTrue(lines[0].hasPrefix("beside the movie"))
        XCTAssertTrue(lines[1].hasPrefix("  SFMono-Bold "))
        XCTAssertTrue(lines[2].hasPrefix("the library"))
        XCTAssertTrue(lines[3].hasPrefix("  SFMono-Regular "))
        XCTAssertEqual(lines[4], "built in")
        XCTAssertTrue(lines.contains("this Mac"))
        XCTAssertTrue(lines.contains { $0.hasPrefix("  Helvetica-Bold ") })
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), original)

        // A word keeps the faces whose name, readable name or family holds it, in any case.
        let mono = tools.run("list_fonts", ["matching": "SF mono"]).answer.components(separatedBy: "\n")
        XCTAssertEqual(mono.filter { $0.hasPrefix("  ") }.prefix(2).map { $0.split(separator: " ")[0] }, ["SFMono-Bold", "SFMono-Regular"])
        XCTAssertFalse(mono.contains { $0.hasPrefix("  Helvetica") })
        let none = tools.run("list_fonts", ["matching": "no-such-face-anywhere"])
        XCTAssertEqual(none.answer, "No font's name holds `no-such-face-anywhere`. Call list_fonts with another word, or with none for every font.")
        XCTAssertFalse(none.isError)
        XCTAssertTrue(tools.run("list_fonts", ["matching": 3]).isError)
    }

    /// `evaluate_formula` and `trace_values` answer as `liven bingo --eval` and `liven trace` do over the scene as the
    /// loop holds it, and change nothing; a formula that breaks is an error that says where.
    func testFormulasAndTracesAnswerWithNumbers() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-api-values-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let scene = folder.appendingPathComponent("s.liven")
        let text = "size = [200, 100]\nend = 2\n\n[[shape]]\nkind = \"rect\"\nid = \"block\"\ncolor = \"blue\"\nat = [100, 50]\nsize = [40, 40]\nmove = { at = 0, dur = 2, to = [140, 50], ease = \"linear\" }\n"
        try Data(text.utf8).write(to: scene)
        var tools = SceneTools(file: try SceneFile(contentsOf: scene), options: OpenOptions())
        let worked = tools.run("evaluate_formula", ["formula": "at('block') + [0, 1]", "at": 1])
        XCTAssertEqual(worked.answer, "[120, 51]")
        XCTAssertFalse(worked.isError)
        XCTAssertEqual(tools.run("evaluate_formula", ["formula": "pose", "thing": "block", "key": "size"]).answer, "[40, 40]")
        let broken = tools.run("evaluate_formula", ["formula": "= 1 +"])
        XCTAssertTrue(broken.isError)
        XCTAssertEqual(broken.answer, "`--eval` is `= 1 +`: a number, a name or `(` at offset 5")
        XCTAssertTrue(tools.run("evaluate_formula", ["formula": "1", "at": "soon"]).isError)
        let traced = tools.run("trace_values", ["thing": "block", "every": 1])
        XCTAssertEqual(traced.answer, "block: at every 1 s to 2 s\n0.00  at [100, 50]\n1.00  at [120, 50]\n2.00  at [140, 50]")
        XCTAssertFalse(traced.isError)
        XCTAssertTrue(tools.run("trace_values", ["thing": "nothing"]).isError)
        XCTAssertTrue(tools.run("trace_values", [:]).isError)
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), text)
    }

    /// `read_narration` answers as `liven words` does, whole or for one phrase, from the words file beside the scene,
    /// and writes nothing; a phrase not spoken is an error with the nearest lines, and a scene with no words says so.
    func testReadNarrationAnswersAsLivenWords() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-api-words-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let scene = folder.appendingPathComponent("s.liven")
        try Data("size = [200, 100]\nend = 2\n".utf8).write(to: scene)
        var tools = SceneTools(file: try SceneFile(contentsOf: scene), options: OpenOptions())
        let missing = tools.run("read_narration", [:])
        XCTAssertTrue(missing.isError)
        XCTAssertEqual(missing.answer, "The movie has no narration: there is no s.words.json beside it. The user makes one by attaching a script or a take to a prompt.")

        let words = #"{"estimated": true, "words": [{"text": "A", "start": 0, "end": 0.2}, {"text": "chart", "start": 0.2, "end": 0.6}, {"text": "appears.", "start": 0.6, "end": 1}, {"text": "A", "start": 1.2, "end": 1.4}, {"text": "chart", "start": 1.4, "end": 1.8}, {"text": "fades.", "start": 1.8, "end": 2.2}]}"#
        let file = folder.appendingPathComponent("s.words.json")
        try Data(words.utf8).write(to: file)
        let whole = tools.run("read_narration", [:])
        XCTAssertFalse(whole.isError)
        XCTAssertEqual(whole.answer, "s.words.json: 6 words in 2 lines, to 2.20 s, estimated from a speaking rate\n   0.00 s  A chart appears.\n   1.20 s  A chart fades.")
        let found = tools.run("read_narration", ["phrase": "a CHART"])
        XCTAssertFalse(found.isError)
        XCTAssertEqual(found.answer, "   0.00 s  \"A chart\"  in: A chart appears.\n   1.20 s  \"A chart\"  in: A chart fades.")
        let unspoken = tools.run("read_narration", ["phrase": "chart vanishes"])
        XCTAssertTrue(unspoken.isError)
        XCTAssertEqual(unspoken.answer, "\"chart vanishes\" is not spoken in s.words.json; the nearest lines:\n   0.00 s  A chart appears.\n   1.20 s  A chart fades.")
        XCTAssertTrue(tools.run("read_narration", ["phrase": 3]).isError)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), words, "the words are read, never written")
    }

    func testTakeMemberCopiesAMemberOfSharedBesideTheSceneAndLeavesTheSceneAlone() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-api-library-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = Library(folder.appendingPathComponent("library", isDirectory: true))
        try FileManager.default.createDirectory(at: library.folder(.props), withIntermediateDirectories: true)
        try Data("[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [4, 4]\n".utf8).write(to: library.folder(.props).appendingPathComponent("chip.toml"))
        // The scene in a folder of its own, so what is taken beside it is the test's alone.
        let scene = folder.appendingPathComponent("project/card.toml")
        try FileManager.default.createDirectory(at: scene.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(original.utf8).write(to: scene)
        let besides = Library.propsFolder(of: scene)

        var tools = SceneTools(file: try SceneFile(contentsOf: scene), options: OpenOptions(), library: library)
        let taken = tools.run("take_member", ["name": "chip"])
        XCTAssertFalse(taken.isError)
        XCTAssertEqual(taken.answer, "Took the cast member `chip` from the External Cast: `props/chip.toml` beside the movie. Use it with a `[[shape]]` entry whose `cast-member` is `chip`.")
        XCTAssertNil(taken.picture)
        XCTAssertTrue(FileManager.default.fileExists(atPath: besides.appendingPathComponent("chip.toml").path))
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), original)
        // Again, the scene's own is used; a name Shared lacks, a missing name and no library are answered as errors.
        XCTAssertTrue(tools.run("take_member", ["name": "chip"]).answer.hasPrefix("The Internal Cast already has `chip`"))
        let ghost = tools.run("take_member", ["name": "ghost"])
        XCTAssertEqual(ghost.answer, "Not taken: The External Cast has no member named `ghost`")
        XCTAssertTrue(ghost.isError)
        XCTAssertTrue(tools.run("take_member", [:]).isError)
        var bare = try self.tools()
        XCTAssertEqual(bare.run("take_member", ["name": "dot"]).answer, "Not taken: there is no library, so the External Cast has no `dot`")
    }

    /// A linked picture goes as an image block after the frame, with its own media type, and a linked text file's
    /// words go in a fence in the text.
    func testAUserTurnCarriesTheLinkedPictureAndTheLinkedWords() throws {
        var context = PromptContext(frame: Data([1, 2, 3]))
        let picture = URL(fileURLWithPath: "/w/shot.jpg"), notes = URL(fileURLWithPath: "/w/notes.md")
        context.links = [PromptLinks.Linked(url: picture, kind: .picture(Data([4, 5]), mediaType: "image/jpeg")),
                         PromptLinks.Linked(url: notes, kind: .text("the words\n"))]
        let turn = AnthropicAPI.userTurn(prompt: "see `/w/shot.jpg` and `/w/notes.md`", scene: URL(fileURLWithPath: "/s/a.toml"), text: "", context: context)
        let content = try XCTUnwrap(turn["content"] as? [[String: Any]])
        XCTAssertEqual(content.count, 3)
        XCTAssertEqual((content[1]["source"] as? [String: Any])?["media_type"] as? String, "image/jpeg")
        XCTAssertEqual((content[1]["source"] as? [String: Any])?["data"] as? String, Data([4, 5]).base64EncodedString())
        let text = try XCTUnwrap(content[2]["text"] as? String)
        XCTAssertTrue(text.contains("`/w/shot.jpg` the request links is image 2."))
        XCTAssertTrue(text.contains("The file `/w/notes.md` the request links holds:\n\n```\nthe words\n```"))
        XCTAssertFalse(text.contains("Read one with your tools"))
    }

    /// A board goes after the members and the reference's pictures, numbered among the request's images, and the
    /// text names it by its shot's mention.
    func testABoardIsNumberedAfterTheMembersAndTheReference() throws {
        let frame = Data([0x89]), logo = Data([1]), strip = Data([2]), board = Data([3])
        let entry = CastList.Entry(name: "logo", kind: .picture, part: .scene, path: "pictures/logo.png")
        var context = PromptContext(time: 0, frame: frame, named: [.init(entry: entry, picture: logo)],
                                    references: [.init(name: "shot-1.png", picture: strip)])
        context.boards = [.init(name: "open", picture: board)]
        let turn = AnthropicAPI.userTurn(prompt: "put #logo in #open", scene: URL(fileURLWithPath: "/s/a.liven"), text: "", context: context)
        let content = try XCTUnwrap(turn["content"] as? [[String: Any]])
        XCTAssertEqual(content.map { $0["type"] as? String }, ["image", "image", "image", "image", "text"])
        XCTAssertEqual((content[3]["source"] as? [String: String])?["data"], board.base64EncodedString())
        let text = try XCTUnwrap(content[4]["text"] as? String)
        XCTAssertTrue(text.contains("Image 2 is how it looks."))
        XCTAssertTrue(text.contains("`shot-1.png` is image 3."))
        XCTAssertTrue(text.contains("the frame each shot's Storyboard board shows: `#open` is image 4."))
    }
}
