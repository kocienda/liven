// How the assistant is set up for a conversation: the model, how hard it thinks, and what it may do without asking.
// The models are the ones Claude Code reports in its `initialize` handshake, kept in the defaults from the last one
// that answered; nothing here names a model. Before any handshake has answered there is one honest row, Default,
// which asks Claude Code for nothing in particular. Older versions of a family fold away behind the newest. Effort
// follows the model, and a model that does not offer the level chosen moves it down to one it does. The mode is
// Claude Code's permission mode, Auto unless chosen otherwise. Settings ▸ AI holds the defaults; a scene's own are
// kept with its transcript (`TranscriptStore`). The words are Tug's.

import Foundation

/// One model Claude Code offers: the value `--model` takes, its names, and the effort levels it supports.
public struct ModelChoice: Equatable, Codable, Sendable {
    /// What `--model` is given: a selector such as `default` or `opus`, or a model's id.
    public var value: String
    /// Claude Code's name for it, such as "Opus 5.5" or "Default (recommended)".
    public var displayName: String
    public var description: String?
    /// The levels it takes `--effort` at, in their order; none when it takes no effort.
    public var effortLevels: [Effort]

    public init(value: String, displayName: String, description: String? = nil, effortLevels: [Effort] = []) {
        self.value = value
        self.displayName = displayName
        self.description = description
        self.effortLevels = effortLevels
    }

    /// The model's name with its version, from Claude Code's own wording: the description's first part when it names
    /// one, as the Default row's does ("Opus 5.5 · Best for…"), else the display name without its parenthetical.
    public var title: String {
        if let lead = description?.components(separatedBy: "·").first?.trimmingCharacters(in: .whitespaces),
           Self.family(lead) != nil {
            return lead
        }
        return displayName.replacingOccurrences(of: #"\s*\([^)]*\)\s*$"#, with: "", options: .regularExpression)
    }

    /// What to say under the name: the description without the name it may lead with.
    public var subtitle: String? {
        guard let description else { return nil }
        let parts = description.components(separatedBy: "·").map { $0.trimmingCharacters(in: .whitespaces) }
        if parts.count > 1, Self.family(parts[0]) != nil { return parts.dropFirst().joined(separator: " · ") }
        return description
    }

    /// `Opus 5.5`, or the API's `Claude Opus 5.5`, as its family and version, `("opus", [5, 5])`; nil for a name
    /// that is not a family and a version.
    static func family(_ title: String) -> (name: String, version: [Int])? {
        guard let match = title.range(of: #"^(Claude\s+)?[A-Za-z]+\s+\d+(\.\d+)*\b"#, options: .regularExpression) else { return nil }
        var words = title[match].split(separator: " ", omittingEmptySubsequences: true)
        if words.count == 3, words[0] == "Claude" { words.removeFirst() }
        guard words.count == 2 else { return nil }
        return (words[0].lowercased(), words[1].split(separator: ".").compactMap { Int($0) })
    }
}

/// The models Claude Code reports, read from its `initialize` response and kept in the defaults.
public enum ModelCatalog {
    static let key = "ClaudeCodeModels"

    /// The one row there is before Claude Code has ever been reached: its default, which names no model.
    public static let unknown = ModelChoice(value: "default", displayName: "Default",
                                            description: "The full list fills in once Claude Code has been reached.")

    /// The models of an `initialize` response, as JSON text. An entry without a value and a name is skipped, and an
    /// effort level Liven does not know is dropped; a model that does not say it supports effort takes none.
    public static func models(initialize text: String) -> [ModelChoice] {
        guard let object = (try? JSONSerialization.jsonObject(with: Data(text.utf8))) as? [String: Any],
              let entries = object["models"] as? [Any] else { return [] }
        return entries.compactMap { entry in
            guard let entry = entry as? [String: Any], let value = entry["value"] as? String,
                  let name = entry["displayName"] as? String else { return nil }
            let levels = entry["supportsEffort"] as? Bool == true ? (entry["supportedEffortLevels"] as? [Any] ?? []) : []
            let known = Set(levels.compactMap { ($0 as? String).flatMap(Effort.init(rawValue:)) })
            return ModelChoice(value: value, displayName: name, description: entry["description"] as? String,
                               effortLevels: Effort.allCases.filter(known.contains))
        }
    }

    /// The rows up front and the older versions folded away, each in the catalog's order. A row is older when
    /// another of its family, by its title, has a higher version. Default is never older, nor a row whose title
    /// is not a family and a version.
    public static func fold(_ models: [ModelChoice]) -> (current: [ModelChoice], older: [ModelChoice]) {
        let parsed = models.map { $0.value == "default" ? nil : ModelChoice.family($0.title) }
        var newest: [String: [Int]] = [:]
        for case let (name, version)? in parsed where newest[name].map({ compare(version, $0) > 0 }) ?? true {
            newest[name] = version
        }
        var current: [ModelChoice] = [], older: [ModelChoice] = []
        for (model, parsed) in zip(models, parsed) {
            if let (name, version) = parsed, let best = newest[name], compare(version, best) < 0 {
                older.append(model)
            } else {
                current.append(model)
            }
        }
        return (current, older)
    }

    /// Negative when `a` is the older version.
    static func compare(_ a: [Int], _ b: [Int]) -> Int {
        for i in 0..<max(a.count, b.count) where (a.count > i ? a[i] : 0) != (b.count > i ? b[i] : 0) {
            return (a.count > i ? a[i] : 0) - (b.count > i ? b[i] : 0)
        }
        return 0
    }
}

/// How hard the model thinks, as `--effort` takes it.
public enum Effort: String, CaseIterable, Codable, Sendable {
    case low, medium, high, xhigh, max

    public var title: String {
        switch self {
        case .low: "Low"
        case .medium: "Medium"
        case .high: "High"
        case .xhigh: "Extra-High"
        case .max: "Max"
        }
    }

    public var description: String {
        switch self {
        case .low: "Quick edits and simple tasks"
        case .medium: "Balanced thinking"
        case .high: "Tricky bugs and harder tasks"
        case .xhigh: "The hardest problems"
        case .max: "Maximum thinking budget"
        }
    }

    /// `level` where `supported` offers it; else the nearest level below it that is offered, else the lowest
    /// offered. None when nothing is offered.
    public static func clamp(_ level: Effort, to supported: [Effort]) -> Effort? {
        let offered = allCases.filter(supported.contains)
        guard let lowest = offered.first else { return nil }
        let index = allCases.firstIndex(of: level)!
        return allCases[...index].last(where: offered.contains) ?? lowest
    }
}

/// What the model may do without asking, as `--permission-mode` takes it.
public enum PermissionMode: String, CaseIterable, Codable, Sendable {
    case manual
    case acceptEdits
    case plan
    case auto
    case bypassPermissions

    public var title: String {
        switch self {
        case .manual: "Default"
        case .acceptEdits: "Accept Edits"
        case .plan: "Plan"
        case .auto: "Auto"
        case .bypassPermissions: "Bypass"
        }
    }

    public var description: String {
        switch self {
        case .manual: "Prompts before edits and commands"
        case .acceptEdits: "Auto-approves file edits"
        case .plan: "Read-only; plans without changes"
        case .auto: "Model approves or denies each call"
        case .bypassPermissions: "Runs all tools without prompts"
        }
    }

    /// Said beneath the mode while it is chosen; only Bypass has one.
    public var warning: String? {
        self == .bypassPermissions ? "Every tool call runs without asking, including commands that change files outside the scene." : nil
    }
}

/// A conversation's model, effort and mode.
public struct AISettings: Equatable, Codable, Sendable {
    /// The model's `--model` value; `default` asks for none.
    public var model: String
    /// The effort chosen; it is passed only where the model takes it.
    public var effort: Effort
    public var mode: PermissionMode

    /// What a conversation has before anything is chosen: Claude Code's default model, at High, which is where
    /// Claude Code runs a model that takes effort with none named, and Auto.
    public static let standard = AISettings(model: "default", effort: .high, mode: .auto)

    public init(model: String = "default", effort: Effort = .high, mode: PermissionMode = .auto) {
        self.model = model
        self.effort = effort
        self.mode = mode
    }

    /// The model's row in the catalog; with no row for it, nil.
    public func row(in catalog: [ModelChoice]) -> ModelChoice? {
        catalog.first { $0.value == model }
    }

    /// The effort levels the model takes, as the catalog says; none when the catalog does not know it.
    public func levels(in catalog: [ModelChoice]) -> [Effort] {
        row(in: catalog)?.effortLevels ?? []
    }

    /// The effort passed, when the model takes one.
    public func effort(in catalog: [ModelChoice]) -> Effort? {
        Effort.clamp(effort, to: levels(in: catalog))
    }

    /// Chooses a model, moving the effort down to a level it offers when it does not offer this one.
    public mutating func choose(_ model: String, in catalog: [ModelChoice]) {
        self.model = model
        if let clamped = Effort.clamp(effort, to: levels(in: catalog)) { effort = clamped }
    }

    /// The effort an API request is sent with: as `effort(in:)` for a model the list knows, and the effort chosen for
    /// one it does not, since every model the API offers today takes one and a list not yet fetched says nothing.
    public func requestEffort(in catalog: [ModelChoice]) -> Effort? {
        row(in: catalog) == nil ? effort : effort(in: catalog)
    }

    /// "Opus 5.5 · High · Auto": the model's title, the effort where it takes one, and the mode, which the API
    /// connection, with no mode to govern, leaves out (`mode: false`).
    public func summary(in catalog: [ModelChoice], mode showsMode: Bool = true) -> String {
        let name = row(in: catalog)?.title ?? (model == "default" ? ModelCatalog.unknown.title : model)
        let level = showsMode ? effort(in: catalog) : requestEffort(in: catalog)
        return ([name] + [level?.title].compactMap { $0 } + (showsMode ? [mode.title] : [])).joined(separator: " · ")
    }

    /// What the choices add to a `claude` run: `--model` unless it is the default, `--effort` where the model takes
    /// one, and `--permission-mode` always.
    public func arguments(in catalog: [ModelChoice]) -> [String] {
        var arguments: [String] = []
        if model != "default", !model.isEmpty { arguments += ["--model", model] }
        if let effort = effort(in: catalog) { arguments += ["--effort", effort.rawValue] }
        return arguments + ["--permission-mode", mode.rawValue]
    }
}

/// A scene's own setup, kept with its transcript: the settings its conversation began with or was given from the
/// chip, and the commands Always Allow for This Scene has let through.
public struct SceneAI: Equatable, Codable, Sendable {
    /// The scene's settings for Claude Code; nil follows the defaults in Settings ▸ AI.
    public var settings: AISettings?
    /// The scene's model and effort for the Anthropic API; nil follows the defaults. Its mode means nothing.
    public var api: AISettings?
    /// Claude Code allow rules for this scene alone, such as `Bash(grep -n ink scene.liven)`.
    public var allowed: [String]

    public init(settings: AISettings? = nil, api: AISettings? = nil, allowed: [String] = []) {
        self.settings = settings
        self.api = api
        self.allowed = allowed
    }

    public var isEmpty: Bool { settings == nil && api == nil && allowed.isEmpty }

    /// The settings the scene's next prompt runs with.
    public func effective(_ defaults: AISettings) -> AISettings { settings ?? defaults }

    /// A conversation keeps the settings it began with: the first prompt through `kind` that finds none of the
    /// scene's own takes `defaults` as the scene's, so a later change to the defaults reaches new conversations
    /// alone, as Settings ▸ AI says. Whether anything was taken.
    @discardableResult
    public mutating func begin(_ kind: AIConnectionKind, defaults: AISettings) -> Bool {
        switch kind {
        case .claudeCode:
            guard settings == nil else { return false }
            settings = defaults
        case .anthropicAPI:
            guard api == nil else { return false }
            api = defaults
        }
        return true
    }

    /// Adds a rule once.
    public mutating func allow(_ rule: String) {
        if !allowed.contains(rule) { allowed.append(rule) }
    }
}

extension Settings {
    static let apiEffortKey = "AnthropicEffort"
    static let apiModelsKey = "AnthropicModels"

    /// The models the API key may use, as the API last listed them; none before it has.
    public var apiModels: [ModelChoice] {
        get {
            guard let data = defaults.data(forKey: Self.apiModelsKey) else { return [] }
            return (try? JSONDecoder().decode([ModelChoice].self, from: data)) ?? []
        }
        nonmutating set {
            guard !newValue.isEmpty, let data = try? JSONEncoder().encode(newValue) else { return }
            defaults.set(data, forKey: Self.apiModelsKey)
        }
    }

    /// The API connection's defaults: the model chosen (`apiModel`) and the effort, High unless another is chosen.
    public var apiDefaults: AISettings {
        get { AISettings(model: apiModel, effort: defaults.string(forKey: Self.apiEffortKey).flatMap(Effort.init(rawValue:)) ?? .high) }
        nonmutating set {
            apiModel = newValue.model
            defaults.set(newValue.effort == .high ? nil : newValue.effort.rawValue, forKey: Self.apiEffortKey)
        }
    }

    static let aiKey = "ClaudeCodeAI"
    /// Where the one Model pop-up kept its choice, before there were settings to keep with it.
    static let oldModelKey = "ClaudeCodeModel"

    /// The models Claude Code last reported; the one Default row before it ever has.
    public var claudeModels: [ModelChoice] {
        get {
            guard let data = defaults.data(forKey: ModelCatalog.key),
                  let models = try? JSONDecoder().decode([ModelChoice].self, from: data), !models.isEmpty else { return [ModelCatalog.unknown] }
            return models
        }
        nonmutating set {
            guard !newValue.isEmpty, let data = try? JSONEncoder().encode(newValue) else { return }
            defaults.set(data, forKey: ModelCatalog.key)
        }
    }

    /// Keeps the models an `initialize` response reports; one that reports none changes nothing.
    public func remember(initialize text: String) {
        let models = ModelCatalog.models(initialize: text)
        if !models.isEmpty { claudeModels = models }
    }

    /// The settings a new conversation starts with. A model chosen in the pop-up that came before is taken up as
    /// the model.
    public var aiDefaults: AISettings {
        get {
            if let data = defaults.data(forKey: Self.aiKey), let settings = try? JSONDecoder().decode(AISettings.self, from: data) {
                return settings
            }
            var settings = AISettings.standard
            if let old = defaults.string(forKey: Self.oldModelKey), !old.isEmpty { settings.model = old }
            return settings
        }
        nonmutating set {
            guard let data = try? JSONEncoder().encode(newValue) else { return }
            defaults.set(data, forKey: Self.aiKey)
            defaults.removeObject(forKey: Self.oldModelKey)
        }
    }
}

/// The words of the panel that sets them, Tug's.
public enum AIPanelText {
    /// Over the panel in Settings ▸ AI.
    public static let defaults = "Defaults for new conversations. Existing ones keep their settings."
    /// Over the panel in the sheet the entry's chip opens.
    public static let scene = "Settings apply to this scene’s conversation."
    public static let showOlder = "Show Older Models"
    public static let hideOlder = "Hide Older Models"

    /// The chip's first line, the connection in capitals: "CLAUDE CODE".
    public static func chipHeader(_ kind: AIConnectionKind) -> String { kind.title.uppercased() }
}
