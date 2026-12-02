// The Text menu's twelve commands, as Tug's text card and prompt have them, laid out after BBEdit's: Make Uppercase
// and Make Lowercase, Un/Comment Lines and Un/Comment Block, Add and Remove Line Breaks, Educate and Straighten
// Quotes, Increase and Decrease Quote Level and Strip Quotes, and Zap Gremlins. Each is a function from a text and a
// selection to an edit, with no window, beside the line edits of `UnderlingLineEditing`, and each editor applies what
// it returns as one undo step. Lines and touched lines are counted as the line edits count them: a `\r\n` is one
// break, and a selection ending at a line's start does not take that line.
import Foundation

public enum UnderlingTextCommands {
    public typealias Edit = UnderlingLineEditing.Edit

    /// The twelve, in the Text menu's order.
    public enum Command: String, CaseIterable, Hashable, Sendable {
        case makeUppercase, makeLowercase
        case commentLines, commentBlock
        case addLineBreaks, removeLineBreaks
        case educateQuotes, straightenQuotes
        case increaseQuoteLevel, decreaseQuoteLevel, stripQuotes
        case zapGremlins

        /// The menu item's title, which is also the name Undo gives it.
        public var title: String {
            switch self {
            case .makeUppercase: return "Make Uppercase"
            case .makeLowercase: return "Make Lowercase"
            case .commentLines: return "Un/Comment Lines"
            case .commentBlock: return "Un/Comment Block"
            case .addLineBreaks: return "Add Line Breaks"
            case .removeLineBreaks: return "Remove Line Breaks"
            case .educateQuotes: return "Educate Quotes"
            case .straightenQuotes: return "Straighten Quotes"
            case .increaseQuoteLevel: return "Increase Quote Level"
            case .decreaseQuoteLevel: return "Decrease Quote Level"
            case .stripQuotes: return "Strip Quotes"
            case .zapGremlins: return "Zap Gremlins"
            }
        }
    }

    /// A language's comment tokens: its line comment, where it has one, and its block comment's two ends.
    public struct Comments: Equatable, Sendable {
        public var line: String?
        public var open: String?
        public var close: String?

        public init(line: String? = nil, open: String? = nil, close: String? = nil) {
            self.line = line
            self.open = open
            self.close = close
        }

        /// Markdown, the language of a script and of the prompt: a block comment and no line comment.
        public static let markdown = Comments(open: "<!--", close: "-->")
    }

    /// Whether a command can act at all in a language: Un/Comment Lines needs a line comment and Un/Comment Block a
    /// block comment. Markdown has no line comment, so its menu item is disabled rather than writing a block comment
    /// nobody asked for.
    public static func isAvailable(_ command: Command, comments: Comments = .markdown) -> Bool {
        switch command {
        case .commentLines: return comments.line != nil
        case .commentBlock: return comments.open != nil && comments.close != nil
        default: return true
        }
    }

    /// What a command does to a text and its selection; nil where it does nothing. `breaks` are the places the
    /// editor soft-wraps the text now, each the start of a continuation row, which only Add Line Breaks reads. `keep`
    /// are spans whose characters the case and quote commands leave as they are, a linked file's among them; the line
    /// commands move them with their lines.
    public static func edit(_ command: Command, in text: String, selection: NSRange,
                            comments: Comments = .markdown, breaks: [Int] = [], keep: [NSRange] = []) -> Edit? {
        switch command {
        case .makeUppercase: return cased(in: text, selection: selection, upper: true, keep: keep)
        case .makeLowercase: return cased(in: text, selection: selection, upper: false, keep: keep)
        case .commentLines: return lineCommented(in: text, selection: selection, comments: comments)
        case .commentBlock: return blockCommented(in: text, selection: selection, comments: comments)
        case .addLineBreaks: return lineBreaksAdded(in: text, selection: selection, breaks: breaks)
        case .removeLineBreaks: return lineBreaksRemoved(in: text, selection: selection)
        case .educateQuotes: return quotesEducated(in: text, selection: selection, keep: keep)
        case .straightenQuotes: return quotesStraightened(in: text, selection: selection, keep: keep)
        case .increaseQuoteLevel: return quoteLevelIncreased(in: text, selection: selection)
        case .decreaseQuoteLevel: return quoteLevelDecreased(in: text, selection: selection)
        case .stripQuotes: return quotesStripped(in: text, selection: selection)
        case .zapGremlins: return gremlinsZapped(in: text, selection: selection)
        }
    }

    // MARK: Case

    /// The selection in capitals or small letters, selected after, the spans of `keep` as they were; nothing at a bare
    /// caret.
    public static func cased(in text: String, selection: NSRange, upper: Bool, keep: [NSRange] = []) -> Edit? {
        guard selection.length > 0 else { return nil }
        let string = text as NSString
        let selected = string.substring(with: selection)
        var changed = ""
        var at = selection.location
        for span in keep.sorted(by: { $0.location < $1.location }) {
            let kept = NSIntersectionRange(span, selection)
            guard kept.length > 0, kept.location >= at else { continue }
            let before = string.substring(with: NSRange(location: at, length: kept.location - at))
            changed += (upper ? before.uppercased() : before.lowercased()) + string.substring(with: kept)
            at = NSMaxRange(kept)
        }
        let rest = string.substring(with: NSRange(location: at, length: NSMaxRange(selection) - at))
        changed += upper ? rest.uppercased() : rest.lowercased()
        guard changed != selected else { return nil }
        return Edit(range: selection, replacement: changed,
                    selection: NSRange(location: selection.location, length: (changed as NSString).length))
    }

    // MARK: Comments

    /// Un/Comment Lines: every touched line that is not blank gains the line comment and a space at the least indent
    /// among them, or, where every one already carries it, loses it and the space after it. Nil where the language
    /// has no line comment, which is markdown's case.
    public static func lineCommented(in text: String, selection: NSRange, comments: Comments) -> Edit? {
        guard let token = comments.line, !token.isEmpty else { return nil }
        let string = text as NSString
        let tokenLength = (token as NSString).length
        let lines = UnderlingLineEditing.lines(of: text)
        let touched = UnderlingLineEditing.touchedLines(selection, starts: lines.map(\.start))
        var filled: [(line: UnderlingLineEditing.Line, indent: Int)] = []
        for i in touched {
            let line = lines[i]
            var at = line.start
            while at < line.end, isSpaceOrTab(string.character(at: at)) { at += 1 }
            if at < line.end { filled.append((line, at - line.start)) }
        }
        guard !filled.isEmpty else { return nil }
        let commented = filled.allSatisfy { item in
            let at = item.line.start + item.indent
            return at + tokenLength <= item.line.end
                && string.substring(with: NSRange(location: at, length: tokenLength)) == token
        }
        var changes: [UnderlingLineEditing.Change] = []
        if commented {
            for item in filled {
                let at = item.line.start + item.indent
                var length = tokenLength
                if at + length < item.line.end, string.character(at: at + length) == 0x20 { length += 1 }
                changes.append(.init(location: at, length: length, insert: ""))
            }
        } else {
            let least = filled.map(\.indent).min() ?? 0
            changes = filled.map { .init(location: $0.line.start + least, length: 0, insert: token + " ") }
        }
        return grown(text, changes, selection: selection)
    }

    /// How far back and ahead of the selection Un/Comment Block looks for a comment's ends, as CodeMirror's does.
    static let searchMargin = 50

    /// Un/Comment Block: the selection wrapped in the block comment's ends with a space inside each, or unwrapped
    /// where it already is, the ends found around it (spaces between allowed) or at its own edges. A bare caret gets
    /// an empty comment with the caret inside it. Nil where the language has no block comment.
    public static func blockCommented(in text: String, selection: NSRange, comments: Comments) -> Edit? {
        guard let open = comments.open, let close = comments.close, !open.isEmpty, !close.isEmpty else { return nil }
        let string = text as NSString
        let from = selection.location
        let to = NSMaxRange(selection)
        if let found = blockComment(in: string, open: open, close: close, from: from, to: to) {
            let openLength = (open as NSString).length
            let closeLength = (close as NSString).length
            let changes: [UnderlingLineEditing.Change] = [
                .init(location: found.open - openLength, length: openLength + found.openMargin, insert: ""),
                .init(location: found.close - found.closeMargin, length: found.closeMargin + closeLength, insert: ""),
            ]
            return UnderlingLineEditing.edit(text, changes, selection: selection)
        }
        if selection.length == 0 {
            let head = open + " "
            return Edit(range: NSRange(location: from, length: 0), replacement: head + " " + close,
                        selection: NSRange(location: from + (head as NSString).length, length: 0))
        }
        let changes: [UnderlingLineEditing.Change] = [
            .init(location: from, length: 0, insert: open + " "),
            .init(location: to, length: 0, insert: " " + close),
        ]
        return UnderlingLineEditing.edit(text, changes, selection: selection)
    }

    /// Where a block comment around or at the edges of `from ..< to` has its ends: just after its opener and just
    /// before its closer, each with the one space beside it that goes with it. CodeMirror's `findBlockComment`.
    static func blockComment(in string: NSString, open: String, close: String, from: Int,
                             to: Int) -> (open: Int, openMargin: Int, close: Int, closeMargin: Int)? {
        let openLength = (open as NSString).length
        let closeLength = (close as NSString).length
        let beforeStart = max(0, from - searchMargin)
        let before = string.substring(with: NSRange(location: beforeStart, length: from - beforeStart)) as NSString
        let after = string.substring(with: NSRange(location: to, length: min(string.length, to + searchMargin) - to)) as NSString
        let spaceBefore = trailingSpace(before)
        let spaceAfter = leadingSpace(after)
        let beforeOffset = before.length - spaceBefore
        if beforeOffset >= openLength,
           before.substring(with: NSRange(location: beforeOffset - openLength, length: openLength)) == open,
           spaceAfter + closeLength <= after.length,
           after.substring(with: NSRange(location: spaceAfter, length: closeLength)) == close {
            return (from - spaceBefore, spaceBefore > 0 ? 1 : 0, to + spaceAfter, spaceAfter > 0 ? 1 : 0)
        }
        let startText: NSString
        let endText: NSString
        if to - from <= 2 * searchMargin {
            startText = string.substring(with: NSRange(location: from, length: to - from)) as NSString
            endText = startText
        } else {
            startText = string.substring(with: NSRange(location: from, length: searchMargin)) as NSString
            endText = string.substring(with: NSRange(location: to - searchMargin, length: searchMargin)) as NSString
        }
        let startSpace = leadingSpace(startText)
        let endSpace = trailingSpace(endText)
        let endOffset = endText.length - endSpace - closeLength
        guard startSpace + openLength <= startText.length, endOffset >= 0,
              startText.substring(with: NSRange(location: startSpace, length: openLength)) == open,
              endText.substring(with: NSRange(location: endOffset, length: closeLength)) == close,
              from + startSpace + openLength <= to - endSpace - closeLength else { return nil }
        let openMargin = startSpace + openLength < startText.length
            && isWhitespace(startText.character(at: startSpace + openLength)) ? 1 : 0
        let closeMargin = endOffset > 0 && isWhitespace(endText.character(at: endOffset - 1)) ? 1 : 0
        return (from + startSpace + openLength, openMargin, to - endSpace - closeLength, closeMargin)
    }

    // MARK: Line breaks

    /// Add Line Breaks: a line feed at each of `breaks` that falls inside a touched line, in place of the spaces and
    /// tabs around it, so what the editor shows wrapped is what is stored. Nil where there is no break to add.
    public static func lineBreaksAdded(in text: String, selection: NSRange, breaks: [Int]) -> Edit? {
        let string = text as NSString
        let lines = UnderlingLineEditing.lines(of: text)
        let starts = lines.map(\.start)
        let touched = UnderlingLineEditing.touchedLines(selection, starts: starts)
        var changes: [UnderlingLineEditing.Change] = []
        for at in Set(breaks).sorted() {
            guard at >= 0, at <= string.length else { continue }
            let index = UnderlingLineEditing.line(at: at, starts: starts)
            guard touched.contains(index) else { continue }
            let line = lines[index]
            guard at > line.start, at < line.end else { continue }
            var from = at
            while from > line.start, isSpaceOrTab(string.character(at: from - 1)) { from -= 1 }
            var to = at
            while to < line.end, isSpaceOrTab(string.character(at: to)) { to += 1 }
            guard from > line.start, to < line.end else { continue }
            if let last = changes.last, from < last.end { continue }
            changes.append(.init(location: from, length: to - from, insert: "\n"))
        }
        guard !changes.isEmpty else { return nil }
        return grown(text, changes, selection: selection)
    }

    /// Remove Line Breaks: each run of touched lines that are not blank joined into one line by single spaces, the
    /// space either side of each join folded into it, blank lines kept as the paragraph breaks they are. A bare caret
    /// takes its whole paragraph. Nil where no touched paragraph has more than one line.
    public static func lineBreaksRemoved(in text: String, selection: NSRange) -> Edit? {
        let string = text as NSString
        let lines = UnderlingLineEditing.lines(of: text)
        let touched = UnderlingLineEditing.touchedLines(selection, starts: lines.map(\.start))
        func blank(_ i: Int) -> Bool {
            let line = lines[i]
            for at in line.start ..< line.end where !isWhitespace(string.character(at: at)) { return false }
            return true
        }
        var scope = Array(touched)
        if selection.length == 0, !blank(touched.lowerBound) {
            var first = touched.lowerBound
            while first > 0, !blank(first - 1) { first -= 1 }
            var last = touched.lowerBound
            while last + 1 < lines.count, !blank(last + 1) { last += 1 }
            scope = Array(first...last)
        }
        var changes: [UnderlingLineEditing.Change] = []
        for (upperIndex, lowerIndex) in zip(scope, scope.dropFirst()) where lowerIndex == upperIndex + 1 {
            guard !blank(upperIndex), !blank(lowerIndex) else { continue }
            let upper = lines[upperIndex]
            let lower = lines[lowerIndex]
            var from = upper.end
            while from > upper.start, isWhitespace(string.character(at: from - 1)) { from -= 1 }
            var to = lower.start
            while to < lower.end, isWhitespace(string.character(at: to)) { to += 1 }
            changes.append(.init(location: from, length: to - from, insert: " "))
        }
        guard !changes.isEmpty else { return nil }
        return grown(text, changes, selection: selection)
    }

    // MARK: Quotes

    /// Educate Quotes: every straight quote in the selection, or in the whole text where nothing is selected, made
    /// curly, outside fenced and inline code. A quote opens after a line's start, a space, an opening bracket or a
    /// dash, or a quote that itself opened; otherwise it closes, so the apostrophe in "don't" is the ’ it is.
    public static func quotesEducated(in text: String, selection: NSRange, keep: [NSRange] = []) -> Edit? {
        let opensAfter = Set("([{<—–-".utf16)
        let openers: Set<unichar> = [0x201C, 0x2018]
        return replacingCharacters(in: text, selection: selection, keep: keep) { string, at, before in
            let character = string.character(at: at)
            guard character == 0x22 || character == 0x27 else { return nil }
            let previous = before ?? (at > 0 ? string.character(at: at - 1) : nil)
            let opens = previous.map { isWhitespace($0) || opensAfter.contains($0) || openers.contains($0) } ?? true
            if character == 0x22 { return opens ? 0x201C : 0x201D }
            return opens ? 0x2018 : 0x2019
        }
    }

    /// Straighten Quotes: every curly quote in the selection, or in the whole text, made straight, outside code.
    public static func quotesStraightened(in text: String, selection: NSRange, keep: [NSRange] = []) -> Edit? {
        let straight: [unichar: unichar] = [0x201C: 0x22, 0x201D: 0x22, 0x201E: 0x22, 0x201F: 0x22,
                                            0x2018: 0x27, 0x2019: 0x27, 0x201A: 0x27, 0x201B: 0x27]
        return replacingCharacters(in: text, selection: selection, keep: keep) { string, at, _ in
            straight[string.character(at: at)]
        }
    }

    /// The single characters `pick` replaces over the selection, or the whole text where nothing is selected,
    /// outside markdown code and the spans of `keep`. `pick` sees the text, the place, and what it chose for the
    /// character before, if it chose anything.
    static func replacingCharacters(in text: String, selection: NSRange, keep: [NSRange] = [],
                                    pick: (NSString, Int, unichar?) -> unichar?) -> Edit? {
        let string = text as NSString
        let scope = selection.length > 0 ? selection : NSRange(location: 0, length: string.length)
        let code = (markdownCodeSpans(text) + keep).sorted { $0.location < $1.location }
        var changes: [UnderlingLineEditing.Change] = []
        var span = 0
        var before: unichar?
        var at = scope.location
        while at < NSMaxRange(scope) {
            while span < code.count, NSMaxRange(code[span]) <= at { span += 1 }
            if span < code.count, code[span].location <= at {
                at = NSMaxRange(code[span])
                before = nil
                continue
            }
            let insert = pick(string, at, before)
            before = insert
            if let insert, insert != string.character(at: at) {
                changes.append(.init(location: at, length: 1, insert: String(utf16CodeUnits: [insert], count: 1)))
            }
            at += 1
        }
        guard !changes.isEmpty else { return nil }
        return grown(text, changes, selection: selection)
    }

    /// The spans of a text that are markdown code: each fenced block from its opening fence through its closing one,
    /// or to the end where it is not closed, and each inline code span outside them, in order. Found from the text
    /// itself, a run of backticks opening an inline span that the next run of the same length closes within its
    /// paragraph.
    public static func markdownCodeSpans(_ text: String) -> [NSRange] {
        let string = text as NSString
        var spans: [NSRange] = []
        var fence: (character: unichar, length: Int)?
        var fenceFrom = 0
        var prose = 0
        var position = 0
        while true {
            let newline = string.range(of: "\n", options: .literal,
                                       range: NSRange(location: position, length: string.length - position))
            let end = newline.location == NSNotFound ? string.length : newline.location
            let marker = fenceMarker(string, from: position, to: end)
            if let open = fence {
                if let marker, marker.character == open.character, marker.length >= open.length,
                   string.substring(with: NSRange(location: marker.end, length: end - marker.end))
                       .trimmingCharacters(in: .whitespaces).isEmpty {
                    spans.append(NSRange(location: fenceFrom, length: end - fenceFrom))
                    fence = nil
                    prose = end
                }
            } else if let marker {
                inlineCodeSpans(string, from: prose, to: position, into: &spans)
                fence = (marker.character, marker.length)
                fenceFrom = position
            }
            if newline.location == NSNotFound { break }
            position = end + 1
        }
        if fence != nil {
            spans.append(NSRange(location: fenceFrom, length: string.length - fenceFrom))
        } else {
            inlineCodeSpans(string, from: prose, to: string.length, into: &spans)
        }
        return spans.sorted { $0.location < $1.location }
    }

    /// A fence's marker at a line's start: up to three spaces, any quote markers, up to three spaces, then three or
    /// more backticks or tildes, with where the run ends.
    static func fenceMarker(_ string: NSString, from start: Int, to end: Int) -> (character: unichar, length: Int, end: Int)? {
        var at = start
        func spaces() {
            var count = 0
            while count < 3, at < end, string.character(at: at) == 0x20 { at += 1; count += 1 }
        }
        while true {
            let mark = at
            spaces()
            if at < end, string.character(at: at) == 0x3E {
                at += 1
                if at < end, string.character(at: at) == 0x20 { at += 1 }
                continue
            }
            at = mark
            break
        }
        spaces()
        guard at < end else { return nil }
        let character = string.character(at: at)
        guard character == 0x60 || character == 0x7E else { return nil }
        var run = at
        while run < end, string.character(at: run) == character { run += 1 }
        guard run - at >= 3 else { return nil }
        return (character, run - at, run)
    }

    static func inlineCodeSpans(_ string: NSString, from: Int, to: Int, into spans: inout [NSRange]) {
        var i = from
        while i < to {
            guard string.character(at: i) == 0x60 else { i += 1; continue }
            var j = i
            while j < to, string.character(at: j) == 0x60 { j += 1 }
            let run = j - i
            let paragraphEnd = self.paragraphEnd(string, from: j, to: to)
            var k = j
            var closed: Int?
            while k < paragraphEnd {
                guard string.character(at: k) == 0x60 else { k += 1; continue }
                var m = k
                while m < paragraphEnd, string.character(at: m) == 0x60 { m += 1 }
                if m - k == run { closed = m; break }
                k = m
            }
            if let closed {
                spans.append(NSRange(location: i, length: closed - i))
                i = closed
            } else {
                i = j
            }
        }
    }

    /// The end of the paragraph a place sits in: the next line feed followed by a blank line, or `to`.
    static func paragraphEnd(_ string: NSString, from: Int, to: Int) -> Int {
        var at = from
        while at < to {
            if string.character(at: at) == 0x0A {
                var next = at + 1
                while next < string.length, isSpaceOrTab(string.character(at: next)) { next += 1 }
                if next < string.length, string.character(at: next) == 0x0A { return at }
            }
            at += 1
        }
        return to
    }

    // MARK: Quote levels

    /// Increase Quote Level: `> ` put on every touched line, a bare `>` on an empty one so the block stays one quote
    /// across its blank lines; again, it nests.
    public static func quoteLevelIncreased(in text: String, selection: NSRange) -> Edit? {
        let lines = UnderlingLineEditing.lines(of: text)
        let touched = UnderlingLineEditing.touchedLines(selection, starts: lines.map(\.start))
        let changes = touched.map { i -> UnderlingLineEditing.Change in
            .init(location: lines[i].start, length: 0, insert: lines[i].end == lines[i].start ? ">" : "> ")
        }
        return grown(text, changes, selection: selection)
    }

    /// Decrease Quote Level: one level off every touched line that has one, its marker being up to three spaces, the
    /// `>` and one space after it. Nil where no touched line is quoted.
    public static func quoteLevelDecreased(in text: String, selection: NSRange) -> Edit? {
        quoteMarkersRemoved(in: text, selection: selection, all: false)
    }

    /// Strip Quotes: every level off every touched line that has one. Nil where no touched line is quoted.
    public static func quotesStripped(in text: String, selection: NSRange) -> Edit? {
        quoteMarkersRemoved(in: text, selection: selection, all: true)
    }

    static func quoteMarkersRemoved(in text: String, selection: NSRange, all: Bool) -> Edit? {
        let string = text as NSString
        let lines = UnderlingLineEditing.lines(of: text)
        let touched = UnderlingLineEditing.touchedLines(selection, starts: lines.map(\.start))
        var changes: [UnderlingLineEditing.Change] = []
        for i in touched {
            let line = lines[i]
            var end = line.start
            while let next = quoteMarkerEnd(string, from: end, to: line.end) {
                end = next
                if !all { break }
            }
            if end > line.start { changes.append(.init(location: line.start, length: end - line.start, insert: "")) }
        }
        guard !changes.isEmpty else { return nil }
        return grown(text, changes, selection: selection)
    }

    /// Where one blockquote marker starting at `from` ends: up to three spaces, `>`, one optional space.
    static func quoteMarkerEnd(_ string: NSString, from: Int, to: Int) -> Int? {
        var at = from
        while at < to, at - from < 3, string.character(at: at) == 0x20 { at += 1 }
        guard at < to, string.character(at: at) == 0x3E else { return nil }
        at += 1
        if at < to, string.character(at: at) == 0x20 { at += 1 }
        return at
    }

    // MARK: Gremlins

    /// Zap Gremlins: in the selection, or the whole text where nothing is selected, the control characters other
    /// than tab, line feed and carriage return and the zero-width characters deleted, and the odd spaces (the
    /// no-break space and the other Unicode spaces) made plain spaces. A carriage return is kept because a `\r\n` is
    /// a line break here. Nil where there is none.
    public static func gremlinsZapped(in text: String, selection: NSRange) -> Edit? {
        let string = text as NSString
        let scope = selection.length > 0 ? selection : NSRange(location: 0, length: string.length)
        var changes: [UnderlingLineEditing.Change] = []
        for at in scope.location ..< NSMaxRange(scope) {
            let character = string.character(at: at)
            if isGremlin(character) {
                changes.append(.init(location: at, length: 1, insert: ""))
            } else if isOddSpace(character) {
                changes.append(.init(location: at, length: 1, insert: " "))
            }
        }
        guard !changes.isEmpty else { return nil }
        return grown(text, changes, selection: selection)
    }

    /// A character Zap Gremlins deletes, written as code points: a gremlin written as itself is invisible to a reader.
    static func isGremlin(_ c: unichar) -> Bool {
        switch c {
        case 0x09, 0x0A, 0x0D: return false
        case 0x00...0x1F, 0x7F...0x9F, 0x200B...0x200D, 0x2060, 0xFEFF: return true
        default: return false
        }
    }

    /// A character Zap Gremlins makes a plain space.
    static func isOddSpace(_ c: unichar) -> Bool {
        switch c {
        case 0xA0, 0x1680, 0x2000...0x200A, 0x202F, 0x205F, 0x3000: return true
        default: return false
        }
    }

    // MARK: Helpers

    static func isSpaceOrTab(_ c: unichar) -> Bool { c == 0x20 || c == 0x09 }

    static func isWhitespace(_ c: unichar) -> Bool {
        guard let scalar = Unicode.Scalar(c) else { return false }
        return CharacterSet.whitespacesAndNewlines.contains(scalar)
    }

    static func leadingSpace(_ string: NSString) -> Int {
        var count = 0
        while count < string.length, isWhitespace(string.character(at: count)) { count += 1 }
        return count
    }

    static func trailingSpace(_ string: NSString) -> Int {
        var count = 0
        while count < string.length, isWhitespace(string.character(at: string.length - 1 - count)) { count += 1 }
        return count
    }

    /// Changes made as one edit with the selection grown over them, as Tug's line commands carry it: a caret goes
    /// past what is put at it, a selection's start stays before what is put at it and its end goes past what is put
    /// at it, so a second press acts on the same lines and the selection reads as the block it is.
    static func grown(_ text: String, _ changes: [UnderlingLineEditing.Change], selection: NSRange) -> Edit {
        var edit = UnderlingLineEditing.edit(text, changes, selection: selection)
        if selection.length == 0 {
            edit.selection = NSRange(location: placed(selection.location, through: changes, after: true), length: 0)
        } else {
            let start = placed(selection.location, through: changes, after: false)
            let end = max(start, placed(NSMaxRange(selection), through: changes, after: true))
            edit.selection = NSRange(location: start, length: end - start)
        }
        return edit
    }

    /// A place after changes in order: one before a change, or at the start of one that replaces text, stays; one
    /// at an insertion goes past it (`after`) or stays before it; one inside a replacement goes to its end
    /// (`after`) or its start; one at or past a replacement's end moves by its delta.
    static func placed(_ position: Int, through changes: [UnderlingLineEditing.Change], after: Bool) -> Int {
        var shift = 0
        for change in changes {
            if position < change.location { break }
            if change.length == 0 {
                if position == change.location, !after { break }
                shift += change.delta
                continue
            }
            if position == change.location { break }
            if position < change.end {
                return change.location + shift + (after ? (change.insert as NSString).length : 0)
            }
            shift += change.delta
        }
        return position + shift
    }
}
