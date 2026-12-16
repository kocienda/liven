import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// The cage patches of `Fixtures/cage-join/`: a raised patch written as a cage on a lofted ball and on a wrapped one,
/// its border landed 1 px off the surface, shaded into it by `into` above and plain below. Read from the picture:
/// across the patch's lit border the light steps by little with the join and plainly without it; and from the meshes:
/// no point of a joined patch stands anywhere a plain one's does not, and a warm load is the cold one.
final class CageJoinFixtureTests: XCTestCase {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/cage-join")
    static let movie = folder.appendingPathComponent("join.liven")

    static let loaded: Result<Scene, Error> = Result {
        guard let s = try loadDrawing(scene: movie) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func scene() throws -> Scene { try Self.loaded.get() }

    /// The picture at 0 as rows of luminance, 0 to 255.
    static let picture: Result<(width: Int, rows: [[Double]]), Error> = Result {
        let image = try loaded.get().image(at: 0, panels: [])
        let w = image.width, h = image.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        guard let context = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw LivenError("no context")
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let rows = (0 ..< h).map { y in
            (0 ..< w).map { x -> Double in
                let k = (y * w + x) * 4
                return 0.2126 * Double(bytes[k]) + 0.7152 * Double(bytes[k + 1]) + 0.0722 * Double(bytes[k + 2])
            }
        }
        return (w, rows)
    }

    /// The largest step in light between two neighboring pixels along row `y` from `x0` to `x1`, the patch's lit
    /// border inside it, and the luminance along it for a message.
    func step(row y: Int, from x0: Int, to x1: Int) throws -> (most: Double, seen: [Int]) {
        let rows = try Self.picture.get().rows
        let line = Array(rows[y][x0 ... x1])
        let most = zip(line, line.dropFirst()).map { abs($1 - $0) }.max() ?? 0
        return (most, line.map { Int($0.rounded()) })
    }

    /// The patch's border on each ball, the side facing the light, crossed along three rows: the lofted ball's patch
    /// spans the picture's x from 280 to 340 and the wrapped ball's from 460 to 520, y 30 px each way of its row's
    /// middle, 110 joined and 330 plain.
    let borders: [(name: String, x0: Int, x1: Int)] = [("lofted", 270, 292), ("wrapped", 450, 472)]

    func testTheJoinedBorderStepsLittleAndThePlainOnePlainly() throws {
        for b in borders {
            // Joined, no two neighbors across the border differ by more than the ball's own light does a few px
            // apart (about 1 a px here, 2.4 at most as drawn); plain, the border steps by 5 or more where it is
            // crossed square, the rows through its middle and its lower half (its upper corner is crossed aslant).
            for dy in [-12, 0, 12] {
                let joined = try step(row: 110 + dy, from: b.x0, to: b.x1)
                XCTAssertLessThanOrEqual(joined.most, 3, "\(b.name) joined, \(dy) from the middle: \(joined.seen)")
            }
            for dy in [0, 12] {
                let plain = try step(row: 330 + dy, from: b.x0, to: b.x1)
                XCTAssertGreaterThanOrEqual(plain.most, 5, "\(b.name) plain, \(dy) from the middle: \(plain.seen)")
            }
        }
    }

    func testNoPointMoves() throws {
        let s = try scene()
        func shape(_ name: String) throws -> Int {
            guard case .shape(let n)? = s.named[name] else { throw LivenError("no shape `\(name)`") }
            return n
        }
        for ball in ["ball", "wrap"] {
            let joined = try XCTUnwrap(s.rootedMeshes[try shape("joined/\(ball)-joined")])
            let plain = try XCTUnwrap(s.rootedMeshes[try shape("plain/\(ball)-plain")])
            XCTAssertNotNil(joined.cage?.joining, ball)
            XCTAssertNil(plain.cage?.joining, ball)
            XCTAssertEqual(joined.cage?.cage.points, plain.cage?.cage.points, ball)
            XCTAssertEqual(joined.mesh.positions, plain.mesh.positions, ball)
            XCTAssertNotEqual(joined.mesh.normals, plain.mesh.normals, ball)
        }
    }

    func testAWarmLoadIsTheColdOne() throws {
        let text = try String(contentsOf: Self.movie, encoding: .utf8)
        let memory = LoadMemory()
        _ = try loadDrawing(text: text, at: Self.movie, memory: memory)
        let edited = text.replacingOccurrences(of: "with = { joined = 0 }", with: "with = { joined = 0, meld = 5 }")
            .replacingOccurrences(of: "at = [400, 110]", with: "at = [400, 112]")
        XCTAssertNotEqual(edited, text)
        let warm = try XCTUnwrap(try loadDrawing(text: edited, at: Self.movie, memory: memory) as? Scene)
        let cold = try XCTUnwrap(try loadDrawing(text: edited, at: Self.movie) as? Scene)
        for (n, made) in cold.rootedMeshes where made.cage != nil {
            XCTAssertEqual(warm.rootedMeshes[n]?.cage?.joining, made.cage?.joining)
            XCTAssertEqual(warm.rootedMeshes[n]?.mesh.normals, made.mesh.normals)
        }
        let a = try XCTUnwrap(try warm.image(at: 0, panels: []).dataProvider?.data as Data?)
        let b = try XCTUnwrap(try cold.image(at: 0, panels: []).dataProvider?.data as Data?)
        XCTAssertEqual(a, b)
    }
}
