import XCTest
import simd
import LivenEngine
@testable import LivenKit

/// `liven measure`'s tones, held to the faults written into `Fixtures/measure/props/measure-tube.toml`: a thin ridge
/// whose under side is a small island of the second tone, and a swell whose band's edges wave.
final class MeasureToneTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/measure")

    func rows() throws -> [MeasureRow] {
        let spec = try MeasureSpec(contentsOf: fixtures.appendingPathComponent("tube.measure.toml"))
        XCTAssertEqual(spec.light, SIMD3(0, 1, 0))
        XCTAssertEqual(spec.area, 3500)
        return try spec.run { setting in try loadDrawing(castMember: try XCTUnwrap(spec.member), size: spec.size, with: setting.with) }
    }

    /// Under a light from above the upright wall is the lit tone, the under sides of the swell and the ridge lean into
    /// the second and the swell's into the third; the ridge's band is an island under the area, just under its middle
    /// 80 px up, and with no ridge there is none there.
    func testTheRidgeIsASmallIslandOfTheSecondTone() throws {
        let r = try rows()
        let ridged = try XCTUnwrap(r[0].tones), bare = try XCTUnwrap(r[1].tones)
        XCTAssertEqual(Set(ridged.counts.keys), [0, 1, 2])
        func nearRidge(_ t: Tones) -> [SurfacePlace] { t.small.filter { $0.member.y > 55 && $0.member.y < 80 } }
        XCTAssertEqual(nearRidge(ridged).count, 1, "\(ridged.small)")
        XCTAssertEqual(try XCTUnwrap(nearRidge(ridged).first).value, 2800, accuracy: 600)
        XCTAssertEqual(nearRidge(bare).count, 0, "\(bare.small)")
        XCTAssertEqual(ridged.islands, bare.islands + 1)
    }

    /// The swell's tone edges are rings, each within a hair of a smooth curve; waved by 4 px twelve times round, they
    /// stray from one by far more, at the swell.
    func testAWavedToneEdgeIsRough() throws {
        let r = try rows()
        let bare = try XCTUnwrap(r[1].tones), waved = try XCTUnwrap(r[2].tones)
        XCTAssertLessThan(bare.roughest, 0.1)
        XCTAssertGreaterThan(waved.roughest, 0.5)
        let worst = try XCTUnwrap(waved.rough.first)
        XCTAssertEqual(worst.member.y, 20, accuracy: 30, "\(worst)")
        // The table carries the islands and the roughest edge.
        let spec = try MeasureSpec(contentsOf: fixtures.appendingPathComponent("tube.measure.toml"))
        let lines = spec.lines(r)
        XCTAssertTrue(lines[0].contains("islands under 3500 px²") && lines[0].contains("roughest edge"), lines[0])
    }

    /// The field whose whole numbers are the tone edges falls on them where `SurfaceTone` steps, for each tone and the
    /// shine.
    func testTheToneFieldsLevelsAreTheSteps() {
        let rule = SurfaceTone(threshold: -0.1, tones: 4, shineEdge: 0.8)
        let levels = SurfaceMeasures.toneLevels(rule)
        XCTAssertEqual(levels.count, 4)
        for d in stride(from: -0.999, through: 0.999, by: 0.001) {
            let field = SurfaceMeasures.toneField(rule, dot: d, sunk: 0)
            let tone = rule.tone(dot: d) ?? -1
            let below = levels.filter { field < $0 }.count, above = levels.count - below
            // The shine is past its level; each tone past as many levels of the steps as it is deep.
            if tone < 0 { XCTAssertEqual(below, 4, "\(d)") } else { XCTAssertEqual(above - 1, tone, "\(d)") }
        }
    }

    /// A surface stepped through its hollows changes tone where a whole hollow is reached, whatever its light's
    /// place, since the painter adds the whole hollows to the light's step: on a flat strip facing the light and sunk
    /// one hollow every 120 px across its 300 px, the tone edges are at 120 and 240 px, where `SurfaceTone` steps.
    func testAHollowsToneEdgesAreWhereItSteps() {
        let rule = SurfaceTone(threshold: 0.3, tones: 3, hollow: 5)
        var points: [SIMD3<Double>] = [], indices: [UInt32] = []
        for x in 0 ... 30 { for y in 0 ... 1 { points.append(SIMD3(Double(x) * 10, Double(y) * 20, 0)) } }
        for x in 0 ..< 30 {
            let a = UInt32(2 * x), b = a + 1, c = a + 2, d = a + 3
            indices += [a, c, b, b, c, d]
        }
        let sunk = points.map { $0.x / 120 }
        let surface = SurfaceReading.Surface(name: "strip", kind: "plain loft", step: 1, points: points,
                                             normals: points.map { _ in SIMD3(0, 0, 1) }, addresses: points.map { _ in .zero },
                                             indices: indices, grid: nil, rings: nil, toMember: nil, scale: 1, tone: rule, sunk: sunk)
        let dots = surface.normals.map { simd_dot($0, SIMD3(0, 0, 1)) }
        let tris = stride(from: 0, to: indices.count, by: 3).map { (Int(indices[$0]), Int(indices[$0 + 1]), Int(indices[$0 + 2])) }
        let edges = SurfaceMeasures.toneFields(rule, dots: dots, sunk: sunk).flatMap {
            SurfaceMeasures.toneEdges(surface, field: $0.field, levels: $0.levels, welded: SurfaceMeasures.weld(points), tris: tris)
        }
        let xs = edges.map { run in run.map(\.point.x).reduce(0, +) / Double(run.count) }.sorted()
        XCTAssertEqual(xs.count, 2, "\(xs)")
        for (x, want) in zip(xs, [120.0, 240.0]) { XCTAssertEqual(x, want, accuracy: 0.01) }
        // Where the tone changes, read vertex by vertex.
        XCTAssertEqual(rule.tone(dot: 1, sunk: 0.99), 0)
        XCTAssertEqual(rule.tone(dot: 1, sunk: 1.01), 1)
    }
}
