// A script read as spoken prose. A script is often markdown, so what is plainly not spoken is left out before its words
// are taken: a heading line, a table row, a rule, a fenced code block and an HTML comment. Emphasis marks are dropped
// from a word's ends, so `*so*` is the word `so`; everything else a word carries is kept as the script writes it. A
// script's comments are read by the same rules, so what is a comment to its words is a comment to its readers, and so
// are the places of its words and of what is left out, so a tone laid by them agrees with what is spoken. A `\r\n` is
// one line break, as a text view counts it.
import Foundation

extension Narration {
    /// A script's spoken words, and how many of its lines were left out as not spoken. A blank line is not counted.
    public struct SpokenScript: Equatable, Sendable {
        public var words: [String]
        public var linesLeftOut: Int
    }

    /// One HTML comment of a script: the text between its `<!--` and its `-->`, its lines joined by a newline, and the
    /// line it starts on, counting from 1. A comment left open runs to the script's end.
    public struct ScriptComment: Equatable, Sendable {
        public var text: String
        public var line: Int

        public init(text: String, line: Int) {
            self.text = text
            self.line = line
        }
    }

    /// A script's HTML comments in order, by the rules `spoken(script:)` reads them by: a fenced code block's lines
    /// hold none, a fence does not open inside a comment, and a comment may sit inside a line or run across several.
    public static func comments(script: String) -> [ScriptComment] {
        scan(lines(of: script), length: (script as NSString).length).comments.map(\.comment)
    }

    /// The spoken words of a script: its lines with headings, table rows, rules, fenced code and HTML comments left
    /// out, split at whitespace, each word's emphasis marks dropped from its ends. A token with no letter or digit in
    /// it, a dash standing alone, is not a word; its punctuation goes to the word before it.
    public static func spoken(script: String) -> SpokenScript {
        let places = scriptPlaces(script: script)
        return SpokenScript(words: places.words.map(\.text), linesLeftOut: places.linesLeftOut)
    }

    /// Where a script's spoken words and the parts left out stand in its text, in UTF-16 units, from the one scan
    /// `spoken(script:)` and `comments(script:)` are read from, so a tone laid by these places and the words spoken
    /// cannot disagree.
    public struct ScriptPlaces: Equatable, Sendable {
        public struct Word: Equatable, Sendable {
            /// The word as `spoken(script:)` gives it.
            public var text: String
            /// From its first token's first unit to its last token's end, emphasis marks and any comment inside it
            /// included.
            public var range: NSRange
        }

        public var words: [Word]
        /// Headings, table rows, rules, fenced lines and comments, each its own range, in the order they start.
        public var leftOut: [NSRange]
        /// The comments among `leftOut`, each from its `<!--` through its `-->`, or to the end when left open.
        public var comments: [NSRange]
        /// Each line's start, a `\r\n` one break.
        public var lineStarts: [Int]
        /// As `SpokenScript.linesLeftOut`.
        public var linesLeftOut: Int
    }

    /// The places of a script's spoken words and of the parts left out.
    public static func scriptPlaces(script: String) -> ScriptPlaces {
        let string = script as NSString
        let lines = lines(of: script)
        let scanned = scan(lines, length: string.length)
        let table = tableRows(lines.map(\.text))
        var words: [ScriptPlaces.Word] = []
        var leftOut: [NSRange] = []
        var leftOutLines = 0
        for (i, line) in scanned.lines.enumerated() {
            let whole = NSRange(location: lines[i].start, length: (lines[i].text as NSString).length)
            guard case let .text(text, hadComment, map) = line else {
                if case .fenced(blank: false) = line { leftOutLines += 1 }
                if whole.length > 0 { leftOut.append(whole) }
                continue
            }
            let rest = text.trimmingCharacters(in: .whitespaces)
            if rest.isEmpty {
                if hadComment { leftOutLines += 1 }
                continue
            }
            if isHeading(rest) || isRule(rest) || table.contains(i) {
                leftOutLines += 1
                leftOut.append(whole)
                continue
            }
            for token in tokens(text) {
                let word = withoutEmphasis(token.text)
                guard !word.isEmpty else { continue }
                let range = NSRange(location: lines[i].start + map[token.start],
                                    length: map[token.end - 1] + 1 - map[token.start])
                if comparable(word).isEmpty {
                    guard let last = words.indices.last else { continue }
                    words[last].text += word
                    words[last].range = NSUnionRange(words[last].range, range)
                } else {
                    words.append(ScriptPlaces.Word(text: word, range: range))
                }
            }
        }
        let comments = scanned.comments.map(\.range)
        leftOut.append(contentsOf: comments)
        leftOut.sort { $0.location != $1.location ? $0.location < $1.location : $0.length < $1.length }
        return ScriptPlaces(words: words, leftOut: leftOut, comments: comments, lineStarts: lines.map(\.start),
                            linesLeftOut: leftOutLines)
    }

    /// One ATX heading of a script: its level, its title, the line it stands on and the section under it.
    public struct ScriptHeading: Equatable, Sendable {
        /// 1 to 6, the count of its `#`.
        public var level: Int
        /// The text after the hashes, trimmed, a closing run of `#` dropped.
        public var title: String
        /// The line it stands on, counting from 1, as the ruler counts.
        public var line: Int
        /// Its own line through the line before the next heading of its level or a higher one (fewer `#`), or the
        /// script's last line.
        public var section: ClosedRange<Int>

        public init(level: Int, title: String, line: Int, section: ClosedRange<Int>) {
            self.level = level
            self.title = title
            self.line = line
            self.section = section
        }
    }

    /// A script's headings in order, read by the scan `spoken(script:)` reads by, so a heading inside fenced code or
    /// a comment is none.
    public static func headings(script: String) -> [ScriptHeading] {
        let lines = lines(of: script)
        let scanned = scan(lines, length: (script as NSString).length)
        var found: [(level: Int, title: String, line: Int)] = []
        for (i, line) in scanned.lines.enumerated() {
            guard case let .text(text, _, _) = line else { continue }
            let rest = text.trimmingCharacters(in: .whitespaces)
            guard isHeading(rest) else { continue }
            let level = rest.prefix(while: { $0 == "#" }).count
            var title = rest.dropFirst(level).trimmingCharacters(in: .whitespaces)
            if title.allSatisfy({ $0 == "#" }) {
                title = ""
            } else if let closing = title.range(of: "\\s#+$", options: .regularExpression) {
                title = title[..<closing.lowerBound].trimmingCharacters(in: .whitespaces)
            }
            found.append((level, title, i + 1))
        }
        return found.enumerated().map { k, heading in
            let next = found[(k + 1)...].first { $0.level <= heading.level }
            let last = max(heading.line, (next?.line ?? lines.count + 1) - 1)
            return ScriptHeading(level: heading.level, title: heading.title, line: heading.line, section: heading.line...last)
        }
    }

    /// One line of a script: its text without its break, and where it starts, in UTF-16 units.
    struct Line: Equatable {
        var text: String
        var start: Int
    }

    /// A script's lines: a `\r\n` is one break, and a lone `\n`, `\r`, U+2028, U+2029 or any other newline is one.
    static func lines(of script: String) -> [Line] {
        let string = script as NSString
        var lines: [Line] = []
        var start = 0
        var at = 0
        while at < string.length {
            let c = string.character(at: at)
            guard let scalar = Unicode.Scalar(c), CharacterSet.newlines.contains(scalar) else { at += 1; continue }
            lines.append(Line(text: string.substring(with: NSRange(location: start, length: at - start)), start: start))
            at += (c == 0x0D && at + 1 < string.length && string.character(at: at + 1) == 0x0A) ? 2 : 1
            start = at
        }
        lines.append(Line(text: string.substring(from: start), start: start))
        return lines
    }

    /// Each line's start in a text, a `\r\n` one break: the rule a line is numbered by.
    public static func lineStarts(of text: String) -> [Int] {
        lines(of: text).map(\.start)
    }

    /// The tokens of a line's kept text, split at whitespace, with their UTF-16 bounds in that text.
    static func tokens(_ text: String) -> [(text: String, start: Int, end: Int)] {
        var found: [(String, Int, Int)] = []
        var offset = 0
        var start: Int?
        var token = ""
        for character in text {
            let width = character.utf16.count
            if character.isWhitespace {
                if let s = start { found.append((token, s, offset)) }
                start = nil
                token = ""
            } else {
                if start == nil { start = offset }
                token.append(character)
            }
            offset += width
        }
        if let s = start { found.append((token, s, offset)) }
        return found.map { (text: $0.0, start: $0.1, end: $0.2) }
    }

    /// A script's line as the scan leaves it: a line of a fenced code block, fence lines included, or the line's text
    /// with its comments taken out, whether it had any, and for each UTF-16 unit kept, its place in the line.
    enum ScannedLine: Equatable {
        case fenced(blank: Bool)
        case text(String, hadComment: Bool, map: [Int])
    }

    /// A comment as the scan finds it: what it says, and its range in the whole script.
    struct FoundComment: Equatable {
        var comment: ScriptComment
        var range: NSRange
    }

    /// The one walk over a script's lines that says what is fenced and what is a comment, which both the spoken words
    /// and the comments are read from.
    static func scan(_ lines: [Line], length: Int) -> (lines: [ScannedLine], comments: [FoundComment]) {
        var scanned: [ScannedLine] = []
        var comments: [FoundComment] = []
        var open: FoundComment?
        var inFence: String?
        for (i, whole) in lines.enumerated() {
            let line = whole.text
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let fence = inFence {
                if trimmed.hasPrefix(fence) { inFence = nil }
                scanned.append(.fenced(blank: trimmed.isEmpty))
                continue
            }
            if open == nil, let fence = ["```", "~~~"].first(where: { trimmed.hasPrefix($0) }) {
                inFence = fence
                scanned.append(.fenced(blank: false))
                continue
            }
            let (text, hadComment, map) = removingComments(line, number: i + 1, start: whole.start, open: &open, into: &comments)
            scanned.append(.text(text, hadComment: hadComment, map: map))
        }
        if var open {
            open.range.length = length - open.range.location
            comments.append(open)
        }
        return (scanned, comments)
    }

    /// A line with its HTML comments taken out, whether it had any, and for each UTF-16 unit kept its place in the
    /// line. `open` carries a comment across lines, gaining each line's part of it, and a comment is put in `comments`
    /// when it closes, its range running from its `<!--` in the line that opened it to its `-->`.
    static func removingComments(_ line: String, number: Int, start: Int, open: inout FoundComment?,
                                 into comments: inout [FoundComment]) -> (String, Bool, [Int]) {
        var out = ""
        var map: [Int] = []
        var rest = Substring(line)
        var had = false
        var continuing = open != nil
        func offset(_ index: String.Index) -> Int { line.utf16.distance(from: line.startIndex, to: index) }
        func keep(_ part: Substring) {
            out += part
            let from = offset(part.startIndex)
            map.append(contentsOf: from..<(from + part.utf16.count))
        }
        while !rest.isEmpty || continuing {
            if var found = open {
                // A blank line inside a comment is a blank line, and is not counted as left out.
                if !rest.isEmpty { had = true }
                if continuing { found.comment.text += "\n" }
                continuing = false
                guard let close = rest.range(of: "-->") else {
                    found.comment.text += rest
                    open = found
                    return (out, had, map)
                }
                found.comment.text += rest[..<close.lowerBound]
                found.range.length = start + offset(close.upperBound) - found.range.location
                comments.append(found)
                open = nil
                rest = rest[close.upperBound...]
            } else {
                guard let opening = rest.range(of: "<!--") else { keep(rest); break }
                keep(rest[..<opening.lowerBound])
                rest = rest[opening.upperBound...]
                open = FoundComment(comment: ScriptComment(text: "", line: number),
                                    range: NSRange(location: start + offset(opening.lowerBound), length: 0))
                had = true
            }
        }
        return (out, had, map)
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
