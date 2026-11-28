import LivenAppCore
import XCTest

final class SelectionInkTests: XCTestCase {
    typealias RGB = SelectionInk.RGB
    let accent = RGB(0, 0.48, 1)

    func testTheAccentIsKeptWhereItStandsOut() {
        XCTAssertEqual(SelectionInk.ink(over: RGB(1, 1, 1), accent: accent), accent)
        XCTAssertEqual(SelectionInk.ink(over: RGB(0.93, 0.9, 0.85), accent: accent), accent)
    }

    func testASlateGroundTheAccentDisappearsInTakesAnInkThatStandsOut() {
        let slate = RGB(0.37, 0.47, 0.52)
        let ink = SelectionInk.ink(over: slate, accent: accent)
        XCTAssertNotEqual(ink, accent)
        XCTAssertGreaterThanOrEqual(SelectionInk.contrast(ink, slate), SelectionInk.leastContrast)
    }

    func testABlueGroundOfTheAccentsOwnLightnessNeverGetsABlueInk() {
        let blue = RGB(0, 0.4, 0.95)
        XCTAssertNotEqual(SelectionInk.ink(over: blue, accent: accent), accent)
    }

    func testEveryGroundGetsAnInkThatClearsTheLeastContrast() {
        let steps = stride(from: 0.0, through: 1.0, by: 0.125).map { $0 }
        for r in steps { for g in steps { for b in steps {
            let ground = RGB(r, g, b)
            let ink = SelectionInk.ink(over: ground, accent: accent)
            XCTAssertGreaterThanOrEqual(SelectionInk.contrast(ink, ground), SelectionInk.leastContrast, "\(ground)")
        } } }
    }

    func testTheGroundIsReadFromTheEdgeAndAClearEdgeIsTheCheckerboard() {
        // 4 by 4: a red edge round a green middle.
        var pixels = [UInt8](repeating: 0, count: 64)
        for y in 0..<4 { for x in 0..<4 {
            let i = (y * 4 + x) * 4
            let edge = x == 0 || y == 0 || x == 3 || y == 3
            pixels[i] = edge ? 255 : 0; pixels[i + 1] = edge ? 0 : 255; pixels[i + 3] = 255
        } }
        XCTAssertEqual(SelectionInk.ground(edgeOf: pixels, width: 4, height: 4, behind: RGB(0.5, 0.5, 0.5)), RGB(1, 0, 0))
        let clear = [UInt8](repeating: 0, count: 64)
        XCTAssertEqual(SelectionInk.ground(edgeOf: clear, width: 4, height: 4, behind: RGB(0.5, 0.5, 0.5)), RGB(0.5, 0.5, 0.5))
    }
}
