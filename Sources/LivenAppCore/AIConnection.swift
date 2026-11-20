// How the app reaches the AI that writes a scene from a sentence: through Claude Code, signed in on this machine, or
// through the Anthropic API with a key. Both are one protocol, a connection, so the prompt area knows nothing about
// which is in use: it hands over a prompt and a scene file, and hears back progress, a closing message or a failure.

import Foundation

/// The two ways the prompt reaches an AI. A third is not designed for.
public enum AIConnectionKind: String, CaseIterable {
    case claudeCode = "claude-code"
    case anthropicAPI = "anthropic-api"

    /// The name the settings pane and the prompt area show.
    public var title: String {
        switch self {
        case .claudeCode: "Claude Code"
        case .anthropicAPI: "Anthropic API"
        }
    }
}

/// One prompt about one scene: what was asked, the file it is about, and what the user is looking at.
public struct PromptRequest: Equatable {
    public var prompt: String
    public var scene: URL
    public var context: PromptContext

    public init(prompt: String, scene: URL, context: PromptContext = PromptContext()) {
        self.prompt = prompt
        self.scene = scene
        self.context = context
    }
}

/// What the AI is doing while a request runs, as it arrives.
public enum ConnectionProgress: Equatable, Sendable {
    /// Thinking before it says or does anything.
    case thinking
    /// The reply so far, whole, each time more of it arrives.
    case saying(String)
    /// A step it is taking, in a few words: "Reading hello.toml", "Checking the scene".
    case working(String)
}

/// A request that did not finish, in the connection's own words: not signed in, no key, the API's error message.
public struct ConnectionFailure: Error, Equatable, Sendable, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}

/// A way to reach the AI. `send` returns the closing message, what the AI said it did, or throws a
/// `ConnectionFailure`; cancelling the task that awaits it is Stop, which ends the request and leaves whatever was
/// already written in the file. A document holds its connection on the main thread.
@MainActor
public protocol Connection: AnyObject {
    var kind: AIConnectionKind { get }
    func send(_ request: PromptRequest, progress: @escaping @Sendable (ConnectionProgress) -> Void) async throws -> String
}

extension Settings {
    static let connectionKey = "AIConnection"
    static let claudePathKey = "ClaudeCodePath"
    static let claudeModelKey = "ClaudeCodeModel"

    /// The connection the prompt uses; none until one is chosen, in the AI pane or by the app on first use. A value
    /// the defaults hold that names no connection reads as none.
    public var connection: AIConnectionKind? {
        get { defaults.string(forKey: Self.connectionKey).flatMap(AIConnectionKind.init(rawValue:)) }
        nonmutating set { defaults.set(newValue?.rawValue, forKey: Self.connectionKey) }
    }

    /// The `claude` the AI pane names, for one that is neither on the `PATH` nor at `~/.local/bin/claude`.
    public var claudePath: String? {
        get { defaults.string(forKey: Self.claudePathKey).flatMap { $0.isEmpty ? nil : $0 } }
        nonmutating set { defaults.set(newValue.flatMap { $0.isEmpty ? nil : $0 }, forKey: Self.claudePathKey) }
    }

    /// The model Claude Code is asked for with `--model`; none is Claude Code's own default.
    public var claudeModel: String? {
        get { defaults.string(forKey: Self.claudeModelKey).flatMap { $0.isEmpty ? nil : $0 } }
        nonmutating set { defaults.set(newValue.flatMap { $0.isEmpty ? nil : $0 }, forKey: Self.claudeModelKey) }
    }
}
