// The prompt area's logic that needs no window: which connection a prompt goes through, the exchange it shows (what
// was asked, what the AI did as it went, and what it said), and the one undo step a prompt makes.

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

/// The prompts of one document and what came back, newest last. The exchange lives with the open document.
public struct Exchange: Equatable {
    public struct Turn: Equatable {
        public enum State: Equatable {
            case running
            case finished
            case failed
            case stopped
        }

        public let prompt: String
        /// The steps the AI took, in a few words each, in order.
        public var steps: [String] = []
        /// What the AI said: the reply so far while it runs, then its closing message, or the failure.
        public var reply = ""
        public var state = State.running
        /// Whether it is thinking now, with nothing yet said since.
        public var thinking = false

        public init(prompt: String) { self.prompt = prompt }

        /// One line saying what is happening now, for while it runs.
        public var now: String {
            if thinking { return "Thinking…" }
            if let step = steps.last, reply.isEmpty || stepCameLast { return step + "…" }
            return reply.isEmpty ? "Waiting for the AI…" : "Writing…"
        }

        /// Whether the latest step came after the reply last grew.
        var stepCameLast = false
    }

    public private(set) var turns: [Turn] = []

    public init() {}

    public var running: Bool { turns.last?.state == .running }

    public mutating func begin(_ prompt: String) {
        turns.append(Turn(prompt: prompt))
    }

    public mutating func apply(_ progress: ConnectionProgress) {
        guard running else { return }
        switch progress {
        case .thinking:
            turns[turns.count - 1].thinking = true
        case .saying(let text):
            turns[turns.count - 1].thinking = false
            turns[turns.count - 1].reply = text
            turns[turns.count - 1].stepCameLast = false
        case .working(let step):
            turns[turns.count - 1].thinking = false
            if turns[turns.count - 1].steps.last != step { turns[turns.count - 1].steps.append(step) }
            turns[turns.count - 1].stepCameLast = true
        }
    }

    /// The request ended: with its closing message, in failure with the connection's words, or stopped.
    public mutating func end(_ outcome: Outcome) {
        guard running else { return }
        let last = turns.count - 1
        turns[last].thinking = false
        switch outcome {
        case .finished(let message):
            turns[last].reply = message
            turns[last].state = .finished
        case .failed(let why):
            turns[last].reply = why
            turns[last].state = .failed
        case .stopped:
            turns[last].state = .stopped
        }
    }

    public enum Outcome: Equatable {
        case finished(String)
        case failed(String)
        case stopped
    }
}
