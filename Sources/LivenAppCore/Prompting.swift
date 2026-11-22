// The prompt area's logic that needs no window: which connection a prompt goes through, and the one undo step a
// prompt makes. The turns themselves are Underling's transcript, and the status bar under it says what a turn is doing.

import Foundation

/// Which connection the prompt uses: the one chosen, once there is one; on first use, Claude Code if it is installed
/// and signed in, else the API if a key is set; else none, and the prompt area says to set one up.
public enum ConnectionChoice {
    public static func choose(saved: AIConnectionKind?, claudeReady: Bool, apiKeySet: Bool) -> AIConnectionKind? {
        if let saved { return saved }
        if claudeReady { return .claudeCode }
        if apiKeySet { return .anthropicAPI }
        return nil
    }
}

/// A prompt is one undo step: the scene's text from before the send put back over whatever the AI left, however
/// many times it wrote the file meanwhile. The step goes through the same guarded save as every other undo, so a
/// file somebody else changes after the prompt clears it as it clears the rest.
public struct PromptUndo {
    public static let name = "Prompt"
    public let before: String

    public init(before: String) { self.before = before }

    /// The step for the file the prompt left, or none when it left the text as it was.
    public func step(after: String) -> UndoStep? {
        after == before ? nil : UndoStep(name: Self.name, before: before, after: after)
    }
}
