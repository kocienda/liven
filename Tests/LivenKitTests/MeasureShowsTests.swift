import XCTest
import simd
import LivenEngine
@testable import LivenKit

/// `liven measure`'s shows-through: the vertices of a surface under the measured one that a view sees with the
/// measured surface behind them. Held on `Fixtures/measure/shows.liven`, the dipped ball with its skin dipped 12 px,
/// so the ball stands 8 px through the skin at its front in a cap whose edge is where `104 - 12 * bump²` meets 100,
/// 13 degrees from the dip's middle.
final class MeasureShowsTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/measure")

    func reading() throws -> SurfaceReading {
        try XCTUnwrap(try loadDrawing(scene: fixtures.appendingPathComponent("shows.liven")) as? Scene).surfaceReading(at: 0)
    }

    /// How many of the ball's vertices lie within `degrees` of the dip's middle, measured as the skin's bump is, in
    /// degrees down from the top and round from the member's left.
    func ballVertices(_ ball: SurfaceReading.Surface, within degrees: Double) -> Int {
        ball.points.indices.filter { i in
            let m = ball.memberPoint(i), r = simd_length(m)
            guard r > 1 else { return false }
            let down = acos(max(-1, min(1, m.y / r))) * 180 / .pi - 90
            let round = atan2(m.z, m.x) * 180 / .pi - 90
            return (down * down + round * round).squareRoot() < degrees
        }.count
    }

    /// From the front, the ball's cap shows through the skin: every vertex well inside the cap's edge and none well
    /// outside it, the farthest the 8 px the cap stands through at its middle. From behind nothing shows, since the cap
    /// lies behind the ball itself, and with no dip nothing shows from either way.
    func testTheCapShowsFromTheFrontAndNotFromBehind() throws {
        let r = try reading()
        let skin = try r.surface(called: "through/skin"), ball = try r.surface(called: "through/ball")
        let front = SurfaceMeasures.shows(through: skin, over: [ball], sight: SurfaceSight(r, measured: skin, from: [SIMD3(0, 0, 1)]))
        let inside = ballVertices(ball, within: 11), outside = ballVertices(ball, within: 15)
        XCTAssertGreaterThan(inside, 10)
        XCTAssertGreaterThanOrEqual(front.count, inside)
        XCTAssertLessThanOrEqual(front.count, outside)
        XCTAssertEqual(front.under.map(\.name), ["through/ball"])
        XCTAssertEqual(front.under[0].count, front.count)
        XCTAssertEqual(front.deepest, 8, accuracy: 0.3)
        let worst = try XCTUnwrap(front.worst.first)
        XCTAssertEqual(simd_distance(worst.member, SIMD3(0, 0, 100)), 0, accuracy: 2)
        for place in front.worst {
            XCTAssertGreaterThan(place.member.z, 95, "\(place)")
        }

        let behind = SurfaceMeasures.shows(through: skin, over: [ball], sight: SurfaceSight(r, measured: skin, from: [SIMD3(0, 0, -1)]))
        XCTAssertEqual(behind.count, 0)
        XCTAssertTrue(behind.worst.isEmpty)

        let levelSkin = try r.surface(called: "level/skin"), levelBall = try r.surface(called: "level/ball")
        let ways: [SIMD3<Double>] = [SIMD3(0, 0, 1), SIMD3(0, 0, -1), SIMD3(1, 0, 0)]
        XCTAssertEqual(SurfaceMeasures.shows(through: levelSkin, over: [levelBall], sight: SurfaceSight(r, measured: levelSkin, from: ways)).count, 0)
    }

    /// `depth` is how far behind a vertex the skin is looked for: at 4 px the cap's middle, 8 px in front of the skin,
    /// is not counted, and only its rim, within 4 px, is.
    func testDepthBoundsHowFarInFrontAVertexIsCounted() throws {
        let r = try reading()
        let skin = try r.surface(called: "through/skin"), ball = try r.surface(called: "through/ball")
        let sight = SurfaceSight(r, measured: skin, from: [SIMD3(0, 0, 1)])
        let whole = SurfaceMeasures.shows(through: skin, over: [ball], sight: sight)
        let shallow = SurfaceMeasures.shows(through: skin, over: [ball], sight: sight, depth: 4)
        XCTAssertGreaterThan(shallow.count, 0)
        XCTAssertLessThan(shallow.count, whole.count)
        XCTAssertLessThanOrEqual(shallow.deepest, 4)
        XCTAssertGreaterThan(ballVertices(ball, within: 6), 0)
        for place in shallow.worst {
            XCTAssertGreaterThan(simd_distance(place.member, SIMD3(0, 0, 100)), 4, "\(place)")
        }
    }

    /// A measure file's `depth` is a length above 0, read only beside `over` and `from`, and the measure it runs
    /// counts what shows through by it.
    func testAMeasureFileReadsDepth() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("measure-shows-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let member = fixtures.appendingPathComponent("props/measure-ball.toml").path
        func spec(_ text: String) throws -> MeasureSpec {
            let file = folder.appendingPathComponent("ball.measure.toml")
            try "member = \"\(member)\"\nsurface = \"skin\"\n\(text)\n[with]\ndip = 12\n".write(to: file, atomically: true, encoding: .utf8)
            return try MeasureSpec(contentsOf: file)
        }
        XCTAssertEqual(try spec("over = \"ball\"\nfrom = [0, 0, 1]").depth, 30)
        XCTAssertEqual(try spec("over = \"ball\"\nfrom = [0, 0, 1]\ndepth = 4").depth, 4)
        for bad in ["over = \"ball\"\nfrom = [0, 0, 1]\ndepth = 0", "over = \"ball\"\nfrom = [0, 0, 1]\ndepth = \"deep\"",
                    "over = \"ball\"\ndepth = 4", "from = [0, 0, 1]\ndepth = 4"] {
            XCTAssertThrowsError(try spec(bad), bad) { XCTAssertTrue("\($0)".contains("`depth`"), "\($0)") }
        }

        let load: (MeasureSpec.Setting) throws -> Drawing = { try loadDrawing(castMember: URL(fileURLWithPath: member), with: $0.with) }
        let deep = try spec("over = \"ball\"\nfrom = [0, 0, 1]")
        let shallow = try spec("over = \"ball\"\nfrom = [0, 0, 1]\ndepth = 4")
        let deepRows = try deep.run(load: load)
        let deepShows = try XCTUnwrap(deepRows[0].shows), shallowShows = try XCTUnwrap(try shallow.run(load: load)[0].shows)
        XCTAssertGreaterThan(deepShows.count, shallowShows.count)
        XCTAssertGreaterThan(shallowShows.count, 0)
        XCTAssertEqual(deepShows.deepest, 8, accuracy: 0.3)
        let lines = deep.lines(deepRows)
        XCTAssertTrue(lines.contains { $0.hasPrefix("shows through ") && $0.contains("skin") }, "\(lines)")
    }
}
