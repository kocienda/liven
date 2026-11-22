import Underling
import XCTest

final class EntryEditingTests: XCTestCase {
    /// The text after an edit is made, with a `|` where the caret then stands.
    private func after(_ text: String, _ edit: UnderlingEntryEditing.Edit?) -> String? {
        guard let edit else { return nil }
        let changed = (text as NSString).replacingCharacters(in: edit.range, with: edit.replacement) as NSString
        return changed.replacingCharacters(in: NSRange(location: edit.caret, length: 0), with: "|")
    }

    private func returned(_ text: String) -> String? {
        let caret = (text as NSString).range(of: "|").location
        let plain = (text as NSString).replacingCharacters(in: NSRange(location: caret, length: 1), with: "")
        return after(plain, UnderlingEntryEditing.returned(in: plain, caret: caret))
    }

    private func tabbed(_ text: String, out: Bool = false) -> String? {
        let caret = (text as NSString).range(of: "|").location
        let plain = (text as NSString).replacingCharacters(in: NSRange(location: caret, length: 1), with: "")
        return after(plain, UnderlingEntryEditing.tabbed(in: plain, caret: caret, out: out))
    }

    func testReturnOnAnItemStartsTheNextAtTheSameIndent() {
        XCTAssertEqual(returned("- one|"), "- one\n- |")
        XCTAssertEqual(returned("* one|"), "* one\n* |")
        XCTAssertEqual(returned("  + one|"), "  + one\n  + |")
        XCTAssertEqual(returned("-   wide|"), "-   wide\n-   |")
    }

    func testReturnOnANumberedItemTakesTheNextNumber() {
        XCTAssertEqual(returned("1. one|"), "1. one\n2. |")
        XCTAssertEqual(returned("9) nine|"), "9) nine\n10) |")
    }

    func testReturnOnATaskStartsAnUntickedOne() {
        XCTAssertEqual(returned("- [x] done|"), "- [x] done\n- [ ] |")
    }

    func testReturnInsideAnItemCarriesTheRestToTheNext() {
        XCTAssertEqual(returned("- one| two"), "- one\n- | two")
    }

    func testReturnOnAnEmptyItemEndsTheList() {
        XCTAssertEqual(returned("- one\n- |"), "- one\n|")
        XCTAssertEqual(returned("- one\n-|"), "- one\n|")
        XCTAssertEqual(returned("1. one\n2. |\nafter"), "1. one\n|\nafter")
    }

    func testReturnInAQuoteCarriesItsMarker() {
        XCTAssertEqual(returned("> said|"), "> said\n> |")
        XCTAssertEqual(returned("> - item|"), "> - item\n> - |")
        XCTAssertEqual(returned("> said\n> |"), "> said\n|")
    }

    func testReturnElsewhereIsTheTextViewsOwn() {
        XCTAssertNil(returned("plain|"))
        XCTAssertNil(returned("-not a list|"))
        XCTAssertNil(returned("|- one"))
        XCTAssertNil(returned("```\n- one|"))
        XCTAssertEqual(returned("```\ncode\n```\n- one|"), "```\ncode\n```\n- one\n- |")
    }

    func testTabNestsAnItemUnderTheOneAboveAndShiftTabBringsItOut() {
        XCTAssertEqual(tabbed("- one\n- tw|o"), "- one\n  - tw|o")
        XCTAssertEqual(tabbed("1. one\n2. |"), "1. one\n   2. |")
        XCTAssertEqual(tabbed("- one\n  - tw|o", out: true), "- one\n- tw|o")
        XCTAssertEqual(tabbed("- tw|o", out: true), "- tw|o")
        XCTAssertEqual(tabbed("> - one\n> - tw|o"), "> - one\n>   - tw|o")
        XCTAssertNil(tabbed("plain|"))
    }
}
