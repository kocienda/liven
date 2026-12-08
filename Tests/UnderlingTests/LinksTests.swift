import AppKit
@testable import Underling
import XCTest

/// A linked file held in the prompt's text: its encoding, and the entry's one chip for it.
@MainActor
final class LinksTests: XCTestCase {
    private var saved: NSPasteboard!
    private var board: NSPasteboard!

    override func setUp() {
        super.setUp()
        saved = UnderlingTextMenu.pasteboard
        board = NSPasteboard(name: .init(UUID().uuidString))
        UnderlingTextMenu.pasteboard = board
    }

    override func tearDown() {
        board.releaseGlobally()
        UnderlingTextMenu.pasteboard = saved
        super.tearDown()
    }

    private func entry(_ text: String, _ selection: NSRange = NSRange(location: 0, length: 0)) -> UnderlingEntryTextView {
        let view = UnderlingEntryView().textView
        view.string = text
        view.setSelectedRange(selection)
        return view
    }

    private func link(_ path: String) -> String { UnderlingLinks.text(for: URL(fileURLWithPath: path)) }

    // MARK: The encoding

    func testRoundTripOfAnAwkwardPath() {
        let path = "/tmp/My Files/#1 100% ⟩done ⟨é 🎬.txt"
        let text = link(path)
        let body = String(text.dropFirst(2).dropLast())
        XCTAssertFalse(body.contains(" "))
        XCTAssertFalse(body.contains("⟨") || body.contains("⟩"))
        let found = UnderlingLinks.ranges(in: text)
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual(found.first?.url.path, path)
        XCTAssertEqual(found.first?.range, NSRange(location: 0, length: (text as NSString).length))
    }

    func testNothingAnotherReaderCouldOpenStandsInsideALink() {
        let text = link("/tmp/(a)!pop &b_c~d @e.txt")
        let body = String(text.dropFirst(2).dropLast())
        for character in ["(", ")", "!", "&", "@", "_", "~", " ", "*", "`"] {
            XCTAssertFalse(body.contains(character), "\(character) in \(body)")
        }
    }

    func testWhereALinkStands() {
        let a = link("/a.txt")
        // At the start, after a space, after an opening parenthesis; never inside a word.
        XCTAssertEqual(UnderlingLinks.ranges(in: a).count, 1)
        XCTAssertEqual(UnderlingLinks.ranges(in: "see " + a).first?.range.location, 4)
        XCTAssertEqual(UnderlingLinks.ranges(in: "(" + a + ")").first?.range.location, 1)
        XCTAssertTrue(UnderlingLinks.ranges(in: "word" + a).isEmpty)
    }

    func testAMalformedLinkIsText() {
        XCTAssertTrue(UnderlingLinks.ranges(in: "@⟨/a.txt").isEmpty)
        XCTAssertTrue(UnderlingLinks.ranges(in: "@⟨⟩").isEmpty)
        XCTAssertTrue(UnderlingLinks.ranges(in: "@⟨a.txt⟩").isEmpty)
        XCTAssertTrue(UnderlingLinks.ranges(in: "@⟨/a b.txt⟩").isEmpty)
        XCTAssertTrue(UnderlingLinks.ranges(in: "@⟨/a%ZZ.txt⟩").isEmpty)
    }

    func testPlainAndMarkdown() {
        let text = "read \(link("/x/one.md")) and \(link("/y/a [b].png")) now"
        XCTAssertEqual(UnderlingLinks.plain(text), "read `/x/one.md` and `/y/a [b].png` now")
        XCTAssertEqual(UnderlingLinks.markdown(text),
                       "read [one.md](underling-link:/x/one.md) and [a \\[b\\].png](underling-link:/y/a%20%5Bb%5D.png) now")
        XCTAssertEqual(UnderlingLinks.url(fromLink: URL(string: "underling-link:/y/a%20%5Bb%5D.png")!)?.path, "/y/a [b].png")
        XCTAssertNil(UnderlingLinks.url(fromLink: URL(string: "https://example.com/a")!))
    }

    func testInsertionSpacesItselfAndNoMore() {
        let one = URL(fileURLWithPath: "/a.txt"), two = URL(fileURLWithPath: "/b.txt")
        let a = UnderlingLinks.text(for: one), b = UnderlingLinks.text(for: two)
        // Into a word's end: a space before and after.
        var edit = UnderlingLinks.insertion(of: [one], at: 3, in: "see")
        XCTAssertEqual(edit.replacement, " " + a + " ")
        XCTAssertEqual(edit.caret, 3 + (edit.replacement as NSString).length)
        // After a space, before a space: none.
        edit = UnderlingLinks.insertion(of: [one, two], at: 4, in: "see  it")
        XCTAssertEqual(edit.replacement, a + " " + b)
        // At the start of an empty text: a space after only.
        edit = UnderlingLinks.insertion(of: [one], at: 0, in: "")
        XCTAssertEqual(edit.replacement, a + " ")
    }

    // MARK: The chip in the entry

    func testALinkIsOneChipWithTheFilesName() {
        let text = "see " + link("/tmp/notes.md") + " now"
        let view = entry(text)
        XCTAssertEqual(view.links.count, 1)
        let range = view.links[0].range
        XCTAssertTrue(view.chipRanges.contains(range))
        XCTAssertEqual(view.titledChips.first { $0.range == range }?.title, "notes.md")
        XCTAssertEqual(view.textStorage?.attribute(.underlingLink, at: range.location, effectiveRange: nil) as? URL,
                       URL(fileURLWithPath: "/tmp/notes.md"))
    }

    func testALinkToNothingIsInTheCautionTone() {
        let view = entry(link("/no/such/file-\(UUID().uuidString).txt"))
        let color = view.textStorage?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor
        XCTAssertEqual(color, view.tokens.caution)
        let there = entry(link(NSTemporaryDirectory()))
        XCTAssertEqual(there.textStorage?.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor, there.tokens.atom)
    }

    func testNoOtherChipStandsInsideALink() {
        let text = "!pop &b " + link("/tmp/(a)!pop &b_c~d @e.txt")
        let view = entry(text)
        view.completions = [Named(trigger: "!", name: "pop"), Named(trigger: "&", name: "b")]
        let linkRange = view.links[0].range
        XCTAssertEqual(view.chipRanges, [NSRange(location: 0, length: 4), NSRange(location: 5, length: 2), linkRange])
    }

    func testTheCaretNeverStandsInsideALinkAndDeleteTakesItWhole() {
        let chip = link("/tmp/notes.md")
        let length = (chip as NSString).length
        let view = entry("a " + chip + " b")
        // Moved in from the end, the caret goes to the start; from the start, to the end.
        view.setSelectedRange(NSRange(location: 2 + length, length: 0))
        view.setSelectedRange(NSRange(location: 2 + length - 1, length: 0))
        XCTAssertEqual(view.selectedRange(), NSRange(location: 2, length: 0))
        view.setSelectedRange(NSRange(location: 3, length: 0))
        XCTAssertEqual(view.selectedRange(), NSRange(location: 2 + length, length: 0))
        // Delete after it, and Forward Delete before it, each take it whole.
        view.deleteBackward(nil)
        XCTAssertEqual(view.string, "a  b")
        view.string = "a " + chip + " b"
        view.setSelectedRange(NSRange(location: 2, length: 0))
        view.deleteForward(nil)
        XCTAssertEqual(view.string, "a  b")
    }

    func testADoubleClickSelectsALinkWhole() {
        let chip = link("/tmp/notes.md")
        let view = entry("a " + chip + " b")
        let range = NSRange(location: 2, length: (chip as NSString).length)
        XCTAssertEqual(view.selectionRange(forProposedRange: NSRange(location: 5, length: 0), granularity: .selectByWord), range)
        XCTAssertEqual(view.selectionRange(forProposedRange: NSRange(location: 2, length: 1), granularity: .selectByWord), range)
        // A word beside it is still a word.
        XCTAssertEqual(view.selectionRange(forProposedRange: NSRange(location: 0, length: 0), granularity: .selectByWord),
                       NSRange(location: 0, length: 1))
    }

    func testUndoBringsALinkBackInTheEntrysOwnManager() {
        let chip = link("/tmp/notes.md")
        let host = UndoHost()
        let view = entry("a " + chip)
        view.delegate = host
        view.allowsUndo = true
        XCTAssertTrue(view.undoManager === host.undo)
        XCTAssertTrue(view.responds(to: #selector(UnderlingEntryTextView.undo(_:))))
        view.setSelectedRange(NSRange(location: (view.string as NSString).length, length: 0))
        view.deleteBackward(nil)
        XCTAssertEqual(view.string, "a ")
        let item = NSMenuItem(title: "", action: #selector(UnderlingEntryTextView.undo(_:)), keyEquivalent: "")
        XCTAssertTrue(view.validateMenuItem(item))
        XCTAssertTrue(item.title.hasPrefix("Undo"))
        view.undo(nil)
        XCTAssertEqual(view.string, "a " + chip)
        XCTAssertEqual(view.links.count, 1)
        // An entry that keeps no undo of its own leaves Undo to the window.
        view.allowsUndo = false
        XCTAssertFalse(view.responds(to: #selector(UnderlingEntryTextView.undo(_:))))
    }

    func testALinkIsNeverSplitAcrossTwoRows() {
        // A long path to a short name: the chip shows the name, and its characters, the whole path, never break.
        let path = "/tmp/" + String(repeating: "abcdefghi/", count: 6) + "x.md"
        XCTAssertGreaterThanOrEqual(path.count, 60)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 120, height: 400), styleMask: [],
                              backing: .buffered, defer: true)
        let host = UnderlingEntryView()
        window.contentView = host
        host.frame = NSRect(x: 0, y: 0, width: 120, height: 400)
        let view = host.textView
        view.frame = NSRect(x: 0, y: 0, width: 120, height: 400)
        view.string = "some words here " + link(path) + " and after"
        let manager = try! XCTUnwrap(view.layoutManager)
        manager.ensureLayout(for: view.textContainer!)
        let range = view.links[0].range
        let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        let first = manager.lineFragmentRect(forGlyphAt: glyphs.location, effectiveRange: nil)
        let last = manager.lineFragmentRect(forGlyphAt: NSMaxRange(glyphs) - 1, effectiveRange: nil)
        XCTAssertEqual(first, last)
    }

    func testCopyGivesPathsAndPasteGivesTheLinkBack() {
        let chip = link("/tmp/notes.md")
        let view = entry("read " + chip + " now")
        view.selectAll(nil)
        view.copy(nil)
        XCTAssertEqual(board.string(forType: .string), "read `/tmp/notes.md` now")
        let other = entry("")
        other.paste(nil)
        XCTAssertEqual(other.string, "read " + chip + " now")
        XCTAssertEqual(other.links.count, 1)
        // Copy as Plain Text writes the paths alone.
        view.copyAsPlainText(nil)
        XCTAssertEqual(board.string(forType: .string), "read `/tmp/notes.md` now")
        XCTAssertNil(board.string(forType: UnderlingLinks.pasteboardType))
    }

    func testMakeUppercaseLeavesALinkAsItWas() {
        let chip = link("/tmp/notes.md")
        let view = entry("read " + chip + " now")
        view.selectAll(nil)
        let item = NSMenuItem(title: "", action: UnderlingTextMenu.textAction, keyEquivalent: "")
        item.representedObject = UnderlingTextCommands.Command.makeUppercase.rawValue
        view.performTextCommand(item)
        XCTAssertEqual(view.string, "READ " + chip + " NOW")
    }

    func testDroppedFilesAreLinkedAtTheDropPlace() {
        let view = entry("see  now", NSRange(location: 0, length: 0))
        view.linksFiles = true
        let a = URL(fileURLWithPath: "/tmp/a.md"), b = URL(fileURLWithPath: "/tmp/b c.png")
        XCTAssertTrue(view.drop([a, b], at: 4))
        XCTAssertEqual(view.string, "see " + link("/tmp/a.md") + " " + link("/tmp/b c.png") + " now")
        XCTAssertEqual(view.links.map(\.url), [a, b])
        XCTAssertEqual(view.selectedRange(), NSRange(location: NSMaxRange(view.links[1].range), length: 0), "the caret after them")
        // A host that links no files leaves a drop to the text view.
        let plain = entry("see")
        XCTAssertFalse(plain.drop([a], at: 3))
        XCTAssertEqual(plain.string, "see")
    }

    func testAPastedFileIsLinkedAtTheCaret() {
        let view = entry("see ", NSRange(location: 4, length: 0))
        view.linksFiles = true
        board.clearContents()
        board.writeObjects([URL(fileURLWithPath: "/tmp/notes.md") as NSURL])
        view.paste(nil)
        XCTAssertEqual(view.string, "see " + link("/tmp/notes.md") + " ")
    }

    func testAPastedPictureIsKeptAndLinked() throws {
        let view = entry("", NSRange(location: 0, length: 0))
        view.linksFiles = true
        let image = NSImage(size: NSSize(width: 4, height: 4))
        image.lockFocus()
        NSColor.red.setFill()
        NSRect(x: 0, y: 0, width: 4, height: 4).fill()
        image.unlockFocus()
        let png = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(image.tiffRepresentation))?.representation(using: .png, properties: [:]))
        board.clearContents()
        board.setData(png, forType: .png)
        var kept: Data?
        view.keepPicture = { data in
            kept = data
            return URL(fileURLWithPath: "/tmp/pasted/one.png")
        }
        view.paste(nil)
        XCTAssertEqual(kept, png)
        XCTAssertEqual(view.string, link("/tmp/pasted/one.png") + " ")
    }

    @MainActor private final class UndoHost: NSObject, NSTextViewDelegate {
        let undo = UndoManager()
        func undoManager(for view: NSTextView) -> UndoManager? { undo }
    }

    /// A provider that knows one name on its trigger.
    private final class Named: UnderlingCompletionProvider {
        let trigger: Character
        let name: String
        let sections = ["Names"]
        init(trigger: Character, name: String) {
            self.trigger = trigger
            self.name = name
        }
        func items() -> [UnderlingCompletionItem] { [UnderlingCompletionItem(name: name, detail: "", section: "Names")] }
        func knows(_ name: String) -> Bool { name == self.name }
        func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }
    }
}
