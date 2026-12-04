// What a reply's folding blocks say, apart from how they are drawn: a tool call's header words, its result word,
// the line its error band shows and what its Copy takes; a diff body's lines; thinking's preview; and whether a
// block stands open or folded.
import Foundation

/// The words of a tool call's block, Tug's header without its Copy: `[dot] Name target… result | ⌄`.
public enum UnderlingToolText {
    /// The call's name, in the host's words when it gave some.
    public static func title(_ call: ToolCall) -> String {
        call.presentation?.title ?? call.name
    }

    /// What the call acts on, the host's when it gave one.
    public static func target(_ call: ToolCall) -> String {
        call.presentation?.target ?? call.target
    }

    /// The header's words: the name, then what it acts on.
    public static func header(_ call: ToolCall) -> String {
        let target = target(call)
        return target.isEmpty ? title(call) : "\(title(call)) \(target)"
    }

    /// The short result shown once the call has ended: the host's word, else `failed`, else the count of lines it
    /// gave back, else `done`. Nil while it runs, when the clock stands in its place.
    public static func result(_ call: ToolCall) -> String? {
        guard call.state != .running else { return nil }
        if let word = call.presentation?.result { return word }
        if call.state == .failed { return "failed" }
        let lines = lineCount(call.result ?? "")
        if lines == 0 { return "done" }
        return lines == 1 ? "1 line" : "\(lines) lines"
    }

    /// The band under a failed call's header: the first line of its error with words on it; nil for any other call.
    /// A call in the caution tone has none: it was refused, and its header's word says so.
    public static func errorLine(_ call: ToolCall) -> String? {
        guard call.state == .failed, !cautioned(call), let result = call.result else { return nil }
        return result.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty }
    }

    /// The call as text: its input, then its result. What a call with no body of its own opens to.
    public static func copy(_ call: ToolCall) -> String {
        [call.input, call.result ?? ""].filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    /// What the call opens to: the host's body, else its input and result as text.
    public static func body(_ call: ToolCall) -> ToolBody {
        if let body = call.presentation?.body { return body }
        let text = copy(call)
        return text.isEmpty ? .none : .text(text)
    }

    /// Whether the host gave the call the caution tone, which its dot and result word take in place of the state's.
    public static func cautioned(_ call: ToolCall) -> Bool {
        call.presentation?.tone == .caution
    }

    /// Whether the call has a body to open, and so a chevron.
    public static func opens(_ call: ToolCall) -> Bool {
        body(call) != .none
    }

    /// How long the call has run, as the header's clock shows it.
    public static func clock(since start: Date, now: Date = Date()) -> String {
        UnderlingFormat.duration(max(0, now.timeIntervalSince(start)))
    }

    private static func lineCount(_ text: String) -> Int {
        var lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        while let last = lines.last, last.trimmingCharacters(in: .whitespaces).isEmpty { lines.removeLast() }
        return lines.count
    }
}

/// Whether a block stands open. A block starts as its kind says; the user's chevron opens and folds it, and once
/// the user has chosen, what the transcript does no longer moves it.
public struct UnderlingFold: Equatable, Sendable {
    public private(set) var open: Bool
    /// Whether the user has opened or folded it by hand.
    public private(set) var chosen = false

    public init(open: Bool) {
        self.open = open
    }

    /// A tool call: folded until the user opens it.
    public static let tool = UnderlingFold(open: false)

    /// Thinking: the turn's latest note open while the turn runs, folded once it has ended.
    public static func thinking(running: Bool) -> UnderlingFold {
        UnderlingFold(open: running)
    }

    /// The chevron, pressed.
    public mutating func toggle() {
        open.toggle()
        chosen = true
    }

    /// What the transcript asks for, which stands unless the user has chosen.
    public mutating func settle(open: Bool) {
        if !chosen { self.open = open }
    }

    /// Makes how it stands the user's choice.
    public mutating func keep() {
        chosen = true
    }

    /// Whether the error band shows: only while folded, and only when there is a line for it.
    public func showsBand(_ line: String?) -> Bool {
        !open && line != nil
    }
}

/// The words of a thinking note: its label, and the line it shows while folded.
public enum UnderlingThinkingText {
    public static let label = "Thinking"
    /// The button over a running note's last lines, which opens the whole note.
    public static let earlier = "Show Earlier Thinking"
    /// How many lines of a running note show; the rest stand behind `earlier`.
    public static let tailLines = 12

    /// The first line of the thinking with words on it, its markdown markers dropped and its spaces run together.
    public static func preview(_ text: String) -> String {
        for line in text.split(whereSeparator: \.isNewline) {
            var words = line.trimmingCharacters(in: .whitespaces)
            while let first = words.first, "#>-*+".contains(first) {
                words = String(words.dropFirst()).trimmingCharacters(in: .whitespaces)
            }
            words = words.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
            let joined = words.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if !joined.isEmpty { return joined }
        }
        return ""
    }

    /// Whether the note has a body to open: only when the connection gave the thinking's words.
    public static func opens(_ text: String) -> Bool {
        !preview(text).isEmpty
    }
}

/// One line of a diff body.
public struct UnderlingDiffLine: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        /// In both texts.
        case same
        /// In the old text only.
        case removed
        /// In the new text only.
        case added
        /// A run of unchanged lines left out; the line's text is empty and `skipped` says how many.
        case gap
    }

    public var kind: Kind
    public var text: String
    public var skipped: Int

    public init(_ kind: Kind, _ text: String, skipped: Int = 0) {
        self.kind = kind
        self.text = text
        self.skipped = skipped
    }
}

/// The lines removed and added between two texts, by the longest run of lines they share.
public enum UnderlingDiff {
    /// Past this many cells of comparison the texts are shown as all removed, then all added.
    static let budget = 4_000_000

    /// Every line of both texts, each marked as kept, removed or added; removals come before the additions they
    /// stand beside.
    public static func lines(old: String, new: String) -> [UnderlingDiffLine] {
        let a = split(old), b = split(new)
        var head = 0
        while head < a.count, head < b.count, a[head] == b[head] { head += 1 }
        var tail = 0
        while tail < a.count - head, tail < b.count - head, a[a.count - 1 - tail] == b[b.count - 1 - tail] { tail += 1 }
        let x = Array(a[head..<(a.count - tail)]), y = Array(b[head..<(b.count - tail)])
        var middle: [UnderlingDiffLine] = []
        if x.count * y.count > budget {
            middle = x.map { UnderlingDiffLine(.removed, $0) } + y.map { UnderlingDiffLine(.added, $0) }
        } else {
            // The length of the longest shared run from each pair of places onward.
            let n = x.count, m = y.count
            var table = [[Int]](repeating: [Int](repeating: 0, count: m + 1), count: n + 1)
            for i in stride(from: n - 1, through: 0, by: -1) {
                for j in stride(from: m - 1, through: 0, by: -1) {
                    table[i][j] = x[i] == y[j] ? table[i + 1][j + 1] + 1 : max(table[i + 1][j], table[i][j + 1])
                }
            }
            var i = 0, j = 0
            while i < n || j < m {
                if i < n, j < m, x[i] == y[j] {
                    middle.append(UnderlingDiffLine(.same, x[i]))
                    i += 1
                    j += 1
                } else if i < n, j == m || table[i + 1][j] >= table[i][j + 1] {
                    middle.append(UnderlingDiffLine(.removed, x[i]))
                    i += 1
                } else {
                    middle.append(UnderlingDiffLine(.added, y[j]))
                    j += 1
                }
            }
        }
        return a[..<head].map { UnderlingDiffLine(.same, $0) } + middle
            + a[(a.count - tail)...].map { UnderlingDiffLine(.same, $0) }
    }

    /// The changed lines with `context` unchanged lines either side of each change; the unchanged lines between
    /// are one gap that says how many it leaves out. Two texts with no change are no lines.
    public static func hunks(old: String, new: String, context: Int = 3) -> [UnderlingDiffLine] {
        let all = lines(old: old, new: new)
        let changed = all.indices.filter { all[$0].kind != .same }
        guard !changed.isEmpty else { return [] }
        var keep = [Bool](repeating: false, count: all.count)
        for index in changed {
            for near in max(0, index - context)...min(all.count - 1, index + context) { keep[near] = true }
        }
        var out: [UnderlingDiffLine] = []
        var skipped = 0
        for (index, line) in all.enumerated() {
            if keep[index] {
                if skipped > 0 { out.append(UnderlingDiffLine(.gap, "", skipped: skipped)) }
                skipped = 0
                out.append(line)
            } else {
                skipped += 1
            }
        }
        if skipped > 0 { out.append(UnderlingDiffLine(.gap, "", skipped: skipped)) }
        return out
    }

    /// How many lines a diff removes and adds.
    public static func counts(_ lines: [UnderlingDiffLine]) -> (removed: Int, added: Int) {
        (lines.filter { $0.kind == .removed }.count, lines.filter { $0.kind == .added }.count)
    }

    private static func split(_ text: String) -> [String] {
        guard !text.isEmpty else { return [] }
        var lines = text.components(separatedBy: "\n")
        if lines.last == "" { lines.removeLast() }
        return lines
    }
}
