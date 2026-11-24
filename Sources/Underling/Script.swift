// A script read as spoken prose. A script is often markdown, so what is plainly not spoken is left out before its words
// are taken: a heading line, a table row, a rule, a fenced code block and an HTML comment. Emphasis marks are dropped
// from a word's ends, so `*so*` is the word `so`; everything else a word carries is kept as the script writes it.
import Foundation

extension Narration {
    /// A script's spoken words, and how many of its lines were left out as not spoken. A blank line is not counted.
    public struct SpokenScript: Equatable, Sendable {
        public var words: [String]
        public var linesLeftOut: Int
    }

    /// The spoken words of a script: its lines with headings, table rows, rules, fenced code and HTML comments left
    /// out, split at whitespace, each word's emphasis marks dropped from its ends. A token with no letter or digit in
    /// it, a dash standing alone, is not a word; its punctuation goes to the word before it.
    public static func spoken(script: String) -> SpokenScript {
        let lines = script.components(separatedBy: .newlines)
        var kept: [String] = []
        var leftOut = 0
        var inFence: String?
        var inComment = false
        let table = tableRows(lines)
        for (i, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let fence = inFence {
                if trimmed.hasPrefix(fence) { inFence = nil }
                if !trimmed.isEmpty { leftOut += 1 }
                continue
            }
            if !inComment, let fence = ["```", "~~~"].first(where: { trimmed.hasPrefix($0) }) {
                inFence = fence
                leftOut += 1
                continue
            }
            let (text, hadComment) = removingComments(line, inComment: &inComment)
            let rest = text.trimmingCharacters(in: .whitespaces)
            if rest.isEmpty {
                if hadComment { leftOut += 1 }
                continue
            }
            if isHeading(rest) || isRule(rest) || table.contains(i) {
                leftOut += 1
                continue
            }
            kept.append(text)
        }
        var words: [String] = []
        for token in kept.joined(separator: "\n").split(whereSeparator: { $0.isWhitespace }).map({ withoutEmphasis(String($0)) }) {
            guard !token.isEmpty else { continue }
            if comparable(token).isEmpty {
                if let last = words.indices.last { words[last] += token }
            } else {
                words.append(token)
            }
        }
        return SpokenScript(words: words, linesLeftOut: leftOut)
    }

    /// A line with its HTML comments taken out, and whether it had any; `inComment` carries a comment across lines.
    static func removingComments(_ line: String, inComment: inout Bool) -> (String, Bool) {
        var out = ""
        var rest = Substring(line)
        var had = false
        while !rest.isEmpty {
            if inComment {
                had = true
                guard let close = rest.range(of: "-->") else { return (out, true) }
                rest = rest[close.upperBound...]
                inComment = false
            } else {
                guard let open = rest.range(of: "<!--") else { out += rest; break }
                out += rest[..<open.lowerBound]
                rest = rest[open.upperBound...]
                inComment = true
                had = true
            }
        }
        return (out, had)
    }

    /// An ATX heading: one to six `#`, then a space or nothing.
    static func isHeading(_ trimmed: String) -> Bool {
        let hashes = trimmed.prefix(while: { $0 == "#" }).count
        guard (1...6).contains(hashes) else { return false }
        let after = trimmed.dropFirst(hashes)
        return after.isEmpty || after.first!.isWhitespace
    }

    /// A rule: three or more of one of `-`, `*`, `_` or `=`, with spaces between allowed and nothing else.
    static func isRule(_ trimmed: String) -> Bool {
        let marks = trimmed.filter { !$0.isWhitespace }
        guard marks.count >= 3, let first = marks.first, "-*_=".contains(first) else { return false }
        return marks.allSatisfy { $0 == first }
    }

    /// The lines of the script's tables: a line that starts with `|`, and every line holding a `|` in a run of such
    /// lines that holds a separator row, as `|---|:--:|`.
    static func tableRows(_ lines: [String]) -> Set<Int> {
        let trimmed = lines.map { $0.trimmingCharacters(in: .whitespaces) }
        func isSeparator(_ s: String) -> Bool {
            s.contains("|") && s.contains("-") && s.allSatisfy { "|:- \t".contains($0) }
        }
        var rows = Set(trimmed.indices.filter { trimmed[$0].hasPrefix("|") })
        var i = 0
        while i < trimmed.count {
            guard trimmed[i].contains("|") else { i += 1; continue }
            var j = i
            while j < trimmed.count && trimmed[j].contains("|") { j += 1 }
            if (i..<j).contains(where: { isSeparator(trimmed[$0]) }) { rows.formUnion(i..<j) }
            i = j
        }
        return rows
    }

    /// A word with the emphasis marks, `*` and `_`, dropped from the punctuation before its first letter or digit and
    /// after its last.
    static func withoutEmphasis(_ word: String) -> String {
        let isMark: (Character) -> Bool = { $0 == "*" || $0 == "_" }
        let isText: (Character) -> Bool = { $0.isLetter || $0.isNumber }
        guard let first = word.firstIndex(where: isText), let last = word.lastIndex(where: isText) else {
            return word.filter { !isMark($0) }
        }
        return word[..<first].filter { !isMark($0) } + word[first...last] + word[word.index(after: last)...].filter { !isMark($0) }
    }
}
