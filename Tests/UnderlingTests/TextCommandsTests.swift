import Underling
import XCTest

/// The Text menu's commands, written as texts with the selection marked: `|` a bare caret, `[` and `]` a selection.
final class TextCommandsTests: XCTestCase {
    private typealias T = UnderlingTextCommands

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

    private func mark(_ text: String, _ selection: NSRange) -> String {
        let string = text as NSString
        if selection.length == 0 { return string.replacingCharacters(in: NSRange(location: selection.location, length: 0), with: "|") }
        let closed = string.replacingCharacters(in: NSRange(location: NSMaxRange(selection), length: 0), with: "]") as NSString
        return closed.replacingCharacters(in: NSRange(location: selection.location, length: 0), with: "[")
    }

    /// A marked text after a command, marked with its selection after; nil where the command does nothing.
    private func apply(_ command: T.Command, _ marked: String, comments: T.Comments = .markdown,
                       breaks: [Int] = []) -> String? {
        let (text, selection) = read(marked)
        guard let edit = T.edit(command, in: text, selection: selection, comments: comments, breaks: breaks) else {
            return nil
        }
        let changed = (text as NSString).replacingCharacters(in: edit.range, with: edit.replacement)
        return mark(changed, edit.selection)
    }

    func testTheMenuOrderAndTitles() {
        XCTAssertEqual(T.Command.allCases.map(\.title), [
            "Make Uppercase", "Make Lowercase", "Un/Comment Lines", "Un/Comment Block", "Add Line Breaks",
            "Remove Line Breaks", "Educate Quotes", "Straighten Quotes", "Increase Quote Level",
            "Decrease Quote Level", "Strip Quotes", "Zap Gremlins",
        ])
    }

    // MARK: Case

    func testCaseChangesTheSelectionOnly() {
        XCTAssertEqual(apply(.makeUppercase, "say [hello] there"), "say [HELLO] there")
        XCTAssertEqual(apply(.makeLowercase, "SAY [HELLO] THERE"), "SAY [hello] THERE")
        // The selection follows a change of length.
        XCTAssertEqual(apply(.makeUppercase, "[straße]"), "[STRASSE]")
        XCTAssertNil(apply(.makeUppercase, "hel|lo"))
        XCTAssertNil(apply(.makeUppercase, "[HI]"))
    }

    // MARK: Comments

    func testMarkdownHasNoLineComment() {
        XCTAssertFalse(T.isAvailable(.commentLines))
        XCTAssertTrue(T.isAvailable(.commentBlock))
        XCTAssertTrue(T.isAvailable(.makeUppercase))
        XCTAssertNil(apply(.commentLines, "one|\ntwo"))
    }

    func testLineCommentsToggleWhereALanguageHasThem() {
        let slashes = T.Comments(line: "//")
        XCTAssertEqual(apply(.commentLines, "[  a\n    b\n]c", comments: slashes), "[  // a\n  //   b\n]c")
        XCTAssertEqual(apply(.commentLines, "[  // a\n  //   b\n]c", comments: slashes), "[  a\n    b\n]c")
        // Blank lines are left alone.
        XCTAssertEqual(apply(.commentLines, "[a\n\nb]", comments: slashes), "[// a\n\n// b]")
    }

    func testBlockCommentWrapsAndUnwraps() {
        XCTAssertEqual(apply(.commentBlock, "say [this line] now"), "say <!-- [this line] --> now")
        XCTAssertEqual(apply(.commentBlock, "say <!-- [this line] --> now"), "say [this line] now")
        // The comment's ends inside the selection count too.
        XCTAssertEqual(apply(.commentBlock, "[<!-- a -->]"), "[a]")
        // Across lines.
        XCTAssertEqual(apply(.commentBlock, "[one\ntwo]\nthree"), "<!-- [one\ntwo] -->\nthree")
        // A bare caret gets an empty comment with the caret inside.
        XCTAssertEqual(apply(.commentBlock, "a|b"), "a<!-- | -->b")
        XCTAssertEqual(apply(.commentBlock, "a<!-- | -->b"), "a|b")
    }

    // MARK: Line breaks

    func testAddLineBreaksAtTheSoftWraps() {
        // "the quick brown fox" wrapped before "brown" (10) and before "fox" (16).
        XCTAssertEqual(apply(.addLineBreaks, "the quick |brown fox\nnext", breaks: [10, 16]),
                       "the quick\n|brown\nfox\nnext")
        XCTAssertEqual(apply(.addLineBreaks, "[the quick brown fox]", breaks: [10, 16]), "[the quick\nbrown\nfox]")
        // A wrap on an untouched line is left alone, and none at all is nothing.
        XCTAssertNil(apply(.addLineBreaks, "on|e\nthe quick", breaks: [8]))
        XCTAssertNil(apply(.addLineBreaks, "on|e", breaks: []))
    }

    func testAddLineBreaksKeepsTheCaret() {
        XCTAssertEqual(apply(.addLineBreaks, "ab cd|ef gh", breaks: [3, 8]), "ab\ncd|ef\ngh")
    }

    func testRemoveLineBreaksJoinsAParagraph() {
        XCTAssertEqual(apply(.removeLineBreaks, "one  \n  tw|o\nthree\n\nfour\nfive"), "one tw|o three\n\nfour\nfive")
        XCTAssertEqual(apply(.removeLineBreaks, "[a\nb\n\nc\nd]"), "[a b\n\nc d]")
        XCTAssertNil(apply(.removeLineBreaks, "on|ly\n\nnext"))
        XCTAssertNil(apply(.removeLineBreaks, "a\n|\nb"))
    }

    // MARK: Quotes

    func testEducateQuotes() {
        XCTAssertEqual(apply(.educateQuotes, "|\"Hi,\" she said, 'don't.'"), "|“Hi,” she said, ‘don’t.’")
        XCTAssertEqual(apply(.educateQuotes, "(\"a\") —'b'|"), "(“a”) —‘b’|")
        // Only the selection, where there is one.
        XCTAssertEqual(apply(.educateQuotes, "\"a\" [\"b\"]"), "\"a\" [“b”]")
        // Code is skipped, inline and fenced.
        XCTAssertEqual(apply(.educateQuotes, "\"a\" `\"b\"` \"c\"|"), "“a” `\"b\"` “c”|")
        XCTAssertEqual(apply(.educateQuotes, "\"a\"\n```\n\"b\"\n```\n\"c\"|"), "“a”\n```\n\"b\"\n```\n“c”|")
        XCTAssertNil(apply(.educateQuotes, "no quotes|"))
    }

    func testStraightenQuotes() {
        XCTAssertEqual(apply(.straightenQuotes, "“a” ‘b’ „c‟|"), "\"a\" 'b' \"c\"|")
        XCTAssertEqual(apply(.straightenQuotes, "`“a”` “b”|"), "`“a”` \"b\"|")
        XCTAssertNil(apply(.straightenQuotes, "\"a\"|"))
    }

    func testCodeSpans() {
        let text = "a `b` c\n~~~~\nd\n~~~\n~~~~\ne ``f`g``"
        let spans = T.markdownCodeSpans(text).map { (text as NSString).substring(with: $0) }
        XCTAssertEqual(spans, ["`b`", "~~~~\nd\n~~~\n~~~~", "``f`g``"])
        // An unclosed fence runs to the end; a lone backtick is literal.
        XCTAssertEqual(T.markdownCodeSpans("a ` b\n```\nc").map { $0.location }, [6])
        // An inline span stays inside its paragraph.
        XCTAssertEqual(T.markdownCodeSpans("`a\n\nb`"), [])
    }

    // MARK: Quote levels

    func testIncreaseQuoteLevel() {
        XCTAssertEqual(apply(.increaseQuoteLevel, "o|ne\ntwo"), "> o|ne\ntwo")
        XCTAssertEqual(apply(.increaseQuoteLevel, "[one\n\ntwo\n]three"), "[> one\n>\n> two\n]three")
        XCTAssertEqual(apply(.increaseQuoteLevel, "> [a]"), "> > [a]")
        XCTAssertEqual(apply(.increaseQuoteLevel, "|one"), "> |one")
    }

    func testDecreaseQuoteLevelAndStrip() {
        XCTAssertEqual(apply(.decreaseQuoteLevel, "> > o|ne"), "> o|ne")
        XCTAssertEqual(apply(.decreaseQuoteLevel, "[   > a\nb\n>c]"), "[a\nb\nc]")
        XCTAssertNil(apply(.decreaseQuoteLevel, "plain|"))
        XCTAssertNil(apply(.decreaseQuoteLevel, "    > code|"))
        XCTAssertEqual(apply(.stripQuotes, "> > >o|ne"), "o|ne")
        XCTAssertEqual(apply(.stripQuotes, "[> a\n> > b]"), "[a\nb]")
        XCTAssertNil(apply(.stripQuotes, "plain|"))
    }

    // MARK: Gremlins

    func testZapGremlins() {
        let zeroWidth = "\u{200B}", noBreak = "\u{00A0}", bell = "\u{0007}", bom = "\u{FEFF}", ideographic = "\u{3000}"
        XCTAssertEqual(apply(.zapGremlins, "a\(zeroWidth)b\(noBreak)c\(bell)d\(bom)e\(ideographic)f|"), "ab cde f|")
        // Tabs and both kinds of break are kept.
        XCTAssertNil(apply(.zapGremlins, "a\tb\r\nc\nd|"))
        // Only the selection, where there is one.
        XCTAssertEqual(apply(.zapGremlins, "\(noBreak)[a\(noBreak)b]"), "\(noBreak)[a b]")
    }
}
