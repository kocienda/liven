import Foundation
import XCTest
@testable import LivenKit

/// `liven check`'s note of slow formulas: a load run under `BingoProfile.slowFormulas` names each formula that took
/// more than `BingoProfile.slowMilliseconds` of processor time by its place, a key's or a kept `let`'s, and leaves the
/// quick ones out.
final class SlowFormulaTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-slow-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func testASlowKeyAndASlowLetAreNamedByTheirPlaces() throws {
        let url = scratch.appendingPathComponent("slow.liven")
        try Data("""
        size = [64, 48]
        bingo = "let heavy = sum(k, 80000000, sin(k))"

        [[shape]]
        id = "slow-dot"
        kind = "disc"
        color = "blue"
        size = 4
        at = ["= sum(k, 80000000, cos(k)) * 0", 10]

        [[shape]]
        id = "quick-dot"
        kind = "disc"
        color = "blue"
        size = 4
        at = ["= heavy * 0 + 20", 10]

        """.utf8).write(to: url)
        let (_, slow) = try BingoProfile.slowFormulas { try loadDrawing(scene: url) }
        let places = slow.map(\.place)
        XCTAssertTrue(places.contains("`shape[0].at[0]`"), "\(slow)")
        XCTAssertTrue(places.contains("`let heavy`"), "\(slow)")
        XCTAssertFalse(places.contains("`shape[1].at[0]`"), "a formula that reads a kept `let` is charged none of its time: \(slow)")
        XCTAssertEqual(slow.first { $0.place == "`shape[0].at[0]`" }?.text, "= sum(k, 80000000, cos(k)) * 0")
        XCTAssertTrue(slow.allSatisfy { $0.milliseconds > BingoProfile.slowMilliseconds })
        XCTAssertFalse(BingoProfile.timingFormulas, "the timing is off once the load is read")
    }

    func testAQuickMovieNotesNothing() throws {
        let url = scratch.appendingPathComponent("quick.liven")
        try Data("size = [64, 48]\n\n[[shape]]\nid = \"dot\"\nkind = \"disc\"\ncolor = \"blue\"\nsize = 4\nat = [\"= 3 * 4\", 10]\n".utf8).write(to: url)
        let (_, slow) = try BingoProfile.slowFormulas { try loadDrawing(scene: url) }
        XCTAssertEqual(slow, [])
        XCTAssertEqual(BingoProfile.notes(slow), [])
    }

    func testTheNoteNamesEachFormulaAndItsTime() {
        let long = "= " + String(repeating: "k + ", count: 30) + "1"
        let lines = BingoProfile.notes([
            .init(place: "`shape[0].at[0]`", text: "= sum(k, 1000, k)", milliseconds: 412.4),
            .init(place: "`let heavy`", text: "", milliseconds: 300),
            .init(place: "`shape[2].size`", text: long, milliseconds: 251),
        ])
        XCTAssertEqual(lines[0], "note: formulas that took more than 250 ms of processor time to work out (the movie draws as it is):")
        XCTAssertEqual(lines[1], "  `shape[0].at[0]` `= sum(k, 1000, k)`: 412 ms")
        XCTAssertEqual(lines[2], "  `let heavy`: 300 ms")
        XCTAssertEqual(lines[3], "  `shape[2].size` `\(long.prefix(79))…`: 251 ms")
    }
}
