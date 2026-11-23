import XCTest
@testable import LivenKit

/// What `--guides` draws: each path's anchors and control points in the frame's coordinates, through its box, its
/// size, its tilt and its group, and each move's `along` as the line it travels; and the frame they are drawn over.
final class GuidesTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    private func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: "size = [400, 300]\nend = 3\n" + text, at: url) as? Scene)
    }

    /// A curve written in a 100 box, drawn 200 by 100 at the frame's centre: x doubles about it and y keeps its scale.
    private let curve = "\n[[shape]]\nkind = \"path\"\nid = \"wave\"\nd = \"M 0 50 C 25 0 75 100 100 50\"\nbox = [100, 100]\nat = [200, 150]\nsize = [200, 100]\n"

    private func assertPoint(_ p: CGPoint?, _ x: Double, _ y: Double, file: StaticString = #filePath, line: UInt = #line) {
        guard let p else { return XCTFail("no point", file: file, line: line) }
        XCTAssertEqual(p.x, x, accuracy: 1e-9, file: file, line: line)
        XCTAssertEqual(p.y, y, accuracy: 1e-9, file: file, line: line)
    }

    func testAPathsAnchorsAndControlsAreInTheFrame() throws {
        let g = try scene(curve).guides(at: 0)
        XCTAssertEqual(g.paths.count, 1)
        XCTAssertEqual(g.paths[0].address, try SceneFile.Address(parsing: "shape[0]"))
        let points = try XCTUnwrap(g.paths[0].subpaths.first)
        XCTAssertEqual(points.count, 2)
        assertPoint(points[0].anchor, 100, 150)
        XCTAssertNil(points[0].incoming)
        assertPoint(points[0].outgoing, 150, 100)
        assertPoint(points[1].incoming, 250, 200)
        assertPoint(points[1].anchor, 300, 150)
        XCTAssertNil(points[1].outgoing)
        XCTAssertTrue(g.tracks.isEmpty)
    }

    func testATiltAndAGroupPlaceThePoints() throws {
        // Turned a quarter: the start, 100 left of the centre, is 100 above it.
        let turned = try scene(curve + "tilt = 90\n").guides(at: 0)
        assertPoint(turned.paths[0].subpaths[0][0].anchor, 200, 50)
        // In a group at [50, 20]: the shape's place is in the group's space.
        let grouped = try scene("\n[group.lifted]\nat = [50, 20]\n" + curve + "in = \"lifted\"\n").guides(at: 0)
        assertPoint(grouped.paths[0].subpaths[0][0].anchor, 150, 170)
    }

    func testAClosedSubpathListsItsFirstPointOnceAndAQuadsControlServesBothEnds() throws {
        let closed = "\n[[shape]]\nkind = \"path\"\nd = \"M 0 0 L 100 0 Q 100 100 0 100 L 0 0 Z\"\nat = [200, 150]\nsize = [100, 100]\n"
        let points = try XCTUnwrap(try scene(closed).guides(at: 0).paths.first?.subpaths.first)
        XCTAssertEqual(points.map(\.anchor), [CGPoint(x: 150, y: 100), CGPoint(x: 250, y: 100), CGPoint(x: 150, y: 200)])
        assertPoint(points[1].outgoing, 250, 200)
        assertPoint(points[2].incoming, 250, 200)
        XCTAssertNil(points[0].incoming)
    }

    func testAHiddenPathAndABooleanHaveNoPoints() throws {
        XCTAssertTrue(try scene(curve + "hide = true\n").guides(at: 0).paths.isEmpty)
        let made = "\n[[shape]]\nkind = \"rect\"\nid = \"a\"\nat = [150, 150]\nsize = [100, 100]\nhide = true\n"
            + "\n[[shape]]\nkind = \"rect\"\nid = \"b\"\nat = [200, 150]\nsize = [100, 100]\nhide = true\n"
            + "\n[[shape]]\nkind = \"path\"\nop = \"union\"\nof = [\"a\", \"b\"]\n"
        XCTAssertTrue(try scene(made).guides(at: 0).paths.isEmpty)
    }

    func testAMoveAlongAPathIsItsTrack() throws {
        // Along path data, laid from where the dot stands as the move starts.
        let data = "\n[[shape]]\nkind = \"disc\"\nat = [50, 100]\nsize = [10, 10]\nmove = { at = 1, dur = 1, along = \"M 0 0 L 300 0\" }\n"
        let track = try XCTUnwrap(try scene(data).guides(at: 0).tracks.first)
        XCTAssertEqual(track.address, try SceneFile.Address(parsing: "shape[0]"))
        assertPoint(track.points.first, 50, 100)
        assertPoint(track.points.last, 350, 100)
        // Along a named path: the path's own outline, from its start to its end.
        let named = curve + "\n[[shape]]\nkind = \"disc\"\nat = [100, 150]\nsize = [10, 10]\nmove = { at = 1, dur = 1, along = \"wave\" }\n"
        let road = try XCTUnwrap(try scene(named).guides(at: 0).tracks.first)
        XCTAssertEqual(road.points.first!.x, 100, accuracy: 1e-6)
        XCTAssertEqual(road.points.first!.y, 150, accuracy: 1e-6)
        XCTAssertEqual(road.points.last!.x, 300, accuracy: 1e-6)
        XCTAssertEqual(road.points.last!.y, 150, accuracy: 1e-6)
    }

    /// A path worked out in each frame has its points where the formula puts it.
    func testTheGuidesFollowAFrameFormula() throws {
        let s = try scene(curve + "frame = { at = \"= pose + [t * 100, 0]\" }\n")
        let at0 = try XCTUnwrap(s.guides(at: 0).paths.first?.subpaths.first)
        let at1 = try XCTUnwrap(s.guides(at: 1).paths.first?.subpaths.first)
        XCTAssertEqual(at0.count, at1.count)
        for (a, b) in zip(at0, at1) {
            assertPoint(b.anchor, Double(a.anchor.x) + 100, Double(a.anchor.y))
        }
        assertPoint(at0[0].anchor, 100, 150)
    }

    private func pixel(_ image: CGImage, _ x: Int, _ y: Int) -> [UInt8] {
        var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let ctx = CGContext(data: &data, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let i = (y * image.width + x) * 4
        return Array(data[i..<i + 3])
    }

    func testTheGuidesAreDrawnOverTheFrameInTheirOwnColourAtAnyScale() throws {
        let s = try scene(curve + "stroke = \"#ffffff\"\ncolor = \"#ffffff\"\n")
        let plain = try s.image(at: 0, scale: 1, ground: true)
        let off = try s.image(at: 0, scale: 1, ground: true, guides: false)
        XCTAssertEqual(pixel(off, 150, 100), pixel(plain, 150, 100))
        // The control point of the start, off the curve, and the start's anchor.
        let on = try s.image(at: 0, scale: 1, ground: true, guides: true)
        XCTAssertEqual(pixel(on, 150, 100), [255, 26, 191])
        XCTAssertEqual(pixel(on, 100, 150), [255, 26, 191])
        XCTAssertNotEqual(pixel(plain, 150, 100), [255, 26, 191])
        // At twice the size the points are where the frame's are, twice as far.
        let big = try s.image(at: 0, scale: 2, ground: true, guides: true)
        XCTAssertEqual(big.width, 800)
        XCTAssertEqual(pixel(big, 300, 200), [255, 26, 191])
        // A strip draws them over each frame.
        let strip = try s.strip(from: 0, to: 1, count: 2, guides: true)
        XCTAssertNotEqual(try s.strip(from: 0, to: 1, count: 2).dataProvider?.data, strip.dataProvider?.data)
    }
}
