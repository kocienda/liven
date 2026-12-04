// What the prompt's editor does with its keys and what it remembers, as Tug's prompt entry does: which Return sends
// and which makes a new line, which arrows walk the prompts sent before, the walk itself, where nothing typed is lost,
// and the draft and the history a scene keeps between launches.

import Foundation

/// The meaning of the editor's keys.
public enum PromptKeys {
    public enum Enter: Equatable {
        case newline
        case submit
    }

    /// Return makes a new line and Shift-Return sends; ⌘Return sends whatever else is held. With Option or Control
    /// and no Command the key is the text view's own, a new line.
    public static func enter(shift: Bool, command: Bool, option: Bool = false, control: Bool = false) -> Enter {
        if command { return .submit }
        if option || control { return .newline }
        return shift ? .submit : .newline
    }

    public enum Arrow: Equatable {
        case history
        case caret
    }

    /// An up or down arrow. Plain, it moves the caret and nothing else. With Option it walks the history wherever the
    /// caret is. With Command it keeps its own meaning, the start or end of the text, and walks the history only when
    /// the caret is already there (`atBoundary`: collapsed at the edge the arrow points to). With Shift or Control it is
    /// never the history: ⇧⌥ duplicates the line and ⇧⌘ selects to an end, as in Tug's prompt.
    public static func arrow(option: Bool, command: Bool, atBoundary: Bool, shift: Bool = false, control: Bool = false) -> Arrow {
        if shift || control { return .caret }
        if option { return .history }
        if command { return atBoundary ? .history : .caret }
        return .caret
    }
}

/// The prompts sent before, oldest first, and a walk through them. Every step stashes what the editor holds into the
/// slot it leaves, the draft or the edits made over a recalled prompt, and gives that back when the walk returns, so
/// no step loses typing. Sending ends the walk.
public struct PromptHistory: Equatable {
    /// The most prompts kept.
    public static let limit = 100

    public private(set) var entries: [String]
    /// The entry the editor shows; nil is the draft.
    private var cursor: Int?
    private var draft = ""
    /// What was typed over an entry while walking, by its index.
    private var edits: [Int: String] = [:]

    public init(_ entries: [String] = []) {
        self.entries = Array(entries.suffix(Self.limit))
    }

    /// One step toward older prompts: the text to show, or nil when there is none older.
    public mutating func back(current: String) -> String? {
        let next = (cursor ?? entries.count) - 1
        guard next >= 0 else { return nil }
        stash(current)
        cursor = next
        return edits[next] ?? entries[next]
    }

    /// One step toward newer prompts, ending on the draft: the text to show, or nil when the editor is on the draft.
    public mutating func forward(current: String) -> String? {
        guard let at = cursor else { return nil }
        stash(current)
        if at + 1 < entries.count {
            cursor = at + 1
            return edits[at + 1] ?? entries[at + 1]
        }
        cursor = nil
        return draft
    }

    /// A prompt was sent: it becomes the newest entry (not twice running), and the walk starts over from an empty
    /// draft.
    public mutating func sent(_ prompt: String) {
        if entries.last != prompt { entries.append(prompt) }
        if entries.count > Self.limit { entries.removeFirst(entries.count - Self.limit) }
        cursor = nil
        draft = ""
        edits = [:]
    }

    private mutating func stash(_ current: String) {
        if let at = cursor {
            if current == entries[at] { edits[at] = nil } else { edits[at] = current }
        } else {
            draft = current
        }
    }
}

/// The prompts waiting on the request under way, in the order they were sent, as Tug queues a prompt sent mid-turn.
public struct PromptQueue: Equatable {
    public private(set) var waiting: [String] = []

    public init() {}

    public var count: Int { waiting.count }

    public mutating func add(_ prompt: String) { waiting.append(prompt) }

    /// The next prompt to send, taken off the queue.
    public mutating func next() -> String? { waiting.isEmpty ? nil : waiting.removeFirst() }

    /// Stop empties the queue: what waited goes back to the editor, above whatever is typed there, a blank line
    /// between each two.
    public mutating func returned(over draft: String) -> String {
        let parts = waiting + (draft.isEmpty ? [] : [draft])
        waiting = []
        return parts.joined(separator: "\n\n")
    }
}

/// Tells a change of the defaults that touched a setting from one that only kept the prompt's text. The draft is
/// kept at every keystroke, and `UserDefaults.didChangeNotification` says nothing of which key changed, so an observer
/// that rebuilds what the settings show would rebuild it at every keystroke; it asks `changed()` first.
public final class SettingsWatch {
    /// The keys that hold no setting: the prompt's draft and its history, kept per scene.
    static let unwatched = [Settings.promptDraftsKey, Settings.promptHistoriesKey]

    private let defaults: UserDefaults
    private var last: NSDictionary

    public init(_ defaults: UserDefaults = .standard) {
        self.defaults = defaults
        last = Self.snapshot(of: defaults)
    }

    private static func snapshot(of defaults: UserDefaults) -> NSDictionary {
        var all = defaults.dictionaryRepresentation()
        for key in unwatched { all[key] = nil }
        return all as NSDictionary
    }

    /// Whether anything but the prompt's kept text changed since it was last asked, or since it was made.
    public func changed() -> Bool {
        let now = Self.snapshot(of: defaults)
        defer { last = now }
        return !now.isEqual(last)
    }
}

extension Settings {
    static let promptDraftsKey = "PromptDrafts"
    static let promptHistoriesKey = "PromptHistories"

    /// What was typed and not sent for the scene at `url`, kept between launches.
    public func promptDraft(for scene: URL) -> String {
        (defaults.dictionary(forKey: Self.promptDraftsKey)?[scene.standardizedFileURL.path] as? String) ?? ""
    }

    public func setPromptDraft(_ draft: String, for scene: URL) {
        var all = defaults.dictionary(forKey: Self.promptDraftsKey) ?? [:]
        all[scene.standardizedFileURL.path] = draft.isEmpty ? nil : draft
        defaults.set(all, forKey: Self.promptDraftsKey)
    }

    /// The prompts sent for the scene at `url`, oldest first.
    public func promptHistory(for scene: URL) -> PromptHistory {
        PromptHistory((defaults.dictionary(forKey: Self.promptHistoriesKey)?[scene.standardizedFileURL.path] as? [String]) ?? [])
    }

    public func setPromptHistory(_ history: PromptHistory, for scene: URL) {
        var all = defaults.dictionary(forKey: Self.promptHistoriesKey) ?? [:]
        all[scene.standardizedFileURL.path] = history.entries.isEmpty ? nil : history.entries
        defaults.set(all, forKey: Self.promptHistoriesKey)
    }
}
