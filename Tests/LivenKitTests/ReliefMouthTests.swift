import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// The mouth egg (`Fixtures/relief-mouth/`): a mouth that opens by the skin between its lips sinking back as a pocket
/// behind two rows of teeth, the teeth forms of the head and of the jaw that nothing cuts the egg for; and the same
/// pocket sunk in time by its `frame.rise`, the egg stood again only where the pocket reaches and only till it stops.
final class ReliefMouthTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/relief-mouth")

    func load(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    /// How deep the pocket of use `use` stands at flat `y` px below its address in the egg as `loft` stands: how far
    /// the egg is from the same egg with its lips and no pocket, along the bare egg's normal. The lips' heights add to
    /// the pocket's where they overlap, so the egg with them is what the pocket is measured from.
    func depth(_ s: Scene, _ use: String, _ loft: Loft, y: Double) throws -> Double {
        let bare = try XCTUnwrap((s.actors[try index(s, "\(use)/egg")].shape as? MeshShape)?.loft)
        var spec = loft.spec
        XCTAssertEqual(spec.reliefs.count, 3, "the upper lip, the lower lip and the pocket, in that order")
        spec.reliefs.removeLast()
        spec.within = 0
        let lips = try Loft(spec)
        let a = SurfaceAddress(0.355 - y / bare.tangents(at: SurfaceAddress(0.355, 0)).perShare, 0)
        return simd_dot(loft.point(at: a).vector - lips.point(at: a).vector, bare.normal(at: a).vector)
    }

    func testTheTeethAreFormsOfTheHeadAndTheJawBehindAPocket() throws {
        let s = try load("mouth.liven")
        XCTAssertEqual(s.planeNotes, [])
        for (use, open) in [("shut", 0.0), ("half", 0.5), ("open", 1.0)] {
            let egg = try index(s, "\(use)/egg"), pocket = try index(s, "\(use)/pocket")
            let upper = try index(s, "\(use)/upper-teeth"), lower = try index(s, "\(use)/lower-teeth")
            XCTAssertTrue(s.actors[upper].shape is MeshShape, use)
            XCTAssertNil(s.formPlaces[upper]?.root, "the teeth grow from no mesh: \(use)")
            let place = try XCTUnwrap(s.formPlaces[upper]), rig = try XCTUnwrap(s.useRigs[place.use])
            XCTAssertEqual(rig.names[place.part], "head", use)
            XCTAssertEqual(rig.names[try XCTUnwrap(s.formPlaces[lower]).part], "jaw", use)
            XCTAssertEqual((s.actors[pocket].shape as? ReliefShape)?.rise ?? 0, -(1 + 14 * open), accuracy: 1e-9, use)
            XCTAssertEqual(s.formPlaces[pocket]?.root, egg, use)
            // The pocket's middle, 3 px below its address and 3 more as it opens, is sunk by its rise where the pocket
            // is wider than its lip either way, and less where it is a crease.
            let relieved = try XCTUnwrap(XCTUnwrap(s.sized(egg, step: 1)).loft)
            let middle = try depth(s, use, relieved, y: 3 + 3 * open)
            if open > 0 {
                XCTAssertEqual(middle, -(1 + 14 * open), accuracy: 0.05, use)
            } else {
                XCTAssertLessThan(middle, -0.01, use)
                XCTAssertGreaterThan(middle, -1, use)
            }
        }
    }

    /// The pocket's walls are held by the grid laid over it: the drawn surface's flat triangles stand within about a
    /// quarter px of the smooth surface over the open pocket at the size it is drawn, so no cut is needed. What is left
    /// stands on the crease at its narrow ends, as over any relief whose falls meet.
    func testThePocketsWallsAreHeldByItsHostsGrid() throws {
        let s = try load("mouth.liven")
        let egg = try index(s, "open/egg")
        let rooted = try XCTUnwrap(s.sized(egg, step: 1))
        let loft: Loft = rooted.loft, mesh = rooted.mesh, grid = loft.gridAddresses
        let columns = grid.prefix { $0.along == grid[0].along }.map(\.around), count = columns.count
        let rows = stride(from: 0, to: grid.count, by: count).map { grid[$0].along }
        let ways = loft.flatWays(at: SurfaceAddress(0.355, 0))
        var worst = 0.0, crease = 0.0
        for i in 0 ... 120 {
            for j in 0 ... 60 {
                let x = -26 + 52 * Double(i) / 120, y = -6 + 24 * Double(j) / 60
                let a = SurfaceAddress(0.355 - y / ways.perShare, x / ways.perDegree)
                let turned = a.around < 0 ? a.around + 360 : a.around
                let r = min(rows.count - 2, rows.lastIndex { $0 <= a.along } ?? 0), c = columns.lastIndex { $0 <= turned } ?? 0
                let v = (a.along - rows[r]) / (rows[r + 1] - rows[r])
                let u = (turned - columns[c]) / ((c + 1 < count ? columns[c + 1] : 360) - columns[c])
                func p(_ row: Int, _ column: Int) -> SIMD3<Double> { SIMD3<Double>(mesh.positions[row * count + column % count]) }
                let a0 = p(r, c), b = p(r, c + 1), d = p(r + 1, c), e = p(r + 1, c + 1)
                let q = u >= v ? (1 - u) * a0 + (u - v) * b + v * e : (1 - v) * a0 + u * e + (v - u) * d
                let off = simd_distance(q, loft.point(at: a).vector)
                // The crease down the pocket's middle line where it narrows at either end, where the falls from its
                // upper and lower edges meet and bend nowhere for a step to be measured by.
                if abs(y - 6) < 1, abs(x) > 17 { crease = max(crease, off) } else { worst = max(worst, off) }
            }
        }
        XCTAssertLessThan(worst, 0.3, "the open pocket's walls, where its 15 px fall over its 3 px lip")
        XCTAssertLessThan(crease, 0.75, "the crease at its narrow ends")
    }

    /// The pixels in a box about the mouth of front use `use`, from both pictures: the box is 70 by 40 px about where
    /// the pocket's address is seen.
    func mouthBox(_ s: Scene, _ use: String) throws -> CGRect {
        let egg = try index(s, "\(use)/egg")
        let place = try XCTUnwrap(s.formPlaces[egg]), part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
        let loft = try XCTUnwrap(XCTUnwrap(s.rootedMeshes[egg]).loft)
        let seen = try XCTUnwrap(s.formLens(at: 0).seen(part.moved(loft.point(at: SurfaceAddress(0.355, 0))))).point
        return CGRect(x: seen.x - 35, y: seen.y - 20, width: 70, height: 40)
    }

    /// How many pixels in `box` differ between the two pictures.
    func differing(_ a: LookBitmap, _ b: LookBitmap, in box: CGRect) -> Int {
        var count = 0
        for y in Int(box.minY) ..< Int(box.maxY) {
            for x in Int(box.minX) ..< Int(box.maxX) {
                let i = (y * a.width + x) * 4
                if (0 ..< 3).contains(where: { abs(Int(a.bytes[i + $0]) - Int(b.bytes[i + $0])) > 3 }) { count += 1 }
            }
        }
        return count
    }

    /// Shut, the skin stands in front of the teeth and hides them: the picture with teeth and the one without are one
    /// about the mouth. Open, the pocket sinks behind them and they show.
    func testTheTeethAreHiddenWhenShutAndShowWhenOpen() throws {
        let with = try load("mouth.liven"), without = try load("toothless.liven")
        let a = try LookBitmap(try with.image(at: 0, scale: 1, ground: true)), b = try LookBitmap(try without.image(at: 0, scale: 1, ground: true))
        XCTAssertEqual(differing(a, b, in: try mouthBox(with, "shut")), 0, "shut, nothing of the teeth is seen")
        XCTAssertGreaterThan(differing(a, b, in: try mouthBox(with, "half")), 20, "half open, a sliver of the teeth is seen")
        XCTAssertGreaterThan(differing(a, b, in: try mouthBox(with, "open")), 150, "open, both rows are seen")
    }

    /// In profile the outline parts between the lips as the mouth opens: shut it dips at the crease where the lips meet,
    /// and open it stands back from the upper lip's by more than 4 px over a stretch that grows with the opening.
    func testTheProfilesOutlinePartsAsTheMouthOpens() throws {
        let s = try load("mouth.liven")
        // Drawn three times over, so a px of the member is three of the picture.
        let k = 3.0
        let bitmap = try LookBitmap(try s.image(at: 0, scale: k, ground: true))
        func rgb(_ x: Int, _ y: Int) -> SIMD3<Int> {
            let i = (y * bitmap.width + x) * 4
            return SIMD3(Int(bitmap.bytes[i]), Int(bitmap.bytes[i + 1]), Int(bitmap.bytes[i + 2]))
        }
        let ground = rgb(2, 2)
        /// How far back the outline stands from the upper lip's at the pocket, in the member's px, and how many of the
        /// member's px down it stands back by more than 4.
        func parting(_ use: String, open: Double) throws -> (depth: Double, height: Double) {
            let egg = try index(s, "\(use)/egg")
            let place = try XCTUnwrap(s.formPlaces[egg]), part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
            let loft = try XCTUnwrap(XCTUnwrap(s.rootedMeshes[egg]).loft)
            let perShare = loft.flatWays(at: SurfaceAddress(0.355, 0)).perShare
            func seen(_ y: Double) throws -> CGPoint {
                let p = try XCTUnwrap(s.formLens(at: 0).seen(part.moved(loft.point(at: SurfaceAddress(0.355 - y / perShare, 0))))).point
                return CGPoint(x: p.x * k, y: p.y * k)
            }
            // The front of the egg in profile faces right: each row's outline is its rightmost pixel not the ground.
            func front(_ y: Int, near x: Double) -> Int {
                (Int(x - 60 * k) ..< Int(x + 20 * k)).last { simd_reduce_max(simd_abs(rgb($0, y) &- ground)) > 6 } ?? 0
            }
            let lip = try seen(-1), middle = try seen(3 + 3 * open)
            let upper = (Int(lip.y - 3 * k) ... Int(lip.y + 1 * k)).map { front($0, near: lip.x) }.max() ?? 0
            let reach = (0.6 + 8 * open) * k
            let rows = (Int(middle.y - reach) ... Int(middle.y + reach)).map { front($0, near: lip.x) }
            let deepest = rows.min() ?? upper
            return (Double(upper - deepest) / k, Double(rows.filter { Double(upper - $0) > 4 * k }.count) / k)
        }
        let shut = try parting("shut-side", open: 0), half = try parting("half-side", open: 0.5), open = try parting("open-side", open: 1)
        // Measured: shut 3.7 px deep and no row past 4; half 6.7 deep over 5.3 px; open 6.3 deep over 10.3 px. Past
        // about 6 px the outline stands on the egg beside the pocket, so it parts taller as the mouth opens, not deeper.
        XCTAssertLessThan(shut.depth, 4.5, "shut, the lips meet at a crease")
        XCTAssertEqual(shut.height, 0, "shut, the outline does not part")
        XCTAssertGreaterThan(open.depth, 5.5, "open, the outline parts between the lips")
        XCTAssertGreaterThan(open.height, half.height, "the wider open, the taller the parting")
        XCTAssertGreaterThan(half.height, 0)
    }

    // MARK: frame.rise

    /// A relief whose `frame.rise` reads nothing that moves stands at its written rise: its host is drawn from the
    /// surface it was sampled as, and nothing is made in a frame.
    func testAStillFrameRiseCostsNothing() throws {
        let s = try load("mouth.liven")
        let egg = try index(s, "open/egg")
        XCTAssertNotNil(s.risingHosts[egg], "the pocket has a `frame.rise`")
        let sized = try XCTUnwrap(s.sized(egg, step: 1)), risen = try XCTUnwrap(s.risenSized(egg, step: 1, at: 0.5))
        XCTAssertEqual(risen.mesh.id, sized.mesh.id)
        XCTAssertLessThan(s.riseSettle(of: egg), 0.25, "it stops at once")
    }

    /// The pocket sinks in time: the host is stood again where the pocket reaches, to the depth its `frame.rise` gives
    /// in each frame, and stands as the bare surface did everywhere else; the art laid on it sinks with it.
    func testARisingPocketStandsItsHostAgainInEachFrame() throws {
        let s = try load("opening.liven")
        let egg = try index(s, "front/egg"), pocket = try index(s, "front/pocket"), dark = try index(s, "front/dark")
        XCTAssertEqual(s.risingHosts[egg]?.contains(pocket), true)
        XCTAssertEqual(s.riseSettle(of: egg), 1.25, accuracy: 0.13, "the pocket stops sinking once `gape` reaches 1")
        let sized = try XCTUnwrap(s.sized(egg, step: 1))
        let early = try XCTUnwrap(s.risenSized(egg, step: 1, at: 0))
        // The same rises asked again, as the art over it asks in the same frame, are the surface made for them, kept.
        XCTAssertEqual(try XCTUnwrap(s.risenSized(egg, step: 1, at: 0)).mesh.id, early.mesh.id)
        let late = try XCTUnwrap(s.risenSized(egg, step: 1, at: 1.5))
        XCTAssertEqual(try depth(s, "front", sized.loft, y: 6), -15, accuracy: 0.05, "as written, the pocket is sunk its whole rise")
        XCTAssertEqual(try depth(s, "front", early.loft, y: 6), -15 * 0.07, accuracy: 0.05, "at first a crease")
        XCTAssertEqual(try depth(s, "front", late.loft, y: 6), -15, accuracy: 0.05, "at last its whole depth")
        XCTAssertEqual(early.loft.spec.reliefs.map(\.rise).last ?? 0, -15 * 0.07, accuracy: 1e-9)
        // Everywhere the pocket does not reach, the surface stood again is the one sampled, vertex for vertex.
        XCTAssertEqual(early.mesh.positions.count, sized.mesh.positions.count)
        XCTAssertEqual(early.mesh.indices, sized.mesh.indices)
        var moved = 0
        for i in sized.mesh.positions.indices where early.mesh.positions[i] != sized.mesh.positions[i] { moved += 1 }
        XCTAssertGreaterThan(moved, 100)
        // Of the grid's own vertices: the crease along each taper fall lies past them, much of it on the pocket's.
        let grid = sized.loft.gridAddresses.count
        let movedOnGrid = (0 ..< grid).filter { early.mesh.positions[$0] != sized.mesh.positions[$0] }.count
        XCTAssertLessThan(movedOnGrid, grid / 4, "only what the pocket reaches is stood again")
        // The dark laid in the pocket is lifted on the egg as written and carried onto the egg as it stands in the
        // frame: at first it stands out with the crease, and once the pocket is sunk its whole rise it is the art as
        // lifted, since the egg is then the egg as written.
        let address = try XCTUnwrap(s.formPlaces[dark]?.address)
        let middle: [SIMD2<Float>] = [SIMD2(-2, 5), SIMD2(2, 5), SIMD2(0, 7)]
        let art = SurfaceArt.lift(triangles: middle, loft: sized.loft, at: address, tolerance: 0.25)
        let carried = early.loft.restood(art: art)
        XCTAssertEqual(carried.positions.count, art.positions.count)
        for (a, b) in zip(art.positions, carried.positions) { XCTAssertGreaterThan(b.z - a.z, 12, "carried out with the crease") }
        XCTAssertEqual(late.loft.restood(art: art).positions, art.positions)
    }

    // MARK: Refusals

    func loadWith(_ extra: String) throws -> Scene {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("relief-mouth-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let member = try String(contentsOf: folder.appendingPathComponent("props/relief-mouth.toml"), encoding: .utf8)
        try (member + "\n" + extra).write(to: dir.appendingPathComponent("props/relief-mouth.toml"), atomically: true, encoding: .utf8)
        let movie = "size = [400, 400]\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"relief-mouth\"\nid = \"one\"\nat = [200, 200]\n"
        try movie.write(to: dir.appendingPathComponent("movie.liven"), atomically: true, encoding: .utf8)
        return try loadDrawing(scene: dir.appendingPathComponent("movie.liven")) as! Scene
    }

    func testAReliefsFrameTakesItsRiseAlone() throws {
        _ = try loadWith("")
        let relief = "[[shape]]\nin = \"head\"\nkind = \"relief\"\nover = \"egg\"\naddress = [0.6, 40]\nd = \"M -5 -5 L 5 -5 L 5 5 L -5 5 Z\"\nrise = 2\n"
        _ = try loadWith(relief + "frame.rise = \"= 2 + t\"\n")
        XCTAssertThrowsError(try loadWith(relief + "frame.opacity = \"= 0.5\"\n")) { error in
            XCTAssertTrue("\(error)".contains("opacity"), "\(error)")
        }
        XCTAssertThrowsError(try loadWith(relief + "frame.rise = \"= [1, 2]\"\n")) { error in
            XCTAssertTrue("\(error)".contains("rise"), "\(error)")
        }
    }
}
