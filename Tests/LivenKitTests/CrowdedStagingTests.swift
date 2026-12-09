import XCTest
@testable import LivenKit

/// `liven check` notes three or more things landing within 0.1 s of one another, counted on arrivals: a sprite once
/// and its parts never, the copies of one `each` once, and a thing in a group that enters as that group. A note only:
/// the movie loads and checks as it would without it.
final class CrowdedStagingTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/crowded-staging.liven")
    let head = "size = [800, 400]\nfps = 30\nend = 4\n\n[style]\nname = \"neomod\"\n"

    func scene(_ text: String) throws -> Scene {
        guard let s = try loadDrawing(text: head + text, at: url) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    /// A rect named `id` that flies in to land at `land`.
    func rect(_ id: String, landing land: Double, x: Double = 100) -> String {
        "\n[[shape]]\nkind = \"rect\"\nid = \"\(id)\"\ncolor = \"blue\"\nat = [\(x), 200]\nsize = [40, 40]\nfly = { land = \(land), from = [-300, 0] }\n"
    }

    func testThreeLandingsWithinATenthAreOneCrowd() throws {
        let s = try scene(rect("red-tile", landing: 2.00) + rect("green-tile", landing: 2.05, x: 200) + rect("blue-tile", landing: 2.09, x: 300))
        XCTAssertEqual(s.stagingNotes, ["at 2.00 s: `blue-tile`, `green-tile` and `red-tile` land within 0.1 s of one another"])
        let summary = s.summary
        let head = try XCTUnwrap(summary.firstIndex(of: "note: crowded staging, which fails nothing (one thing should arrive at a time):"))
        XCTAssertEqual(summary[head + 1], "  " + s.stagingNotes[0])
    }

    func testALandingPastATenthBreaksTheCrowd() throws {
        let s = try scene(rect("red-tile", landing: 2.00) + rect("green-tile", landing: 2.05, x: 200) + rect("blue-tile", landing: 2.20, x: 300))
        XCTAssertEqual(s.stagingNotes, [])
        XCTAssertFalse(s.summary.contains { $0.contains("crowded staging") })
    }

    func testTheCopiesOfOneEachAreOneThing() throws {
        let s = try scene("""

        [[shape]]
        kind = "disc"
        id = "spark"
        color = "blue"
        size = 10
        each = 4
        at = "= [100 + 100 * i, 200]"
        appear = { at = 1 }
        """)
        XCTAssertEqual(s.stagingNotes, [])
    }

    func testTwoSpritesAndAGroupAreThreeThings() throws {
        let s = try scene("""

        [[shape]]
        cast-member = "lock"
        at = [150, 200]
        size = 120
        fly = { land = 1.5, from = [-400, 0] }

        [[shape]]
        cast-member = "cart"
        id = "delivery-cart"
        at = [400, 200]
        size = 120
        fly = { land = 1.55, from = [-400, 0] }

        [group.title-card]
        at = [650, 200]
        appear = { at = 1.2, dur = 0.3 }

        [[shape]]
        kind = "rect"
        id = "card-face"
        in = "title-card"
        color = "blue"
        at = [0, 0]
        size = [80, 40]
        fly = { land = 1.55, from = [0, -300] }
        """)
        // The group's appear ends at 1.2 + 0.3 × 1.2 = 1.56; the rect inside it counts as the group.
        XCTAssertEqual(s.stagingNotes, ["at 1.50 s: `delivery-cart`, `lock` and `title-card` land within 0.1 s of one another"])
    }

    func testAMovieWithTheNoteLoadsAndChecks() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("crowded-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let movie = dir.appendingPathComponent("crowd.liven")
        try Data((head + rect("red-tile", landing: 1) + rect("green-tile", landing: 1, x: 200) + rect("blue-tile", landing: 1, x: 300)).utf8).write(to: movie)
        let s = try XCTUnwrap(try loadDrawing(scene: movie) as? Scene)
        XCTAssertEqual(s.stagingNotes.count, 1)
        let lenient = try XCTUnwrap(try loadDrawing(scene: movie, lenient: true) as? Scene)
        XCTAssertEqual(lenient.stagingNotes, s.stagingNotes)
    }
}
