import AppKit
import Underling
import XCTest

final class CompletionTests: XCTestCase {
    /// A list in the shape a motion catalog gives: moves by role, then curves.
    private let catalog: [UnderlingCompletionItem] = [
        ("Enter", ["fade-in", "move-in", "pop", "scale-up", "drop", "rise", "spin-in"]),
        ("Leave", ["fade-out", "move-out", "scale-down", "pop-out", "fall"]),
        ("Emphasis", ["pulse", "shake", "wiggle", "bounce", "flash"]),
        ("Curves", ["linear", "in-quad", "out-quad", "in-out-quad", "in-cubic", "out-cubic", "in-out-cubic", "in-quart",
                    "out-quart", "in-out-quart", "in-expo", "out-expo", "in-out-expo", "back", "bounce", "elastic", "spring",
                    "spring-soft", "spring-stiff"]),
    ].flatMap { section, names in names.map { UnderlingCompletionItem(name: $0, detail: "", section: section) } }

    private func query(_ marked: String) -> String? {
        let caret = (marked as NSString).range(of: "|").location
        let text = (marked as NSString).replacingCharacters(in: NSRange(location: caret, length: 1), with: "")
        return UnderlingCompletion.query(in: text, caret: caret, trigger: "!")?.query
    }

    func testQueryFindsTheTokenAtTheCaret() {
        XCTAssertEqual(query("make it !po|"), "po")
        XCTAssertEqual(query("!po|"), "po")
        XCTAssertEqual(query("then (!po|"), "po")
        XCTAssertEqual(query("make it !|"), "")
        let found = UnderlingCompletion.query(in: "make it !po", caret: 11, trigger: "!")
        XCTAssertEqual(found?.range, NSRange(location: 8, length: 3))
    }

    func testQueryIsNilOffTheToken() {
        XCTAssertNil(query("a!po|"))
        XCTAssertNil(query("make it |!po"))
        XCTAssertNil(query("make it po|"))
        XCTAssertNil(UnderlingCompletion.query(in: "make it !po", selection: NSRange(location: 9, length: 2), trigger: "!"))
        XCTAssertEqual(UnderlingCompletion.query(in: "make it !po", selection: NSRange(location: 11, length: 0), trigger: "!")?.query, "po")
    }

    func testRankPutsPrefixesThenContainingThenLettersInOrder() {
        let names = UnderlingCompletion.rank(catalog, query: "po").map(\.name)
        XCTAssertEqual(names, ["pop", "pop-out", "in-expo", "out-expo", "in-out-expo", "spring-soft"])
    }

    func testRankKeepsSectionOrderAndAnEmptyQueryGivesEverything() {
        XCTAssertEqual(UnderlingCompletion.rank(catalog, query: ""), catalog)
        let bounce = UnderlingCompletion.rank(catalog, query: "bounce")
        XCTAssertEqual(bounce.map(\.section), ["Emphasis", "Curves"])
        XCTAssertEqual(UnderlingCompletion.rank(catalog, query: "zzz"), [])
    }

    func testAcceptReplacesTheTokenAndAddsOneSpace() {
        let pop = UnderlingCompletionItem(name: "pop", detail: "", section: "Enter")
        let text = "make it !po"
        let edit = UnderlingCompletion.accept(pop, replacing: NSRange(location: 8, length: 3), in: text, trigger: "!")
        XCTAssertEqual((text as NSString).replacingCharacters(in: edit.range, with: edit.replacement), "make it !pop ")
        XCTAssertEqual(edit.caret, 13)

        let followed = "make it !po now"
        let again = UnderlingCompletion.accept(pop, replacing: NSRange(location: 8, length: 3), in: followed, trigger: "!")
        XCTAssertEqual((followed as NSString).replacingCharacters(in: again.range, with: again.replacement), "make it !pop now")
        XCTAssertEqual(again.caret, 13)
    }

    func testChipsAreKnownNamesStandingAsTokens() {
        let knows = { (name: String) in name == "pop" || name == "spring" }
        let text = "!pop then (!spring) but not x!pop or !popx, and !pop."
        let chips = UnderlingCompletion.chips(in: text, trigger: "!", knows: knows)
        let words = chips.map { (text as NSString).substring(with: $0) }
        XCTAssertEqual(words, ["!pop", "!spring", "!pop"])
        XCTAssertEqual(chips.first, NSRange(location: 0, length: 4))
    }

    /// A provider of a few names with no pictures.
    private final class Names: UnderlingCompletionProvider {
        let trigger: Character = "!"
        let sections = ["Enter", "Leave"]
        func items() -> [UnderlingCompletionItem] {
            [UnderlingCompletionItem(name: "pop", detail: "", section: "Enter"),
             UnderlingCompletionItem(name: "pop-out", detail: "", section: "Leave")]
        }
        func knows(_ name: String) -> Bool { items().contains { $0.name == name } }
        func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }
    }

    /// A second provider on another trigger, whose names may hold capitals and dots, as a file's name may.
    private final class Members: UnderlingCompletionProvider {
        let trigger: Character = "@"
        let sections = ["This Scene"]
        func items() -> [UnderlingCompletionItem] {
            ["logo", "Lake", "phone.old"].map { UnderlingCompletionItem(name: $0, detail: "picture", section: "This Scene") }
        }
        func knows(_ name: String) -> Bool { items().contains { $0.name == name } }
        func isNameCharacter(_ c: unichar) -> Bool {
            guard let scalar = Unicode.Scalar(c) else { return false }
            return CharacterSet.alphanumerics.contains(scalar) || c == 0x2E
        }
        func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }
    }

    /// A provider's own name characters decide where its token ends, in the query and in the chips.
    func testAProviderSaysWhichCharactersItsNamesHold() {
        let capitals: (unichar) -> Bool = { c in Unicode.Scalar(c).map { CharacterSet.alphanumerics.contains($0) } ?? false || c == 0x2E }
        XCTAssertEqual(UnderlingCompletion.query(in: "put @La", caret: 7, trigger: "@", names: capitals)?.query, "La")
        XCTAssertNil(UnderlingCompletion.query(in: "put @La", caret: 7, trigger: "@"), "a capital is no name character unless the provider says so")
        XCTAssertNil(UnderlingCompletion.query(in: "mail@lo", caret: 7, trigger: "@", names: capitals), "an address is not a token")
        XCTAssertEqual(UnderlingCompletion.chips(in: "see @Lake and @phone.old here", trigger: "@", knows: { ["Lake", "phone.old"].contains($0) }, names: capitals),
                       [NSRange(location: 4, length: 5), NSRange(location: 14, length: 10)])
        XCTAssertEqual(UnderlingCompletion.rank(Members().items(), query: "la").map(\.name), ["Lake"])
    }

    /// Two providers on one entry: each trigger opens its own list, and both providers' names are chips.
    func testTwoProvidersCompleteEachAfterItsOwnTrigger() throws {
        let names = Names(), members = Members()
        let entry = UnderlingEntryView()
        let window = NSWindow(contentRect: NSRect(x: 200, y: 400, width: 300, height: 300), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = entry
        let text = entry.textView
        text.completions = [names, members]
        window.makeFirstResponder(text)
        let ret = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                 windowNumber: window.windowNumber, context: nil, characters: "\r",
                                                 charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36))
        text.insertText("@La", replacementRange: text.selectedRange())
        XCTAssertTrue(text.isCompleting)
        XCTAssertTrue(text.completionHandles(ret))
        XCTAssertEqual(text.string, "@Lake ")
        text.insertText("!po", replacementRange: text.selectedRange())
        XCTAssertTrue(text.isCompleting)
        XCTAssertTrue(text.completionHandles(ret))
        XCTAssertEqual(text.string, "@Lake !pop ")
        XCTAssertEqual(text.textStorage?.attribute(.underlingChip, at: 0, effectiveRange: nil) as? Bool, true)
        XCTAssertEqual(text.textStorage?.attribute(.underlingChip, at: 6, effectiveRange: nil) as? Bool, true)
        // A word neither trigger begins opens nothing.
        text.insertText("#po", replacementRange: text.selectedRange())
        XCTAssertFalse(text.isCompleting)
        window.close()
    }

    /// Typing a trigger and a name in an entry opens the list; Return puts the highlighted name in as a chip and
    /// closes it; Delete after the chip takes it out whole.
    func testTheEntryOpensTheListAndAcceptsANameAsAChip() throws {
        let names = Names()
        let entry = UnderlingEntryView()
        let window = NSWindow(contentRect: NSRect(x: 200, y: 400, width: 300, height: 300), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = entry
        let text = entry.textView
        text.completions = [names]
        window.makeFirstResponder(text)
        text.insertText("make it !po", replacementRange: text.selectedRange())
        XCTAssertTrue(text.isCompleting)

        let ret = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                                 windowNumber: window.windowNumber, context: nil, characters: "\r",
                                                 charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36))
        XCTAssertTrue(text.completionHandles(ret))
        XCTAssertEqual(text.string, "make it !pop ")
        XCTAssertFalse(text.isCompleting)
        XCTAssertEqual(text.textStorage?.attribute(.underlingChip, at: 9, effectiveRange: nil) as? Bool, true)

        text.setSelectedRange(NSRange(location: 12, length: 0))
        text.deleteBackward(nil)
        XCTAssertEqual(text.string, "make it  ")
        window.close()
    }

    func testStateMoveWrapsBothWays() {
        var state = UnderlingCompletionState(items: Array(catalog.prefix(3)))
        state.move(by: -1)
        XCTAssertEqual(state.highlighted, 2)
        state.move(by: 1)
        XCTAssertEqual(state.highlighted, 0)
        state.move(by: 4)
        XCTAssertEqual(state.highlighted, 1)
        var empty = UnderlingCompletionState(items: [])
        empty.move(by: 1)
        XCTAssertEqual(empty.highlighted, 0)
    }
}
