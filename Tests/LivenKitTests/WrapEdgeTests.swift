import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// The wrapped egg (`Fixtures/wrap-edges/`): the relief edges egg's loft under a skin wrapped 2 px off it. A wrap that
/// close to one smooth loft should draw as the loft draws, so each tone edge of the skin, across its own surface at
/// the egg's limb and across a pointed relief over it, is read off the picture and held to one smooth curve, by a
/// measure the loft's own edges pass.
final class WrapEdgeTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")

    /// The movie `movie` of the fixture with its sprite drawn `size` px tall at `at`, loaded from a copy in a temporary
    /// folder beside copies of the wrapped egg and the relief edges egg. With `loft` the sprite is the relief edges
    /// egg, the loft alone, with the params `loft` gives.
    func loadSized(_ movie: String, size: Double, at: [Double]?, loft: String? = nil) throws -> Scene {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("wrap-edges-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        for member in ["wrap-edges/props/wrap-egg.toml", "relief-edges/props/rag-egg.toml"] {
            let from = fixtures.appendingPathComponent(member)
            try FileManager.default.copyItem(at: from, to: dir.appendingPathComponent("props/\(from.lastPathComponent)"))
        }
        let text = try String(contentsOf: fixtures.appendingPathComponent("wrap-edges/\(movie)"), encoding: .utf8)
        let lines = text.components(separatedBy: "\n").map { line -> String in
            if line == "size = 3000" { return "size = \(size)" }
            if let at, line.hasPrefix("at = ") { return "at = [\(at[0]), \(at[1])]" }
            if loft != nil, line.hasPrefix("cast-member = ") { return "cast-member = \"rag-egg\"" }
            if let loft, line.hasPrefix("with = ") { return "with = \(loft)" }
            return line
        }
        try lines.joined(separator: "\n").write(to: dir.appendingPathComponent(movie), atomically: true, encoding: .utf8)
        return try XCTUnwrap(try loadDrawing(scene: dir.appendingPathComponent(movie)) as? Scene)
    }

    func picture(_ s: Scene) throws -> LookBitmap {
        try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
    }

    func rgb(_ b: LookBitmap, _ x: Int, _ y: Int) -> SIMD3<Int> {
        let i = (y * b.width + x) * 4
        return SIMD3(Int(b.bytes[i]), Int(b.bytes[i + 1]), Int(b.bytes[i + 2]))
    }

    func near(_ a: SIMD3<Int>, _ b: SIMD3<Int>, within: Int = 6) -> Bool {
        simd_reduce_max(simd_abs(a &- b)) <= within
    }

    /// The tone edges in `box`, line by line, a line a column or, with `rows`, a row: a pixel is the lit skin's when
    /// each channel is within 6 of the tone at the box's top-left corner, and every other pixel is another tone or
    /// the ground. For each line, scanning down a column or along a row, the place of each change between the two; the
    /// result's `k`th list is each line's `k`th change. Only a line with as many changes as most lines that have any is
    /// read, so the `k`th change is one edge across the run, and it is nil in every list for any other line.
    func edges(_ b: LookBitmap, in box: CGRect, rows: Bool = false) -> [[Double?]] {
        let host = rgb(b, Int(box.minX), Int(box.minY))
        let lines = rows ? Int(box.minY) ..< Int(box.maxY) : Int(box.minX) ..< Int(box.maxX)
        let along = rows ? Int(box.minX) ..< Int(box.maxX) : Int(box.minY) ..< Int(box.maxY)
        func lit(_ line: Int, _ place: Int) -> Bool { near(rows ? rgb(b, place, line) : rgb(b, line, place), host) }
        var found: [[Double]] = []
        for line in lines {
            var changes: [Double] = []
            var was = lit(line, along.lowerBound)
            for place in along.dropFirst() {
                let now = lit(line, place)
                if now != was { changes.append(Double(place)) }
                was = now
            }
            found.append(changes)
        }
        let counts = Dictionary(grouping: found.map(\.count).filter { $0 > 0 }, by: { $0 })
        let usual = counts.max { $0.value.count < $1.value.count }?.key ?? 0
        return (0 ..< usual).map { k in found.map { $0.count == usual ? $0[k] : nil } }
    }

    /// How far the edge `ys`, one place a line, strays from a smooth curve: about each line with a value, a
    /// least-squares cubic through the values in the `window` lines centered on it, where two thirds or more have
    /// one, and the largest distance of the center's value from it. The first and last `window / 2` valued lines, the
    /// edge's tips, are no center. A wave shorter than the window strays from the cubic by about its depth, so the
    /// window is what says how long a wave the measure sees.
    func residual(_ ys: [Double?], window: Int) -> Double {
        let valued = ys.indices.filter { ys[$0] != nil }
        let half = window / 2
        guard valued.count > 2 * half else { return 0 }
        var worst = 0.0
        for c in valued[half ..< valued.count - half] {
            let points = (max(0, c - half) ... min(ys.count - 1, c + half)).compactMap { x in ys[x].map { (Double(x - c) / Double(half), $0) } }
            guard 3 * points.count >= 2 * window, let fit = cubic(points) else { continue }
            worst = max(worst, abs(ys[c]! - fit))
        }
        return worst
    }

    /// The value at 0 of the least-squares cubic through `points`.
    func cubic(_ points: [(Double, Double)]) -> Double? {
        var m = simd_double4x4(0), v = SIMD4<Double>(repeating: 0)
        for (x, y) in points {
            let row = SIMD4<Double>(1, x, x * x, x * x * x)
            m += simd_double4x4(rows: [row * row.x, row * row.y, row * row.z, row * row.w])
            v += row * y
        }
        guard abs(m.determinant) > 1e-12 else { return nil }
        return (m.inverse * v).x
    }

    /// The edge `ys` with its pixel steps smoothed away: at each line, the value there of the least-squares cubic
    /// through the values in the 31 lines centered on it, nil where fewer than 27 of them have one, as at an edge's
    /// tips. A wave tens of px long is kept; the half px a pixel's edge strays by is not.
    func smoothed(_ ys: [Double?]) -> [Double?] {
        ys.indices.map { c in
            let points = (max(0, c - 15) ... min(ys.count - 1, c + 15)).compactMap { x in ys[x].map { (Double(x - c) / 15, $0) } }
            return points.count >= 27 ? cubic(points) : nil
        }
    }

    /// How far the edge `ys` strays from the edge `others`, read in a box of the same size about the same address of
    /// another surface, apart from where the two stand: both smoothed, the difference between them at every line
    /// where each has a value, and its largest distance from the one least-squares cubic through all of it. The two
    /// surfaces differ by a small depth, which moves and scales an edge a little along its whole run and is what the
    /// cubic takes out; a wave on one that the other does not have stays.
    func strays(_ ys: [Double?], from others: [Double?]) -> Double {
        let a = smoothed(ys), b = smoothed(others)
        let lines = a.indices.filter { $0 < b.count && a[$0] != nil && b[$0] != nil }
        guard lines.count >= 20, let first = lines.first, let last = lines.last else { return .infinity }
        let middle = Double(first + last) / 2, half = Double(last - first) / 2
        let apart = lines.map { ((Double($0) - middle) / half, a[$0]! - b[$0]!) }
        var worst = 0.0
        for (x, d) in apart {
            guard let fit = cubic(apart.map { ($0.0 - x, $0.1) }) else { return .infinity }
            worst = max(worst, abs(d - fit))
        }
        return worst
    }

    /// The window a tone edge is read by, in lines, at `size` px: 241 at 3,000, wide enough that a wave 160 px long
    /// lies inside it, and in step with the size drawn, never under the 31 a relief's edge is read by.
    func window(size: Double) -> Int {
        max(31, Int(241 * size / 3000) | 1)
    }

    /// Where the egg's address `[0.55, 0]`, the pointed relief's own, is seen in the picture, with a box about it: 250
    /// px across either way and 200 up and down at 3,000 px, in step with the size drawn, held to the picture.
    func reliefBox(_ s: Scene, size: Double) throws -> CGRect {
        let egg = try XCTUnwrap(s.actors.indices.first { s.named["x/egg"] == .shape($0) })
        let place = try XCTUnwrap(s.formPlaces[egg]), part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
        let loft = try XCTUnwrap(XCTUnwrap(s.rootedMeshes[egg]).loft)
        let seen = try XCTUnwrap(s.formLens(at: 0).seen(part.moved(loft.point(at: SurfaceAddress(0.55, 0))))).point
        let k = size / 3000, across = 250 * k, up = 200 * k
        let frame = CGRect(x: 0, y: 0, width: s.env.width, height: s.env.height)
        return CGRect(x: seen.x - across, y: seen.y - up, width: 2 * across, height: 2 * up).intersection(frame).integral
    }

    /// The box the limb's tone edge is read in: about the picture's middle, 500 px across either way and 350 up and
    /// down at 3,000 px, in step with the size drawn.
    func limbBox(_ s: Scene, size: Double) -> CGRect {
        let k = size / 3000
        return CGRect(x: s.env.width / 2 - 500 * k, y: s.env.height / 2 - 350 * k, width: 1000 * k, height: 700 * k).integral
    }

    /// Where the sprite stands when `pointed.liven` is drawn 900 px tall, so the relief is in the picture, and when
    /// `limb.liven` is, so the same stretch of the limb is at the picture's middle.
    let smallPointed = [400.0, 520.0], smallLimb = [349.0, 271.0]

    /// How far a wrap's tone edge may stray, px: from a smooth curve at its limb, and across a relief from the edge
    /// the loft under it draws.
    let bound = 1.0

    /// Each tone edge across the pointed relief drawn `size` px tall, in order down each column, in a box about the
    /// relief's address.
    func pointed(size: Double, loft: Bool = false, moved: Double = 0) throws -> [[Double?]] {
        let at = size == 3000 ? [50.0, 700.0] : smallPointed
        let s = try loadSized("pointed.liven", size: size, at: [at[0] + moved, at[1] + moved],
                              loft: loft ? "{ roll = 0, slit = 0, point = 1 }" : nil)
        let box = try reliefBox(s, size: size)
        return edges(try picture(s), in: box).map { $0.map { $0.map { $0 - Double(box.minY) } } }
    }

    /// The residual of each tone edge at the limb drawn `size` px tall, in order along each row.
    func limb(size: Double, loft: Bool = false) throws -> [Double] {
        let s = try loadSized("limb.liven", size: size, at: size == 3000 ? nil : smallLimb,
                              loft: loft ? "{ roll = 0, slit = 0 }" : nil)
        return edges(try picture(s), in: limbBox(s, size: size), rows: true).map { residual($0, window: window(size: size)) }
    }

    /// The measures pass what they should. The loft's own tone edge at its limb is within the bound of a smooth curve
    /// at either size, read by the window a wrap's is; and its edges across the pointed relief, read again with the
    /// egg moved 0.4 px so every pixel step falls elsewhere, stray from themselves by less than the bound.
    func testTheLoftsToneEdgesPassTheMeasures() throws {
        for size in [3000.0, 900.0] {
            let limb = try limb(size: size, loft: true)
            XCTAssertEqual(limb.count, 1, "the lit tone's one edge at the loft's limb at \(size) px")
            for edge in limb { XCTAssertLessThanOrEqual(edge, bound, "the loft's limb at \(size) px") }
            let still = try pointed(size: size, loft: true), moved = try pointed(size: size, loft: true, moved: 0.4)
            XCTAssertEqual(still.count, 2, "the dark tone's two edges across the loft's pointed relief at \(size) px")
            XCTAssertEqual(moved.count, 2, "and with the egg moved 0.4 px")
            for (k, (a, b)) in zip(still, moved).enumerated() {
                XCTAssertLessThanOrEqual(strays(a, from: b), bound, "edge \(k) across the loft's pointed relief at \(size) px, against itself moved")
            }
        }
    }

    /// A wrap's own tone edge, with no relief near it, is one smooth curve at any size, as its source's is.
    func testAWrapsToneEdgeAtItsLimbIsOneCurve() throws {
        for size in [3000.0, 900.0] {
            let edges = try limb(size: size)
            XCTAssertEqual(edges.count, 1, "the lit tone's one edge at the wrap's limb at \(size) px")
            for edge in edges { XCTAssertLessThanOrEqual(edge, bound, "the wrap's limb at \(size) px") }
        }
    }

    /// A tone's edge across a pointed taper relief over a wrap is the curve it is over the loft the wrap lies on: no
    /// wave on it that the loft's edge does not have, at any size.
    func testATonesEdgeAcrossAPointedReliefOnAWrapIsTheLoftsCurve() throws {
        for size in [3000.0, 900.0] {
            let wrap = try pointed(size: size), loft = try pointed(size: size, loft: true)
            XCTAssertEqual(wrap.count, 2, "the dark tone's two edges across the wrap's pointed relief at \(size) px")
            XCTAssertEqual(loft.count, 2, "and across the loft's")
            for (k, (a, b)) in zip(wrap, loft).enumerated() {
                XCTAssertLessThanOrEqual(strays(a, from: b), bound, "edge \(k) across the wrap's pointed relief at \(size) px, against the loft's")
            }
        }
    }
}
