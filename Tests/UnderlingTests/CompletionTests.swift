import AppKit
@testable import Underling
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

    /// A provider that counts what it is asked.
    private final class Counted: UnderlingCompletionProvider {
        let trigger: Character = "#"
        let sections = ["Cast"]
        var listed = 0, chipped = 0
        var onChange: (() -> Void)?
        var names = ["queen", "question", "king"]
        func items() -> [UnderlingCompletionItem] {
            listed += 1
            return names.map { UnderlingCompletionItem(name: $0, detail: "", section: "Cast") }
        }
        func knows(_ name: String) -> Bool { names.contains(name) }
        func chipRanges(in text: String) -> [NSRange]? {
            chipped += 1
            return UnderlingCompletion.chips(in: text, trigger: trigger, knows: knows)
        }
        func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }
    }

    /// A keystroke changes the text and moves the caret, and the entry asks the provider for its list once for the
    /// token it leaves, and for its chips once; a name the provider learns later is drawn as a chip when it says so.
    func testTheEntryAsksAProviderOncePerKeystroke() {
        let counted = Counted()
        let entry = UnderlingEntryView()
        let window = NSWindow(contentRect: NSRect(x: 200, y: 400, width: 300, height: 300), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = entry
        let text = entry.textView
        text.completions = [counted]
        window.makeFirstResponder(text)
        text.insertText("fix #king and #", replacementRange: text.selectedRange())
        counted.listed = 0
        counted.chipped = 0
        for key in "que" { text.insertText(String(key), replacementRange: text.selectedRange()) }
        XCTAssertTrue(text.isCompleting)
        XCTAssertEqual(counted.listed, 3, "one list a keystroke")
        XCTAssertEqual(counted.chipped, 3, "one look for chips a keystroke")
        text.setSelectedRange(text.selectedRange())
        XCTAssertEqual(counted.listed, 3, "the caret standing where it stood asks nothing")

        text.insertText(" #queenie", replacementRange: text.selectedRange())
        XCTAssertNil(text.textStorage?.attribute(.underlingChip, at: (text.string as NSString).length - 1, effectiveRange: nil))
        counted.names.append("queenie")
        counted.onChange?()
        XCTAssertEqual(text.textStorage?.attribute(.underlingChip, at: (text.string as NSString).length - 1, effectiveRange: nil) as? Bool, true)
        window.close()
    }

    /// Styles given where they already stand edit nothing, so the text is not laid out again for them; a run that
    /// differs is the one changed.
    func testGivingStylesChangesOnlyTheRunsThatDiffer() {
        let storage = NSTextStorage(string: "plain and **bold**")
        let font = NSFont.systemFont(ofSize: 13)
        UnderlingEntryStyler.apply(UnderlingEntryGrammar.style(storage.string), to: storage, font: font)
        var edits: [NSRange] = []
        let observer = NotificationCenter.default.addObserver(forName: NSTextStorage.didProcessEditingNotification, object: storage, queue: nil) { _ in
            edits.append(storage.editedRange)
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        let same = NSTextStorage(string: storage.string)
        UnderlingEntryStyler.apply(UnderlingEntryGrammar.style(storage.string), to: same, font: font)
        UnderlingEntryStyler.give(same, to: storage)
        XCTAssertEqual(edits, [], "nothing differs, nothing is edited")
        same.addAttribute(.foregroundColor, value: NSColor.red, range: NSRange(location: 0, length: 5))
        UnderlingEntryStyler.give(same, to: storage)
        XCTAssertEqual(edits, [NSRange(location: 0, length: 5)])
        XCTAssertEqual(storage.attribute(.foregroundColor, at: 2, effectiveRange: nil) as? NSColor, .red)
    }

    /// A provider whose names are written one way and read another, as a font's are.
    private final class Faces: UnderlingCompletionProvider {
        let trigger: Character = "&"
        let sections = ["Faces"]
        let titles = ["SnellRoundhand-Bold": "Snell Roundhand Bold", "Menlo-Regular": "Menlo Regular"]
        var titlesOff = false
        func items() -> [UnderlingCompletionItem] {
            titles.keys.sorted().map { UnderlingCompletionItem(name: $0, detail: "", section: "Faces", title: titles[$0]) }
        }
        func knows(_ name: String) -> Bool { titles[name] != nil }
        func isNameCharacter(_ c: unichar) -> Bool { Unicode.Scalar(c).map { CharacterSet.alphanumerics.contains($0) } ?? false || c == 0x2D }
        func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }
        func title(of name: String) -> String? { titlesOff ? nil : titles[name] }
    }

    /// A provider that says where its chips stand, one of them a quoted stretch with spaces in it.
    private final class Quoting: UnderlingCompletionProvider {
        let trigger: Character = "#"
        let sections = ["Script"]
        func items() -> [UnderlingCompletionItem] { [UnderlingCompletionItem(name: "script", detail: "", section: "Script")] }
        func knows(_ name: String) -> Bool { name == "script" }
        func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }
        func chipRanges(in text: String) -> [NSRange]? {
            let range = (text as NSString).range(of: "#script:a few words#")
            return range.location == NSNotFound ? [] : [range]
        }
    }

    private final class Marked: UnderlingCompletionProvider {
        let trigger: Character = "#"
        let sections = ["Things"]
        func items() -> [UnderlingCompletionItem] { ["here", "gone", "plain"].map { UnderlingCompletionItem(name: $0, detail: "", section: "Things") } }
        func knows(_ name: String) -> Bool { items().contains { $0.name == name } }
        func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }
        func caution(of name: String) -> Bool { name == "gone" }
        func tip(of name: String) -> String? { name == "plain" ? nil : "the \(name) one" }
    }

    /// A chip the provider says is gone is in the caution tone, and a chip with a tip keeps it for its tooltip; a
    /// provider that says neither draws its chips as before.
    func testAProviderMarksAChipGoneAndGivesItATip() {
        let entry = UnderlingEntryView()
        let text = entry.textView
        text.completions = [Marked()]
        text.insertText("#here and #gone and #plain", replacementRange: text.selectedRange())
        let color = { (at: Int) in text.textStorage?.attribute(.foregroundColor, at: at, effectiveRange: nil) as? NSColor }
        XCTAssertEqual(color(1), text.tokens.atom)
        XCTAssertEqual(color(11), text.tokens.caution)
        XCTAssertEqual(color(21), text.tokens.atom)
        XCTAssertEqual(text.tippedChips.map(\.tip), ["the here one", "the gone one"])
        XCTAssertEqual(text.tippedChips.map(\.range), [NSRange(location: 0, length: 5), NSRange(location: 10, length: 5)])
        text.completions = [Names()]
        text.string = "!pop"
        XCTAssertTrue(text.tippedChips.isEmpty)
        XCTAssertEqual(color(1), text.tokens.atom)
    }

    /// A provider's own chip ranges stand in place of the usual ones, so a chip may hold spaces.
    func testAProvidersChipRangesAreDrawnAsChipsSpacesAndAll() {
        let entry = UnderlingEntryView()
        let text = entry.textView
        text.completions = [Quoting()]
        text.insertText("look at #script:a few words# and #script", replacementRange: text.selectedRange())
        let storage = text.textStorage
        for at in [8, 20, 27] { XCTAssertEqual(storage?.attribute(.underlingChip, at: at, effectiveRange: nil) as? Bool, true, "at \(at)") }
        XCTAssertNil(storage?.attribute(.underlingChip, at: 29, effectiveRange: nil))
        XCTAssertNil(storage?.attribute(.underlingChip, at: 34, effectiveRange: nil), "the usual chips are not drawn where the provider says where its chips are")
    }

    func testAnItemWithATitleIsShownAndFoundByIt() {
        let items = Faces().items()
        XCTAssertEqual(items.map(\.shown), ["Menlo Regular", "Snell Roundhand Bold"])
        XCTAssertEqual(UnderlingCompletionItem(name: "pop", detail: "", section: "Enter").shown, "pop")
        XCTAssertEqual(UnderlingCompletion.rank(items, query: "snellround").map(\.name), ["SnellRoundhand-Bold"])
        XCTAssertEqual(UnderlingCompletion.rank(items, query: "roundhandb").map(\.name), ["SnellRoundhand-Bold"], "the title is read without its spaces")
        XCTAssertEqual(UnderlingCompletion.rank(items, query: "hand-b").map(\.name), ["SnellRoundhand-Bold"])
    }

    /// A chip whose provider gives it a title keeps the name as its text, stands as wide as the title's words, and
    /// is stepped over whole, since the name's own characters are not drawn.
    func testAChipWithATitleShowsTheTitleAndIsSteppedOverWhole() throws {
        let faces = Faces()
        let entry = UnderlingEntryView()
        let window = NSWindow(contentRect: NSRect(x: 200, y: 400, width: 500, height: 300), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = entry
        let text = entry.textView
        text.completions = [faces]
        window.makeFirstResponder(text)
        text.insertText("set it in &SnellRoundhand-Bold now", replacementRange: text.selectedRange())
        XCTAssertEqual(text.string, "set it in &SnellRoundhand-Bold now")
        let chip = NSRange(location: 10, length: 20)
        XCTAssertEqual(text.textStorage?.attribute(.underlingChipTitle, at: 10, effectiveRange: nil) as? String, "&Snell Roundhand Bold")
        XCTAssertNil(text.textStorage?.attribute(.underlingChipTitle, at: 9, effectiveRange: nil))

        let manager = try XCTUnwrap(text.layoutManager), container = try XCTUnwrap(text.textContainer)
        let font = try XCTUnwrap(text.textStorage?.attribute(.font, at: 10, effectiveRange: nil) as? NSFont)
        let box = manager.boundingRect(forGlyphRange: manager.glyphRange(forCharacterRange: chip, actualCharacterRange: nil), in: container)
        let title = ("&Snell Roundhand Bold" as NSString).size(withAttributes: [.font: font]).width
        XCTAssertEqual(box.width, title, accuracy: 4)

        // Left from the chip's end lands before it; right from there lands after it; a press inside goes to the nearer end.
        text.setSelectedRange(NSRange(location: 30, length: 0))
        text.setSelectedRange(NSRange(location: 29, length: 0))
        XCTAssertEqual(text.selectedRange(), NSRange(location: 10, length: 0))
        text.setSelectedRange(NSRange(location: 11, length: 0))
        XCTAssertEqual(text.selectedRange(), NSRange(location: 30, length: 0))
        text.setSelectedRange(NSRange(location: 0, length: 0))
        text.setSelectedRange(NSRange(location: 14, length: 0))
        XCTAssertEqual(text.selectedRange(), NSRange(location: 10, length: 0))
        text.setSelectedRange(NSRange(location: 4, length: 12))
        XCTAssertEqual(text.selectedRange(), NSRange(location: 4, length: 26), "a selection takes the chip whole")

        // A name with no title is a chip as before, its own characters drawn.
        faces.titlesOff = true
        text.string = "&Menlo-Regular"
        XCTAssertNil(text.textStorage?.attribute(.underlingChipTitle, at: 0, effectiveRange: nil))
        XCTAssertEqual(text.textStorage?.attribute(.underlingChip, at: 0, effectiveRange: nil) as? Bool, true)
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

    // MARK: A provider's own token, ranking and acceptance

    /// A provider of paths: its token any run of characters but whitespace after `@`, its ranking its own, and Tab on
    /// a folder going into it with the list kept open.
    private final class Paths: UnderlingCompletionProvider {
        let trigger: Character = "@"
        let sections = ["Files"]
        var onChange: (() -> Void)?
        let all = ["dir", "dir/file.txt", "zeta.md"]
        func items() -> [UnderlingCompletionItem] { all.map { UnderlingCompletionItem(name: $0, detail: "", section: "Files") } }
        func knows(_ name: String) -> Bool { false }
        func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }
        func token(in text: String, caret: Int) -> (range: NSRange, query: String)? {
            let string = text as NSString
            var start = caret
            while start > 0, let s = Unicode.Scalar(string.character(at: start - 1)),
                  !CharacterSet.whitespacesAndNewlines.contains(s), s != "@" { start -= 1 }
            guard start > 0, string.character(at: start - 1) == 0x40, UnderlingCompletion.opens(string, before: start - 1) else { return nil }
            return (NSRange(location: start - 1, length: caret - start + 1), string.substring(with: NSRange(location: start, length: caret - start)))
        }
        /// Its own order: last first, so the list is plainly its.
        func ranked(for query: String) -> [UnderlingCompletionItem]? {
            items().filter { $0.name.hasPrefix(query) }.reversed()
        }
        func acceptance(of item: UnderlingCompletionItem, replacing range: NSRange, in text: String,
                        descending: Bool) -> UnderlingCompletionAcceptance? {
            if descending, item.name == "dir" {
                return .init(edit: .init(range: range, replacement: "@dir/", caret: range.location + 5), keepsOpen: true)
            }
            let words = "<" + item.name + "> "
            return .init(edit: .init(range: range, replacement: words, caret: range.location + (words as NSString).length))
        }
    }

    private func key(_ code: UInt16, _ characters: String, in window: NSWindow) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                       windowNumber: window.windowNumber, context: nil, characters: characters,
                                       charactersIgnoringModifiers: characters, isARepeat: false, keyCode: code))
    }

    private func entryInWindow(_ providers: [UnderlingCompletionProvider]) -> (UnderlingEntryTextView, NSWindow) {
        let entry = UnderlingEntryView()
        let window = NSWindow(contentRect: NSRect(x: 200, y: 400, width: 300, height: 300), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = entry
        entry.textView.completions = providers
        window.makeFirstResponder(entry.textView)
        return (entry.textView, window)
    }

    func testAProvidersOwnTokenTakesAnyCharactersButWhitespace() {
        let paths = Paths()
        let (text, window) = entryInWindow([paths])
        text.insertText("see @a/b.txt", replacementRange: text.selectedRange())
        let found = text.tokenAtCaret()
        XCTAssertTrue(found?.provider === paths)
        XCTAssertEqual(found?.range, NSRange(location: 4, length: 8))
        XCTAssertEqual(found?.query, "a/b.txt")
        window.close()
    }

    func testAProvidersOwnRankingIsTheList() {
        let (text, window) = entryInWindow([Paths()])
        text.insertText("@d", replacementRange: text.selectedRange())
        XCTAssertTrue(text.isCompleting)
        XCTAssertEqual(text.completionItems.map(\.name), ["dir/file.txt", "dir"])
        window.close()
    }

    func testTabMayGoIntoAFolderAndKeepTheListOpen() throws {
        let (text, window) = entryInWindow([Paths()])
        text.insertText("@dir", replacementRange: text.selectedRange())
        // Highlight `dir`, the second of the provider's own order.
        XCTAssertEqual(text.completionItems.map(\.name), ["dir/file.txt", "dir"])
        XCTAssertTrue(text.completionHandles(try key(125, "\u{F701}", in: window)))
        XCTAssertTrue(text.completionHandles(try key(48, "\t", in: window)))
        XCTAssertEqual(text.string, "@dir/")
        XCTAssertTrue(text.isCompleting)
        XCTAssertEqual(text.completionItems.map(\.name), ["dir/file.txt"])
        XCTAssertTrue(text.completionHandles(try key(36, "\r", in: window)))
        XCTAssertEqual(text.string, "<dir/file.txt> ")
        XCTAssertFalse(text.isCompleting)
        window.close()
    }

    func testReturnTakesAFolderWhereTabWouldGoIntoIt() throws {
        let (text, window) = entryInWindow([Paths()])
        text.insertText("@dir", replacementRange: text.selectedRange())
        XCTAssertTrue(text.completionHandles(try key(125, "\u{F701}", in: window)))
        XCTAssertTrue(text.completionHandles(try key(36, "\r", in: window)))
        XCTAssertEqual(text.string, "<dir> ")
        XCTAssertFalse(text.isCompleting)
        window.close()
    }

    func testTheUsualAcceptanceTakesANameOnTabAsOnReturn() throws {
        let (text, window) = entryInWindow([Names()])
        text.insertText("!po", replacementRange: text.selectedRange())
        XCTAssertTrue(text.completionHandles(try key(48, "\t", in: window)))
        XCTAssertEqual(text.string, "!pop ")
        XCTAssertFalse(text.isCompleting)
        window.close()
    }

    func testAProvidersChangeUpdatesTheList() {
        let paths = Paths()
        let (text, window) = entryInWindow([paths])
        text.insertText("@z", replacementRange: text.selectedRange())
        XCTAssertEqual(text.completionItems.map(\.name), ["zeta.md"])
        XCTAssertNotNil(paths.onChange)
        text.closeCompletion()
        XCTAssertFalse(text.isCompleting)
        paths.onChange?()
        XCTAssertTrue(text.isCompleting)
        window.close()
    }

    func testMarkedLettersAreSemibold() {
        let font = NSFont.systemFont(ofSize: 13)
        let words = UnderlingCompletionListView.marked("lamp.png", [NSRange(location: 0, length: 4)],
                                                       [.font: font, .foregroundColor: NSColor.textColor], color: .red)
        XCTAssertEqual(words.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor, .red)
        XCTAssertEqual(words.attribute(.foregroundColor, at: 5, effectiveRange: nil) as? NSColor, .textColor)
        let bold = words.attribute(.font, at: 0, effectiveRange: nil) as? NSFont
        XCTAssertNotEqual(bold, font)
        XCTAssertEqual(words.attribute(.font, at: 5, effectiveRange: nil) as? NSFont, font)
    }
}
