import XCTest
@testable import LivenKit

/// `Examples/nudge.liven`, the window pile's nudge written as `frame` formulas that read where later windows stand
/// and when they land, against the `pile` choreography that draws it in code: where each window stands and at what
/// tilt, frame by frame, until the pile draws in before the snap. The two paint windows differently, so it is their
/// places that are compared, not their pixels.
final class NudgeTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func pile() throws -> Pile {
        var bindings = Bindings()
        for i in 0..<4 { bindings.cells["slots.\(i)"] = [Double(i) * 260 + 20, 470, 250, 520] }
        bindings.cells["tray"] = [0, 430, 1080, 607.5]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-pile-\(UUID().uuidString).toml")
        try "choreography = \"pile\"\nlands = [0.35, 1.0, 1.6, 2.1, 2.75, 3.25]\nsnap = 3.96\nuntil = 6.4\n".write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        return try XCTUnwrap(try loadDrawing(scene: url, bindings: bindings) as? Pile)
    }

    func nudge() throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/nudge.liven")) as? Scene)
    }

    /// The layout item the scene file writes at `shape[i]`, which is `window-<i+1>`.
    func window(_ items: [SceneLayout.Item], _ i: Int) -> SceneLayout.Item? {
        items.first { $0.address.map { "\($0)" } == "shape[\(i)]" }
    }

    func testTheNudgeIsThePilesNudge() throws {
        let pile = try pile(), scene = try nudge()
        var compared = 0
        for k in 0... {
            let t = Double(k) / 30
            guard t < 3.76 else { break }
            let items = scene.layout(at: t).items
            for i in 0..<6 {
                let item = try XCTUnwrap(window(items, i), "window-\(i + 1)")
                guard let p = pile.pose(i, t) else {
                    XCTAssertNil(item.outline, "window-\(i + 1) is not in the frame yet at \(t)")
                    continue
                }
                let o = try XCTUnwrap(item.outline, "window-\(i + 1) at \(t)")
                XCTAssertEqual(o.x, p.cx, accuracy: 0.5, "window-\(i + 1) at \(t)")
                XCTAssertEqual(o.y, p.cy, accuracy: 0.5, "window-\(i + 1) at \(t)")
                XCTAssertEqual(o.tilt, p.angle, accuracy: 0.05, "window-\(i + 1) at \(t)")
                compared += 1
            }
        }
        XCTAssertGreaterThan(compared, 300)
    }

    func testTheWindowsMoveUnderTheirFormulas() throws {
        let scene = try nudge()
        let o = try XCTUnwrap(window(scene.layout(at: 1.05).items, 0)?.outline)
        XCTAssertGreaterThan(hypot(o.x - 330, o.y - 520), 3, "window-1 is pushed 0.05 s after window-2 lands")
        let rest = try XCTUnwrap(window(scene.layout(at: 0.9).items, 0)?.outline)
        XCTAssertEqual(rest.x, 330, accuracy: 1e-9, "and stands at rest before")
    }

    func testALoopThroughTheNudgeIsRefusedNamingItsWindows() throws {
        var text = try String(contentsOf: package.appendingPathComponent("Examples/nudge.liven"), encoding: .utf8)
        text += "frame = { at = \"= pose + at('window-1') - at('window-1')\" }\n"
        do {
            _ = try loadDrawing(text: text, at: URL(fileURLWithPath: "/tmp/nudge-loop.liven"))
            XCTFail("not refused")
        } catch {
            let message = "\(error)"
            XCTAssertTrue(message.contains("`window-6`") && message.contains("`window-1`"), message)
            XCTAssertTrue(message.contains("which reads `window-1`"), message)
            XCTAssertTrue(message.contains("a thing cannot read itself"), message)
        }
    }
}
