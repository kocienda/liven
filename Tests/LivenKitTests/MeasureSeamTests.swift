import XCTest
import simd
@testable import LivenKit

/// `liven measure`'s seams and sweep, held to the fixture `Fixtures/measure/props/measure-seam.toml`: a tube whose top
/// ring faces a cone's bottom ring `gap` px above it, the cone's wall leaning `tilt` degrees out.
final class MeasureSeamTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/measure")

    func run(_ spec: MeasureSpec) throws -> [MeasureRow] {
        try spec.run { setting in try loadDrawing(castMember: try XCTUnwrap(spec.member), size: spec.size, with: setting.with) }
    }

    /// The seam holds both facing rings and nothing else; each vertex of it stands the gap off the other surface and
    /// turns the tilt from it, and flush and straight it is closed and smooth.
    func testTheSeamIsTheGapAndTheTilt() throws {
        let spec = try MeasureSpec(contentsOf: fixtures.appendingPathComponent("seam.measure.toml"))
        XCTAssertEqual(spec.seams, ["upper"])
        XCTAssertEqual(spec.reach, 8)
        let rows = try run(spec)
        let apart = try XCTUnwrap(rows[0].seams.first), flush = try XCTUnwrap(rows[1].seams.first)
        XCTAssertTrue(apart.surface.hasSuffix("/lower") && apart.other.hasSuffix("/upper"), "\(apart.surface) \(apart.other)")
        // Two rings of 96, the far ends left out.
        XCTAssertEqual(apart.vertices, 192)
        XCTAssertEqual(apart.widest, 2, accuracy: 0.05)
        XCTAssertEqual(apart.sharpest, 20, accuracy: 0.5)
        for place in apart.gaps + apart.turns { XCTAssertEqual(place.member.y, place.surface.hasSuffix("/lower") ? 0 : 2, accuracy: 0.01, "\(place)") }
        XCTAssertEqual(flush.widest, 0, accuracy: 0.05)
        XCTAssertEqual(flush.sharpest, 0, accuracy: 0.5)
        let lines = spec.lines(rows)
        XCTAssertTrue(lines[0].contains("widest seam") && lines[0].contains("sharpest seam"), lines[0])
        XCTAssertTrue(lines[1].contains("2.00 px") && lines[1].contains("20.0°"), lines[1])
    }

    /// A reach short of the gap finds no seam.
    func testAReachShortOfTheGapFindsNone() throws {
        var spec = try MeasureSpec(contentsOf: fixtures.appendingPathComponent("seam.measure.toml"))
        spec.reach = 1
        let rows = try run(spec)
        XCTAssertEqual(rows[0].seams.first?.vertices, 0)
        XCTAssertTrue(spec.lines(rows)[1].contains("none"), spec.lines(rows)[1])
    }

    /// A sweep loads every setting at each value, a row a value named by both, and each row reads its own value.
    func testASweepIsARowAValue() throws {
        var spec = try MeasureSpec(contentsOf: fixtures.appendingPathComponent("seam.measure.toml"))
        spec.settings = [spec.settings[0]]
        spec.sweep = try Sweep("gap=0..6/4")
        let rows = try run(spec)
        XCTAssertEqual(rows.map(\.setting), ["apart gap=0", "apart gap=2", "apart gap=4", "apart gap=6"])
        for (row, gap) in zip(rows, [0.0, 2, 4, 6]) { XCTAssertEqual(try XCTUnwrap(row.seams.first).widest, gap, accuracy: 0.05) }
    }

    /// A sweep is read from its one form, and a measure file's seam keys strictly.
    func testTheSweepAndSeamKeysAreReadStrictly() throws {
        let sweep = try Sweep("brow=-0.1..0.1/5")
        XCTAssertEqual(sweep.param, "brow")
        XCTAssertEqual(sweep.values.count, 5)
        XCTAssertEqual(sweep.values[2], 0, accuracy: 1e-12)
        XCTAssertEqual(sweep.values[4], 0.1, accuracy: 1e-12)
        for bad in ["brow", "brow=1..2", "=1..2/3", "brow=a..2/3", "brow=1..2/1"] { XCTAssertThrowsError(try Sweep(bad), bad) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("measure-seam-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let member = fixtures.appendingPathComponent("props/measure-seam.toml").path
        func refusal(_ body: String) -> String {
            let file = folder.appendingPathComponent("x.measure.toml")
            try? "member = \"\(member)\"\nsurface = \"lower\"\n\(body)\n".write(to: file, atomically: true, encoding: .utf8)
            do { _ = try MeasureSpec(contentsOf: file); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal("reach = 4").contains("`reach` is for a seam"), refusal("reach = 4"))
        XCTAssertTrue(refusal("seam = 3").contains("`seam`"))
        XCTAssertTrue(refusal("seam = \"upper\"\nreach = 0").contains("`reach`"))
        XCTAssertTrue(refusal("sweep = \"gap\"").contains("`sweep`"))
        XCTAssertEqual(refusal("seam = [\"upper\"]\nsweep = \"gap=0..4/3\""), "")
    }
}
