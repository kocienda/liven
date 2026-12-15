import XCTest
@testable import LivenKit

/// A folio's callouts take the first of its paper's colors that stands out from what the leaders cross
/// (`docs/folios.md`, rule 9): green over red muscle and flesh, and something else over leaves.
final class FolioCalloutTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-folio-callout-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// A folio of one disc in `under` with two leaders ending on it, offering `colors`, drawn with candidate `drawn`.
    func folio(under: String, colors: [String] = ["#00c853", "#ff2bd6", "#00b8ff"], drawn: Int = 0, leaders: Bool = true) throws -> (Drawing, URL) {
        let chain = colors.indices.dropFirst().reversed().reduce("'\(colors[0])'") { "if k == \($1) then '\(colors[$1])' else \($0)" }
        var text = """
        size = [1200, 800]
        end = 1
        bingo = \"\"\"
        let callout_count = \(colors.count)
        fn callout_color(k) = \(chain)
        \"\"\"
        [data]
        callout = [\(drawn)]
        [template.leader]
        kind = "line"
        shadow = false
        stroke = "= callout_color(item(callout, 0))"
        stroke_width = 5
        [template.leader-dot]
        kind = "disc"
        shadow = false
        size = [24, 24]
        color = "= callout_color(item(callout, 0))"
        [[shape]]
        kind = "rect"
        shadow = false
        at = [600, 400]
        size = [1200, 800]
        color = "#f7ecd7"
        [[shape]]
        kind = "disc"
        shadow = false
        at = [600, 400]
        size = [700, 500]
        color = "\(under)"

        """
        if leaders {
            text += """
            [[shape]]
            like = "leader"
            from = [100, 100]
            to = [600, 400]
            [[shape]]
            like = "leader-dot"
            at = [600, 400]
            [[shape]]
            like = "leader"
            from = [1100, 150]
            to = [700, 450]
            [[shape]]
            like = "leader-dot"
            at = [700, 450]

            """
        }
        let url = scratch.appendingPathComponent("f-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: url)
        return (try loadDrawing(scene: url), url)
    }

    func testGreenStandsOverRedMuscle() throws {
        let (drawing, url) = try folio(under: "#a6202f")
        let pick = try XCTUnwrap(FolioCheck.callout(drawing, file: url))
        XCTAssertEqual(pick.index, 0)
        XCTAssertEqual(pick.color, "#00c853")
        XCTAssertTrue(pick.standsOut)
        XCTAssertEqual(pick.scores.count, 3)
    }

    func testLeavesTakeTheNextColor() throws {
        let (drawing, url) = try folio(under: "#5f9e3a")
        let pick = try XCTUnwrap(FolioCheck.callout(drawing, file: url))
        XCTAssertEqual(pick.index, 1, pick.line)
        XCTAssertLessThan(pick.scores[0].score, FolioCheck.floor)
    }

    /// The pick reads beside the leaders and never the leaders themselves, so a folio drawn in another candidate
    /// picks the same one and is drawn once more at most.
    func testThePickDoesNotDependOnTheColorDrawn() throws {
        let (a, ua) = try folio(under: "#5f9e3a", drawn: 0)
        let (b, ub) = try folio(under: "#5f9e3a", drawn: 2)
        let first = try XCTUnwrap(FolioCheck.callout(a, file: ua)), second = try XCTUnwrap(FolioCheck.callout(b, file: ub))
        XCTAssertEqual(first.index, second.index)
        XCTAssertEqual(second.drawn, 2)
    }

    /// One candidate is a pinned color: it is taken whatever it is drawn over, and said not to stand out.
    func testAPinnedColorIsKeptAndWarned() throws {
        let (drawing, url) = try folio(under: "#5f9e3a", colors: ["#00c853"])
        let pick = try XCTUnwrap(FolioCheck.callout(drawing, file: url))
        XCTAssertEqual(pick.index, 0)
        XCTAssertFalse(pick.standsOut)
    }

    func testAFolioWithNoLeaderHasNoPick() throws {
        let (drawing, url) = try folio(under: "#5f9e3a", leaders: false)
        XCTAssertNil(FolioCheck.callout(drawing, file: url))
    }
}
