// How many tokens each Claude model Liven offers can hold, for the status bar's CONTEXT when a connection does not
// say. Claude Code reports its model's window in the stream's closing result, which wins over this table; the API's
// stream reports none, so a turn through it reads its window here.
import Foundation

public enum ModelWindows {
    /// Windows by model id, from Anthropic's model table (2026-11): every current model holds a million tokens
    /// except Haiku 4.5.
    public static let table: [String: Int] = [
        "claude-fable-5-2": 1_000_000,
        "claude-fable-5-1": 1_000_000,
        "claude-fable-5": 1_000_000,
        "claude-mythos-5-2": 1_000_000,
        "claude-mythos-5-1": 1_000_000,
        "claude-opus-5-5": 1_000_000,
        "claude-opus-5": 1_000_000,
        "claude-opus-4-8": 1_000_000,
        "claude-opus-4-7": 1_000_000,
        "claude-opus-4-6": 1_000_000,
        "claude-sonnet-5-5": 1_000_000,
        "claude-sonnet-5": 1_000_000,
        "claude-sonnet-4-6": 1_000_000,
        "claude-haiku-5-5": 1_000_000,
        "claude-haiku-4-5": 200_000,
    ]

    /// The window of `model`, as a connection names it: an id with a date after it is read as the id without,
    /// and `[1m]` asks for the million-token window. Nil for a model the table does not know.
    public static func window(for model: String) -> Int? {
        if model.hasSuffix("[1m]") { return 1_000_000 }
        if let size = table[model] { return size }
        // "claude-haiku-4-5-20251001" is "claude-haiku-4-5".
        let parts = model.split(separator: "-")
        if let last = parts.last, last.count == 8, last.allSatisfy(\.isNumber) {
            return table[parts.dropLast().joined(separator: "-")]
        }
        return nil
    }
}
