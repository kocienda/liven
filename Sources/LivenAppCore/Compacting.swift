// Compact Conversation: the one command that has the AI go on from a summary of the conversation so far, reached from
// Edit, by typing `/compact` in the prompt with an optional focus after it, and by a click on CONTEXT. Under Claude
// Code the summary is Claude Code's own `/compact`; under the API it is the API's on-demand compaction
// (`ToolLoop.compact`). Either way the transcript keeps every turn.
import Foundation
import Underling

public enum Compacting {
    /// The Edit menu's item.
    public static let title = "Compact Conversation"
    /// What the prompt takes as the command.
    public static let command = "/compact"
    /// CONTEXT's tooltip, which says what a click on it does.
    public static let help = "Click to compact the conversation: the AI goes on from a summary of it."
    /// What the bar says to a compaction asked of a conversation with nothing in it.
    public static let nothing = "There is no conversation to compact yet."
    /// What the bar says to one asked while a request runs.
    public static let busy = "The conversation can be compacted once the request under way has finished."

    /// The focus of a prompt that is the command, empty for none; nil for any other prompt. The command is the
    /// prompt's first word, alone or followed by space.
    public static func focus(of prompt: String) -> String? {
        let text = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.hasPrefix(command) else { return nil }
        let rest = text.dropFirst(command.count)
        guard rest.isEmpty || rest.first!.isWhitespace else { return nil }
        return rest.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The prompt the transcript shows for a compaction, and the one Claude Code is sent: the command and its focus.
    public static func prompt(focus: String) -> String {
        let focus = focus.trimmingCharacters(in: .whitespacesAndNewlines)
        return focus.isEmpty ? command : command + " " + focus
    }

    /// Whether the command is offered: never while a request runs, and only once the conversation has a turn.
    public static func enabled(prompting: Bool, transcript: Transcript) -> Bool {
        !prompting && !transcript.turns.isEmpty
    }

    /// Why a compaction asked now is refused; nil where it goes.
    public static func refusal(prompting: Bool, transcript: Transcript) -> String? {
        if prompting { return busy }
        return transcript.turns.isEmpty ? nothing : nil
    }
}

extension ToolLoop.Compaction {
    /// What the turn is told of it: the counts before and after, the summary's tokens standing for the count after,
    /// which the next request then makes whole; or why the history was kept.
    public var events: [TurnEvent] {
        switch self {
        case .compacted(let before, let summary): return [.compacted(before: before, after: summary)]
        case .kept(let why): return [.text("The conversation was not compacted: \(why).")]
        }
    }
}
