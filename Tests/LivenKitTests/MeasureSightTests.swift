import XCTest
import simd
import LivenEngine
@testable import LivenKit

/// `liven measure`'s `from`: a measure counts only what is seen from one of the ways given, so a fault that lies where
/// no view shows it, inside the head or behind the thing, is left out. Held on the dipped ball of `Fixtures/measure/`,
/// whose skin dips 2 px inside the ball at its front.
final class MeasureSightTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/measure")

    func reading() throws -> SurfaceReading {
        try XCTUnwrap(try loadDrawing(scene: fixtures.appendingPathComponent("ball.liven")) as? Scene).surfaceReading(at: 0)
    }

    /// Seen from the front, the ball standing through the dip is seen and counted, -2 px at the dip's middle. Seen
    /// from behind, the dip's place on the ball lies behind the ball itself, so nothing is under the floor and the
    /// least is the 4 px the skin stands off it everywhere else.
    func testTheDipIsCountedFromTheFrontAndNotFromBehind() throws {
        let r = try reading()
        let skin = try r.surface(called: "dipped/skin"), ball = try r.surface(called: "dipped/ball")
        let front = SurfaceSight(r, measured: skin, from: [SIMD3(0, 0, 1)])
        let seenFront = SurfaceMeasures.clearance(of: skin, over: [ball], floor: 0, sight: front)
        XCTAssertEqual(seenFront.least, -2, accuracy: 0.1)
        XCTAssertGreaterThan(seenFront.under, 0)
        XCTAssertEqual(simd_distance(try XCTUnwrap(seenFront.worst.first).member, SIMD3(0, 0, 98)), 0, accuracy: 0.5)

        let behind = SurfaceSight(r, measured: skin, from: [SIMD3(0, 0, -1)])
        let seenBehind = SurfaceMeasures.clearance(of: skin, over: [ball], floor: 0, sight: behind)
        XCTAssertEqual(seenBehind.under, 0)
        XCTAssertEqual(seenBehind.least, 4, accuracy: 0.1)
        XCTAssertLessThan(seenBehind.vertices, skin.points.count)

        // Both ways together see what either sees.
        let both = SurfaceSight(r, measured: skin, from: [SIMD3(0, 0, -1), SIMD3(0, 0, 1)])
        XCTAssertEqual(SurfaceMeasures.clearance(of: skin, over: [ball], floor: 0, sight: both).least, -2, accuracy: 0.1)
    }

    /// From the front, a vertex of the skin's front half is seen but in the dip, which lies inside the ball, and one of
    /// its back half, behind the ball, is not; with no way given, every vertex is.
    func testAVertexIsSeenWhereNothingStandsBetweenItAndTheViewer() throws {
        let r = try reading()
        let skin = try r.surface(called: "dipped/skin")
        let seen = SurfaceSight(r, measured: skin, from: [SIMD3(0, 0, 1)]).seen(skin)
        var front = 0, back = 0, frontSeen = 0, backSeen = 0
        for i in skin.points.indices {
            let m = skin.memberPoint(i), z = m.z
            if z > 20, simd_distance(m, SIMD3(0, 0, 100)) > 40 { front += 1; if seen[i] { frontSeen += 1 } }
            if z < -20 { back += 1; if seen[i] { backSeen += 1 } }
        }
        XCTAssertGreaterThan(front, 0)
        XCTAssertEqual(frontSeen, front)
        XCTAssertGreaterThan(back, 0)
        XCTAssertEqual(backSeen, 0)
        XCTAssertTrue(SurfaceSight(r, measured: skin, from: []).seen(skin).allSatisfy { $0 })
    }

    /// A measure file's `from` is one way or a list of them, refused otherwise with the file and the key named, and
    /// the measure it runs says how much of the surface was seen.
    func testAMeasureFileReadsFrom() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("measure-sight-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let member = fixtures.appendingPathComponent("props/measure-ball.toml").path
        func spec(_ from: String) throws -> MeasureSpec {
            let file = folder.appendingPathComponent("ball.measure.toml")
            try "member = \"\(member)\"\nsurface = \"skin\"\nover = \"ball\"\n\(from)\n".write(to: file, atomically: true, encoding: .utf8)
            return try MeasureSpec(contentsOf: file)
        }
        XCTAssertEqual(try spec("from = [0, 0, 1]").from, [SIMD3(0, 0, 1)])
        XCTAssertEqual(try spec("from = [[0, 0, 1], [1, 0, 0]]").from, [SIMD3(0, 0, 1), SIMD3(1, 0, 0)])
        XCTAssertEqual(try spec("").from, [])
        for bad in ["from = [0, 0]", "from = [0, 0, 0]", "from = \"front\"", "from = [[0, 0, 1], 2]", "from = []"] {
            XCTAssertThrowsError(try spec(bad), bad) { XCTAssertTrue("\($0)".contains("`from`"), "\($0)") }
        }

        let file = try spec("from = [0, 0, 1]")
        let rows = try file.run { try loadDrawing(castMember: URL(fileURLWithPath: member), with: $0.with) }
        let seen = try XCTUnwrap(rows[0].seen)
        XCTAssertGreaterThan(seen.0, 0)
        XCTAssertLessThan(seen.0, seen.1)
        XCTAssertEqual(try XCTUnwrap(rows[0].clearance).least, -2, accuracy: 0.1)
        XCTAssertTrue(file.lines(rows)[0].hasPrefix("seen from [0, 0, 1]:"), file.lines(rows)[0])
    }
}
