import AppKit
@testable import Underling
import XCTest

final class MentionsTests: XCTestCase {
    /// A mention goes in as a token: a space before it unless it opens the text or follows a space, a space after it
    /// unless one follows, and the caret after what went in.
    func testAMentionIsSpacedAsAToken() {
        func put(_ text: String, at location: Int) -> String {
            let edit = UnderlingMentions.insertion(of: "#open", at: location, in: text)
            return (text as NSString).replacingCharacters(in: edit.range, with: edit.replacement)
        }
        XCTAssertEqual(put("", at: 0), "#open ")
        XCTAssertEqual(put("see", at: 3), "see #open ")
        XCTAssertEqual(put("now", at: 0), "#open now")
        XCTAssertEqual(put("see now", at: 3), "see #open now")
        XCTAssertEqual(put("see  now", at: 4), "see #open now")
        XCTAssertEqual(put("a\nb", at: 2), "a\n#open b")
        let edit = UnderlingMentions.insertion(of: "#open", at: 3, in: "see")
        XCTAssertEqual(edit.caret, 3 + (" #open " as NSString).length)
    }

    /// The pasteboard item holds the mention under the mention type and nothing else, so no text view takes it for
    /// words.
    func testTheItemCarriesTheMentionTypeAlone() {
        let item = UnderlingMentions.item(for: "#open")
        XCTAssertEqual(item.types, [UnderlingMentions.pasteboardType])
        XCTAssertEqual(item.string(forType: UnderlingMentions.pasteboardType), "#open")
    }

    private final class UndoHost: NSObject, NSTextViewDelegate {
        let undo = UndoManager()
        func undoManager(for view: NSTextView) -> UndoManager? { undo }
    }

    /// A provider that knows `#open`.
    private final class Shots: UnderlingCompletionProvider {
        let trigger: Character = "#"
        let sections = ["Shots"]
        func items() -> [UnderlingCompletionItem] { [UnderlingCompletionItem(name: "open", detail: "", section: "Shots")] }
        func knows(_ name: String) -> Bool { name == "open" }
        func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }
    }

    /// A provider that knows `#open`, shows `#gone` as gone with a tip, and titles `#t` as `#Title`.
    private final class Marked: UnderlingCompletionProvider {
        let trigger: Character = "#"
        let sections = ["Shots"]
        func items() -> [UnderlingCompletionItem] { ["open", "gone", "t"].map { UnderlingCompletionItem(name: $0, detail: "", section: "Shots") } }
        func knows(_ name: String) -> Bool { ["open", "gone", "t"].contains(name) }
        func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }
        func caution(of name: String) -> Bool { name == "gone" }
        func tip(of name: String) -> String? { name == "gone" ? "no longer there" : nil }
        func title(of name: String) -> String? { name == "t" ? "Title" : nil }
    }

    /// The chips a text holds are its providers', each with what it shows, whether it is gone and its tip, as the
    /// entry draws them; a linked file, whose name holds the trigger, is none of them.
    func testChipsAreTheProvidersAsTheEntryDrawsThem() {
        let link = UnderlingLinks.text(for: URL(fileURLWithPath: "/tmp/#open"))
        let text = "#open, #gone and #t, " + link
        let chips = UnderlingMentions.chips(in: text, providers: [Marked()])
        XCTAssertEqual(chips, [
            UnderlingMentions.Chip(range: NSRange(location: 0, length: 5), title: "#open"),
            UnderlingMentions.Chip(range: NSRange(location: 7, length: 5), title: "#gone", gone: true, tip: "no longer there"),
            UnderlingMentions.Chip(range: NSRange(location: 17, length: 2), title: "#Title", titled: true),
        ])
        let entry = UnderlingEntryView().textView
        entry.completions = [Marked()]
        entry.string = text
        // The entry's chips are these and then its linked file's.
        let linked = entry.links.map(\.range)
        XCTAssertEqual(linked.count, 1)
        XCTAssertEqual(entry.chipRanges.filter { !linked.contains($0) }, chips.map(\.range), "the entry draws the same chips")
        XCTAssertEqual(entry.titledChips.filter { !linked.contains($0.range) }.map(\.title), ["#Title"])
    }

    /// A dropped mention goes in spaced where it lands, never inside a chip, draws as a chip where a provider knows
    /// it, and one undo takes it out.
    func testADroppedMentionIsAChipAndOneUndo() {
        let view = UnderlingEntryView().textView
        let host = UndoHost()
        view.delegate = host
        view.allowsUndo = true
        view.completions = [Shots()]
        view.string = "see now"
        XCTAssertTrue(view.dropMention("#open", at: 3))
        XCTAssertEqual(view.string, "see #open now")
        XCTAssertTrue(view.chipRanges.contains(NSRange(location: 4, length: 5)), "the mention is a chip")
        XCTAssertEqual(view.selectedRange(), NSRange(location: 9, length: 0), "the caret after it, before the space that was there")
        XCTAssertEqual(host.undo.undoActionName, "Drop")
        view.undo(nil)
        XCTAssertEqual(view.string, "see now")
        // A place inside a linked file's chip lands at its edge.
        let link = UnderlingLinks.text(for: URL(fileURLWithPath: "/tmp/notes.md"))
        view.string = "a " + link
        XCTAssertTrue(view.dropMention("#open", at: 2 + (link as NSString).length - 1))
        XCTAssertEqual(view.string, "a " + link + " #open ")
        // A read-only entry takes nothing.
        view.isEditable = false
        XCTAssertFalse(view.dropMention("#open", at: 0))
    }

    /// Insert Mention puts it in at the caret under its own name.
    func testInsertMentionGoesInAtTheCaret() {
        let entry = UnderlingEntryView()
        let host = UndoHost()
        entry.textView.delegate = host
        entry.textView.allowsUndo = true
        entry.textView.string = "put  here"
        entry.textView.setSelectedRange(NSRange(location: 4, length: 0))
        entry.insertMention("#open")
        XCTAssertEqual(entry.textView.string, "put #open here")
        XCTAssertEqual(host.undo.undoActionName, "Insert Mention")
    }
}
