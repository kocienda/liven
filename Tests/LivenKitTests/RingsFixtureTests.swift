import XCTest
import CoreGraphics
import simd
import LivenEngine
@testable import LivenKit

/// The rings band and the rings crease, `Fixtures/rings/`: a mesh written as rings in space, held by numbers. The
/// band starts on a ball, folds back under itself and ends a depth off a bone; the crease's skirt ends on two balls
/// that cross. Each is read from the loft the scene made, its grid as landed, and the band's pictures by their pixels.
final class RingsFixtureTests: XCTestCase {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/rings")
    static let around = 96, stations = 24

    nonisolated(unsafe) static var loaded: [String: Scene] = [:]
    static func scene(_ movie: String) throws -> Scene {
        if let s = loaded[movie] { return s }
        guard let s = try loadDrawing(scene: folder.appendingPathComponent("\(movie).liven")) as? Scene else { throw LivenError("not a scene") }
        loaded[movie] = s
        return s
    }

    /// One use of a member: its meshes by `id`.
    struct Use {
        let s: Scene
        let name: String

        func index(_ id: String) throws -> Int {
            guard case .shape(let n)? = s.named["\(name)/\(id)"] else { throw LivenError("no shape `\(name)/\(id)`") }
            return n
        }

        /// A mesh as the scene made it, or for one that grows from nothing and waits for nothing, as it was read.
        func rooted(_ id: String) throws -> Scene.Rooted {
            let n = try index(id)
            if let made = s.rootedMeshes[n] { return made }
            let mesh = try XCTUnwrap(s.actors[n].shape as? MeshShape, id)
            return Scene.Rooted(loft: try XCTUnwrap(mesh.loft, id), mesh: mesh.mesh)
        }
        func loft(_ id: String) throws -> Loft { try rooted(id).loft }

        /// A free mesh's grid as the scene lofted it, row by row.
        func grid(_ id: String) throws -> (points: [SIMD3<Double>], rows: Int, around: Int) {
            let free = try XCTUnwrap(try loft(id).spec.free, id)
            return (free.points.points, free.rows, free.around)
        }

        func row(_ id: String, _ r: Int) throws -> [SIMD3<Double>] {
            let g = try grid(id)
            return Array(g.points[(r < 0 ? g.rows + r : r) * g.around ..< ((r < 0 ? g.rows + r : r) + 1) * g.around])
        }
    }

    static func use(_ movie: String, _ name: String) throws -> Use { Use(s: try scene(movie), name: name) }

    /// How far a point stands from a loft's smooth surface: from the nearest vertex of its mesh, stepped onto the
    /// surface by its own ways there.
    static func distance(_ p: SIMD3<Double>, to rooted: Scene.Rooted) -> Double {
        var best = 0, least = Float.infinity
        let q = SIMD3<Float>(p)
        for (i, v) in rooted.mesh.positions.enumerated() {
            let d = simd_distance_squared(v, q)
            if d < least { (best, least) = (i, d) }
        }
        let start = SurfaceAddress(Double(rooted.mesh.addresses[best].x), Double(rooted.mesh.addresses[best].y))
        var at = rooted.loft.nearestAddress(to: p, from: start)
        at = rooted.loft.nearestAddress(to: p, from: at)
        return simd_distance(p, rooted.loft.point(at: at).vector)
    }

    static func address(_ a: SIMD2<Float>) -> SurfaceAddress { SurfaceAddress(Double(a.x), Double(a.y)) }

    // MARK: Where the ends stand

    /// The first ring stands on the ball, 40 px from its center, though it was written off it all the way round.
    func testTheFirstRingStandsOnTheBall() throws {
        let band = try Self.use("band", "h10")
        let first = try band.row("band", 0)
        XCTAssertEqual(first.count, Self.around)
        XCTAssertEqual(try band.grid("band").rows, Self.stations)
        for (c, p) in first.enumerated() { XCTAssertEqual(simd_length(p), 40, accuracy: 0.05, "place \(c) round") }
        // As written it stood off the ball: across, where each ring is stretched, by several px.
        XCTAssertGreaterThan(simd_length(SIMD3(1.2 * 23, 0, 33)) - 40, 2)
    }

    /// The last ring stands its depth, 6 px, off the bone's smooth surface.
    func testTheLandedRingStandsItsDepthOffTheBone() throws {
        let band = try Self.use("band", "h10")
        let bone = try band.rooted("bone")
        for (c, p) in try band.row("band", -1).enumerated() {
            XCTAssertEqual(Self.distance(p, to: bone), 6, accuracy: 0.05, "place \(c) round")
            XCTAssertGreaterThan(p.z, -40, "on the bone's front")
        }
    }

    /// Every ring is a loop no axis could give: neither flat nor round.
    func testNoRingIsFlatOrRound() throws {
        let band = try Self.use("band", "h10")
        for r in 0 ..< Self.stations {
            let ring = try band.row("band", r)
            let zs = ring.map(\.z), far = ring.map { simd_length(SIMD2($0.x, $0.y)) }
            XCTAssertGreaterThan(zs.max()! - zs.min()!, 2, "ring \(r) is not flat")
            XCTAssertGreaterThan(far.max()! - far.min()!, 2, "ring \(r) is not round")
        }
    }

    // MARK: The fold

    /// Where a line through `p` along z meets a mesh's triangles: each crossing's z, one a crossing.
    static func crossings(_ mesh: SurfaceMesh, through p: SIMD3<Double>) -> [Double] {
        var hits: [Double] = []
        for k in stride(from: 0, to: mesh.indices.count, by: 3) {
            let a = SIMD3<Double>(mesh.positions[Int(mesh.indices[k])]), b = SIMD3<Double>(mesh.positions[Int(mesh.indices[k + 1])])
            let c = SIMD3<Double>(mesh.positions[Int(mesh.indices[k + 2])])
            func side(_ u: SIMD3<Double>, _ v: SIMD3<Double>) -> Double { (v.x - u.x) * (p.y - u.y) - (v.y - u.y) * (p.x - u.x) }
            let (ab, bc, ca) = (side(a, b), side(b, c), side(c, a)), area = ab + bc + ca
            guard abs(area) > 1e-12, (ab >= 0 && bc >= 0 && ca >= 0) || (ab <= 0 && bc <= 0 && ca <= 0) else { continue }
            hits.append((bc * a.z + ca * b.z + ab * c.z) / area)
        }
        hits.sort()
        var out: [Double] = []
        for z in hits where out.last.map({ z - $0 > 1e-6 }) ?? true { out.append(z) }
        return out
    }

    /// The fold overhangs: at four places round, the band comes 2 px or more nearer the z axis while it falls, and a
    /// line along z through a point between the two meets the band three times, its upper sheet, the underside of
    /// its fold and its lower sheet.
    func testTheFoldOverhangs() throws {
        let band = try Self.use("band", "h10").rooted("band")
        for around in [20.0, 110, 200, 290] {
            let shares = stride(from: 0.36, through: 0.64, by: 0.01).map { $0 }
            let points = shares.map { band.loft.point(at: SurfaceAddress($0, around)).vector }
            let far = points.map { simd_length(SIMD2($0.x, $0.y)) }
            let out = far.indices.max { far[$0] < far[$1] }!
            let back = far.indices.filter { $0 > out }.min { far[$0] < far[$1] }!
            let here = "\(around)° round, from share \(shares[out]) to \(shares[back])"
            XCTAssertGreaterThanOrEqual(far[out] - far[back], 2, "\(here): it comes back toward the axis")
            XCTAssertGreaterThan(points[out].z - points[back].z, 2, "\(here): while it falls")
            XCTAssertEqual(Self.crossings(band.mesh, through: (points[out] + points[back]) / 2).count, 3, here)
            // Clear of the fold, further out, a line meets it once.
            XCTAssertEqual(Self.crossings(band.mesh, through: band.loft.point(at: SurfaceAddress(0.92, around)).vector).count, 1, here)
        }
    }

    /// Whether the segment from `p` to `q` passes through the inside of the triangle `a`, `b`, `c`.
    static func pierces(_ p: SIMD3<Double>, _ q: SIMD3<Double>, _ a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>) -> Bool {
        let way = q - p, e1 = b - a, e2 = c - a, h = simd_cross(way, e2), det = simd_dot(e1, h)
        guard abs(det) > 1e-12 else { return false }
        let s = p - a, u = simd_dot(s, h) / det
        guard u > 1e-6, u < 1 - 1e-6 else { return false }
        let k = simd_cross(s, e1), v = simd_dot(way, k) / det
        guard v > 1e-6, u + v < 1 - 1e-6 else { return false }
        let t = simd_dot(e2, k) / det
        return t > 1e-6 && t < 1 - 1e-6
    }

    /// The pairs of a mesh's triangles that share no corner and pass through one another.
    static func crossingPairs(_ mesh: SurfaceMesh) -> Int {
        // Corners by place, so two triangles that meet across the grid's seam or at a wall's top share them.
        var ids: [SIMD3<Int>: Int] = [:]
        let corner = mesh.positions.map { v -> Int in
            let key = SIMD3<Int>(Int((Double(v.x) * 1e3).rounded()), Int((Double(v.y) * 1e3).rounded()), Int((Double(v.z) * 1e3).rounded()))
            if let id = ids[key] { return id }
            ids[key] = ids.count
            return ids.count - 1
        }
        struct Triangle {
            var p: [SIMD3<Double>]
            var id: [Int]
            var low: SIMD3<Double>
            var high: SIMD3<Double>
        }
        var triangles: [Triangle] = []
        for k in stride(from: 0, to: mesh.indices.count, by: 3) {
            let i = (0 ..< 3).map { Int(mesh.indices[k + $0]) }, p = i.map { SIMD3<Double>(mesh.positions[$0]) }
            guard Set(i.map { corner[$0] }).count == 3 else { continue }
            triangles.append(Triangle(p: p, id: i.map { corner[$0] }, low: simd_min(p[0], simd_min(p[1], p[2])), high: simd_max(p[0], simd_max(p[1], p[2]))))
        }
        triangles.sort { $0.low.x < $1.low.x }
        var crossing = 0
        for i in triangles.indices {
            let a = triangles[i]
            for j in (i + 1) ..< triangles.count {
                let b = triangles[j]
                if b.low.x > a.high.x { break }
                guard b.low.y <= a.high.y, a.low.y <= b.high.y, b.low.z <= a.high.z, a.low.z <= b.high.z else { continue }
                guard !a.id.contains(where: b.id.contains) else { continue }
                let through = (0 ..< 3).contains { pierces(a.p[$0], a.p[($0 + 1) % 3], b.p[0], b.p[1], b.p[2]) }
                    || (0 ..< 3).contains { pierces(b.p[$0], b.p[($0 + 1) % 3], a.p[0], a.p[1], a.p[2]) }
                if through { crossing += 1 }
            }
        }
        return crossing
    }

    /// The fold does not cross itself: no two of the band's triangles that share no corner pass through one another.
    /// The check can fail: two sheets laid through one another do.
    func testTheFoldDoesNotCrossItself() throws {
        let mesh = try Self.use("band", "h10").rooted("band").mesh
        XCTAssertGreaterThan(mesh.indices.count / 3, 2 * Self.around * (Self.stations - 1))
        XCTAssertEqual(Self.crossingPairs(mesh), 0)
        let flat: [SIMD3<Float>] = [SIMD3(-1, -1, 0), SIMD3(1, -1, 0), SIMD3(0, 1, 0)], up: [SIMD3<Float>] = [SIMD3(0, 0, -1), SIMD3(0.2, 0, 1), SIMD3(-0.2, 0.1, 1)]
        let two = SurfaceMesh(positions: flat + up, normals: Array(repeating: SIMD3(0, 0, 1), count: 6), indices: [0, 1, 2, 3, 4, 5],
                              addresses: Array(repeating: .zero, count: 6))
        XCTAssertEqual(Self.crossingPairs(two), 1)
    }

    // MARK: Nothing shows between the band and the ball

    static let headings = [-70, -50, -30, -10, 10, 30, 50, 70]
    static var views: [String] { headings.map { "h\($0)".replacingOccurrences(of: "-", with: "m") } }
    /// The scale the pictures are drawn at, and how far in from the first ring's outline a pixel is counted, px of
    /// that picture.
    static let scale = 2.0, inset = 2.0

    /// Whether a pixel shows the bone. The bone is green and nothing else of the member or the ground is: in the
    /// ball's color, the band's in any tone, its inside and the ground, red or blue stands over green.
    static func showsBone(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Bool { Int(g) - max(Int(r), Int(b)) > 30 }

    /// For each of a movie's sixteen views, upper row then lower: the pixels inside the band's first ring as the
    /// picture shows it, drawn in from its outline by `inset`, and how many of them show the bone.
    static func boneSeen(_ movie: String) throws -> [(view: String, inside: Int, bone: Int)] {
        let s = try scene(movie)
        let bitmap = try LookBitmap(try s.image(at: 0, scale: scale, ground: true))
        let lens = s.formLens(at: 0)
        var out: [(String, Int, Int)] = []
        for name in views + views.map({ "low-\($0)" }) {
            let band = Use(s: s, name: name), n = try band.index("band")
            let (pose, _) = try XCTUnwrap(s.framePose(s.actors[n], 0))
            let solid = try XCTUnwrap(try XCTUnwrap(s.formDrawn(n, pose, at: 0, lens: lens)).solid)
            let ring = try band.row("band", 0).map { p -> SIMD2<Double> in
                let seen = try XCTUnwrap(lens.seen(solid.moved(Point3(p.x, p.y, p.z)))).point
                return SIMD2(seen.x * scale, seen.y * scale)
            }
            let low = ring.reduce(ring[0]) { simd_min($0, $1) }, high = ring.reduce(ring[0]) { simd_max($0, $1) }
            var inside = 0, bone = 0
            for y in max(0, Int(low.y)) ... min(bitmap.height - 1, Int(high.y)) {
                for x in max(0, Int(low.x)) ... min(bitmap.width - 1, Int(high.x)) {
                    let p = SIMD2(Double(x) + 0.5, Double(y) + 0.5)
                    var within = false, nearest = Double.infinity
                    for k in ring.indices {
                        let a = ring[k], b = ring[(k + 1) % ring.count]
                        if (a.y > p.y) != (b.y > p.y), p.x < a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x) { within.toggle() }
                        let ab = b - a, f = min(1, max(0, simd_dot(p - a, ab) / max(simd_length_squared(ab), 1e-12)))
                        nearest = min(nearest, simd_distance(p, a + f * ab))
                    }
                    guard within, nearest >= inset else { continue }
                    inside += 1
                    let i = (y * bitmap.width + x) * 4
                    if showsBone(bitmap.bytes[i], bitmap.bytes[i + 1], bitmap.bytes[i + 2]) { bone += 1 }
                }
            }
            out.append((name, inside, bone))
        }
        return out
    }

    /// From eight headings, level and from below, no pixel inside the band's first ring shows the bone: the band
    /// starts on the ball, so there is no way past its edge to what lies under it.
    func testNothingShowsBetweenTheBandAndTheBall() throws {
        let seen = try Self.boneSeen("band")
        XCTAssertEqual(seen.count, 16)
        for view in seen {
            XCTAssertGreaterThan(view.inside, 40, "\(view.view): the ring's inside is counted")
            XCTAssertEqual(view.bone, 0, "\(view.view): px of the bone inside the first ring, of \(view.inside)")
        }
        // The bone is in the picture, and is told by its color.
        let bitmap = try LookBitmap(try Self.scene("band").image(at: 0, scale: 1, ground: true))
        let green = stride(from: 0, to: bitmap.bytes.count, by: 4).filter { Self.showsBone(bitmap.bytes[$0], bitmap.bytes[$0 + 1], bitmap.bytes[$0 + 2]) }.count
        XCTAssertGreaterThan(green, 50_000)
    }

    /// The count can fail: with the first ring 6 px off the ball, the bone shows through the slit from a side view.
    func testWithAGapTheBoneShowsFromTheSide() throws {
        let seen = try Self.boneSeen("gap")
        let side = seen.filter { $0.view.hasSuffix("50") || $0.view.hasSuffix("30") }
        XCTAssertEqual(side.count, 8)
        XCTAssertGreaterThan(side.filter { $0.bone > 20 }.count, 2, "\(seen)")
        for p in try Self.use("gap", "h10").row("band", 0) { XCTAssertEqual(simd_length(p), 46, accuracy: 0.05) }
    }

    // MARK: Its edges

    /// The band's `rim` is in its mesh: under each open edge a wall 2 px deep, hung from the edge's own vertices,
    /// its feet a tone and more deeper by `hollow`.
    func testEachOpenEdgeHasItsWall() throws {
        let band = try Self.use("band", "h10").rooted("band")
        let mesh = band.mesh, sunk = try XCTUnwrap(mesh.sunk)
        for (end, share) in [("first", Float(0)), ("last", Float(1))] {
            let edge = mesh.positions.indices.filter { mesh.addresses[$0].x == share }
            let feet = edge.filter { sunk[$0] > 1.5 }
            XCTAssertGreaterThanOrEqual(feet.count, Self.around, "\(end): a foot a column")
            for i in feet {
                XCTAssertEqual(sunk[i], 2, accuracy: 1e-3, "\(end): a foot is its rim over its hollow past its top's 1")
                let at = Self.address(mesh.addresses[i])
                let under = band.loft.ringedPosition(at: at) - 2 * band.loft.ringedNormal(at: at)
                XCTAssertLessThan(simd_distance(SIMD3<Double>(mesh.positions[i]), under), 1e-3, "\(end): 2 px under its edge")
            }
        }
        XCTAssertEqual(band.loft.spec.free?.rim, 2)
    }

    // MARK: What lies on it

    /// The relief stands its rise, 2 px, off the surface the rings give at its address.
    func testAReliefStandsItsRiseOffTheBand() throws {
        let band = try Self.use("extras", "front").loft("band")
        XCTAssertEqual(band.spec.reliefs.count, 2)
        XCTAssertEqual(band.spec.carried.count, 1)
        let at = SurfaceAddress(0.25, 90)
        let out = band.point(at: at).vector - band.ringedPosition(at: at)
        XCTAssertEqual(simd_dot(out, band.ringedNormal(at: at)), 2, accuracy: 1e-6)
        XCTAssertEqual(simd_length(out), 2, accuracy: 1e-6)
        XCTAssertTrue(try Self.use("band", "h10").loft("band").spec.reliefs.isEmpty, "left out with no extras")
    }

    /// The hole is cut: no triangle lies inside it, its rim is one line and under each rim vertex hangs a wall
    /// 1.5 px deep.
    func testAnOpenReliefIsAHoleWithItsWall() throws {
        let use = try Self.use("extras", "front")
        let sized = try XCTUnwrap(use.s.sized(try use.index("band"), step: 1))
        let loft: Loft = sized.loft, mesh = sized.mesh
        let spec = try XCTUnwrap(loft.spec.reliefs.first { $0.open })
        XCTAssertEqual(spec.thick, 1.5)
        let hole = try SurfaceHeight(relief: spec, on: loft)
        let past = mesh.addresses.map { hole.past(at: Self.address($0)) }
        for k in stride(from: 0, to: mesh.indices.count, by: 3) {
            XCTAssertFalse((0 ..< 3).allSatisfy { past[Int(mesh.indices[k + $0])] > 0.05 }, "a triangle inside the hole")
        }
        // The rim's vertices, and with each the wall's two at its address: its top there again and its foot under it.
        var byAddress: [SIMD2<Float>: [SIMD3<Float>]] = [:]
        for i in mesh.positions.indices where abs(past[i]) < 1e-3 { byAddress[mesh.addresses[i], default: []].append(mesh.positions[i]) }
        XCTAssertGreaterThan(byAddress.count, 8)
        var walls = 0
        for (_, stack) in byAddress {
            let deepest = stack.map { simd_distance($0, stack[0]) }.max()!
            if deepest > 0.1 {
                walls += 1
                XCTAssertEqual(Double(deepest), 1.5, accuracy: 1e-2)
            }
        }
        XCTAssertGreaterThan(walls, 8)
    }

    /// The mark's art stands a quarter px off the band where it is laid.
    func testAMarkLiesOnTheBand() throws {
        let use = try Self.use("extras", "front")
        let n = try use.index("band"), dot = try use.index("dot")
        let address = try XCTUnwrap(use.s.formPlaces[dot]?.address)
        let drawn = try XCTUnwrap(use.s.markDrawn(dot, over: n, side: nil, address: address, at: 0, lens: use.s.formLens(at: 0)))
        let art = try XCTUnwrap(drawn.surface).mesh
        let loft = try XCTUnwrap(XCTUnwrap(use.s.sized(n, step: try XCTUnwrap(drawn.surface).step)).loft)
        XCTAssertGreaterThan(art.positions.count, 8)
        for (i, p) in art.positions.enumerated() {
            let (point, normal) = loft.pointAndNormal(at: Self.address(art.addresses[i]))
            XCTAssertEqual(simd_dot(SIMD3<Double>(p) - point, normal), 0.25, accuracy: 0.02, "corner \(i)")
        }
    }

    /// The lock grows from the band at its address, along the band's normal there, and the patch stands on the band
    /// with its skirt reaching just inside it.
    func testALockAndAShellStandOnTheBand() throws {
        let use = try Self.use("extras", "front")
        let band = try use.loft("band"), tuft = try use.loft("tuft")
        let at = SurfaceAddress(0.5, 45)
        func middle(_ along: Double) -> SIMD3<Double> {
            (tuft.point(at: SurfaceAddress(along, 0)).vector + tuft.point(at: SurfaceAddress(along, 180)).vector) / 2
        }
        XCTAssertLessThan(simd_distance(middle(0), band.point(at: at).vector), 1e-6, "the lock's foot is on the band")
        XCTAssertLessThan(simd_distance(tuft.point(at: SurfaceAddress(1, 0)).vector, band.point(at: at).vector + 5 * band.normal(at: at).vector), 1e-6)
        // It grows from the underside of the fold: out from the axis and back.
        XCTAssertLessThan(band.normal(at: at).vector.z, 0)

        let patch = try use.rooted("patch")
        let shell = try XCTUnwrap(patch.shell)
        func height(_ i: Int) -> Double {
            let (point, normal) = patch.loft.pointAndNormal(at: Self.address(shell.mesh.addresses[i]))
            return simd_dot(SIMD3<Double>(shell.mesh.positions[i]) - point, normal)
        }
        XCTAssertGreaterThan(shell.topCount, 8)
        XCTAssertEqual((0 ..< shell.topCount).map(height).max()!, 1.75, accuracy: 0.02, "its rise and art's lift at its middle")
        let feet = (shell.topCount ..< shell.mesh.positions.count).map(height).filter { $0 < 0 }
        XCTAssertGreaterThan(feet.count, 8)
        for h in feet { XCTAssertEqual(h, -0.5, accuracy: 0.02, "a skirt's foot stands just inside the band") }
    }

    /// The lid carries its strip of the band: turned 20 degrees, the vertices well inside the region stand where the
    /// lid's place from rest puts them, and those outside it stand where they stood.
    func testTheLidCarriesItsRegion() throws {
        let open = try Self.use("open", "open"), rest = try Self.use("open", "rest")
        func lid(_ use: Use) throws -> (Transform3, SurfaceBones?) {
            let n = try use.index("band"), place = try XCTUnwrap(use.s.formPlaces[n])
            let rig = try XCTUnwrap(use.s.useRigs[place.use]), pose = try XCTUnwrap(use.s.skeleton(of: place.use, at: 0))
            let eye = try XCTUnwrap(rig.names.firstIndex(of: "eye")), lid = try XCTUnwrap(rig.names.firstIndex(of: "lid"))
            return (try XCTUnwrap(pose.worlds[eye].inverse) * pose.worlds[lid], Scene.surfaceBones(try use.rooted("band"), pose: pose))
        }
        let (turned, bones) = try lid(open), (still, _) = try lid(rest)
        let place = turned * (try XCTUnwrap(still.inverse))
        let carried = try XCTUnwrap(bones, "the band is carried")
        let mesh = try open.rooted("band").mesh, shares = try XCTUnwrap(mesh.carried)
        XCTAssertEqual(try open.loft("band").spec, try rest.loft("band").spec, "the pose lofts nothing again")
        var whole = 0, none = 0, farthest = 0.0
        for i in mesh.positions.indices {
            let p = Point3(Double(mesh.positions[i].x), Double(mesh.positions[i].y), Double(mesh.positions[i].z))
            let w = (0 ..< CarriedShare.most).reduce(0.0) { $0 + Double(shares[i].share[$1]) }
            let now = carried.carried(p, along: Double(mesh.addresses[i].x), shares: shares[i])
            if w > 1 - 1e-6 {
                whole += 1
                XCTAssertLessThan(now.distance(to: place.moved(p)), 1e-3, "vertex \(i) goes with the lid")
                farthest = max(farthest, now.distance(to: p))
            } else if w == 0 {
                none += 1
                XCTAssertLessThan(now.distance(to: p), 1e-9, "vertex \(i) stays")
            }
        }
        XCTAssertGreaterThan(whole, 3)
        XCTAssertGreaterThan(none, 1000)
        XCTAssertGreaterThan(farthest, 5, "the lid has turned")
        XCTAssertNoThrow(try open.s.image(at: 0, scale: 1, ground: true))
    }

    // MARK: A ring landed on two meshes

    /// The skirt's last ring stands 5 px off the nearer of the two balls and no nearer than that to the other, and
    /// where it was written across the plane the balls cross in, 5 px off both at once: on the line where their
    /// covers meet.
    func testARingLandedOnTwoBallsRunsThroughTheirCrease() throws {
        for view in ["front", "three"] {
            let use = try Self.use("crease", view)
            let last = try use.row("skirt", -1), a = SIMD3<Double>(0, 0, 0), b = SIMD3<Double>(70, 0, 0)
            XCTAssertEqual(last.count, 64)
            var onA = 0, onB = 0
            for (c, p) in last.enumerated() {
                let da = simd_distance(p, a) - 60, db = simd_distance(p, b) - 60
                XCTAssertEqual(min(da, db), 5, accuracy: 0.05, "place \(c) round")
                XCTAssertGreaterThanOrEqual(max(da, db), 4.95, "place \(c) round")
                if da < db { onA += 1 } else { onB += 1 }
                // Written at 90 and 270 degrees round on the plane x = 35.
                if c == 16 || c == 48 {
                    XCTAssertEqual(da, 5, accuracy: 0.05, "place \(c) round, in the crease")
                    XCTAssertEqual(db, 5, accuracy: 0.05, "place \(c) round, in the crease")
                    XCTAssertEqual(p.x, 35, accuracy: 0.05)
                }
            }
            XCTAssertGreaterThan(onA, 20)
            XCTAssertGreaterThan(onB, 20)
            // Its first ring, the whole surface away, is where it was written.
            for (c, p) in try use.row("skirt", 0).enumerated() {
                let round = 2 * Double.pi * Double(c) / 64
                XCTAssertLessThan(simd_distance(p, SIMD3(35 + 20 * cos(round), -20 * sin(round), 95)), 1e-9)
            }
        }
    }

    // MARK: Cost and kept work

    /// Loading the band's sheet, sixteen uses of one band, holds a processor-time bound several times what it takes.
    func testTheFixtureLoadsInBoundedTime() throws {
        let (s, seconds) = try cpuSeconds { try loadDrawing(scene: Self.folder.appendingPathComponent("band.liven")) }
        XCTAssertNotNil(s as? Scene)
        XCTAssertLessThan(seconds, 5, "loading the rings band costs \(seconds) s of processor time")
    }

    /// A load that takes what the load before it kept makes the band a cold load makes.
    func testAWarmLoadEqualsAColdOne() throws {
        let url = Self.folder.appendingPathComponent("extras.liven")
        let text = try String(contentsOf: url, encoding: .utf8)
        let memory = LoadMemory()
        _ = try loadDrawing(text: text, at: url, memory: memory)
        let edited = text.replacingOccurrences(of: "at = [190, 190]", with: "at = [200, 180]")
        XCTAssertNotEqual(edited, text)
        let warm = try XCTUnwrap(try loadDrawing(text: edited, at: url, memory: memory) as? Scene)
        let cold = try XCTUnwrap(try loadDrawing(text: edited, at: url) as? Scene)
        for name in ["front", "three"] {
            XCTAssertEqual(try Use(s: warm, name: name).loft("band").spec, try Use(s: cold, name: name).loft("band").spec, name)
        }
        let a = try XCTUnwrap(try warm.image(at: 0, panels: []).dataProvider?.data as Data?)
        let b = try XCTUnwrap(try cold.image(at: 0, panels: []).dataProvider?.data as Data?)
        XCTAssertEqual(a, b)
    }
}
