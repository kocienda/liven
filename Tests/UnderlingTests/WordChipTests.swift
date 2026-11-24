import AppKit
@testable import Underling
import XCTest

final class WordChipTests: XCTestCase {
    private func narration(_ words: [Narration.Word], duration: Double = 10) -> Narration {
        Narration(source: "take.wav", duration: duration, locale: "en-US", words: words)
    }

    // MARK: The edits

    func testCorrectingAWordConfirmsItAndAnEmptyOneIsTakenOut() throws {
        let n = narration([.init("every", 0, 0.4, heard: true), .init("scene", 0.5, 0.9)])
        let corrected = try XCTUnwrap(n.applying(.text(0, " Every ")))
        XCTAssertEqual(corrected.words[0], .init("Every", 0, 0.4))
        XCTAssertEqual(n.applying(.text(1, "")), narration([.init("every", 0, 0.4, heard: true)]))
        XCTAssertNil(n.applying(.text(1, "scene")), "the same text changes nothing")
        XCTAssertEqual(n.applying(.text(0, "every"))?.words[0].heard, false, "the same text on a heard word confirms it")
        XCTAssertNil(n.applying(.text(5, "x")))
        XCTAssertEqual(NarrationEdit.text(0, "  ").name, "Delete Word")
        XCTAssertEqual(NarrationEdit.text(0, "a").name, "Correct Word")
    }

    func testOnlyAHeardWordIsConfirmedAndTheFileSaysSoNoMore() throws {
        let n = narration([.init("every", 0, 0.4, heard: true), .init("scene", 0.5, 0.9)])
        XCTAssertNil(n.applying(.confirm(1)))
        let confirmed = try XCTUnwrap(n.applying(.confirm(0)))
        XCTAssertFalse(String(decoding: try confirmed.encoded(), as: UTF8.self).contains("heard"))
    }

    func testRemovingAWordLeavesItsNeighborsTimesAndSelectsTheNext() {
        let n = narration([.init("a", 0, 1), .init("b", 1, 2), .init("c", 2, 3)])
        XCTAssertEqual(n.applying(.remove(1))?.words, [.init("a", 0, 1), .init("c", 2, 3)])
        XCTAssertEqual(NarrationEdit.focusAfterRemoving(1, count: 3), 1)
        XCTAssertEqual(NarrationEdit.focusAfterRemoving(2, count: 3), 1, "the last word gives the keyboard to the one before")
        XCTAssertNil(NarrationEdit.focusAfterRemoving(0, count: 1))
    }

    func testAWordPutInTakesThePauseOrHalfTheWordBeforeAndMovesNoOtherWord() {
        let paused = narration([.init("a", 0, 1), .init("c", 1.5, 2)])
        XCTAssertEqual(paused.applying(.insert(1, "b"))?.words, [.init("a", 0, 1), .init("b", 1, 1.5), .init("c", 1.5, 2)])
        let abutting = narration([.init("a", 0, 1), .init("c", 1, 2)])
        XCTAssertEqual(abutting.applying(.insert(1, "b"))?.words, [.init("a", 0, 0.5), .init("b", 0.5, 1), .init("c", 1, 2)])
        XCTAssertEqual(narration([.init("a", 1, 2)]).applying(.insert(0, "z"))?.words.first, .init("z", 0.5, 1))
        XCTAssertEqual(narration([.init("a", 0, 1)], duration: 3).applying(.insert(1, "z"))?.words.last, .init("z", 1, 1.5))
        XCTAssertEqual(narration([.init("a", 0, 1)], duration: 1).applying(.insert(1, "z"))?.words, [.init("a", 0, 0.5), .init("z", 0.5, 1)])
        XCTAssertEqual(narration([.init("a", 0, 1)]).applying(.insert(0, "z"))?.words, [.init("z", 0, 0.5), .init("a", 0.5, 1)])
        XCTAssertNil(paused.applying(.insert(1, " ")), "a word put in and left empty was never there")
    }

    // MARK: The flow

    func testChipsWrapLikeTextAndAGapIsWhereAWordGoes() {
        let laid = UnderlingWordFlow.layout([CGSize(width: 40, height: 20), CGSize(width: 40, height: 20), CGSize(width: 40, height: 20)], width: 100)
        XCTAssertEqual(laid.frames.map(\.origin), [CGPoint(x: 0, y: 0), CGPoint(x: 48, y: 0), CGPoint(x: 0, y: 28)])
        XCTAssertEqual(laid.height, 48)
        XCTAssertEqual(UnderlingWordFlow.gap(at: CGPoint(x: 44, y: 10), in: laid.frames)?.index, 1)
        XCTAssertEqual(UnderlingWordFlow.gap(at: CGPoint(x: 92, y: 10), in: laid.frames)?.index, 2)
        XCTAssertNil(UnderlingWordFlow.gap(at: CGPoint(x: 10, y: 10), in: laid.frames), "on a chip")
        XCTAssertNil(UnderlingWordFlow.gap(at: CGPoint(x: 90, y: 38), in: laid.frames), "far past the row's last chip")
    }

    // MARK: The view

    private var edits: [NarrationEdit] = []

    /// A chips view in a window whose host keeps each edit by applying it and showing the words again.
    private func host(_ start: Narration) -> (UnderlingWordChipsView, NSWindow, () -> Narration) {
        var words = start
        let view = UnderlingWordChipsView(tokens: .standard)
        let window = NSWindow(contentRect: NSRect(x: 200, y: 400, width: 400, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
        view.frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        view.translatesAutoresizingMaskIntoConstraints = true
        window.contentView?.addSubview(view)
        let chips = { (n: Narration) in n.words.map { UnderlingWordChip($0.text, heard: $0.heard) } }
        view.onEdit = { [unowned self, unowned view] edit in
            self.edits.append(edit)
            guard let next = words.applying(edit) else { return false }
            words = next
            view.show(chips(next))
            return true
        }
        view.show(chips(start))
        return (view, window, { words })
    }

    private func type(_ text: String, in view: UnderlingWordChipsView, cell k: Int) throws -> NSTextView {
        view.beginEditing(k)
        let editor = try XCTUnwrap(view.cells[k].field.currentEditor() as? NSTextView)
        editor.string = text
        return editor
    }

    private func press(_ selector: Selector, in view: UnderlingWordChipsView, cell k: Int, _ editor: NSTextView) {
        _ = view.control(view.cells[k].field, textView: editor, doCommandBy: selector)
    }

    func testReturnKeepsAnEditAndLetsGoOfTheKeyboard() throws {
        let (view, window, words) = host(narration([.init("every", 0, 0.4), .init("scen", 0.5, 0.9)]))
        let editor = try type("scene", in: view, cell: 1)
        press(#selector(NSResponder.insertNewline(_:)), in: view, cell: 1, editor)
        XCTAssertEqual(edits, [.text(1, "scene")])
        XCTAssertEqual(words().words.map(\.text), ["every", "scene"])
        XCTAssertEqual(view.cellTexts, ["every", "scene"])
        XCTAssertFalse(window.firstResponder is NSText, "nothing holds the keyboard")
    }

    func testEscapeKeepsTheEditTooAndAnEmptiedChipIsTakenOut() throws {
        let (view, _, words) = host(narration([.init("every", 0, 0.4), .init("scene", 0.5, 0.9)]))
        let editor = try type("", in: view, cell: 0)
        press(#selector(NSResponder.cancelOperation(_:)), in: view, cell: 0, editor)
        XCTAssertEqual(edits, [.remove(0)])
        XCTAssertEqual(words().words.map(\.text), ["scene"])
    }

    func testReturnOnAHeardWordConfirmsItAndEscapeDoesNot() throws {
        let (view, _, words) = host(narration([.init("every", 0, 0.4, heard: true), .init("scene", 0.5, 0.9, heard: true)]))
        view.beginEditing(1)
        press(#selector(NSResponder.cancelOperation(_:)), in: view, cell: 1, try XCTUnwrap(view.cells[1].field.currentEditor() as? NSTextView))
        XCTAssertEqual(edits, [])
        view.beginEditing(0)
        press(#selector(NSResponder.insertNewline(_:)), in: view, cell: 0, try XCTUnwrap(view.cells[0].field.currentEditor() as? NSTextView))
        XCTAssertEqual(edits, [.confirm(0)])
        XCTAssertEqual(words().words.map(\.heard), [false, true])
    }

    func testDeleteOnTheWholeWordTakesItOutAndSelectsTheNext() throws {
        let (view, window, words) = host(narration([.init("a", 0, 1), .init("b", 1, 2), .init("c", 2, 3)]))
        view.beginEditing(1)
        let editor = try XCTUnwrap(view.cells[1].field.currentEditor() as? NSTextView)
        editor.selectAll(nil)
        press(#selector(NSResponder.deleteBackward(_:)), in: view, cell: 1, editor)
        XCTAssertEqual(edits, [.remove(1)])
        XCTAssertEqual(words().words.map(\.text), ["a", "c"])
        let next = try XCTUnwrap(view.cells[1].field.currentEditor() as? NSTextView, "the next word has the keyboard")
        XCTAssertTrue(window.firstResponder === next)
        XCTAssertEqual(next.selectedRange(), NSRange(location: 0, length: 1), "selected whole")
        // Delete with only part of a word selected deletes letters, as text does.
        next.setSelectedRange(NSRange(location: 1, length: 0))
        XCTAssertFalse(view.control(view.cells[1].field, textView: next, doCommandBy: #selector(NSResponder.deleteBackward(_:))))
    }

    func testAClickInAGapPutsInAChipThatBecomesAWordOnlyOnceItHasText() throws {
        let (view, _, words) = host(narration([.init("a", 0, 1), .init("c", 1.5, 2)]))
        view.insertChip(at: 1)
        XCTAssertEqual(view.cellTexts, ["a", "", "c"])
        XCTAssertEqual(view.pending, 1)
        let left = try XCTUnwrap(view.cells[1].field.currentEditor() as? NSTextView)
        press(#selector(NSResponder.insertNewline(_:)), in: view, cell: 1, left)
        XCTAssertEqual(edits, [], "an empty chip let go is never a word")
        XCTAssertEqual(view.cellTexts, ["a", "c"])

        view.insertChip(at: 1)
        let editor = try XCTUnwrap(view.cells[1].field.currentEditor() as? NSTextView, "the new chip has the keyboard")
        editor.string = "b"
        press(#selector(NSResponder.insertNewline(_:)), in: view, cell: 1, editor)
        XCTAssertEqual(edits, [.insert(1, "b")])
        XCTAssertEqual(words().words, [.init("a", 0, 1), .init("b", 1, 1.5), .init("c", 1.5, 2)])
        XCTAssertNil(view.pending)
    }

    func testAnEditTheHostRefusesPutsTheWordsBack() throws {
        let view = UnderlingWordChipsView(tokens: .standard)
        let window = NSWindow(contentRect: NSRect(x: 200, y: 400, width: 400, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
        view.frame = NSRect(x: 0, y: 0, width: 400, height: 200)
        window.contentView?.addSubview(view)
        view.onEdit = { _ in false }
        view.show([UnderlingWordChip("every"), UnderlingWordChip("scene", mark: "title")])
        let editor = try type("seen", in: view, cell: 1)
        press(#selector(NSResponder.insertNewline(_:)), in: view, cell: 1, editor)
        XCTAssertEqual(view.cellTexts, ["every", "scene"])
        XCTAssertEqual(view.cells[1].mark.stringValue, "title")
        XCTAssertFalse(view.cells[1].mark.isHidden)
        XCTAssertTrue(view.cells[0].mark.isHidden)
    }

    func testTheSelectedWordsAreOutlinedAndAChipPutInIsNotAmongThem() throws {
        let (view, _, _) = host(narration([.init("a", 0, 1), .init("b", 1, 2), .init("c", 2, 3)]))
        var picked: [Int] = []
        view.onPick = { picked.append($0) }
        view.selected = 1...2
        XCTAssertEqual(view.cells.map(\.selected), [false, true, true])
        view.insertChip(at: 1)
        XCTAssertEqual(view.cells.map(\.selected), [false, false, true, true], "the words keep their outline past the new chip")
        XCTAssertEqual(picked, [], "a chip put in is no word to pick")
        view.beginEditing(0)
        XCTAssertEqual(picked, [0], "a word taking the keyboard is picked")
        view.selected = nil
        XCTAssertEqual(view.cells.map(\.selected), [false, false, false])
    }

    // MARK: The take

    func testATakesWaveformIsItsPeaksScaledToTheLoudest() throws {
        let take = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/example.wav")
        let peaks = try UnderlingWaveform.peaks(of: take, count: 100)
        XCTAssertEqual(peaks.count, 100)
        XCTAssertEqual(peaks.max(), 1)
        XCTAssertTrue(peaks.allSatisfy { (0...1).contains($0) })
        XCTAssertTrue(peaks.contains { $0 < 0.5 }, "quiet stretches stay quiet")
    }
}
