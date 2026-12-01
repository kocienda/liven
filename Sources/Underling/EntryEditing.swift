// What Return, Tab and Shift-Tab do to a list or a quote in the prompt entry, as Tug's entry does: Return on an item
// starts the next one at the same indent, with the same bullet or the next number; Return on an item with nothing in
// it ends the list; Tab and Shift-Tab nest an item one level in or bring it one level out; Return in a quote carries
// its `>`. Inside a code fence, and anywhere else, the keys are the text view's own.
import Foundation

public enum UnderlingEntryEditing {
    /// One change to the text: the range replaced, what replaces it, and what is selected after, a bare caret where
    /// the selection is empty. The prompt's list keys and the line commands of `UnderlingLineEditing` both return it.
    public struct Edit: Equatable, Sendable {
        public var range: NSRange
        public var replacement: String
        public var selection: NSRange

        /// Where the selection after the edit starts: the caret, when nothing is selected.
        public var caret: Int { selection.location }

        public init(range: NSRange, replacement: String, caret: Int) {
            self.init(range: range, replacement: replacement, selection: NSRange(location: caret, length: 0))
        }

        public init(range: NSRange, replacement: String, selection: NSRange) {
            self.range = range
            self.replacement = replacement
            self.selection = selection
        }
    }

    /// A line's lead: its indent, its quote markers, the indent inside the quote, and its list marker with the space
    /// after it.
    struct Lead: Equatable {
        var indent: String
        var quotes: String
        var inner: String
        var marker: String
        var gap: String

        var text: String { indent + quotes + inner + marker + gap }
        var isList: Bool { !marker.isEmpty }
    }

    /// What Return does with the caret at `caret` and nothing selected; nil leaves it to the text view.
    public static func returned(in text: String, caret: Int) -> Edit? {
        let string = text as NSString
        guard caret >= 0, caret <= string.length, !insideFence(string, at: caret) else { return nil }
        let line = string.lineRange(for: NSRange(location: caret, length: 0))
        let content = lineContent(string, line)
        let lead = lead(of: string.substring(with: content))
        guard lead.isList || !lead.quotes.isEmpty else { return nil }
        // A bare marker at the line's end has no space after it yet: the lead stops at the line's end.
        let leadEnd = min(content.location + (lead.text as NSString).length, NSMaxRange(content))
        // Within the lead itself, Return is only a new line.
        guard caret >= leadEnd else { return nil }
        if NSMaxRange(content) == leadEnd {
            // An empty item or an empty quote line ends it: the lead goes, and the line is left blank.
            return Edit(range: NSRange(location: content.location, length: content.length), replacement: "",
                        caret: content.location)
        }
        let next = lead.indent + lead.quotes + (lead.isList ? lead.inner + nextMarker(lead.marker) + lead.gap : "")
        let inserted = "\n" + next
        return Edit(range: NSRange(location: caret, length: 0), replacement: inserted,
                    caret: caret + (inserted as NSString).length)
    }

    /// What Tab (`out` false) or Shift-Tab (`out` true) does on the line the caret stands on; nil leaves it to the
    /// text view. An item nests as far in as its own words stand from its marker, so it lands under the item above.
    public static func tabbed(in text: String, caret: Int, out: Bool) -> Edit? {
        let string = text as NSString
        guard caret >= 0, caret <= string.length, !insideFence(string, at: caret) else { return nil }
        let line = string.lineRange(for: NSRange(location: caret, length: 0))
        let content = lineContent(string, line)
        let lead = lead(of: string.substring(with: content))
        guard lead.isList else { return nil }
        let step = ((lead.marker + lead.gap) as NSString).length
        // Outside a quote the item's indent moves; inside one, the indent after its `>`s.
        let start = content.location + (lead.quotes.isEmpty ? 0 : ((lead.indent + lead.quotes) as NSString).length)
        if out {
            let spaces = ((lead.quotes.isEmpty ? lead.indent : lead.inner) as NSString).length
            let removed = min(step, spaces)
            guard removed > 0 else { return Edit(range: NSRange(location: caret, length: 0), replacement: "", caret: caret) }
            return Edit(range: NSRange(location: start, length: removed), replacement: "",
                        caret: max(start, caret - removed))
        }
        return Edit(range: NSRange(location: start, length: 0), replacement: String(repeating: " ", count: step),
                    caret: caret + step)
    }

    // MARK: Reading a line

    /// The line without its line break.
    static func lineContent(_ string: NSString, _ line: NSRange) -> NSRange {
        var end = NSMaxRange(line)
        while end > line.location, let c = Unicode.Scalar(string.character(at: end - 1)), c == "\n" || c == "\r" { end -= 1 }
        return NSRange(location: line.location, length: end - line.location)
    }

    /// A line's lead, read as the grammar reads it: spaces, then `>`s each with a space after, then spaces, then a
    /// bullet or a number and the spaces after it, and a task's box where there is one.
    static func lead(of line: String) -> Lead {
        let c = Array(line.unicodeScalars)
        var at = 0
        while at < c.count, c[at] == " " { at += 1 }
        let indent = String(String.UnicodeScalarView(c[0..<at]))
        var quotesEnd = at
        while quotesEnd < c.count, c[quotesEnd] == ">" {
            quotesEnd += 1
            if quotesEnd < c.count, c[quotesEnd] == " " { quotesEnd += 1 }
        }
        let quotes = String(String.UnicodeScalarView(c[at..<quotesEnd]))
        var markerStart = quotesEnd
        var inner = ""
        if !quotes.isEmpty {
            while markerStart < c.count, c[markerStart] == " " { markerStart += 1 }
            inner = String(String.UnicodeScalarView(c[quotesEnd..<markerStart]))
        }
        var end = markerStart
        if end < c.count, c[end] == "-" || c[end] == "*" || c[end] == "+" {
            end += 1
        } else {
            while end < c.count, end - markerStart < 9, c[end].properties.numericType == .decimal, c[end].isASCII { end += 1 }
            if end > markerStart, end < c.count, c[end] == "." || c[end] == ")" { end += 1 } else { end = markerStart }
        }
        guard end > markerStart, end == c.count || c[end] == " " else {
            return Lead(indent: indent, quotes: quotes, inner: inner, marker: "", gap: "")
        }
        var gapEnd = end
        while gapEnd < c.count, c[gapEnd] == " " { gapEnd += 1 }
        // A task's box goes with its marker: the next item starts unticked.
        var marker = String(String.UnicodeScalarView(c[markerStart..<end]))
        var gap = String(String.UnicodeScalarView(c[end..<gapEnd]))
        if gapEnd + 2 < c.count, c[gapEnd] == "[", c[gapEnd + 1] == " " || c[gapEnd + 1] == "x" || c[gapEnd + 1] == "X",
           c[gapEnd + 2] == "]", gapEnd + 3 == c.count || c[gapEnd + 3] == " " {
            var boxEnd = gapEnd + 3
            while boxEnd < c.count, c[boxEnd] == " " { boxEnd += 1 }
            marker += gap + "[" + String(c[gapEnd + 1]) + "]"
            gap = String(String.UnicodeScalarView(c[(gapEnd + 3)..<boxEnd]))
        }
        if gap.isEmpty { gap = " " }
        return Lead(indent: indent, quotes: quotes, inner: inner, marker: marker, gap: gap)
    }

    /// The marker for the item after one: the same bullet, the next number, a fresh box.
    static func nextMarker(_ marker: String) -> String {
        guard !marker.isEmpty else { return "" }
        var marker = marker
        if marker.hasSuffix("[x]") || marker.hasSuffix("[X]") { marker = String(marker.dropLast(3)) + "[ ]" }
        let digits = marker.prefix { $0.isASCII && $0.isNumber }
        guard !digits.isEmpty, let number = Int(digits) else { return marker }
        return String(number + 1) + marker.dropFirst(digits.count)
    }

    /// Whether `at` stands inside a fenced code block: an odd count of fences opens before its line.
    static func insideFence(_ string: NSString, at: Int) -> Bool {
        let before = string.substring(to: string.lineRange(for: NSRange(location: at, length: 0)).location)
        var open: String?
        for line in before.split(separator: "\n", omittingEmptySubsequences: false) {
            let trimmed = line.drop { $0 == " " }
            for fence in ["```", "~~~"] where trimmed.hasPrefix(fence) {
                if open == nil { open = fence } else if open == fence { open = nil }
            }
        }
        return open != nil
    }
}
