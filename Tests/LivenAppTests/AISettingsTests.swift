import Foundation
import LivenAppCore
import XCTest

/// The model, effort and mode a conversation runs with: the models read from the `initialize` handshake Claude Code
/// 2.1.325 answered on this machine (`Fixtures/claude/control-allow.jsonl`), kept in the defaults; the older ones
/// folded away; effort following the model; the mode; the summary; the arguments; and a scene's own, kept with its
/// transcript.
final class AISettingsTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/claude")
    var suite: String!
    var defaults: UserDefaults!

    override func setUp() {
        suite = "liven-ai-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
    }

    /// The `initialize` response's JSON text, as the reader hands it on.
    func handshake() throws -> String {
        var reader = ClaudeStreamReader()
        let lines = try String(contentsOf: fixtures.appendingPathComponent("control-allow.jsonl"), encoding: .utf8).split(separator: "\n")
        for line in lines {
            for case .initialized(let text) in reader.read(String(line)) { return text }
        }
        throw XCTSkip("no handshake in the fixture")
    }

    func catalog() throws -> [ModelChoice] { ModelCatalog.models(initialize: try handshake()) }

    func testTheModelsAreTheOnesTheHandshakeReports() throws {
        let models = try catalog()
        XCTAssertEqual(models.count, 14)
        XCTAssertEqual(models.map(\.value).prefix(6), ["default", "opus", "fable", "sonnet", "haiku", "claude-fable-5-1"])
        // The Default row is named by the model it stands for, which its description leads with.
        XCTAssertEqual(models[0].title, "Opus 5.5")
        XCTAssertEqual(models[0].subtitle, "Best for everyday, complex tasks")
        XCTAssertEqual(models[1].title, "Opus 5.5")
        XCTAssertEqual(models[1].subtitle, "For complex work and everyday tasks")
        XCTAssertEqual(models[0].effortLevels, Effort.allCases)
        // A model that does not say it takes effort takes none; one that takes fewer levels lists those in order.
        let haiku45 = try XCTUnwrap(models.first { $0.value == "claude-haiku-4-5-20251001" })
        XCTAssertEqual(haiku45.effortLevels, [])
        XCTAssertEqual(models.first { $0.value == "claude-opus-4-6" }?.effortLevels, [.low, .medium, .high, .max])
        // What is not a model, and what is not JSON, is no model.
        XCTAssertEqual(ModelCatalog.models(initialize: #"{"models":[{"value":"x"},{"displayName":"Y"},3]}"#), [])
        XCTAssertEqual(ModelCatalog.models(initialize: "not json"), [])
    }

    /// Before any handshake has answered there is one honest row; once one has, its models are kept, and a later
    /// handshake that reports none leaves them be. Nothing is a model Liven names itself.
    func testTheCatalogIsKeptFromTheLastHandshakeWithNoSeed() throws {
        let settings = Settings(defaults)
        XCTAssertEqual(settings.claudeModels, [ModelCatalog.unknown])
        XCTAssertEqual(ModelCatalog.unknown.value, "default")
        XCTAssertEqual(ModelCatalog.unknown.title, "Default")
        settings.remember(initialize: try handshake())
        XCTAssertEqual(Settings(defaults).claudeModels, try catalog())
        settings.remember(initialize: #"{"models":[]}"#)
        XCTAssertEqual(Settings(defaults).claudeModels.count, 14)
    }

    /// An older version of a family folds behind the newest of it; Default and the newest of each stay up front, in
    /// the catalog's order.
    func testOlderModelsFoldAway() throws {
        let fold = ModelCatalog.fold(try catalog())
        XCTAssertEqual(fold.current.map(\.title), ["Opus 5.5", "Opus 5.5", "Fable 5.2", "Sonnet 5.5", "Haiku 5.5"])
        XCTAssertEqual(fold.older.map(\.title), ["Fable 5.1", "Haiku 4.5", "Sonnet 5", "Opus 5", "Fable 5", "Opus 4.8",
                                                 "Opus 4.7", "Opus 4.6", "Sonnet 4.6"])
        let odd = [ModelChoice(value: "x", displayName: "Experimental"), ModelChoice(value: "y", displayName: "Opus 5")]
        XCTAssertEqual(ModelCatalog.fold(odd).current.map(\.value), ["x", "y"])
    }

    /// A model that does not offer the level chosen moves it down to one it does, never up; a model with no levels
    /// leaves the choice for the next that has them, and passes none.
    func testEffortFollowsTheModelAndClampsDown() throws {
        XCTAssertEqual(Effort.clamp(.xhigh, to: [.low, .medium, .high, .max]), .high)
        XCTAssertEqual(Effort.clamp(.max, to: [.low, .medium, .high, .max]), .max)
        XCTAssertEqual(Effort.clamp(.low, to: [.medium, .high]), .medium, "with nothing below, the lowest offered")
        XCTAssertNil(Effort.clamp(.high, to: []))

        let models = try catalog()
        var ai = AISettings(model: "opus", effort: .xhigh, mode: .auto)
        XCTAssertEqual(ai.levels(in: models), Effort.allCases)
        ai.choose("claude-opus-4-6", in: models)
        XCTAssertEqual(ai.effort, .high)
        ai.choose("opus", in: models)
        XCTAssertEqual(ai.effort, .high, "never moved back up")
        ai.choose("claude-haiku-4-5-20251001", in: models)
        XCTAssertEqual(ai.effort, .high)
        XCTAssertNil(ai.effort(in: models))
        XCTAssertEqual(ai.arguments(in: models), ["--model", "claude-haiku-4-5-20251001", "--permission-mode", "auto"])
        XCTAssertEqual(Effort.xhigh.title, "Extra-High")
        XCTAssertEqual(Effort.high.description, "Tricky bugs and harder tasks")
    }

    /// Each mode is Claude Code's permission mode of the same meaning, with Tug's words, and Auto is the default.
    func testTheModesAndTheirArguments() {
        XCTAssertEqual(PermissionMode.allCases.map(\.title), ["Default", "Accept Edits", "Plan", "Auto", "Bypass"])
        XCTAssertEqual(PermissionMode.allCases.map(\.rawValue), ["manual", "acceptEdits", "plan", "auto", "bypassPermissions"])
        XCTAssertEqual(PermissionMode.auto.description, "Model approves or denies each call")
        XCTAssertEqual(AISettings.standard.mode, .auto)
        XCTAssertNotNil(PermissionMode.bypassPermissions.warning)
        XCTAssertEqual(PermissionMode.allCases.filter { $0.warning != nil }, [.bypassPermissions])
    }

    /// The summary names the model by its version, then the effort where it takes one, then the mode; the arguments
    /// name the model unless it is the default, the effort where it takes one, and the mode always.
    func testTheSummaryAndTheArguments() throws {
        let models = try catalog()
        XCTAssertEqual(AISettings.standard.summary(in: models), "Opus 5.5 · High · Auto")
        XCTAssertEqual(AISettings.standard.arguments(in: models), ["--effort", "high", "--permission-mode", "auto"])
        let chosen = AISettings(model: "fable", effort: .max, mode: .plan)
        XCTAssertEqual(chosen.summary(in: models), "Fable 5.2 · Max · Plan")
        XCTAssertEqual(chosen.arguments(in: models), ["--model", "fable", "--effort", "max", "--permission-mode", "plan"])
        // Before the catalog is known: the one Default row, which takes no effort.
        XCTAssertEqual(AISettings.standard.summary(in: [ModelCatalog.unknown]), "Default · Auto")
        XCTAssertEqual(AISettings.standard.arguments(in: [ModelCatalog.unknown]), ["--permission-mode", "auto"])
        XCTAssertEqual(AISettings(model: "gone").summary(in: models), "gone · Auto")
    }

    /// The defaults are kept, and a model the old Model pop-up chose is taken up as theirs.
    func testTheDefaultsAreKeptAndTakeUpTheOldModel() {
        let settings = Settings(defaults)
        XCTAssertEqual(settings.aiDefaults, .standard)
        defaults.set("sonnet", forKey: "ClaudeCodeModel")
        XCTAssertEqual(Settings(defaults).aiDefaults, AISettings(model: "sonnet", effort: .high, mode: .auto))
        settings.aiDefaults = AISettings(model: "haiku", effort: .low, mode: .manual)
        XCTAssertEqual(Settings(defaults).aiDefaults, AISettings(model: "haiku", effort: .low, mode: .manual))
        XCTAssertNil(defaults.string(forKey: "ClaudeCodeModel"))
    }

    /// The API's models say which effort levels each takes in their capabilities, as `/v1/models` lists them.
    func testTheAPIsModelsTakeTheEffortTheirCapabilitiesSay() {
        let list = Data(#"""
        {"data":[
          {"id":"claude-opus-5-5","display_name":"Claude Opus 5.5","capabilities":{"effort":{"supported":true,
            "low":{"supported":true},"medium":{"supported":true},"high":{"supported":true},"xhigh":{"supported":true},"max":{"supported":true}}}},
          {"id":"claude-opus-4-6","display_name":"Claude Opus 4.6","capabilities":{"effort":{"supported":true,
            "low":{"supported":true},"medium":{"supported":true},"high":{"supported":true},"xhigh":{"supported":false},"max":{"supported":true}}}},
          {"id":"claude-haiku-4-5","display_name":"Claude Haiku 4.5","capabilities":{"effort":{"supported":false}}}
        ],"has_more":false}
        """#.utf8)
        let models = AnthropicAPI.models(list)
        XCTAssertEqual(models.map(\.effortLevels), [Effort.allCases, [.low, .medium, .high, .max], []])
        // The API's names lead with "Claude", and fold by the family and version after it.
        XCTAssertEqual(ModelCatalog.fold(models).older.map(\.value), ["claude-opus-4-6"])
    }

    /// The API connection's request carries the effort where its model takes one, the effort chosen for a model the
    /// list does not know, and none where the model takes none; its summary has no mode.
    func testTheAPIsEffortAndSummary() {
        let models = [ModelChoice(value: "claude-opus-5-5", displayName: "Claude Opus 5.5", effortLevels: Effort.allCases),
                      ModelChoice(value: "claude-haiku-4-5", displayName: "Claude Haiku 4.5")]
        let opus = AISettings(model: "claude-opus-5-5", effort: .max)
        XCTAssertEqual(opus.requestEffort(in: models), .max)
        XCTAssertEqual(opus.summary(in: models, mode: false), "Claude Opus 5.5 · Max")
        XCTAssertEqual(AISettings(model: "claude-haiku-4-5").requestEffort(in: models), nil)
        XCTAssertEqual(AISettings(model: "claude-haiku-4-5").summary(in: models, mode: false), "Claude Haiku 4.5")
        XCTAssertEqual(AISettings(model: "claude-opus-5-5", effort: .low).requestEffort(in: []), .low)
        XCTAssertEqual(AISettings(model: "claude-opus-5-5").summary(in: [], mode: false), "claude-opus-5-5 · High")

        let body = AnthropicAPI.body(model: "claude-haiku-4-5", system: [], messages: [], effort: nil)
        XCTAssertNil(body["output_config"])
        let max = AnthropicAPI.body(model: "claude-opus-5-5", system: [], messages: [], effort: "max")
        XCTAssertEqual((max["output_config"] as? [String: Any])?["effort"] as? String, "max")
    }

    /// The API's defaults are its model and an effort, High unless another is chosen; its list is kept.
    func testTheAPIsDefaultsAndListAreKept() {
        let settings = Settings(defaults)
        XCTAssertEqual(settings.apiDefaults, AISettings(model: AnthropicAPI.defaultModel, effort: .high))
        XCTAssertEqual(settings.apiModels, [])
        settings.apiDefaults = AISettings(model: "claude-sonnet-5-5", effort: .medium)
        XCTAssertEqual(Settings(defaults).apiDefaults, AISettings(model: "claude-sonnet-5-5", effort: .medium))
        XCTAssertEqual(Settings(defaults).apiModel, "claude-sonnet-5-5")
        settings.apiModels = [ModelChoice(value: "claude-sonnet-5-5", displayName: "Claude Sonnet 5.5")]
        XCTAssertEqual(Settings(defaults).apiModels.map(\.value), ["claude-sonnet-5-5"])
    }

    /// The chip's first line and the panel's words.
    func testThePanelsWords() {
        XCTAssertEqual(AIPanelText.chipHeader(.claudeCode), "CLAUDE CODE")
        XCTAssertEqual(AIPanelText.chipHeader(.anthropicAPI), "ANTHROPIC API")
        XCTAssertEqual(AIPanelText.defaults, "Defaults for new conversations. Existing ones keep their settings.")
        XCTAssertEqual(ModelCatalog.unknown.subtitle, "The full list fills in once Claude Code has been reached.")
    }

    /// A scene's settings and its own allow rules are kept with its transcript, go with it through Save As…, and
    /// are gone after Clear Transcript, which leaves it on the defaults. Its rules are passed after Liven's own.
    func testASceneKeepsItsOwnSettingsWithItsTranscript() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("liven-ai-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = TranscriptStore(root: root)
        let scene = URL(fileURLWithPath: "/tmp/scenes/die.liven"), copy = URL(fileURLWithPath: "/tmp/scenes/die copy.liven")
        XCTAssertEqual(store.loadSceneAI(for: scene), SceneAI())

        var ai = SceneAI(settings: AISettings(model: "sonnet", effort: .medium, mode: .manual),
                         api: AISettings(model: "claude-opus-5-5", effort: .max))
        ai.allow("Bash(grep -n ink die.liven)")
        ai.allow("Bash(grep -n ink die.liven)")
        XCTAssertEqual(ai.allowed, ["Bash(grep -n ink die.liven)"])
        try store.saveSceneAI(ai, for: scene)
        XCTAssertEqual(store.loadSceneAI(for: scene), ai)
        XCTAssertEqual(ai.effective(.standard), ai.settings)
        XCTAssertEqual(SceneAI().effective(.standard), .standard)

        try store.copy(from: scene, to: copy)
        XCTAssertEqual(store.loadSceneAI(for: copy), ai)
        store.clear(for: scene)
        XCTAssertEqual(store.loadSceneAI(for: scene), SceneAI())
        XCTAssertEqual(store.loadSceneAI(for: copy), ai)
        try store.saveSceneAI(SceneAI(), for: copy)
        XCTAssertEqual(store.loadSceneAI(for: copy), SceneAI())

        // A conversation's first prompt takes the defaults as its own, so a later change to them reaches only new ones.
        var begun = SceneAI()
        let defaults = AISettings(model: "opus", effort: .low, mode: .plan)
        XCTAssertTrue(begun.begin(.claudeCode, defaults: defaults))
        XCTAssertFalse(begun.begin(.claudeCode, defaults: .standard))
        XCTAssertEqual(begun.effective(.standard), defaults)
        XCTAssertNil(begun.api)
        XCTAssertTrue(begun.begin(.anthropicAPI, defaults: .standard))
        XCTAssertFalse(begun.begin(.anthropicAPI, defaults: defaults))
        XCTAssertEqual(begun.api, .standard)

        let arguments = ClaudeCode.arguments(session: UUID(), resuming: false, systemPrompt: "S", ai: ai.effective(.standard),
                                             allowed: ai.allowed + ["Read"], checker: nil)
        XCTAssertEqual(arguments[arguments.firstIndex(of: "--allowedTools")! + 1], "Read,Edit,Write,Bash(grep -n ink die.liven)")
        XCTAssertEqual(Array(arguments.suffix(4)), ["--model", "sonnet", "--permission-mode", "manual"])
    }
}
