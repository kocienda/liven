// How the app reaches the AI that writes a scene from a sentence: through Claude Code, signed in on this machine, or
// through the Anthropic API with a key. Both are one protocol, a connection, so the prompt area knows nothing about
// which is in use: it hands over a prompt and a scene file, and hears back the reply as Underling's turn events (its text,
// its thinking, its tool calls with their inputs and results, the model and each request's tokens), then that it
// finished, or a failure.

import Underling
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
    /// Whether `scene` is a cast member, a member of the cast drawn standing alone: its assistant is told only to draw it
    /// (`ClaudeCode.castMemberPrompt`, `AnthropicAPI.castMemberSystem`), with the cast member's tools.
    public var castMember: Bool
    /// For a cast member, the scene it was opened from, whose style's manner it is drawn in; nil for one standing alone,
    /// which is drawn in the fallback's.
    public var setting: URL?
    /// The members on audition while the Audition is up: the request is the movie's, in its conversation, but runs
    /// under the cast member branch's words for these members' files and leaves the movie file alone. Empty for any
    /// other request. A built-in's copy beside the movie is made before the request is sent (`Audition.copyBuiltIns`).
    public var roster: [Auditioned]
    /// For Compact Conversation, the focus the summary is to keep, empty for none (`Compacting`): the request asks
    /// for the conversation's summary and nothing else, and `prompt` is not sent. Nil for any other request.
    public var compaction: String?

    public init(prompt: String, scene: URL, context: PromptContext = PromptContext(), castMember: Bool = false, setting: URL? = nil,
                roster: [Auditioned] = [], compaction: String? = nil) {
        self.prompt = prompt
        self.scene = scene
        self.context = context
        self.castMember = castMember
        self.setting = setting
        self.roster = roster
        self.compaction = compaction
    }

    /// Whether the request is an audition's: the movie's, working on the roster's member files.
    public var auditioning: Bool { !castMember && !roster.isEmpty }
}

/// A request that did not finish, in the connection's own words: not signed in, no key, the API's error message.
public struct ConnectionFailure: Error, Equatable, Sendable, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}

/// A way to reach the AI. `send` reports the reply as it arrives and returns when the request has finished, or throws
/// a `ConnectionFailure`; canceling the task that awaits it is Stop, which ends the request and leaves whatever was
/// already written in the file. Words the AI did not stream but the connection has to say, such as a request it
/// declined, are reported as text. A document holds its connection on the main thread.
@MainActor
public protocol Connection: AnyObject {
    var kind: AIConnectionKind { get }
    /// The folder the connection keeps a session's pictures in, the frames it is sent and the ones the AI draws;
    /// a tool call's picture is shown from there.
    var picturesFolder: URL { get }
    func send(_ request: PromptRequest, report: @escaping @Sendable (TurnEvent) -> Void) async throws
}

extension Settings {
    static let connectionKey = "AIConnection"
    static let claudePathKey = "ClaudeCodePath"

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
}
