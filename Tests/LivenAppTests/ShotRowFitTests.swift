import CoreGraphics
@testable import LivenAppCore
import XCTest

/// A shot's row in the Shots tab: its name line, its kind line and its note, the row as tall as a note of one line or
/// two and never more.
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
        XCTAssertEqual(one, ShotRowFit.top + ShotRowFit.nameLine + ShotRowFit.gap + ShotRowFit.kindLine + ShotRowFit.gap + 16 + ShotRowFit.bottom)
        XCTAssertEqual(two - one, 16)
        // Past two lines the note ends in an ellipsis, so the row grows no further; and no row is shorter than one line's.
        XCTAssertEqual(ShotRowFit.height(lines: 5, line: 16), two)
        XCTAssertEqual(ShotRowFit.height(lines: 0, line: 16), one)
    }
}
