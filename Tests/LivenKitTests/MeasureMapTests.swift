import XCTest
import simd
@testable import LivenKit

/// `liven measure`'s tone map, held to the band of `Fixtures/measure/props/measure-tube.toml`'s swell seen from the
/// front: drawn clean, and drawn ragged by `rag`, which puts six thin tongues on each of its edges, two of them in
/// view.
final class MeasureMapTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/measure")

    func rows(step: Double? = nil) throws -> (MeasureSpec, [MeasureRow]) {
        var spec = try MeasureSpec(contentsOf: fixtures.appendingPathComponent("band.measure.toml"))
        if let step { spec.map?.step = step }
        let member = try XCTUnwrap(spec.member)
        return (spec, try spec.run { setting in try loadDrawing(castMember: member, size: spec.size, with: setting.with) })
    }

    /// The map is the band as text: from the front under a light from above, the upright wall over the swell is its
    /// lit tone, the swell's under side its second and third, and nothing else is in the box; the clean band's rows are
    /// each one tone across the tube, and the ragged band's are not.
    func testTheMapDrawsTheBandAsText() throws {
        let (spec, r) = try rows()
        let clean = try XCTUnwrap(r[0].map), ragged = try XCTUnwrap(r[1].map)
        XCTAssertEqual(clean.spec.columns, 64)
        XCTAssertEqual(clean.surfaces, ["measure-tube#1/tube"])
        for row in clean.rows + ragged.rows {
            XCTAssertEqual(row.count, 64)
            XCTAssertFalse(row.contains("#"), row)
        }
        let middles = clean.rows.map { $0[$0.index($0.startIndex, offsetBy: 32)] }
        XCTAssertEqual(middles.first, "0")
        XCTAssertTrue(middles.contains("2"), "\(clean.rows)")
        // Down the middle the tones go 0, then 1, then 2, then back to 1, each once.
        var runs: [Character] = []
        for c in middles where runs.last != c { runs.append(c) }
        XCTAssertEqual(runs, ["0", "1", "2", "1"], "\(clean.rows)")
        func mixed(_ m: ToneMap) -> Int { m.rows.filter { Set($0.filter(\.isNumber)).count > 1 }.count }
        XCTAssertEqual(mixed(clean), 0, "\(clean.rows)")
        XCTAssertGreaterThan(mixed(ragged), 2, "\(ragged.rows)")
        let lines = spec.lines(r)
        XCTAssertTrue(lines[0].contains("map mean stray") && lines[0].contains("map tongues") && lines[0].contains("map islands"), lines[0])
        XCTAssertTrue(lines.contains { $0.hasPrefix("tone map of measure-tube#1/tube from [0, 0, 1]") }, "\(lines)")
        XCTAssertTrue(lines.contains { $0.hasPrefix("band in the map at 1.00 px: ") && $0.contains("tongues past 1.50 px") }, "\(lines)")
    }

    /// At every step the map's numbers were settled on, and at the step a file gets unless it says, the ragged band
    /// ranks worse than the clean one: its edges stray more on average and it has tongues where the clean one has
    /// none. Every listed edge is at least a window long, roughest on average first, its mean no more than its worst.
    func testTheRaggedBandRanksWorseAtEveryStep() throws {
        for step in [0.5, 1, 2] {
            let (_, r) = try rows(step: step)
            let clean = try XCTUnwrap(r[0].map), ragged = try XCTUnwrap(r[1].map)
            XCTAssertLessThan(clean.meanStray, 0.05, "step \(step)")
            XCTAssertEqual(clean.tongues, 0, "step \(step)")
            XCTAssertGreaterThan(ragged.meanStray, clean.meanStray + 0.2, "step \(step)")
            XCTAssertGreaterThanOrEqual(ragged.tongues, 4, "step \(step)")
            XCTAssertGreaterThan(ragged.worst, clean.worst, "step \(step)")
            XCTAssertEqual(ragged.edges.map(\.mean), ragged.edges.map(\.mean).sorted(by: >))
            for e in clean.edges + ragged.edges {
                XCTAssertGreaterThanOrEqual(e.length, 24)
                XCTAssertLessThanOrEqual(e.mean, e.worst + 1e-9)
            }
            XCTAssertEqual(ragged.tongues >= ragged.edges.reduce(0) { $0 + $1.tongues }, true)
        }
    }

    /// A tongue is a stretch of edge straying past the size, two less than half a window apart one.
    func testATongueIsAStretchStrayingPastItsSize() {
        let run = (0 ..< 100).map { SIMD3(Double($0), 0, 0) }
        let strays = (0 ..< 100).map { i -> (Int, Double) in (i, [20, 21, 30, 70].contains(i) ? 2 : 0.1) }
        XCTAssertEqual(SurfaceMeasures.tongueCount(run, strays: strays, size: 1.5, window: 24), 2)
        XCTAssertEqual(SurfaceMeasures.tongueCount(run, strays: strays, size: 2.5, window: 24), 0)
    }

    func testATongueAcrossALoopsStartIsOne() {
        // A closed run of 100 points round a circle, its last point its first again, straying at both ends of the list.
        let r = 100 / (2 * Double.pi)
        let ring = (0 ..< 100).map { k -> SIMD3<Double> in let a = Double(k) / 100 * 2 * .pi; return SIMD3(r * cos(a), r * sin(a), 0) }
        let loop = ring + [ring[0]]
        let strays = (0 ..< 100).map { i -> (Int, Double) in (i, [1, 2, 97, 98, 50].contains(i) ? 2 : 0.1) }
        XCTAssertEqual(SurfaceMeasures.tongueCount(loop, strays: strays, size: 1.5, window: 24), 2)
        XCTAssertEqual(SurfaceMeasures.tongueCount(Array(ring), strays: strays, size: 1.5, window: 24), 3)
    }
}
