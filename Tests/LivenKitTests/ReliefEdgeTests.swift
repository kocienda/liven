import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// The relief edges egg (`Fixtures/relief-edges/`): an egg with an eye's opening cut by an open relief and a raised
/// crescent over the opening's upper edge. A tone's edge across a taper relief's fall is read off the picture column by
/// column and held to a smooth curve, and the opening's hole is held to its written outline whatever lies over its edge.
final class ReliefEdgeTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/relief-edges")

    func load(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    /// The movie `movie` of the fixture with its sprite drawn `size` px tall at `at`, and its `with` replaced where one
    /// is given, loaded from a copy in a temporary folder beside a copy of the member.
    func loadSized(_ movie: String, size: Double = 3000, at: [Double]? = nil, with: String? = nil) throws -> Scene {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("relief-edges-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.copyItem(at: folder.appendingPathComponent("props/rag-egg.toml"),
                                         to: dir.appendingPathComponent("props/rag-egg.toml"))
        let text = try String(contentsOf: folder.appendingPathComponent(movie), encoding: .utf8)
        let lines = text.components(separatedBy: "\n").map { line -> String in
            if line == "size = 3000" { return "size = \(size)" }
            if let at, line.hasPrefix("at = ") { return "at = [\(at[0]), \(at[1])]" }
            if let with, line.hasPrefix("with = ") { return "with = \(with)" }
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

    /// Where the egg's address `[0.55, 0]`, the reliefs' own, is seen in the picture, with a box about it: 250 px
    /// across either way and 200 up and down at 3,000 px, in step with the size drawn, held to the picture. At that
    /// reach the box holds the eye and its reliefs and none of the egg's outline, so every change in it is the fall's.
    func box(_ s: Scene, size: Double = 3000) throws -> CGRect {
        let egg = try index(s, "x/egg")
        let place = try XCTUnwrap(s.formPlaces[egg]), part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
        let loft = try XCTUnwrap(s.rootedMeshes[egg]).loft
        let seen = try XCTUnwrap(s.formLens(at: 0).seen(part.moved(loft.point(at: SurfaceAddress(0.55, 0))))).point
        let k = size / 3000, across = 250 * k, up = 200 * k
        let frame = CGRect(x: 0, y: 0, width: s.env.width, height: s.env.height)
        return CGRect(x: seen.x - across, y: seen.y - up, width: 2 * across, height: 2 * up).intersection(frame).integral
    }

    /// The tone edges in `box`, column by column: a pixel is the host's when each channel is within 6 of the lit host
    /// tone, read at the box's top-left corner, and every other pixel is another tone, the eyeball or the hole. For
    /// each column, scanning down, the y of each change between the two; the result's `k`th list is each column's
    /// `k`th change. Only a column with as many changes as most columns that have any is read, so the `k`th change is
    /// one edge across the run: where a tone thins to nothing at a tip, or meets the hole, a column has fewer or more,
    /// and it is nil in every list.
    func edges(_ b: LookBitmap, in box: CGRect) -> [[Double?]] {
        let host = rgb(b, Int(box.minX), Int(box.minY))
        var columns: [[Double]] = []
        for x in Int(box.minX) ..< Int(box.maxX) {
            var changes: [Double] = []
            var was = near(rgb(b, x, Int(box.minY)), host)
            for y in Int(box.minY) + 1 ..< Int(box.maxY) {
                let now = near(rgb(b, x, y), host)
                if now != was { changes.append(Double(y)) }
                was = now
            }
            columns.append(changes)
        }
        let counts = Dictionary(grouping: columns.map(\.count).filter { $0 > 0 }, by: { $0 })
        let usual = counts.max { $0.value.count < $1.value.count }?.key ?? 0
        return (0 ..< usual).map { k in columns.map { $0.count == usual ? $0[k] : nil } }
    }

    /// How far the edge `ys`, one y a column, strays from a smooth curve: about each column with a value, a
    /// least-squares quadratic through the values in the 31 columns centered on it, where 20 or more have one, and the
    /// largest distance of the center's value from it. The first and last 15 valued columns, the edge's tips, are no
    /// center.
    func residual(_ ys: [Double?], window: Int = 31, trim: Int = 15) -> Double {
        let valued = ys.indices.filter { ys[$0] != nil }
        guard valued.count > 2 * trim else { return 0 }
        let half = window / 2
        var worst = 0.0
        for c in valued[trim ..< valued.count - trim] {
            let points = (max(0, c - half) ... min(ys.count - 1, c + half)).compactMap { x in ys[x].map { (Double(x - c), $0) } }
            guard points.count >= 20, let fit = quadratic(points) else { continue }
            worst = max(worst, abs(ys[c]! - fit))
        }
        return worst
    }

    /// The value at 0 of the least-squares quadratic through `points`.
    func quadratic(_ points: [(Double, Double)]) -> Double? {
        var m = simd_double3x3(0), v = SIMD3<Double>(0, 0, 0)
        for (x, y) in points {
            let row = SIMD3<Double>(1, x, x * x)
            m += simd_double3x3(rows: [row * row.x, row * row.y, row * row.z])
            v += row * y
        }
        guard abs(m.determinant) > 1e-9 else { return nil }
        return (m.inverse * v).x
    }

    // MARK: Tone edges

    /// Where the sprite stands when the fixture's turned movies are drawn 900 px tall, so the eye is in the picture.
    let smallAt = [400.0, 520.0]

    /// The residual of each tone edge of `movie` drawn `size` px tall, in order down each column.
    func residuals(_ movie: String, size: Double) throws -> [Double] {
        let s = try loadSized(movie, size: size, at: size == 3000 ? nil : smallAt)
        return edges(try picture(s), in: try box(s, size: size)).map { residual($0) }
    }

    /// The dark tone along a raised crescent's fall is bounded below, toward the crescent's middle, by one smooth curve
    /// at any size: the region's outline is flattened finely enough that the fall's slope turns nowhere a tone can see.
    func testATonesEdgeNearARaisedReliefsMiddleIsOneCurve() throws {
        for size in [3000.0, 900.0] {
            let edges = try residuals("raised.liven", size: size)
            XCTAssertEqual(edges.count, 2, "the dark tone's two edges at \(size) px")
            XCTAssertLessThanOrEqual(edges[1], 1.0, "the edge toward the crescent's middle at \(size) px")
        }
    }

    /// The tone along a sunk lip's fall is bounded toward the hole by one smooth curve at any size.
    func testATonesEdgeNearASunkLipsMiddleIsOneCurve() throws {
        for size in [3000.0, 900.0] {
            let edges = try residuals("sunk.liven", size: size)
            XCTAssertEqual(edges.count, 4, "the fall's tone's two edges and the hole's two at \(size) px")
            XCTAssertLessThanOrEqual(edges[1], 1.0, "the edge toward the hole at \(size) px")
        }
    }

    /// The dark tone along a raised crescent's fall is bounded above, along its free edge, by one smooth curve at any
    /// size: the fall is creased into the grid where its slope starts, so no triangle paints that bend a cell off.
    func testATonesEdgeAlongARaisedReliefsFreeEdgeIsOneCurve() throws {
        for size in [3000.0, 900.0] {
            let edges = try residuals("raised.liven", size: size)
            XCTAssertEqual(edges.count, 2, "the dark tone's two edges at \(size) px")
            XCTAssertLessThanOrEqual(edges[0], 1.0, "the edge along the crescent's free edge at \(size) px")
        }
    }

    /// The tone along a sunk lip's fall is bounded along its free edge by one smooth curve at any size.
    func testATonesEdgeAlongASunkLipsFreeEdgeIsOneCurve() throws {
        for size in [3000.0, 900.0] {
            let edges = try residuals("sunk.liven", size: size)
            XCTAssertEqual(edges.count, 4, "the fall's tone's two edges and the hole's two at \(size) px")
            XCTAssertLessThanOrEqual(edges[0], 1.0, "the edge along the lip's free edge at \(size) px")
        }
    }

    /// The crease adds vertices along two lines of each taper fall and lays the grid no finer: the egg as `raised.liven`
    /// draws it, at step 16, had 78,281 vertices before it was creased.
    func testACreaseAddsFewVertices() throws {
        let s = try load("raised.liven")
        let egg = try index(s, "x/egg")
        let count = try XCTUnwrap(s.sized(egg, step: 16)).mesh.positions.count
        XCTAssertGreaterThan(count, 78_281, "the crease adds vertices")
        XCTAssertLessThanOrEqual(Double(count), 1.1 * 78_281, "and few of them")
    }

    // MARK: The hole

    /// A hole is cut by address and never by rise: the opening drawn with the crescent over its upper edge and drawn
    /// with it hidden is one hole. What is seen through it, the eyeball white, covers the same pixels but a hair; the
    /// rim's wall about it may shade a little differently, since the crescent raises the skin it stands down from.
    func testAHoleIsItsOutlineWhateverLiesOverItsEdge() throws {
        let with = try load("hole.liven")
        let without = try loadSized("hole.liven", with: "{ roll = 0, sround = 0, rround = 0, srise = 3, slip = 4, rrise = 3, rlip = 4 }")
        let a = try picture(with), b = try picture(without), hole = try holeBox(with)
        var moved = 0
        for y in Int(hole.minY) ..< Int(hole.maxY) {
            for x in Int(hole.minX) ..< Int(hole.maxX) where near(rgb(a, x, y), white) != near(rgb(b, x, y), white) {
                moved += 1
            }
        }
        XCTAssertLessThanOrEqual(moved, 8, "the pixels seen through the hole with the crescent and without it")
    }

    /// The box of the hole's own pixels, the eyeball white seen through it, grown by 3 px.
    func holeBox(_ s: Scene) throws -> CGRect {
        let b = try picture(s), around = try box(s)
        var found = CGRect.null
        for y in Int(around.minY) ..< Int(around.maxY) {
            for x in Int(around.minX) ..< Int(around.maxX) where near(rgb(b, x, y), white) {
                found = found.union(CGRect(x: x, y: y, width: 1, height: 1))
            }
        }
        XCTAssertFalse(found.isNull, "the eyeball is seen through the hole")
        return found.insetBy(dx: -3, dy: -3)
    }

    let white = SIMD3<Int>(0xfb, 0xfa, 0xf4)

    /// The top of the eyeball white in each column of `box`, nil where a column has none.
    func whiteTops(_ b: LookBitmap, in box: CGRect) -> [Int?] {
        (Int(box.minX) ..< Int(box.maxX)).map { x in (Int(box.minY) ..< Int(box.maxY)).first { near(rgb(b, x, $0), white) } }
    }

    /// The eyeball stands behind the skin even where the opening is sunk 3 px: the white seen through the hole stands
    /// no higher than in the hole sunk 2 px, which is its written curve.
    func testTheEyeballStandsBehindTheSkin() throws {
        let deep = try load("hole.liven")
        let shallow = try loadSized("hole.liven", with: "{ roll = 1, sround = 0, rround = 0, srise = 2, slip = 4, rrise = 3, rlip = 4 }")
        let around = try box(deep)
        let a = whiteTops(try picture(deep), in: around), b = whiteTops(try picture(shallow), in: around)
        var worst = 0
        for (top, written) in zip(a, b) {
            guard let top else { continue }
            XCTAssertNotNil(written, "white shows only where the written hole does")
            if let written { worst = max(worst, written - top) }
        }
        XCTAssertLessThanOrEqual(worst, 2, "no white stands more than 2 px above the written hole's top")
    }
}
