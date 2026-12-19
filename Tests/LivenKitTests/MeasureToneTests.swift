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
        XCTAssertTrue(lines[0].contains("islands under 3500 px²") && lines[0].contains("roughest edge") && lines[0].contains("mean stray"), lines[0])
    }

    /// Each run of tone edge says its length and its mean stray beside its worst: the swell's ring edges, smooth, stray
    /// a hair on average and at most; waved, every run strays on average, so the length-weighted mean of the waved
    /// band reads far above the smooth one's, and no run's mean passes its worst.
    func testEachEdgeSaysItsMeanStrayAndLength() throws {
        let r = try rows()
        let bare = try XCTUnwrap(r[1].tones), waved = try XCTUnwrap(r[2].tones)
        XCTAssertFalse(bare.runs.isEmpty)
        XCTAssertFalse(waved.runs.isEmpty)
        XCTAssertLessThan(bare.meanStray, 0.05)
        XCTAssertGreaterThan(waved.meanStray, 0.2)
        XCTAssertGreaterThan(waved.meanStray, bare.meanStray * 10)
        for run in bare.runs + waved.runs {
            XCTAssertGreaterThanOrEqual(run.length, waved.window)
            XCTAssertLessThanOrEqual(run.mean, run.worst + 1e-9)
            XCTAssertEqual(run.place.value, run.worst)
        }
        XCTAssertEqual(waved.runs.map(\.mean), waved.runs.map(\.mean).sorted(by: >))
        XCTAssertEqual(try XCTUnwrap(waved.runs.first).worst, waved.roughest, accuracy: 1e-9)
        // A ring of the swell runs round the tube, 60 px in radius at least.
        XCTAssertGreaterThan(try XCTUnwrap(waved.runs.map(\.length).max()), 2 * .pi * 60)
        XCTAssertGreaterThanOrEqual(waved.edgeLength, waved.runs.reduce(0) { $0 + $1.length } - 1e-6)
        let lines = SurfaceMeasures.lines(waved)
        XCTAssertTrue(lines.contains { $0.hasPrefix("tone edge runs of ") && $0.contains("on average") }, "\(lines)")
        XCTAssertTrue(lines.contains { $0.contains("mean ") && $0.contains(", worst ") && $0.contains(" over ") }, "\(lines)")
    }

    /// `also` reads another surface's tones beside the measured one's, each reported: the tube named again reads as
    /// the tube does, its columns in the table under its name; a surface the member does not have is refused with
    /// the setting.
    func testAlsoReadsAnotherSurfacesTones() throws {
        var spec = try MeasureSpec(contentsOf: fixtures.appendingPathComponent("tube.measure.toml"))
        spec.also = ["tube"]
        let member = try XCTUnwrap(spec.member)
        let r = try spec.run { setting in try loadDrawing(castMember: member, size: spec.size, with: setting.with) }
        for row in r {
            let own = try XCTUnwrap(row.tones), also = try XCTUnwrap(row.alsoTones.first)
            XCTAssertEqual(row.alsoTones.count, 1)
            XCTAssertEqual(also.islands, own.islands)
            XCTAssertEqual(also.meanStray, own.meanStray, accuracy: 1e-9)
        }
        let lines = spec.lines(r)
        XCTAssertTrue(lines[0].contains("tube islands") && lines[0].contains("tube mean stray"), lines[0])
        XCTAssertEqual(lines.filter { $0.hasPrefix("tone edge runs of ") }.count, 6)

        spec.also = ["nowhere"]
        XCTAssertThrowsError(try spec.run { setting in try loadDrawing(castMember: member, size: spec.size, with: setting.with) }) { error in
            XCTAssertTrue("\(error)".hasPrefix("setting `ridged`: ") && "\(error)".contains("nowhere"), "\(error)")
        }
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

    /// A surface that starts tones down its ramp has an edge where its tone changes and nowhere else: those the start
    /// holds at the last tone are no edges.
    func testAToneStartsEdgesAreWhereItSteps() {
        for (start, smooth) in [(1, false), (2, false), (3, false), (1, true)] {
            let rule = SurfaceTone(threshold: -0.1, tones: 5, smooth: smooth, shineEdge: 0.8, start: start)
            let levels = SurfaceMeasures.toneLevels(rule)
            XCTAssertEqual(levels.count, 4 - start + 1, "start \(start)")
            guard !smooth else { continue }
            var before: (field: Double, tone: Int)?
            for d in stride(from: -0.999, through: 0.999, by: 0.001) {
                let now = (field: SurfaceMeasures.toneField(rule, dot: d, sunk: 0), tone: rule.tone(dot: d) ?? -1)
                if let b = before {
                    let crossed = levels.contains { min(b.field, now.field) < $0 && $0 <= max(b.field, now.field) }
                    XCTAssertEqual(crossed, b.tone != now.tone, "start \(start) at \(d)")
                }
                before = now
            }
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
