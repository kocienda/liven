import CoreGraphics
@testable import LivenAppCore
import XCTest

/// A shot's row in the Shots tab: its name line, its kind line and its note, the row as tall as a note of one line or
/// two and never more, its name and note each in their field's box.
final class ShotRowFitTests: XCTestCase {
    func testANoteTakesOneLineOrTwo() {
        XCTAssertEqual(ShotRowFit.lines(noteHeight: 0, line: 16), 1)
        XCTAssertEqual(ShotRowFit.lines(noteHeight: 16, line: 16), 1)
        XCTAssertEqual(ShotRowFit.lines(noteHeight: 32, line: 16), 2)
        XCTAssertEqual(ShotRowFit.lines(noteHeight: 160, line: 16), 2)
        XCTAssertEqual(ShotRowFit.lines(noteHeight: 32, line: 0), 1)
    }

    func testTheRowFollowsItsNote() {
        let one = ShotRowFit.height(lines: 1, line: 16), two = ShotRowFit.height(lines: 2, line: 16)
        XCTAssertEqual(one, ShotRowFit.top + ShotRowFit.nameLine + ShotRowFit.gap + ShotRowFit.kindLine + ShotRowFit.gap
            + 16 + FieldBox.height + ShotRowFit.bottom)
        XCTAssertEqual(two - one, 16)
        // Past two lines the note ends in an ellipsis, so the row grows no further; and no row is shorter than one line's.
        XCTAssertEqual(ShotRowFit.height(lines: 5, line: 16), two)
        XCTAssertEqual(ShotRowFit.height(lines: 0, line: 16), one)
    }

    func testTheBoxesTakeTheirRoomFromAroundTheRowAndKeepTheTextWhereItStood() {
        // The name's text starts as far down the row as it did with no box, and the note's ends as far up.
        XCTAssertEqual(ShotRowFit.top + FieldBox.vertical, 6)
        XCTAssertEqual(ShotRowFit.bottom + FieldBox.vertical, 8)
        XCTAssertGreaterThanOrEqual(ShotRowFit.top, 0)
        XCTAssertGreaterThanOrEqual(ShotRowFit.bottom, 0)
    }

    func testTheNoteWrapsInsideItsBox() {
        XCTAssertEqual(ShotRowFit.noteWrap(room: 300), 300 - 4 - FieldBox.width)
        XCTAssertEqual(ShotRowFit.noteWrap(room: 5), 0)
    }
}
