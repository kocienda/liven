import XCTest
@testable import LivenAppCore
import LivenKit

/// A document's load handed its memory draws the movie a load with none draws: the app's draws after an edit take
/// the last load's cast member work and give the same movie.
final class SceneLoadMemoryTests: XCTestCase {
    let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Examples")

    func testDrawWithMemoryGivesTheSameMovie() throws {
        for name in ["fireworks.liven", "rig.liven", "expressions.liven"] {
            var file = try SceneFile(contentsOf: examples.appendingPathComponent(name))
            let memory = LoadMemory()
            _ = try SceneLoad.draw(file, with: OpenOptions(), bake: .later, cards: true, memory: memory).get()
            try file.setText(try LoadReading.edit(file.text).text)
            let warm = try SceneLoad.draw(file, with: OpenOptions(), bake: .later, cards: true, memory: memory).get().drawing
            let cold = try SceneLoad.draw(file, with: OpenOptions(), bake: .later, cards: true).get().drawing
            XCTAssertGreaterThan(memory.carried, 0, "\(name): the draw after the edit took the first draw's work")
            XCTAssertEqual(warm.frames, cold.frames, name)
            let w = try XCTUnwrap(warm as? Scene), c = try XCTUnwrap(cold as? Scene)
            XCTAssertEqual(w.env.sources, c.env.sources, name)
            for t in [0, Double(c.frames) / c.env.fps / 2, Double(c.frames - 1) / c.env.fps] {
                let a = w.layout(at: t).items, b = c.layout(at: t).items
                XCTAssertEqual(a.count, b.count, "\(name) at \(t)")
                for (x, y) in zip(a, b) {
                    XCTAssertEqual(x.address, y.address, "\(name) at \(t)")
                    XCTAssertEqual(x.outline, y.outline, "\(name) at \(t)")
                    XCTAssertEqual(x.drawn, y.drawn, "\(name) at \(t)")
                }
            }
        }
    }
}
