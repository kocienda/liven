import XCTest
@testable import LivenKit

/// The layout kept for a quiet span (`Scene.layout(at:)`): every time of one span is answered from the layout worked
/// out once, said of the time asked, and a time inside a stir is measured alone.
final class LayoutSpanTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A shape that moves from 1 s to 2 s, and a group with a disc in it that rests.
    func scene() throws -> Scene {
        let text = """
        size = [400, 300]
        fps = 10
        end = 4
        [style]
        name = "neomod"

        [group.g]
        at = [200, 150]

        [[shape]]
        kind = "rect"
        color = "#ff0000"
        shadow = false
        at = [100, 100]
        size = [40, 40]
        move = { at = 1, dur = 1, to = [300, 100] }

        [[shape]]
        kind = "disc"
        color = "#0000ff"
        shadow = false
        size = 10
        at = [0, 0]
        in = "g"
        """
        return try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    func measures(_ s: Scene) -> Int {
        s.layoutLock.lock()
        defer { s.layoutLock.unlock() }
        return s.layoutMeasures
    }

    func assertSame(_ a: SceneLayout, _ b: SceneLayout, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.items.count, b.items.count, file: file, line: line)
        for (x, y) in zip(a.items, b.items) {
            XCTAssertEqual(x.address, y.address, file: file, line: line)
            XCTAssertEqual(x.outline, y.outline, file: file, line: line)
            XCTAssertEqual(x.drawn, y.drawn, file: file, line: line)
            XCTAssertEqual(x.holders, y.holders, file: file, line: line)
        }
    }

    func testTwoTimesOfOneQuietSpanShareOneLayoutSaidOfEachTime() throws {
        let s = try scene()
        XCTAssertEqual(s.changeSpans.span(at: 0.2), 0)
        XCTAssertEqual(s.changeSpans.span(at: 0.7), 0)
        let before = measures(s)
        let a = s.layout(at: 0.2)
        let b = s.layout(at: 0.7)
        XCTAssertEqual(measures(s) - before, 1)
        XCTAssertEqual(a.time, 0.2)
        XCTAssertEqual(b.time, 0.7)
        assertSame(a, b)
        // The kept layout is the layout that time measures alone.
        let alone = try scene().layout(at: 0.7)
        assertSame(b, alone)
    }

    func testTimesOnEitherSideOfAStirAreMeasuredApart() throws {
        let s = try scene()
        let before = measures(s)
        let early = s.layout(at: 0.5)
        let late = s.layout(at: 3)
        XCTAssertEqual(measures(s) - before, 2)
        let rect = try XCTUnwrap(early.items.firstIndex { $0.kind == .shape("rect") })
        XCTAssertEqual(try XCTUnwrap(early.items[rect].outline).x, 100, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(late.items[rect].outline).x, 300, accuracy: 1e-9)
    }

    func testATimeInsideAStirIsKeptForItselfAlone() throws {
        let s = try scene()
        XCTAssertNil(s.changeSpans.span(at: 1.5))
        let before = measures(s)
        let a = s.layout(at: 1.5)
        let again = s.layout(at: 1.5)
        XCTAssertEqual(measures(s) - before, 1)
        assertSame(a, again)
        let other = s.layout(at: 1.6)
        XCTAssertEqual(measures(s) - before, 2)
        XCTAssertEqual(other.time, 1.6)
        let rect = try XCTUnwrap(a.items.firstIndex { $0.kind == .shape("rect") })
        XCTAssertNotEqual(try XCTUnwrap(a.items[rect].outline).x, try XCTUnwrap(other.items[rect].outline).x)
    }
}
