import CoreGraphics
@testable import LivenAppCore
import XCTest

/// A shot's head in the Script: its name as wide as its text up to a share of the bar, its note the rest, and the bar
/// as tall as a note of one line or two.
final class ScriptHeadFitTests: XCTestCase {
    func testTheNameIsAsWideAsItsText() {
        let fit = ScriptHeadFit.widths(bar: 800, fixed: 300, name: 150)
        XCTAssertEqual(fit.name, 158)
        XCTAssertEqual(fit.note, 342)
    }

    func testAShortNameKeepsTheLeastWidth() {
        XCTAssertEqual(ScriptHeadFit.widths(bar: 800, fixed: 300, name: 20).name, ScriptHeadFit.leastName)
        XCTAssertEqual(ScriptHeadFit.widths(bar: 800, fixed: 300, name: 0).name, ScriptHeadFit.leastName)
    }

    func testALongNameStopsAtItsShareOfTheBar() {
        let fit = ScriptHeadFit.widths(bar: 800, fixed: 300, name: 600)
        XCTAssertEqual(fit.name, 320)
        XCTAssertEqual(fit.note, 180)
        // A bar too narrow for the share still gives the least, and the note never goes below nothing.
        let narrow = ScriptHeadFit.widths(bar: 150, fixed: 300, name: 600)
        XCTAssertEqual(narrow.name, ScriptHeadFit.leastName)
        XCTAssertEqual(narrow.note, 0)
    }

    func testANoteTakesOneLineOrTwo() {
        XCTAssertEqual(ScriptHeadFit.lines(noteHeight: 16, line: 16), 1)
        XCTAssertEqual(ScriptHeadFit.lines(noteHeight: 32, line: 16), 2)
        XCTAssertEqual(ScriptHeadFit.lines(noteHeight: 80, line: 16), 2)
        XCTAssertEqual(ScriptHeadFit.lines(noteHeight: 0, line: 16), 1)
    }

    func testTheBarGrowsForTwoLines() {
        XCTAssertEqual(ScriptHeadFit.barHeight(lines: 1, line: 16), ScriptHeadFit.oneLine)
        XCTAssertEqual(ScriptHeadFit.barHeight(lines: 2, line: 16), 40)
        XCTAssertEqual(ScriptHeadFit.barHeight(lines: 2, line: 10), ScriptHeadFit.oneLine)
    }
}
