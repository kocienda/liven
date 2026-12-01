import Underling
import XCTest

/// The shared line editing, written as texts with the selection marked: `|` a bare caret, `[` and `]` a selection.
final class LineEditingTests: XCTestCase {
    private typealias L = UnderlingLineEditing

    /// A marked text read as its plain text and its selection.
    private func read(_ marked: String) -> (String, NSRange) {
        var plain = ""
        var start = 0
        var end = 0
        var offset = 0
        for character in marked {
            switch character {
            case "|": start = offset; end = offset
            case "[": start = offset
            case "]": end = offset
            default:
                plain.append(character)
                offset += String(character).utf16.count
            }
        }
        return (plain, NSRange(location: start, length: end - start))
    }

    /// A text after an edit, marked with its selection after.
    private func after(_ text: String, _ edit: L.Edit?) -> String? {
        guard let edit else { return nil }
        let changed = (text as NSString).replacingCharacters(in: edit.range, with: edit.replacement) as NSString
        return mark(changed as String, edit.selection)
    }

    private func mark(_ text: String, _ selection: NSRange) -> String {
        let string = text as NSString
        if selection.length == 0 { return string.replacingCharacters(in: NSRange(location: selection.location, length: 0), with: "|") }
        let closed = string.replacingCharacters(in: NSRange(location: NSMaxRange(selection), length: 0), with: "]") as NSString
        return closed.replacingCharacters(in: NSRange(location: selection.location, length: 0), with: "[")
    }

    private func apply(_ marked: String, _ command: (String, NSRange) -> L.Edit?) -> String? {
        let (text, selection) = read(marked)
        return after(text, command(text, selection))
    }

    private let soft = L.Tabs(soft: true, width: 4)
    private let hard = L.Tabs(soft: false, width: 4)

    // MARK: Touched lines

    func testTouchedLines() {
        let starts = Narration.lineStarts(of: "one\ntwo\nthree")
        XCTAssertEqual(L.touchedLines(NSRange(location: 5, length: 0), starts: starts), 1...1)
        XCTAssertEqual(L.touchedLines(NSRange(location: 1, length: 6), starts: starts), 0...1)
        // A selection ending at a line's start does not take that line.
        XCTAssertEqual(L.touchedLines(NSRange(location: 0, length: 8), starts: starts), 0...1)
        XCTAssertEqual(L.touchedLines(NSRange(location: 4, length: 0), starts: starts), 1...1)
        XCTAssertEqual(L.touchedLines(NSRange(location: 13, length: 0), starts: starts), 2...2)
    }

    func testACRLFIsOneBreak() {
        let starts = Narration.lineStarts(of: "one\r\ntwo\r\nthree")
        XCTAssertEqual(starts, [0, 5, 10])
        XCTAssertEqual(L.touchedLines(NSRange(location: 0, length: 10), starts: starts), 0...1)
    }

    // MARK: The ruler

    func testAPressSelectsTheLineWithItsBreak() {
        let text = "one\ntwo\nthree"
        let starts = Narration.lineStarts(of: text)
        XCTAssertEqual(mark(text, L.lineSelection(0, starts: starts, length: 13)), "[one\n]two\nthree")
        XCTAssertEqual(mark(text, L.lineSelection(1, starts: starts, length: 13)), "one\n[two\n]three")
        // The last line runs to the text's end.
        XCTAssertEqual(mark(text, L.lineSelection(2, starts: starts, length: 13)), "one\ntwo\n[three]")
        let crlf = "a\r\nb"
        XCTAssertEqual(L.lineSelection(0, starts: Narration.lineStarts(of: crlf), length: 4), NSRange(location: 0, length: 3))
    }

    func testADragSelectsWholeLinesEitherWay() {
        let text = "one\ntwo\nthree\nfour"
        let starts = Narration.lineStarts(of: text)
        XCTAssertEqual(mark(text, L.lineSpan(from: 1, to: 2, starts: starts, length: 18)), "one\n[two\nthree\n]four")
        XCTAssertEqual(mark(text, L.lineSpan(from: 2, to: 0, starts: starts, length: 18)), "[one\ntwo\nthree\n]four")
        XCTAssertEqual(mark(text, L.lineSpan(from: 1, to: 3, starts: starts, length: 18)), "one\n[two\nthree\nfour]")
        XCTAssertEqual(L.line(at: 9, starts: starts), 2)
        XCTAssertEqual(L.line(at: 8, starts: starts), 2)
        XCTAssertEqual(L.line(at: 7, starts: starts), 1)
    }

    func testAShiftClickExtendsFromTheFarEnd() {
        let text = "one\ntwo\nthree\nfour"
        let starts = Narration.lineStarts(of: text)
        let two = NSRange(location: 4, length: 4)
        XCTAssertEqual(mark(text, L.extended(two, to: 3, starts: starts, length: 18)), "one\n[two\nthree\nfour]")
        XCTAssertEqual(mark(text, L.extended(two, to: 0, starts: starts, length: 18)), "[one\ntwo\n]three\nfour")
        // A drag's own anchor wins where it is known.
        let twoThree = NSRange(location: 4, length: 10)
        XCTAssertEqual(mark(text, L.extended(twoThree, to: 1, anchor: 2, starts: starts, length: 18)), "one\n[two\nthree\n]four")
        // From a caret, the caret's line.
        XCTAssertEqual(mark(text, L.extended(NSRange(location: 5, length: 0), to: 2, starts: starts, length: 18)),
                       "one\n[two\nthree\n]four")
    }

    // MARK: Tab and Shift-Tab

    func testTabAtACaretGoesToTheNextStop() {
        XCTAssertEqual(apply("|abc") { L.tabbed(in: $0, selection: $1, tabs: soft) }, "    |abc")
        XCTAssertEqual(apply("ab|c") { L.tabbed(in: $0, selection: $1, tabs: soft) }, "ab  |c")
        XCTAssertEqual(apply("abcd|") { L.tabbed(in: $0, selection: $1, tabs: soft) }, "abcd    |")
        // A tab to the left counts as its width.
        XCTAssertEqual(apply("\ta|") { L.tabbed(in: $0, selection: $1, tabs: soft) }, "\ta   |")
        XCTAssertEqual(apply("x\nab|") { L.tabbed(in: $0, selection: $1, tabs: L.Tabs(soft: true, width: 2)) }, "x\nab  |")
        XCTAssertEqual(apply("ab|c") { L.tabbed(in: $0, selection: $1, tabs: hard) }, "ab\t|c")
    }

    func testTabOnASelectionIndentsItsLines() {
        XCTAssertEqual(apply("[one\ntwo\n]three") { L.tabbed(in: $0, selection: $1, tabs: soft) },
                       "    [one\n    two\n]three")
        XCTAssertEqual(apply("o[ne\ntw]o\nthree") { L.tabbed(in: $0, selection: $1, tabs: hard) },
                       "\to[ne\n\ttw]o\nthree")
        // A selection within one line still indents it.
        XCTAssertEqual(apply("o[n]e") { L.tabbed(in: $0, selection: $1, tabs: soft) }, "    o[n]e")
        XCTAssertEqual(apply("[one\r\ntwo]") { L.indented(in: $0, selection: $1, tabs: soft) }, "    [one\r\n    two]")
    }

    func testShiftTabOutdents() {
        XCTAssertEqual(apply("    [one\n      two\n]three") { L.outdented(in: $0, selection: $1, tabs: soft) },
                       "[one\n  two\n]three")
        XCTAssertEqual(apply("  ab|c") { L.outdented(in: $0, selection: $1, tabs: soft) }, "ab|c")
        XCTAssertEqual(apply("\t\tab|c") { L.outdented(in: $0, selection: $1, tabs: hard) }, "\tab|c")
        // Spaces read as columns and written back as a tab where a stop is whole.
        XCTAssertEqual(apply("      a|") { L.outdented(in: $0, selection: $1, tabs: hard) }, "  a|")
        XCTAssertEqual(apply("        a|") { L.outdented(in: $0, selection: $1, tabs: hard) }, "\ta|")
        // No leading space: nothing changes.
        XCTAssertEqual(apply("ab|c") { L.outdented(in: $0, selection: $1, tabs: soft) }, "ab|c")
    }

    // MARK: The line keys

    func testMoveLineUpAndDown() {
        XCTAssertEqual(apply("one\ntw|o\nthree") { L.moved(in: $0, selection: $1, down: true) }, "one\nthree\ntw|o")
        XCTAssertEqual(apply("one\ntw|o\nthree") { L.moved(in: $0, selection: $1, down: false) }, "tw|o\none\nthree")
        XCTAssertEqual(apply("[one\ntwo\n]three") { L.moved(in: $0, selection: $1, down: true) }, "three\n[one\ntwo]")
        XCTAssertEqual(apply("one\n[two\nthree]") { L.moved(in: $0, selection: $1, down: false) }, "[two\nthree]\none")
        XCTAssertEqual(apply("a\r\nb|\r\nc") { L.moved(in: $0, selection: $1, down: false) }, "b|\r\na\r\nc")
    }

    func testMoveAtTheEdgesDoesNothing() {
        XCTAssertNil(apply("on|e\ntwo") { L.moved(in: $0, selection: $1, down: false) })
        XCTAssertNil(apply("one\ntw|o") { L.moved(in: $0, selection: $1, down: true) })
        XCTAssertNil(apply("on|ly") { L.moved(in: $0, selection: $1, down: true) })
    }

    func testDuplicateLine() {
        XCTAssertEqual(apply("one\ntw|o\nthree") { L.duplicated(in: $0, selection: $1, down: true) },
                       "one\ntwo\ntw|o\nthree")
        XCTAssertEqual(apply("one\ntw|o\nthree") { L.duplicated(in: $0, selection: $1, down: false) },
                       "one\ntw|o\ntwo\nthree")
        XCTAssertEqual(apply("[one\ntwo\n]three") { L.duplicated(in: $0, selection: $1, down: true) },
                       "one\ntwo\n[one\ntwo\n]three")
        // The last line, with no break of its own, takes the one before it.
        XCTAssertEqual(apply("a\r\nb|") { L.duplicated(in: $0, selection: $1, down: true) }, "a\r\nb\r\nb|")
        XCTAssertEqual(apply("on|ly") { L.duplicated(in: $0, selection: $1, down: false) }, "on|ly\nonly")
    }

    func testTheKeysNameTugsLineCommands() {
        let up = "\u{F700}", down = "\u{F701}"
        func key(_ k: String, cmd: Bool = false, opt: Bool = false, shift: Bool = false, ctrl: Bool = false) -> L.Command? {
            L.command(key: k, command: cmd, option: opt, shift: shift, control: ctrl)
        }
        XCTAssertEqual(key(up, opt: true), .moveUp)
        XCTAssertEqual(key(down, opt: true), .moveDown)
        XCTAssertEqual(key(up, opt: true, shift: true), .duplicateUp)
        XCTAssertEqual(key(down, opt: true, shift: true), .duplicateDown)
        XCTAssertEqual(key("K", cmd: true, shift: true), .deleteLine)
        XCTAssertEqual(key("[", cmd: true), .outdent)
        XCTAssertEqual(key("]", cmd: true), .indent)
        // A plain arrow, ⌘K without Shift, Control on a chord and ⌘⌥ on an arrow are the text view's.
        XCTAssertNil(key(up))
        XCTAssertNil(key("k", cmd: true))
        XCTAssertNil(key(up, opt: true, ctrl: true))
        XCTAssertNil(key(down, cmd: true, opt: true))
        XCTAssertNil(key("[", cmd: true, shift: true))
    }

    func testDeleteLine() {
        XCTAssertEqual(apply("one\ntw|o\nthree") { L.deleted(in: $0, selection: $1) }, "one\nth|ree")
        XCTAssertEqual(apply("on|e\ntwo") { L.deleted(in: $0, selection: $1) }, "tw|o")
        XCTAssertEqual(apply("one\ntw|o") { L.deleted(in: $0, selection: $1) }, "one|")
        XCTAssertEqual(apply("one\nlongl|ine\nab") { L.deleted(in: $0, selection: $1) }, "one\nab|")
        XCTAssertEqual(apply("[one\ntwo\n]three") { L.deleted(in: $0, selection: $1) }, "|three")
        XCTAssertEqual(apply("a\r\nb|\r\nc") { L.deleted(in: $0, selection: $1) }, "a\r\nc|")
        XCTAssertEqual(apply("on|ly") { L.deleted(in: $0, selection: $1) }, "|")
    }
}
