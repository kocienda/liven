import CoreGraphics
@testable import LivenAppCore
import XCTest

/// A shot's head in the Script, laid out as a row of the Shots tab: its name on the first line as wide as its text up
/// to the room left there, and its note under it, the bar as tall as a note of one line or two. Each field's box stands
/// around its text, so the fit counts it.
final class ScriptHeadFitTests: XCTestCase {
    func testTheNameIsAsWideAsItsTextAndItsBox() {
        XCTAssertEqual(ScriptHeadFit.nameWidth(room: 500, name: 150), 150 + ScriptHeadFit.fieldSlack + FieldBox.width)
    }

    func testAShortNameKeepsTheLeastWidth() {
        XCTAssertEqual(ScriptHeadFit.nameWidth(room: 500, name: 20), ScriptHeadFit.leastName)
        XCTAssertEqual(ScriptHeadFit.nameWidth(room: 500, name: 0), ScriptHeadFit.leastName)
    }

    func testALongNameTakesAllTheRoomLeftAndNoMore() {
        XCTAssertEqual(ScriptHeadFit.nameWidth(room: 500, name: 600), 500)
        // A first line too narrow for the floor still gives the floor.
        XCTAssertEqual(ScriptHeadFit.nameWidth(room: 30, name: 600), ScriptHeadFit.leastName)
    }

    func testANoteTakesOneLineOrTwo() {
        XCTAssertEqual(ScriptHeadFit.lines(noteHeight: 16, line: 16), 1)
        XCTAssertEqual(ScriptHeadFit.lines(noteHeight: 32, line: 16), 2)
        XCTAssertEqual(ScriptHeadFit.lines(noteHeight: 80, line: 16), 2)
        XCTAssertEqual(ScriptHeadFit.lines(noteHeight: 0, line: 16), 1)
    }

    func testTheBarHoldsTheFirstLineAndTheNoteUnderIt() {
        let box = FieldBox.height
        XCTAssertEqual(ScriptHeadFit.barHeight(lines: 1, line: 16), ScriptHeadFit.oneLine + 16 + box + ScriptHeadFit.noteFoot)
        XCTAssertEqual(ScriptHeadFit.barHeight(lines: 2, line: 16), ScriptHeadFit.oneLine + 32 + box + ScriptHeadFit.noteFoot)
        // Never more than two lines of note.
        XCTAssertEqual(ScriptHeadFit.barHeight(lines: 5, line: 16), ScriptHeadFit.barHeight(lines: 2, line: 16))
    }

    func testTheNoteFieldHoldsItsLinesInItsBoxAndTheBarHoldsTheField() {
        XCTAssertEqual(ScriptHeadFit.noteHeight(lines: 1, line: 16), 16 + 2 + FieldBox.height)
        XCTAssertEqual(ScriptHeadFit.noteHeight(lines: 2, line: 16), 32 + 2 + FieldBox.height)
        XCTAssertEqual(ScriptHeadFit.noteHeight(lines: 5, line: 16), ScriptHeadFit.noteHeight(lines: 2, line: 16))
        // The note field, laid under the first line, stands inside the bar with room to spare.
        for lines in 1...2 {
            XCTAssertLessThanOrEqual(ScriptHeadFit.oneLine + ScriptHeadFit.noteHeight(lines: lines, line: 16),
                                     ScriptHeadFit.barHeight(lines: lines, line: 16))
        }
    }

    func testTheNoteWrapsInsideItsBox() {
        XCTAssertEqual(ScriptHeadFit.noteWrap(width: 500), 500 - 4 - FieldBox.width)
        XCTAssertEqual(ScriptHeadFit.noteWrap(width: 0), 1)
    }
}
