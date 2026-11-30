import XCTest
@testable import LivenKit

/// `liven check`'s note on names that say nothing: a thing the scene file writes that acts but has no `id`, and an
/// `id` or group name of one or two characters. It is a note at the end of the summary, never a refusal.
final class NamingNoteTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A scene's text drawn as a file of `Examples/`, so its cast members are `Examples/props`.
    func scene(_ toml: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: toml, at: package.appendingPathComponent("Examples/naming.toml")) as? Scene)
    }

    let heading = "note: names that say nothing; give each thing an `id` that says what it is, such as `ivory-die` (the scene draws as it is):"

    func testNamesThatSayNothingAreNotedAtTheEnd() throws {
        let d = try scene("""
            size = [400, 400]
            end = 2

            [group.ab]
            at = [200, 200]
            appear = { at = 0.5 }

            [[shape]]
            kind = "rect"
            id = "a"
            color = "blue"
            at = [0, 0]
            size = [40, 40]
            in = "ab"

            [[shape]]
            kind = "disc"
            color = "red"
            at = [100, 100]
            size = 40
            appear = { at = 1 }

            [[shape]]
            kind = "rect"
            color = "green"
            at = [300, 300]
            size = [20, 20]

            [[shape]]
            cast-member = "phone"
            at = [200, 200]
            appear = { at = 1 }
            """)
        let summary = d.summary
        let start = try XCTUnwrap(summary.firstIndex(of: heading))
        XCTAssertEqual(Array(summary[start...]), [
            heading,
            "  `ab` (group.ab) is too short to say what it is",
            "  shape[3], a use of the cast member `phone` with acts, has no `id`",
            "  `a` (shape[0]) is too short to say what it is",
            "  shape[1], a disc with acts, has no `id`",
        ])
        // The still green square has no `id` and does nothing, so there is nothing to follow it by; the phone's own
        // shapes are the cast member file's to name.
        XCTAssertFalse(summary[start...].contains { $0.contains("shape[2]") })
    }

    func testAWellNamedSceneHasNoNote() throws {
        let d = try scene("""
            size = [400, 400]
            end = 2

            [group.dice]
            at = [200, 200]
            appear = { at = 0.5 }

            [[shape]]
            kind = "rect"
            id = "ivory-die"
            color = "blue"
            at = [0, 0]
            size = [40, 40]
            in = "dice"
            move = { at = 1, to = [10, 0] }

            [[shape]]
            kind = "rect"
            color = "green"
            at = [300, 300]
            size = [20, 20]

            [[shape]]
            cast-member = "phone"
            id = "phone"
            at = [200, 200]
            appear = { at = 1 }
            """)
        XCTAssertFalse(d.summary.contains { $0.hasPrefix("note:") })
    }

    /// A note fails nothing: `hello`, whose shapes act with no `id`, is noted and still draws.
    func testANotedSceneStillDraws() throws {
        let d = try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml"))
        let summary = d.summary
        let start = try XCTUnwrap(summary.firstIndex(of: heading))
        XCTAssertEqual(summary[(start + 1)...].first, "  shape[0], a rect with acts, has no `id`")
        XCTAssertGreaterThan(d.until, 0)
        XCTAssertNoThrow(try d.image(at: d.until / 2, panels: []))
    }
}
