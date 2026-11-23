import XCTest
@testable import LivenKit

/// SVG path data read into absolute segments, every command in both its forms, and the `path` shape that draws it in
/// its `box`.
final class PathDataTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

    private func read(_ d: String) throws -> [PathData.Subpath] { try PathData(parsing: d).subpaths }

    private func failure(_ d: String) -> PathData.ParseError? {
        do { _ = try PathData(parsing: d); return nil } catch { return error as? PathData.ParseError }
    }

    func testMoveLineHorizontalVerticalAndCloseAbsoluteAndRelative() throws {
        let absolute = try read("M 10 20 L 30 40 H 50 V 60 Z")
        XCTAssertEqual(absolute, [PathData.Subpath(start: p(10, 20), segments: [.line(p(30, 40)), .line(p(50, 40)), .line(p(50, 60))], closed: true)])
        XCTAssertEqual(try read("m 10 20 l 20 20 h 20 v 20 z"), absolute)
    }

    func testTheNumbersAfterAMoveAreLines() throws {
        XCTAssertEqual(try read("M 0 0 10 0 10 10"), [PathData.Subpath(start: p(0, 0), segments: [.line(p(10, 0)), .line(p(10, 10))])])
        XCTAssertEqual(try read("m 5 5 10 0 0 10"), [PathData.Subpath(start: p(5, 5), segments: [.line(p(15, 5)), .line(p(15, 15))])])
    }

    func testACommandRepeatsForEachSetOfNumbers() throws {
        XCTAssertEqual(try read("M0 0 L 1 1 2 2 3 3")[0].segments, [.line(p(1, 1)), .line(p(2, 2)), .line(p(3, 3))])
        XCTAssertEqual(try read("M0 0 h 1 1 1")[0].segments, [.line(p(1, 0)), .line(p(2, 0)), .line(p(3, 0))])
    }

    func testSeparatorsMayBeLeftOutWhereTheNotationAllows() throws {
        XCTAssertEqual(try read("M10,20L30-40l.5.5"), [PathData.Subpath(start: p(10, 20), segments: [.line(p(30, -40)), .line(p(30.5, -39.5))])])
        XCTAssertEqual(try read("M1e1 2E-1")[0].start, p(10, 0.2))
        XCTAssertEqual(try read(" \n M\t+1 , 2 "), [PathData.Subpath(start: p(1, 2))])
    }

    func testCubicsAndTheSmoothCubicsReflection() throws {
        let s = try read("M 0 0 C 0 10 10 10 10 0 S 20 -10 20 0")[0].segments
        XCTAssertEqual(s, [.cubic(p(0, 10), p(10, 10), p(10, 0)), .cubic(p(10, -10), p(20, -10), p(20, 0))])
        XCTAssertEqual(try read("m 0 0 c 0 10 10 10 10 0 s 10 -10 10 0")[0].segments, s)
        // With no cubic before it, `S`'s first control is the current point.
        XCTAssertEqual(try read("M 0 0 L 5 0 S 10 5 10 0")[0].segments.last, .cubic(p(5, 0), p(10, 5), p(10, 0)))
    }

    func testQuadsAndTheSmoothQuadsReflection() throws {
        let s = try read("M 0 0 Q 5 10 10 0 T 20 0")[0].segments
        XCTAssertEqual(s, [.quad(p(5, 10), p(10, 0)), .quad(p(15, -10), p(20, 0))])
        XCTAssertEqual(try read("m 0 0 q 5 10 10 0 t 10 0")[0].segments, s)
        XCTAssertEqual(try read("M 0 0 L 5 0 T 10 0")[0].segments.last, .quad(p(5, 0), p(10, 0)))
    }

    /// A half circle of radius 10 is two quarter-turn cubics whose points all lie on the circle, ending exactly at the
    /// end written; the sweep flag says which way round, and a radius too small to reach is grown until it does.
    func testArcsAreCubicsOnTheEllipse() throws {
        func onCircle(_ segs: [PathData.Segment], centre: CGPoint, r: Double, file: StaticString = #filePath, line: UInt = #line) {
            var from = p(0, 0)
            for s in segs {
                guard case .cubic(let c1, let c2, let end) = s else { return XCTFail("not a cubic", file: file, line: line) }
                // The curve's middle, by de Casteljau, lies on the circle within a hair.
                let mid = p((from.x + 3 * c1.x + 3 * c2.x + end.x) / 8, (from.y + 3 * c1.y + 3 * c2.y + end.y) / 8)
                XCTAssertEqual(hypot(mid.x - centre.x, mid.y - centre.y), r, accuracy: r * 0.001, file: file, line: line)
                XCTAssertEqual(hypot(end.x - centre.x, end.y - centre.y), r, accuracy: 1e-9, file: file, line: line)
                from = end
            }
        }
        let down = try read("M 0 0 A 10 10 0 0 1 20 0")[0].segments
        XCTAssertEqual(down.count, 2)
        XCTAssertEqual(down.last?.end, p(20, 0))
        onCircle(down, centre: p(10, 0), r: 10)
        // Sweep 1 runs clockwise on screen, with y down: through (10, -10).
        XCTAssertEqual(down[0].end.x, 10, accuracy: 1e-9)
        XCTAssertEqual(down[0].end.y, -10, accuracy: 1e-9)
        let up = try read("M 0 0 a 10 10 0 0 0 20 0")[0].segments
        XCTAssertEqual(up[0].end.y, 10, accuracy: 1e-9)
        onCircle(up, centre: p(10, 0), r: 10)
        // A radius of 1 between points 20 apart is grown to 10.
        onCircle(try read("M 0 0 A 1 1 0 0 1 20 0")[0].segments, centre: p(10, 0), r: 10)
        // The large arc of a circle of 10 between two points 10 apart turns 300 degrees, in four pieces.
        XCTAssertEqual(try read("M 0 0 A 10 10 0 1 1 10 0")[0].segments.count, 4)
        // Flags need no separators, and a radius of 0 is a line.
        XCTAssertEqual(try read("M0 0a10 10 0 0120 0"), try read("M 0 0 a 10 10 0 0 1 20 0"))
        XCTAssertEqual(try read("M 0 0 A 0 5 0 0 1 20 0")[0].segments, [.line(p(20, 0))])
        XCTAssertEqual(try read("M 0 0 A 5 5 0 0 1 0 0")[0].segments, [])
    }

    func testSeveralSubpathsAndACommandAfterClose() throws {
        let two = try read("M 0 0 H 10 V 10 Z M 3 3 h 4 v 4 z")
        XCTAssertEqual(two.map(\.start), [p(0, 0), p(3, 3)])
        XCTAssertEqual(two.map(\.closed), [true, true])
        // After `Z` the pen is back at the start, and a line starts a new subpath there.
        let after = try read("M 5 5 l 10 0 z l 0 10")
        XCTAssertEqual(after.count, 2)
        XCTAssertEqual(after[1], PathData.Subpath(start: p(5, 5), segments: [.line(p(5, 15))]))
    }

    func testBadDataSaysWhereItBreaksAndWhatWasExpected() {
        XCTAssertEqual(failure("M 10 10 C 20 x")?.description, "a number after `C` at offset 13")
        XCTAssertEqual(failure("M 10 10 C 20 20 30"), PathData.ParseError(offset: 18, expected: "a number after `C`"))
        XCTAssertEqual(failure("L 1 1"), PathData.ParseError(offset: 0, expected: "`M` to start the path"))
        XCTAssertEqual(failure("   "), PathData.ParseError(offset: 0, expected: "a path, starting with `M`,"))
        XCTAssertEqual(failure("M 0 0 X 1 1"), PathData.ParseError(offset: 6, expected: "a path command (one of M L H V C S Q T A Z)"))
        XCTAssertEqual(failure("M 0 0 Z 4"), PathData.ParseError(offset: 8, expected: "a command after `Z`"))
        XCTAssertEqual(failure("M 0 0 A 5 5 0 2 1 9 9"), PathData.ParseError(offset: 14, expected: "a flag, 0 or 1, after `A`"))
        XCTAssertEqual(failure("M 0 0 l 1 -"), PathData.ParseError(offset: 10, expected: "a number after `l`"))
    }

    // MARK: The shape

    private func scene(_ shapes: String) throws -> Drawing {
        try loadDrawing(text: "size = [400, 300]\n" + shapes, at: package.appendingPathComponent("Examples/hello.toml"))
    }

    private func bytes(_ d: Drawing) throws -> Data {
        try XCTUnwrap(try d.image(at: 0, panels: []).dataProvider?.data as Data?)
    }

    /// A square written in a 10-unit box fills the shape's size as a rect with square corners does.
    func testAPathFillsItsBoxScaledToItsSize() throws {
        let path = try scene("\n[[shape]]\nkind = \"path\"\nd = \"M 0 0 H 10 V 10 H 0 Z\"\nbox = [10, 10]\ncolor = \"blue\"\nat = [200, 150]\nsize = [300, 200]\n")
        let rect = try scene("\n[[shape]]\nkind = \"rect\"\nradius = 0\ncolor = \"blue\"\nat = [200, 150]\nsize = [300, 200]\n")
        XCTAssertEqual(try bytes(path), try bytes(rect))
        // With no box, `d` is in the size's own pixels.
        let pixels = try scene("\n[[shape]]\nkind = \"path\"\nd = \"M 0 0 H 300 V 200 H 0 Z\"\ncolor = \"blue\"\nat = [200, 150]\nsize = [300, 200]\n")
        XCTAssertEqual(try bytes(pixels), try bytes(rect))
    }

    /// A box sets the aspect of a size given as one number; a path with no colour is drawn, as a line; a bad `d`
    /// names the shape and the offset.
    func testThePathShapesBoxLineAndErrors() throws {
        let one = try XCTUnwrap(try scene("\n[[shape]]\nkind = \"path\"\nd = \"M 0 0 L 20 10\"\nbox = [20, 10]\nat = [200, 150]\nsize = 200\n") as? Scene)
        XCTAssertEqual(try XCTUnwrap(one.layout(at: 0).items.first?.outline).h, 100, accuracy: 1e-9)
        let empty = try scene("")
        XCTAssertNotEqual(try bytes(try scene("\n[[shape]]\nkind = \"path\"\nd = \"M 0 0 L 20 10\"\nat = [200, 150]\nsize = 200\n")), try bytes(empty))
        XCTAssertThrowsError(try scene("\n[[shape]]\nkind = \"path\"\nd = \"M 0 0 C 1\"\nat = [200, 150]\nsize = 200\n")) { error in
            XCTAssertEqual("\(error)", "`shape[0].d`: a number after `C` at offset 9")
        }
        XCTAssertThrowsError(try scene("\n[[shape]]\nkind = \"path\"\nd = \"M 0 0\"\nrule = \"odd\"\nat = [0, 0]\nsize = 2\n")) { error in
            XCTAssertEqual("\(error)", "`shape[0].rule` is nonzero or evenodd, not `odd`")
        }
        XCTAssertThrowsError(try scene("\n[[shape]]\nkind = \"path\"\nd = \"M 0 0\"\nbox = [0, 4]\nat = [0, 0]\nsize = 2\n"))
        XCTAssertThrowsError(try scene("\n[[shape]]\nkind = \"path\"\nat = [0, 0]\nsize = 2\n"))
    }
}
