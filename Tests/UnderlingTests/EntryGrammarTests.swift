import AppKit
@testable import Underling
import XCTest

final class EntryGrammarTests: XCTestCase {
    /// The spans of `text`, each written as its kind and the characters it covers.
    private func spans(_ text: String) -> [String] {
        let string = text as NSString
        return UnderlingEntryGrammar.style(text).spans.map { "\($0.kind):\(string.substring(with: $0.range))" }
    }

    func testAHeadingIsBoldWithItsMarksKept() {
        XCTAssertEqual(spans("## Make it bigger"), ["heading:## Make it bigger", "marker:##"])
        XCTAssertEqual(spans("#no space"), [])
        XCTAssertEqual(spans("####### seven"), [])
    }

    func testASetextUnderlineMakesAHeadingButALoneDashStartsAList() {
        XCTAssertEqual(spans("Title\n==="), ["heading:Title", "marker:==="])
        XCTAssertEqual(spans("Title\n--"), ["heading:Title", "marker:--"])
        XCTAssertEqual(spans("Title\n-"), ["marker:-"])
        XCTAssertEqual(UnderlingEntryGrammar.style("Title\n-").indents.count, 1)
    }

    func testEmphasisStrongAndStrikethroughFollowDelimiterRuns() {
        XCTAssertEqual(spans("a *b* c"), ["emphasis:*b*", "marker:*", "marker:*"])
        XCTAssertEqual(spans("**bold**"), ["strong:**bold**", "marker:**", "marker:**"])
        XCTAssertEqual(spans("***both***"),
                       ["strong:**both**", "marker:**", "marker:**", "emphasis:***both***", "marker:*", "marker:*"])
        XCTAssertEqual(spans("~~gone~~"), ["strikethrough:~~gone~~", "marker:~~", "marker:~~"])
        // A star with spaces either side opens nothing, and an underscore inside a word is a letter.
        XCTAssertEqual(spans("2 * 3 * 4"), [])
        XCTAssertEqual(spans("snake_case_name"), [])
        XCTAssertEqual(spans("_it_"), ["emphasis:_it_", "marker:_", "marker:_"])
        XCTAssertEqual(spans("~one~"), [])
        XCTAssertEqual(spans("\\*not\\*"), [])
    }

    func testCodeIsMonoAndHidesWhatIsInsideIt() {
        XCTAssertEqual(spans("use `a*b*c` here"), ["code:`a*b*c`", "marker:`", "marker:`"])
        XCTAssertEqual(spans("``a ` b``"), ["code:``a ` b``", "marker:``", "marker:``"])
        XCTAssertEqual(spans("`open"), [])
    }

    func testAFenceIsCodeToItsClose() {
        let text = "```toml\nsize = 72\n*not emphasis*\n```\nafter *this*"
        XCTAssertEqual(spans(text), [
            "marker:```", "marker:toml", "code:size = 72", "code:*not emphasis*", "marker:```",
            "emphasis:*this*", "marker:*", "marker:*",
        ])
        // An unclosed fence runs to the end, as it does while it is being typed.
        XCTAssertEqual(spans("~~~\nstill code"), ["marker:~~~", "code:still code"])
    }

    func testLinksAutolinksAndBareURLsTakeTheLinkTone() {
        XCTAssertEqual(spans("see [the docs](https://x.com/a)"),
                       ["marker:[", "link:the docs", "marker:](", "url:https://x.com/a", "marker:)"])
        XCTAssertEqual(spans("<https://x.com>"), ["marker:<", "url:https://x.com", "marker:>"])
        XCTAssertEqual(spans("go to https://x.com/a."), ["url:https://x.com/a"])
        XCTAssertEqual(spans("[**bold** link](u)"),
                       ["marker:[", "link:**bold** link", "marker:](", "url:u", "marker:)",
                        "strong:**bold**", "marker:**", "marker:**"])
    }

    func testAQuoteIsMutedAndARuleIsMarkup() {
        XCTAssertEqual(spans("> said *so*"), ["marker:>", "quote:said *so*", "emphasis:*so*", "marker:*", "marker:*"])
        XCTAssertEqual(spans("> > deep"), ["marker:>", "marker:>", "quote:deep"])
        XCTAssertEqual(spans("---"), ["rule:---"])
        XCTAssertEqual(spans("* * *"), ["rule:* * *"])
    }

    func testAListItemHangsUnderItsWords() {
        let text = "- first\n  12. second\n> - quoted"
        let style = UnderlingEntryGrammar.style(text)
        let string = text as NSString
        XCTAssertEqual(style.indents.map { string.substring(with: $0.prefix) }, ["- ", "  12. ", "> - "])
        XCTAssertEqual(spans(text), ["marker:-", "marker:12.", "marker:>", "quote:- quoted", "marker:-"])
    }

    func testAHardBreakTintsItsSpaces() {
        XCTAssertEqual(spans("one  \ntwo  "), ["hardBreak:  "])
    }

    func testRangesCountAsNSStringCounts() {
        let text = "🎬 **go**"
        let style = UnderlingEntryGrammar.style(text)
        XCTAssertEqual(style.spans.first?.range, NSRange(location: 3, length: 6))
        XCTAssertEqual(style.kinds(at: 5), [.strong])
    }

    func testTheStylerKeepsEveryCharacterAndPaintsTheMarks() {
        let text = "## Big `code` and *it*"
        let storage = NSTextStorage(string: text)
        let tokens = UnderlingTokens.standard
        UnderlingEntryStyler.apply(UnderlingEntryGrammar.style(text), to: storage, font: tokens.body, tokens: tokens)
        XCTAssertEqual(storage.string, text)
        let string = text as NSString
        func colour(_ at: Int) -> NSColor? { storage.attribute(.foregroundColor, at: at, effectiveRange: nil) as? NSColor }
        func font(_ at: Int) -> NSFont? { storage.attribute(.font, at: at, effectiveRange: nil) as? NSFont }
        XCTAssertEqual(colour(0), tokens.marker)
        XCTAssertEqual(colour(3), tokens.keyword)
        XCTAssertTrue(font(3)?.fontDescriptor.symbolicTraits.contains(.bold) ?? false)
        let code = string.range(of: "code").location
        XCTAssertEqual(colour(code), tokens.code)
        XCTAssertTrue(font(code)?.fontDescriptor.symbolicTraits.contains(.monoSpace) ?? false)
        let it = string.range(of: "it").location
        XCTAssertTrue(font(it)?.fontDescriptor.symbolicTraits.contains(.italic) ?? false)
    }

    func testAListLineHangsByItsPrefixsWidth() throws {
        let text = "- an item that wraps"
        let storage = NSTextStorage(string: text)
        let font = UnderlingTokens.standard.body
        UnderlingEntryStyler.apply(UnderlingEntryGrammar.style(text), to: storage, font: font)
        let paragraph = try XCTUnwrap(storage.attribute(.paragraphStyle, at: 5, effectiveRange: nil) as? NSParagraphStyle)
        XCTAssertEqual(paragraph.headIndent, ("- " as NSString).size(withAttributes: [.font: font]).width, accuracy: 0.01)
    }

    func testTheEntryGrowsToItsLimitThenScrolls() {
        XCTAssertEqual(UnderlingEntrySizing.height(content: 20, rest: 60, limit: 300).height, 60)
        XCTAssertEqual(UnderlingEntrySizing.height(content: 200, rest: 60, limit: 300).height, 200)
        XCTAssertEqual(UnderlingEntrySizing.height(content: 500, rest: 60, limit: 300).height, 300)
        XCTAssertTrue(UnderlingEntrySizing.height(content: 500, rest: 60, limit: 300).scrolls)
        XCTAssertEqual(UnderlingEntrySizing.height(content: 500, rest: 60, limit: 10).height, 60)

        let entry = UnderlingEntryView()
        entry.frame = NSRect(x: 0, y: 0, width: 300, height: 100)
        entry.textView.frame = NSRect(x: 0, y: 0, width: 300, height: 100)
        entry.hostHeight = 600
        let resting = entry.currentHeight
        entry.textView.string = Array(repeating: "a line", count: 8).joined(separator: "\n")
        entry.fit()
        XCTAssertGreaterThan(entry.currentHeight, resting)
        entry.textView.string = Array(repeating: "a line", count: 80).joined(separator: "\n")
        entry.fit()
        XCTAssertEqual(entry.currentHeight, 300)
        entry.textView.string = ""
        entry.fit()
        XCTAssertEqual(entry.currentHeight, resting)
    }

    /// Typing line by line, the entry only grows, never jumps back, and keeps its text at the top while it all fits;
    /// its scroller takes no width, so it never rewraps the text as it comes and goes.
    func testTheEntryGrowsSteadilyAsLinesAreTyped() {
        let entry = UnderlingEntryView()
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 700), styleMask: [.titled],
                              backing: .buffered, defer: false)
        let host = NSView()
        window.contentView = host
        host.addSubview(entry)
        NSLayoutConstraint.activate([
            entry.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            entry.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            entry.bottomAnchor.constraint(equalTo: host.bottomAnchor),
        ])
        entry.hostHeight = 600
        host.layoutSubtreeIfNeeded()
        window.makeFirstResponder(entry.textView)
        var last = entry.currentHeight
        for line in 1...40 {
            // Typed, as a person types: each keystroke changes the text, and the text view shows the caret.
            if line > 1 { entry.textView.insertNewline(nil) }
            for character in "line \(line)" { entry.textView.insertText(String(character), replacementRange: entry.textView.selectedRange()) }
            host.layoutSubtreeIfNeeded()
            XCTAssertGreaterThanOrEqual(entry.currentHeight, last, "line \(line)")
            if entry.currentHeight < 300 { XCTAssertEqual(entry.scrolledBy, 0, "line \(line)") }
            last = entry.currentHeight
        }
        XCTAssertEqual(entry.currentHeight, 300)
        XCTAssertEqual(entry.scrollView.scrollerStyle, .overlay)
    }

    func testTheEntryStylesWhatIsSetAndShowsItsPlaceholder() {
        let entry = UnderlingEntryView()
        entry.textView.placeholder = "Say what to liven."
        entry.textView.string = "**bold**"
        let font = entry.textView.textStorage?.attribute(.font, at: 3, effectiveRange: nil) as? NSFont
        XCTAssertTrue(font?.fontDescriptor.symbolicTraits.contains(.bold) ?? false)
        XCTAssertEqual(entry.textView.string, "**bold**")
    }
}
