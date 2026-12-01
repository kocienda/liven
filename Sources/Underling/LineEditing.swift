// The editing both of Underling's text editors share, the Script's and the prompt's, as Tug's text card and prompt
// share theirs: Tab and Shift-Tab on lines, Tab at a caret to the next stop, the line keys (move a line up or down,
// duplicate it up or down, delete it) and the arithmetic of a press, a drag and a Shift-click on the line numbers.
// Each is a function from a text and a selection to an edit, with no window, and each editor applies what it returns.
// Lines are counted as the Script's ruler counts them (`Narration.lineStarts(of:)`): a `\r\n` is one break.
import Foundation

public enum UnderlingLineEditing {
    public typealias Edit = UnderlingEntryEditing.Edit

    /// How Tab indents: spaces to the next stop (`soft`) or a tab character, and how wide a stop is.
    public struct Tabs: Equatable, Sendable {
        public var soft: Bool
        public var width: Int

        public init(soft: Bool = true, width: Int = 4) {
            self.soft = soft
            self.width = max(1, width)
        }

        /// One level of indent: a tab, or a stop's width of spaces.
        var unit: String { soft ? String(repeating: " ", count: width) : "\t" }
    }

    // MARK: The keys

    /// A line command on a key of the editor's own: Tug's editor keymap, the same in the Script and the prompt but
    /// where the prompt keeps ⌥↑ and ⌥↓ for its history.
    public enum Command: String, Hashable, Sendable {
        case indent, outdent, moveUp, moveDown, duplicateUp, duplicateDown, deleteLine

        /// Whether it moves the line, which the prompt leaves to its history.
        public var moves: Bool { self == .moveUp || self == .moveDown }

        /// Its name in the Text menu and on Undo.
        public var title: String {
            switch self {
            case .moveUp: return "Move Line Up"
            case .moveDown: return "Move Line Down"
            case .duplicateUp, .duplicateDown: return "Duplicate Line"
            case .deleteLine: return "Delete Line"
            case .outdent: return "Shift Left"
            case .indent: return "Shift Right"
            }
        }
    }

    /// The command a key names: ⌥↑ and ⌥↓ move the line, ⇧⌥↑ and ⇧⌥↓ duplicate it, ⇧⌘K deletes it, ⌘[ and ⌘]
    /// outdent and indent. `key` is the key's characters ignoring modifiers (an arrow's function-key character);
    /// Control on any of them, or any other key, is no command.
    public static func command(key: String, command: Bool, option: Bool, shift: Bool, control: Bool) -> Command? {
        guard !control else { return nil }
        let up = "\u{F700}", down = "\u{F701}"
        switch (key.lowercased(), command, option, shift) {
        case (up, false, true, false): return .moveUp
        case (down, false, true, false): return .moveDown
        case (up, false, true, true): return .duplicateUp
        case (down, false, true, true): return .duplicateDown
        case ("k", true, false, true): return .deleteLine
        case ("[", true, false, false): return .outdent
        case ("]", true, false, false): return .indent
        default: return nil
        }
    }

    /// What a command does to a text and its selection; nil where it does nothing, a move at the text's edge.
    public static func edit(_ command: Command, in text: String, selection: NSRange, tabs: Tabs) -> Edit? {
        switch command {
        case .indent: return indented(in: text, selection: selection, tabs: tabs)
        case .outdent: return outdented(in: text, selection: selection, tabs: tabs)
        case .moveUp: return moved(in: text, selection: selection, down: false)
        case .moveDown: return moved(in: text, selection: selection, down: true)
        case .duplicateUp: return duplicated(in: text, selection: selection, down: false)
        case .duplicateDown: return duplicated(in: text, selection: selection, down: true)
        case .deleteLine: return deleted(in: text, selection: selection)
        }
    }

    // MARK: Lines

    /// One line: where it starts, where its text ends, and where the line after it starts (the text's length for the
    /// last line), so `end ..< next` is its break.
    struct Line: Equatable {
        var start: Int
        var end: Int
        var next: Int

        var breakLength: Int { next - end }
    }

    static func lines(of text: String) -> [Line] {
        let found = Narration.lines(of: text)
        let length = (text as NSString).length
        return found.enumerated().map { i, line in
            let end = line.start + (line.text as NSString).length
            return Line(start: line.start, end: end, next: i + 1 < found.count ? found[i + 1].start : length)
        }
    }

    /// The line an offset is on, by the lines' starts; an offset at a line's start is on that line.
    public static func line(at offset: Int, starts: [Int]) -> Int {
        guard !starts.isEmpty else { return 0 }
        var low = 0
        var high = starts.count - 1
        while low < high {
            let mid = (low + high + 1) / 2
            if starts[mid] <= offset { low = mid } else { high = mid - 1 }
        }
        return low
    }

    /// The lines a selection touches: every line it covers, a bare caret its own line, and a selection that ends at
    /// a line's start not taking that line.
    public static func touchedLines(_ selection: NSRange, starts: [Int]) -> ClosedRange<Int> {
        let first = line(at: selection.location, starts: starts)
        var last = line(at: NSMaxRange(selection), starts: starts)
        if selection.length > 0, last > first, starts[last] == NSMaxRange(selection) { last -= 1 }
        return first...max(first, last)
    }

    // MARK: The line numbers

    /// What a press on a line's number selects: the whole line with its break, the last line to the text's end.
    public static func lineSelection(_ line: Int, starts: [Int], length: Int) -> NSRange {
        lineSpan(from: line, to: line, starts: starts, length: length)
    }

    /// What a drag from one line's number to another's selects, in either direction: every line from the one to the
    /// other, whole, with the last one's break.
    public static func lineSpan(from anchor: Int, to head: Int, starts: [Int], length: Int) -> NSRange {
        guard !starts.isEmpty else { return NSRange(location: 0, length: length) }
        let first = max(0, min(anchor, head, starts.count - 1))
        let last = min(max(anchor, head), starts.count - 1)
        let start = starts[first]
        let end = last + 1 < starts.count ? starts[last + 1] : length
        return NSRange(location: start, length: max(0, end - start))
    }

    /// What a Shift-click on a line's number selects: every line from the selection's far end to the line clicked.
    /// The anchor is the line a drag started on where it is known; otherwise it is the selection's first line when
    /// the click is at or below it, and its last touched line when the click is above it.
    public static func extended(_ selection: NSRange, to line: Int, anchor: Int? = nil, starts: [Int],
                                length: Int) -> NSRange {
        let touched = touchedLines(selection, starts: starts)
        let from = anchor ?? (line >= touched.lowerBound ? touched.lowerBound : touched.upperBound)
        return lineSpan(from: from, to: line, starts: starts, length: length)
    }

    // MARK: Tab and Shift-Tab

    /// What Tab does: a selection indents the lines it touches by one level; a bare caret takes a tab, or spaces to
    /// the next stop counted in columns from the line's start, a tab to its left counting as its width.
    public static func tabbed(in text: String, selection: NSRange, tabs: Tabs) -> Edit {
        if selection.length > 0 { return indented(in: text, selection: selection, tabs: tabs) }
        let string = text as NSString
        let lines = lines(of: text)
        let line = lines[self.line(at: selection.location, starts: lines.map(\.start))]
        let insert: String
        if tabs.soft {
            let column = columns(of: string.substring(with: NSRange(location: line.start,
                                                                      length: selection.location - line.start)),
                                 width: tabs.width)
            insert = String(repeating: " ", count: tabs.width - column % tabs.width)
        } else {
            insert = "\t"
        }
        let caret = selection.location + (insert as NSString).length
        return Edit(range: NSRange(location: selection.location, length: 0), replacement: insert,
                    selection: NSRange(location: caret, length: 0))
    }

    /// Indent: one level put at the start of every line the selection touches.
    public static func indented(in text: String, selection: NSRange, tabs: Tabs) -> Edit {
        let lines = lines(of: text)
        let touched = touchedLines(selection, starts: lines.map(\.start))
        let changes = touched.map { Change(location: lines[$0].start, length: 0, insert: tabs.unit) }
        return edit(text, changes, selection: selection)
    }

    /// Shift-Tab, outdent: each touched line's leading space taken one level back, written again in the tabs' kind
    /// (tabs for a hard indent, then spaces for what is left of a stop). A line with no leading space is left alone,
    /// and so is the selection when no line has any.
    public static func outdented(in text: String, selection: NSRange, tabs: Tabs) -> Edit {
        let string = text as NSString
        let lines = lines(of: text)
        let touched = touchedLines(selection, starts: lines.map(\.start))
        var changes: [Change] = []
        for i in touched {
            let line = lines[i]
            var spaceEnd = line.start
            while spaceEnd < line.end, string.character(at: spaceEnd) == 0x20 || string.character(at: spaceEnd) == 0x09 {
                spaceEnd += 1
            }
            guard spaceEnd > line.start else { continue }
            let space = string.substring(with: NSRange(location: line.start, length: spaceEnd - line.start))
            let column = columns(of: space, width: tabs.width)
            let wanted = indent(columns: max(0, column - tabs.width), tabs: tabs)
            let had = Array(space.utf16)
            let want = Array(wanted.utf16)
            var keep = 0
            while keep < had.count, keep < want.count, had[keep] == want[keep] { keep += 1 }
            changes.append(Change(location: line.start + keep, length: had.count - keep,
                                  insert: String(utf16CodeUnits: Array(want[keep...]), count: want.count - keep)))
        }
        return edit(text, changes, selection: selection)
    }

    // MARK: The line keys

    /// Move the touched lines one line up (`down` false) or down, past the line beside them, the selection moving
    /// with them; nil at the text's top or bottom, where there is no line to pass.
    public static func moved(in text: String, selection: NSRange, down: Bool) -> Edit? {
        let string = text as NSString
        let lines = lines(of: text)
        let touched = touchedLines(selection, starts: lines.map(\.start))
        let first = lines[touched.lowerBound]
        let last = lines[touched.upperBound]
        let block = string.substring(with: NSRange(location: first.start, length: last.end - first.start))
        if down {
            guard touched.upperBound + 1 < lines.count else { return nil }
            let other = lines[touched.upperBound + 1]
            let otherText = string.substring(with: NSRange(location: other.start, length: other.end - other.start))
            let lineBreak = string.substring(with: NSRange(location: last.end, length: last.breakLength))
            let size = other.end - other.start + last.breakLength
            let moved = NSRange(location: min(string.length, selection.location + size),
                                length: 0)
            let end = min(string.length, NSMaxRange(selection) + size)
            return Edit(range: NSRange(location: first.start, length: other.end - first.start),
                        replacement: otherText + lineBreak + block,
                        selection: NSRange(location: moved.location, length: end - moved.location))
        }
        guard touched.lowerBound > 0 else { return nil }
        let other = lines[touched.lowerBound - 1]
        let otherText = string.substring(with: NSRange(location: other.start, length: other.end - other.start))
        let lineBreak = string.substring(with: NSRange(location: other.end, length: other.breakLength))
        let size = other.end - other.start + other.breakLength
        return Edit(range: NSRange(location: other.start, length: last.end - other.start),
                    replacement: block + lineBreak + otherText,
                    selection: NSRange(location: selection.location - size, length: selection.length))
    }

    /// Duplicate the touched lines: the copy goes below them (`down`) with the selection moving onto it, or above
    /// them with the selection staying where it was, on the copy above. The copy's break is the block's own, or the
    /// one before it where the block is the last line, or a line feed where the text is one line.
    public static func duplicated(in text: String, selection: NSRange, down: Bool) -> Edit {
        let string = text as NSString
        let lines = lines(of: text)
        let touched = touchedLines(selection, starts: lines.map(\.start))
        let first = lines[touched.lowerBound]
        let last = lines[touched.upperBound]
        let block = string.substring(with: NSRange(location: first.start, length: last.end - first.start))
        let lineBreak: String
        if last.breakLength > 0 {
            lineBreak = string.substring(with: NSRange(location: last.end, length: last.breakLength))
        } else if touched.lowerBound > 0 {
            let before = lines[touched.lowerBound - 1]
            lineBreak = string.substring(with: NSRange(location: before.end, length: before.breakLength))
        } else {
            lineBreak = "\n"
        }
        if down {
            let insert = block + lineBreak
            let size = (insert as NSString).length
            return Edit(range: NSRange(location: first.start, length: 0), replacement: insert,
                        selection: NSRange(location: selection.location + size, length: selection.length))
        }
        return Edit(range: NSRange(location: last.end, length: 0), replacement: lineBreak + block,
                    selection: selection)
    }

    /// Delete the touched lines with the break before them, or after them where they begin the text. The caret goes
    /// to the line that comes up into their place, at the column it stood at in the block's last line, kept to that
    /// line's length; where nothing follows, to the end of the line before.
    public static func deleted(in text: String, selection: NSRange) -> Edit {
        let lines = lines(of: text)
        let touched = touchedLines(selection, starts: lines.map(\.start))
        let first = lines[touched.lowerBound]
        let last = lines[touched.upperBound]
        var from = first.start
        var to = last.end
        if touched.lowerBound > 0 {
            from = lines[touched.lowerBound - 1].end
        } else {
            to = last.next
        }
        let removed = to - from
        // A selection that takes the block's last break stands at column 0 of what follows.
        let head = NSMaxRange(selection) > last.end ? last.start : max(NSMaxRange(selection), last.start)
        let column = head - last.start
        let caret: Int
        if touched.upperBound + 1 < lines.count {
            let following = lines[touched.upperBound + 1]
            caret = following.start + min(column, following.end - following.start) - removed
        } else {
            caret = from
        }
        return Edit(range: NSRange(location: from, length: removed), replacement: "",
                    selection: NSRange(location: caret, length: 0))
    }

    // MARK: Columns and changes

    /// The columns a run of text takes, a tab reaching the next stop.
    static func columns(of text: String, width: Int) -> Int {
        var column = 0
        for character in text {
            column += character == "\t" ? width - column % width : 1
        }
        return column
    }

    /// The indent that reaches a column: tabs while a whole stop is left, then spaces, for a hard indent; spaces
    /// alone for a soft one.
    static func indent(columns: Int, tabs: Tabs) -> String {
        if tabs.soft { return String(repeating: " ", count: columns) }
        return String(repeating: "\t", count: columns / tabs.width) + String(repeating: " ", count: columns % tabs.width)
    }

    /// One change among several made at once, in the text before any of them.
    struct Change {
        var location: Int
        var length: Int
        var insert: String

        var end: Int { location + length }
        var delta: Int { (insert as NSString).length - length }
    }

    /// A position after changes in order: one before a change stays, one after moves by its delta, and one at or in
    /// it goes to its start (`after` false) or past its insertion.
    static func map(_ position: Int, through changes: [Change], after: Bool) -> Int {
        var shift = 0
        for change in changes {
            if position < change.location || (position == change.location && change.length == 0 && !after) { break }
            if position > change.end || (position == change.end && change.length > 0) {
                shift += change.delta
                continue
            }
            return change.location + shift + (after ? (change.insert as NSString).length : 0)
        }
        return position + shift
    }

    /// Changes made as one edit, from the first's start to the last's end, the selection carried through them: a
    /// caret stays before an insertion at it, and a selection keeps out what is put at its start and in what is put
    /// inside it.
    static func edit(_ text: String, _ changes: [Change], selection: NSRange) -> Edit {
        let string = text as NSString
        guard let firstChange = changes.first, let lastChange = changes.last else {
            return Edit(range: NSRange(location: selection.location, length: 0), replacement: "", selection: selection)
        }
        var replacement = ""
        var at = firstChange.location
        for change in changes {
            replacement += string.substring(with: NSRange(location: at, length: change.location - at)) + change.insert
            at = change.end
        }
        let mapped: NSRange
        if selection.length == 0 {
            mapped = NSRange(location: map(selection.location, through: changes, after: false), length: 0)
        } else {
            let start = map(selection.location, through: changes, after: true)
            let end = max(start, map(NSMaxRange(selection), through: changes, after: false))
            mapped = NSRange(location: start, length: end - start)
        }
        return Edit(range: NSRange(location: firstChange.location, length: lastChange.end - firstChange.location),
                    replacement: replacement, selection: mapped)
    }
}
