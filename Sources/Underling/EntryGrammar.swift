// The prompt entry's markdown styling: which characters of what is typed are a heading, emphasis, code, a link, a
// quote, a rule, and which are the markup itself. It is Tug's rule, carried across from its markdown text style:
// markdown is styled and never stops being text. Every `#`, `*`, `` ` ``, `>`, `~~` and fence stays on screen, in a
// marker tone, and nothing is hidden.
//
// Tug reads GFM with a full parser. This is a line reader of the same constructs, made for a prompt: ATX and setext
// headings (a lone `-` under a paragraph starts a list rather than making a heading, as Tug's grammar has it), fences,
// rules, quotes, list items with their hanging indent, and inside a line code spans, links, autolinks and bare URLs,
// emphasis, strong and strikethrough by CommonMark's delimiter runs, and the two spaces of a hard break. Inline marks
// do not reach across lines.
import Foundation

/// One run of the entry's text and what it is.
public struct UnderlingEntrySpan: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case heading, emphasis, strong, code, link, url, quote, strikethrough
        /// Markup: a `#`, a `*`, a backtick, a `>`, a fence, a list's bullet.
        case marker
        /// A thematic break, `---`, drawn in the marker's tone.
        case rule
        /// The trailing spaces of a hard break, which take a tint since spaces have no glyphs to colour.
        case hardBreak
    }

    public var range: NSRange
    public var kind: Kind

    public init(_ kind: Kind, _ range: NSRange) {
        self.kind = kind
        self.range = range
    }
}

/// A list line's hanging indent: the line, and the width its wrapped lines stand in from, as the run of its prefix.
public struct UnderlingEntryIndent: Equatable, Sendable {
    public var line: NSRange
    /// The marker and the spaces after it, from the line's start: wrapped lines align under what follows.
    public var prefix: NSRange
}

public struct UnderlingEntryStyle: Equatable, Sendable {
    public var spans: [UnderlingEntrySpan] = []
    public var indents: [UnderlingEntryIndent] = []

    /// The kinds over the character at `location`, in the order they were found.
    public func kinds(at location: Int) -> [UnderlingEntrySpan.Kind] {
        spans.filter { NSLocationInRange(location, $0.range) }.map(\.kind)
    }
}

public enum UnderlingEntryGrammar {
    /// The styling of `text`, its ranges in UTF-16 units as `NSString` counts them.
    public static func style(_ text: String) -> UnderlingEntryStyle {
        var reader = Reader(text)
        reader.read()
        return reader.style
    }

    private struct Line {
        var start: Int
        var chars: [unichar]
        var isLast: Bool
    }

    private struct Reader {
        let lines: [Line]
        var style = UnderlingEntryStyle()

        init(_ text: String) {
            let units = Array(text.utf16)
            var lines: [Line] = []
            var start = 0
            for (index, unit) in units.enumerated() where unit == newline {
                lines.append(Line(start: start, chars: Array(units[start..<index]), isLast: false))
                start = index + 1
            }
            lines.append(Line(start: start, chars: Array(units[start...]), isLast: true))
            self.lines = lines
        }

        mutating func add(_ kind: UnderlingEntrySpan.Kind, _ location: Int, _ length: Int) {
            guard length > 0 else { return }
            style.spans.append(UnderlingEntrySpan(kind, NSRange(location: location, length: length)))
        }

        mutating func read() {
            var fence: (char: unichar, count: Int)?
            var paragraph: [Line] = []
            for line in lines {
                let c = line.chars
                let lead = leadingSpaces(c)
                if let open = fence {
                    let run = runLength(c, from: lead, of: open.char)
                    if lead < 4, run >= open.count, isBlank(c, from: lead + run) {
                        add(.marker, line.start + lead, run)
                        fence = nil
                    } else {
                        add(.code, line.start, c.count)
                    }
                    continue
                }
                if lead < 4, lead < c.count, c[lead] == backtick || c[lead] == tilde {
                    let run = runLength(c, from: lead, of: c[lead])
                    let info = Array(c[(lead + run)...])
                    if run >= 3, !(c[lead] == backtick && info.contains(backtick)) {
                        add(.marker, line.start + lead, run)
                        let infoStart = lead + run + leadingSpaces(info)
                        add(.marker, line.start + infoStart, trimmedEnd(c) - infoStart)
                        fence = (c[lead], run)
                        paragraph = []
                        continue
                    }
                }
                if isBlank(c, from: 0) {
                    paragraph = []
                    continue
                }
                if !paragraph.isEmpty, lead < 4, isSetextUnderline(c, from: lead) {
                    for above in paragraph { add(.heading, above.start, trimmedEnd(above.chars)) }
                    add(.marker, line.start + lead, trimmedEnd(c) - lead)
                    paragraph = []
                    continue
                }
                if lead < 4, isRule(c, from: lead) {
                    add(.rule, line.start + lead, trimmedEnd(c) - lead)
                    paragraph = []
                    continue
                }
                if lead < 4, case let hashes = runLength(c, from: lead, of: hash), (1...6).contains(hashes),
                   lead + hashes == c.count || isSpace(c[lead + hashes]) {
                    add(.heading, line.start + lead, trimmedEnd(c) - lead)
                    add(.marker, line.start + lead, hashes)
                    inline(line, from: lead + hashes)
                    paragraph = []
                    continue
                }

                var at = lead
                var quoted = false
                while at < c.count, c[at] == greater {
                    add(.marker, line.start + at, 1)
                    quoted = true
                    at += 1
                    if at < c.count, c[at] == space { at += 1 }
                    at += leadingSpaces(Array(c[at...]))
                }
                if quoted { add(.quote, line.start + at, c.count - at) }
                var listed = false
                if let marker = listMarker(c, from: at) {
                    add(.marker, line.start + at, marker)
                    var content = at + marker
                    while content < c.count, isSpace(c[content]) { content += 1 }
                    // A bare marker with nothing after it hangs one space past itself, as Tug's does.
                    let prefix = content == at + marker ? content + 1 : content
                    style.indents.append(UnderlingEntryIndent(line: NSRange(location: line.start, length: c.count),
                                                         prefix: NSRange(location: line.start, length: min(prefix, c.count + 1))))
                    at = content
                    listed = true
                }
                inline(line, from: at)
                if !line.isLast {
                    let end = trimmedEnd(c)
                    if c.count - end >= 2 { add(.hardBreak, line.start + end, c.count - end) }
                }
                if quoted || listed { paragraph = [] } else { paragraph.append(line) }
            }
        }

        // MARK: Inline

        private struct Delimiter {
            var char: unichar
            var position: Int
            var count: Int
            var canOpen: Bool
            var canClose: Bool
        }

        mutating func inline(_ line: Line, from start: Int) {
            let c = line.chars
            var opaque = Array(repeating: false, count: c.count)
            func shut(_ from: Int, _ to: Int) { for i in max(0, from)..<min(to, c.count) { opaque[i] = true } }

            var i = start
            while i < c.count {
                let ch = c[i]
                // A link's brackets and destination are its own; only its text is read further.
                if opaque[i] { i += 1; continue }
                if ch == backslash, i + 1 < c.count, isPunctuation(c[i + 1]) {
                    shut(i, i + 2)
                    i += 2
                    continue
                }
                if ch == backtick {
                    let run = runLength(c, from: i, of: backtick)
                    if let close = closingRun(c, from: i + run, length: run) {
                        add(.code, line.start + i, close + run - i)
                        add(.marker, line.start + i, run)
                        add(.marker, line.start + close, run)
                        shut(i, close + run)
                        i = close + run
                    } else {
                        shut(i, i + run)
                        i += run
                    }
                    continue
                }
                if ch == less, let end = autolink(c, from: i) {
                    add(.marker, line.start + i, 1)
                    add(.url, line.start + i + 1, end - i - 1)
                    add(.marker, line.start + end, 1)
                    shut(i, end + 1)
                    i = end + 1
                    continue
                }
                if ch == bracketOpen, let link = linkAt(c, from: i) {
                    add(.marker, line.start + i, 1)
                    add(.link, line.start + i + 1, link.textEnd - i - 1)
                    add(.marker, line.start + link.textEnd, 2)
                    add(.url, line.start + link.textEnd + 2, link.close - link.textEnd - 2)
                    add(.marker, line.start + link.close, 1)
                    shut(i, i + 1)
                    shut(link.textEnd, link.close + 1)
                    i += 1
                    continue
                }
                if let end = bareURL(c, from: i) {
                    add(.url, line.start + i, end - i)
                    shut(i, end)
                    i = end
                    continue
                }
                i += 1
            }

            // Delimiter runs of `*`, `_` and `~`, matched as CommonMark matches them.
            var runs: [Delimiter] = []
            i = start
            while i < c.count {
                let ch = c[i]
                guard !opaque[i], ch == star || ch == underscore || ch == tilde else { i += 1; continue }
                var run = 1
                while i + run < c.count, c[i + run] == ch, !opaque[i + run] { run += 1 }
                let before: unichar = i > 0 ? c[i - 1] : space
                let after: unichar = i + run < c.count ? c[i + run] : space
                let left = !isSpace(after) && (!isPunctuation(after) || isSpace(before) || isPunctuation(before))
                let right = !isSpace(before) && (!isPunctuation(before) || isSpace(after) || isPunctuation(after))
                var open = left, close = right
                if ch == underscore {
                    open = left && (!right || isPunctuation(before))
                    close = right && (!left || isPunctuation(after))
                }
                if ch == tilde, run != 2 { open = false; close = false }
                runs.append(Delimiter(char: ch, position: i, count: run, canOpen: open, canClose: close))
                i += run
            }
            var stack: [Delimiter] = []
            for var closer in runs {
                while closer.canClose, closer.count > 0,
                      let index = stack.lastIndex(where: { $0.char == closer.char && $0.canOpen && $0.count > 0 }) {
                    var opener = stack[index]
                    let use: Int
                    if closer.char == tilde {
                        guard opener.count >= 2, closer.count >= 2 else { break }
                        use = 2
                    } else {
                        use = opener.count >= 2 && closer.count >= 2 ? 2 : 1
                    }
                    let openAt = opener.position + opener.count - use
                    let kind: UnderlingEntrySpan.Kind = closer.char == tilde ? .strikethrough : use == 2 ? .strong : .emphasis
                    add(kind, line.start + openAt, closer.position + use - openAt)
                    add(.marker, line.start + openAt, use)
                    add(.marker, line.start + closer.position, use)
                    opener.count -= use
                    closer.position += use
                    closer.count -= use
                    stack[index] = opener
                    stack.removeSubrange((index + 1)...)
                    if opener.count == 0 { stack.remove(at: index) }
                }
                if closer.count > 0, closer.canOpen { stack.append(closer) }
            }
        }

        // MARK: Pieces

        func leadingSpaces(_ c: [unichar]) -> Int {
            var n = 0
            while n < c.count, c[n] == space || c[n] == tab { n += 1 }
            return n
        }


        func runLength(_ c: [unichar], from: Int, of ch: unichar) -> Int {
            var n = 0
            while from + n < c.count, c[from + n] == ch { n += 1 }
            return n
        }

        func isBlank(_ c: [unichar], from: Int) -> Bool {
            from >= c.count || c[from...].allSatisfy(isSpace)
        }

        func trimmedEnd(_ c: [unichar]) -> Int {
            var end = c.count
            while end > 0, isSpace(c[end - 1]) { end -= 1 }
            return end
        }

        /// `===` or `--` and longer, alone on the line. A single `-` is a list's start, never an underline.
        func isSetextUnderline(_ c: [unichar], from: Int) -> Bool {
            guard from < c.count, c[from] == equals || c[from] == dash else { return false }
            let run = runLength(c, from: from, of: c[from])
            if c[from] == dash, run < 2 { return false }
            return isBlank(c, from: from + run)
        }

        /// Three or more of one of `-`, `*`, `_`, with spaces between and nothing else.
        func isRule(_ c: [unichar], from: Int) -> Bool {
            guard from < c.count, c[from] == dash || c[from] == star || c[from] == underscore else { return false }
            let mark = c[from]
            var count = 0
            for ch in c[from...] {
                if ch == mark { count += 1 } else if !isSpace(ch) { return false }
            }
            return count >= 3
        }

        /// The length of a list marker at `from`: `-`, `*`, `+`, or up to nine digits and `.` or `)`, followed by a
        /// space or the line's end.
        func listMarker(_ c: [unichar], from: Int) -> Int? {
            guard from < c.count else { return nil }
            var end = from
            if c[from] == dash || c[from] == star || c[from] == plus {
                end = from + 1
            } else {
                while end < c.count, end - from < 9, isDigit(c[end]) { end += 1 }
                guard end > from, end < c.count, c[end] == period || c[end] == parenClose else { return nil }
                end += 1
            }
            guard end == c.count || isSpace(c[end]) else { return nil }
            return end - from
        }

        func closingRun(_ c: [unichar], from: Int, length: Int) -> Int? {
            var i = from
            while i < c.count {
                if c[i] == backtick {
                    let run = runLength(c, from: i, of: backtick)
                    if run == length { return i }
                    i += run
                } else {
                    i += 1
                }
            }
            return nil
        }

        /// `<https://…>` or `<mailto:…>`: the index of its `>`.
        func autolink(_ c: [unichar], from: Int) -> Int? {
            let rest = String(utf16CodeUnits: Array(c[(from + 1)...]), count: c.count - from - 1)
            guard ["http://", "https://", "mailto:"].contains(where: rest.hasPrefix) else { return nil }
            var i = from + 1
            while i < c.count, c[i] != greater {
                if isSpace(c[i]) || c[i] == less { return nil }
                i += 1
            }
            return i < c.count ? i : nil
        }

        /// `[text](destination)`: where the text ends (its `]`) and where the link closes (its `)`).
        func linkAt(_ c: [unichar], from: Int) -> (textEnd: Int, close: Int)? {
            var depth = 0
            var i = from
            while i < c.count {
                if c[i] == backslash { i += 2; continue }
                if c[i] == bracketOpen { depth += 1 }
                if c[i] == bracketClose {
                    depth -= 1
                    if depth == 0 { break }
                }
                i += 1
            }
            guard i + 1 < c.count, c[i] == bracketClose, c[i + 1] == parenOpen else { return nil }
            var j = i + 2
            while j < c.count, c[j] != parenClose {
                if c[j] == space, j == i + 2 { return nil }
                j += 1
            }
            return j < c.count ? (i, j) : nil
        }

        /// A bare `https://…`, `http://…` or `www.…` at a word's start: where it ends, without trailing punctuation.
        func bareURL(_ c: [unichar], from: Int) -> Int? {
            if from > 0, !isSpace(c[from - 1]), c[from - 1] != parenOpen { return nil }
            let rest = String(utf16CodeUnits: Array(c[from...]), count: c.count - from)
            guard ["https://", "http://", "www."].contains(where: rest.hasPrefix) else { return nil }
            var end = from
            while end < c.count, !isSpace(c[end]), c[end] != less { end += 1 }
            while end > from, [period, comma, colon, semicolon, bang, question, parenClose].contains(c[end - 1]) {
                end -= 1
            }
            return end - from > 4 ? end : nil
        }
    }
}

private let newline = unichar(10), space = unichar(32), tab = unichar(9), hash = unichar(35)
private let backtick = unichar(96), tilde = unichar(126), star = unichar(42), underscore = unichar(95)
private let dash = unichar(45), plus = unichar(43), equals = unichar(61), greater = unichar(62), less = unichar(60)
private let period = unichar(46), comma = unichar(44), colon = unichar(58), semicolon = unichar(59)
private let bang = unichar(33), question = unichar(63), backslash = unichar(92)
private let bracketOpen = unichar(91), bracketClose = unichar(93), parenOpen = unichar(40), parenClose = unichar(41)

private func isSpace(_ c: unichar) -> Bool { c == space || c == tab || c == newline || c == 13 }
private func isDigit(_ c: unichar) -> Bool { c >= 48 && c <= 57 }
private func isPunctuation(_ c: unichar) -> Bool {
    guard let scalar = Unicode.Scalar(c) else { return false }
    return CharacterSet.punctuationCharacters.contains(scalar) || CharacterSet.symbols.contains(scalar)
}
