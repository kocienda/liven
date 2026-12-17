import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A cage's chart as a movie writes it: its `seams` and its points' `chart` pins read with their refusals, the chart
/// unfolded when the cage is made and carried on its surface as its `lay`, and a lit pattern laid on the surface,
/// refused on a cage with no chart, drawn on one that has one.
final class CageChartKeysTests: XCTestCase {
    /// A cube's eight corners, 40 apart, as a cage in `body`, the first named `tip`; `seams` and `chart` written into
    /// it by each test.
    func member(seams: String? = nil, tip: String = "", lit: String? = nil, art: String = "") -> String {
        """
        [params]
        wide = 20

        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "skin"
        kind = "mesh"
        color = "#cc8866"
        \(lit.map { "finish = \"lit\"\npattern = \($0)" } ?? "")
        cage = { points = [
          { name = "tip", at = [-20, -20, -20]\(tip) }, [20, -20, -20], [20, 20, -20], [-20, 20, -20],
          [-20, -20, 20], [20, -20, 20], [20, 20, 20], [-20, 20, 20],
        ], faces = [
          ["tip", 3, 2, 1], [4, 5, 6, 7], ["tip", 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, "tip", 4, 7],
        ]\(seams.map { ", seams = \($0)" } ?? "") }
        \(art)
        """
    }

    /// A disc of art over the cage in `body` about `address`, its `extra` keys after.
    func disc(_ address: String, size: Int = 20, extra: String = "") -> String {
        "\n[[shape]]\nin = \"body\"\nkind = \"disc\"\nover = \"skin\"\naddress = \(address)\nat = [0, 0]\nsize = [\(size), \(size)]\ncolor = \"#101010\"\n\(extra)"
    }

    /// A path through every corner, so the cube lies flat cut along it.
    let path = "[[4, 5], [5, 6], [6, 7], [7, 3], [3, 2], [2, 1], [1, \"tip\"]]"

    let movie = "size = [400, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\nat = [260, 120, 700]\nlook = [200, 200, 0]\n\n[[shape]]\ncast-member = \"caged\"\nid = \"it\"\nat = [200, 200]\nscale = 3\n"

    func scene(member: String, camera: String = "[260, 120, 700]") throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cage-chart-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/caged.toml"), atomically: true, encoding: .utf8)
        try movie.replacingOccurrences(of: "at = [260, 120, 700]", with: "at = \(camera)").write(to: folder.appendingPathComponent("caged.liven"), atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: folder.appendingPathComponent("caged.liven")) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func index(_ s: Scene) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named["it/skin"] == .shape($0) })
    }

    func assertRefused(_ member: String, says words: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(member: member), file: file, line: line) { error in
            for w in words { XCTAssertTrue("\(error)".contains(w), "says \(w): \(error)", file: file, line: line) }
        }
    }

    // MARK: What it reads

    func testSeamsAreReadByNumberOrNameAndAPinIsAFormula() throws {
        let s = try scene(member: member(seams: path, tip: ", chart = [\"= $wide * 2\", 3]"))
        let n = try index(s)
        let caged = try XCTUnwrap((s.actors[n].shape as? MeshShape)?.cage)
        XCTAssertEqual(caged.seams.first, Cage.Edge(4, 5))
        XCTAssertEqual(caged.seams.last, Cage.Edge(0, 1), "`tip` names point 0")
        XCTAssertEqual(caged.pins, [0: SIMD2(40, 3)])
        XCTAssertTrue(caged.charted)
    }

    func testACageWithNoSeamsAndNoPinHasNoChart() throws {
        let s = try scene(member: member())
        let n = try index(s)
        XCTAssertEqual((s.actors[n].shape as? MeshShape)?.cage?.charted, false)
        XCTAssertNil(s.rootedMeshes[n]?.cage?.chart)
        XCTAssertNil(s.rootedMeshes[n]?.mesh.lay, "a cage with no chart lays nothing")
    }

    func testACageWithSeamsIsMadeWithItsChartAndLaysIt() throws {
        let s = try scene(member: member(seams: path, tip: ", chart = [\"= $wide * 2\", 3]"))
        let n = try index(s)
        let chart = try XCTUnwrap(s.rootedMeshes[n]?.cage?.chart)
        XCTAssertEqual(chart.seams.count, 7)
        let pinned = try XCTUnwrap(chart.place(ofPoint: 0), "the path's end is one place")
        XCTAssertEqual(pinned.x, 40, accuracy: 1e-9, "one pin moves the island so it holds")
        XCTAssertEqual(pinned.y, 3, accuracy: 1e-9)
        let made = try XCTUnwrap(s.rootedMeshes[n]?.cage)
        XCTAssertEqual(chart.lengthStray(over: made.cage.points), 0, accuracy: 1e-7, "a cube's net keeps its lengths")
        let mesh = try XCTUnwrap(s.sized(n, step: 1)).mesh
        let lay = try XCTUnwrap(mesh.lay, "its surface carries the chart as its lay")
        XCTAssertEqual(lay.count, mesh.positions.count)
    }

    // MARK: Its refusals

    func testSeamsAndPinsAreRefusedWhereWrittenWrong() {
        assertRefused(member(seams: "3"), says: ["cage.seams` is the edges the cage's chart is cut along"])
        assertRefused(member(seams: "[[0]]"), says: ["cage.seams[0]` is an edge the chart is cut along"])
        assertRefused(member(seams: "[[0, \"nose\"]]"), says: ["cage.seams[0][1]` names `nose`"])
        assertRefused(member(seams: "[[\"tip\", 6]]"), says: ["cage.seams[0]` runs from `tip` to point 6, which is no edge"])
        assertRefused(member(seams: "[[4, 5], [5, 4]]"), says: ["cage.seams[1]` cuts the edge from point 4 to point 5 again"])
        assertRefused(member(tip: ", chart = [1]"), says: ["cage.points[0].chart` is where the point is pinned"])
    }

    func testAChartThatCannotBeLaidIsRefusedSayingWhereASeamIsNeeded() {
        assertRefused(member(seams: "[]"), says: ["cage`: a cage's chart cannot lay", "mark a run of at least two edges as `seams`"])
    }

    func testAPinOnAPointASeamRunsThroughIsRefused() {
        assertRefused(member(seams: "[[4, 5], [5, 6], [6, 7], [7, 3], [3, 2], [2, 1], [1, \"tip\"]]",
                             tip: "").replacingOccurrences(of: "[20, -20, 20]", with: "{ at = [20, -20, 20], chart = [0, 0] }"),
                      says: ["pins point 5, which a seam runs through"])
    }

    // MARK: Art over it

    /// The chart place of the middle of the cube's front face, the face the camera sees most of.
    func frontMiddle() throws -> SIMD2<Double> {
        let s = try scene(member: member(seams: path))
        let chart = try XCTUnwrap(s.rootedMeshes[try index(s)]?.cage?.chart)
        let corners = chart.faceCorners[1].map { chart.places[$0] }
        return corners.reduce(.zero, +) / Double(corners.count)
    }

    func testArtIsLaidByAChartPlaceOrAPointsName() throws {
        let middle = try frontMiddle()
        let s = try scene(member: member(seams: path, art: disc("[\(middle.x), \(middle.y)]") + disc("\"tip\"")))
        let marks = s.actors.indices.filter { s.formPlaces[$0]?.chart != nil }
        XCTAssertEqual(marks.map { s.formPlaces[$0]?.chart }, [.place(middle), .point(0)])
        let chart = try XCTUnwrap(s.rootedMeshes[try index(s)]?.cage?.chart)
        XCTAssertEqual(s.chartPlace(of: marks[1], over: try index(s)), chart.place(ofPoint: 0), "a point's name stands where the chart puts it")
    }

    func testArtOverACageIsRefusedWhereItsAddressIsWrittenWrong() throws {
        assertRefused(member(art: disc("[0, 0]")), says: ["a cage with no chart: art lies on a cage by its chart"])
        assertRefused(member(seams: path, art: disc("[1, 2, 3]")), says: ["address` is a place on the cage's chart, `[x, y]` in px, or the name of one of its points"])
        assertRefused(member(seams: path, art: disc("\"nose\"")), says: ["address` names `nose`, which is no point of the cage"])
        assertRefused(member(seams: path, art: disc("[0, 0]").replacingOccurrences(of: "address = [0, 0]\n", with: "")),
                      says: ["lies on a cage: give it `address`"])
        assertRefused(member(seams: path, art: disc("[100000, 0]")), says: ["falls on no face of the cage's chart"])
        let named = member(seams: path, art: disc("\"five\"")).replacingOccurrences(of: "[20, -20, 20]", with: "{ name = \"five\", at = [20, -20, 20] }")
        assertRefused(named, says: ["names `five`, a point a seam runs through, which has a place on each side of the seam"])
    }

    func testArtIsCombinedAndClippedOnlyWithArtAtItsOwnPlace() throws {
        let m = try frontMiddle(), at = "[\(m.x), \(m.y)]"
        let both = disc(at, extra: "id = \"a\"\n") + disc(at, extra: "id = \"b\"\n")
            + "\n[[shape]]\nin = \"body\"\nkind = \"path\"\nop = \"union\"\nof = [\"a\", \"b\"]\nover = \"skin\"\naddress = \(at)\ncolor = \"#101010\"\ntoned = true\n"
        XCTAssertNoThrow(try scene(member: member(seams: path, art: both)))
        let apart = disc("[0, 0]", extra: "id = \"a\"\n") + disc("[5, 0]", extra: "clip = \"a\"\n")
        assertRefused(member(seams: path, art: apart), says: ["which is not art over the same mesh at the same `address`"])
    }

    func testArtIsDrawnOnTheCageWhereItsChartPlaceLies() throws {
        let middle = try frontMiddle()
        // How many pixels about the frame's middle are near black: the disc's, over a face of the cube's own color.
        func dark(_ s: Scene) throws -> Int {
            let b = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
            var count = 0
            for y in 150 ..< 270 {
                for x in 140 ..< 260 {
                    let i = (y * b.width + x) * 4
                    if Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2]) < 120 { count += 1 }
                }
            }
            return count
        }
        let bare = try dark(try scene(member: member(seams: path)))
        let laid = try dark(try scene(member: member(seams: path, art: disc("[\(middle.x), \(middle.y)]"))))
        // The disc is 20 px of the cube's 40, drawn three times over: about 940 px of the picture seen face on.
        XCTAssertLessThan(bare, 20, "the bare cube draws no near black there")
        XCTAssertGreaterThan(laid, 500, "the disc is drawn on the front face: \(laid) dark pixels")
        // Off the chart's island, past its edge, nothing is drawn, and nothing breaks.
        let edge = try XCTUnwrap(try scene(member: member(seams: path)).rootedMeshes.values.compactMap { $0.cage?.chart }.first)
        let corner = edge.places[edge.faceCorners[1][0]] * 0.9 + middle * 0.1
        XCTAssertNoThrow(try scene(member: member(seams: path, art: disc("[\(corner.x), \(corner.y)]", size: 60))).image(at: 0, scale: 1, ground: true))
    }

    // MARK: A lock grown from it

    /// A lock in `body` grown from the cage at `address`: a green post 24 px long and 6 across, its axis out of the
    /// surface, its `extra` keys after.
    func post(_ address: String, extra: String = "") -> String {
        "\n[[shape]]\nin = \"body\"\nid = \"post\"\nkind = \"mesh\"\nover = \"skin\"\naddress = \(address)\naxis = [[0, 0, 0], [0, 0, 24]]\nrings = [{ at = 0, size = [6, 6] }, { at = 1, size = [6, 6] }]\ncolor = \"#00ff00\"\n\(extra)"
    }

    func postIndex(_ s: Scene) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named["it/post"] == .shape($0) })
    }

    func testALockGrowsFromAChartPlaceStandingOnItsFootAlongTheNormal() throws {
        let middle = try frontMiddle()
        let s = try scene(member: member(seams: path, art: post("[\(middle.x), \(middle.y)]")))
        let n = try postIndex(s), host = try index(s)
        XCTAssertEqual(s.formPlaces[n]?.root, host, "it grows from the cage")
        let made = try XCTUnwrap(s.rootedMeshes[host]?.cage)
        let root = try XCTUnwrap(Scene.cageRoot(n, made: made, places: s.formPlaces))
        let axis = try XCTUnwrap(s.rootedMeshes[n]?.loft).spec.axis
        // Its foot is where the place lies on the cage's surface, the middle of the front face, and it stands out of it
        // along the face's normal, +z by the cube's symmetry: near the face's middle, the chart being carried to the
        // limit by the cage's own map, which mixes in its neighbors' places across the seams.
        let foot = root.frame.moved(.origin)
        XCTAssertEqual(axis[0].distance(to: foot), 0, accuracy: 1e-9)
        XCTAssertEqual(foot.vector.x, 0, accuracy: 0.5)
        XCTAssertEqual(foot.vector.y, 0, accuracy: 0.5)
        XCTAssertGreaterThan(foot.vector.z, 10, "on the smoothed front face")
        let way = simd_normalize(axis[1].vector - axis[0].vector)
        XCTAssertEqual(way.z, 1, accuracy: 1e-3, "out of the surface along its normal: \(way)")
        // Its frame's x and y are the chart's two ways on the surface: square to each other and to the normal.
        let x = root.frame.applied(to: Direction3.right).vector, y = root.frame.applied(to: Direction3.up).vector
        XCTAssertEqual(simd_dot(x, y), 0, accuracy: 1e-9)
        XCTAssertEqual(simd_dot(x, way), 0, accuracy: 1e-3)
        // The surface's place one px of the chart along x lies along the frame's x: a little short of a px, the chart
        // keeping the control cage's lengths and a cube's smoothed surface standing inside its cage.
        let along = try XCTUnwrap(root.locator.point(at: root.place + SIMD2(1, 0))).point
        let step = along - foot.vector
        XCTAssertEqual(simd_dot(step, x) / simd_length(step), 1, accuracy: 1e-3)
        XCTAssertEqual(simd_length(step), 0.8, accuracy: 0.2)
    }

    func testALockIsGrownFromAPointByNameAndALockGrowsFromIt() throws {
        let tip = post("\"tip\"") + "\n[[shape]]\nin = \"body\"\nid = \"twig\"\nkind = \"mesh\"\nover = \"post\"\naddress = [1, 0]\naxis = [[0, 0, 0], [0, 0, 8]]\nrings = [{ at = 0, size = [2, 2] }, { at = 1, size = [1, 1] }]\ncolor = \"#00ff00\"\n"
        let s = try scene(member: member(seams: path, art: tip))
        let n = try postIndex(s)
        let chart = try XCTUnwrap(s.rootedMeshes[try index(s)]?.cage?.chart)
        let made = try XCTUnwrap(s.rootedMeshes[try index(s)]?.cage)
        XCTAssertEqual(Scene.cageRoot(n, made: made, places: s.formPlaces)?.place, chart.place(ofPoint: 0))
        let twig = try XCTUnwrap(s.actors.indices.first { s.named["it/twig"] == .shape($0) })
        let post = try XCTUnwrap(s.rootedMeshes[n]?.loft), grown = try XCTUnwrap(s.rootedMeshes[twig]?.loft)
        XCTAssertEqual(grown.spec.axis[0].distance(to: post.frame(at: SurfaceAddress(1, 0)).moved(.origin)), 0, accuracy: 1e-9,
                       "a lock grown from the lock is rooted on it as lofted on the cage")
    }

    func testALockIsSeenStandingOnTheCageFromEveryView() throws {
        let middle = try frontMiddle()
        // The post's green pixels, and how many of them stand next to a pixel of the cube: it is drawn, and drawn
        // touching the cube, from the front, from each side, from above and from below.
        for camera in ["[260, 120, 700]", "[-300, 200, 600]", "[700, 200, 500]", "[200, -350, 600]", "[200, 750, 600]"] {
            let s = try scene(member: member(seams: path, art: post("[\(middle.x), \(middle.y)]")), camera: camera)
            let b = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
            func rgb(_ x: Int, _ y: Int) -> (Int, Int, Int) {
                let i = (y * b.width + x) * 4
                return (Int(b.bytes[i]), Int(b.bytes[i + 1]), Int(b.bytes[i + 2]))
            }
            func green(_ x: Int, _ y: Int) -> Bool { let c = rgb(x, y); return c.1 > 90 && c.1 > c.0 * 2 && c.1 > c.2 * 2 }
            func skin(_ x: Int, _ y: Int) -> Bool { let c = rgb(x, y); return c.0 > 70 && c.0 > c.2 + 30 && c.1 < c.0 }
            var greens = 0, touching = 0
            for y in 2 ..< b.height - 2 {
                for x in 2 ..< b.width - 2 where green(x, y) {
                    greens += 1
                    if [(-2, 0), (2, 0), (0, -2), (0, 2)].contains(where: { skin(x + $0.0, y + $0.1) }) { touching += 1 }
                }
            }
            XCTAssertGreaterThan(greens, 150, "the post is drawn seen from \(camera): \(greens) px")
            XCTAssertGreaterThan(touching, 3, "the post stands on the cube seen from \(camera): \(touching) px touch it")
        }
    }

    func testALockRidesTheCageAsItsPointsMove() throws {
        let middle = try frontMiddle()
        let grown = member(seams: path, art: post("[\(middle.x), \(middle.y)]"))
            .replacingOccurrences(of: "color = \"#cc8866\"\n", with: "color = \"#cc8866\"\nframe.points = \"= list(k, 8, pose[k] * (1 + t))\"\n")
        let s = try scene(member: grown)
        let n = try postIndex(s), host = try index(s)
        let made = try XCTUnwrap(s.rootedMeshes[host]?.cage)
        let rest = try XCTUnwrap(Scene.cageRoot(n, made: made, places: s.formPlaces)).frame.moved(.origin)
        let place = try XCTUnwrap(s.formPlaces[n])
        let pose = try XCTUnwrap(s.skeleton(of: place.use, at: 0.5))
        let ride = try XCTUnwrap(s.meshRide(n, pose: pose, at: 0.5), "a lock on a cage whose points move rides it")
        // The cage grown half again about its middle carries the foot half again as far out, as smoothing is linear.
        let moved = ride.moved(rest).vector
        XCTAssertEqual(moved.x, rest.vector.x * 1.5, accuracy: 0.05)
        XCTAssertEqual(moved.y, rest.vector.y * 1.5, accuracy: 0.05)
        XCTAssertEqual(moved.z, rest.vector.z * 1.5, accuracy: 0.05)
        XCTAssertEqual(ride.applied(to: Direction3(0, 0, 1)).vector.z, 1, accuracy: 1e-3, "still out of the surface")
        let still = try XCTUnwrap(s.skeleton(of: place.use, at: 0))
        if let none = s.meshRide(n, pose: still, at: 0) {
            XCTAssertEqual(none.moved(rest).distance(to: rest), 0, accuracy: 1e-6, "at rest it stands where it grew")
        }
    }

    func testALockPastTheSmoothedSurfacesEdgeIsRefusedAndNeverLeftOut() throws {
        // The front face's corner at point 5, which the seam turns at, and a place a twentieth of the way in from it:
        // on the control cage's chart, but past the edge of the smoothed surface, which stands inside its cage there.
        let s = try scene(member: member(seams: path))
        let chart = try XCTUnwrap(s.rootedMeshes[try index(s)]?.cage?.chart)
        let corners = chart.faceCorners[1].map { chart.places[$0] }
        let middle = corners.reduce(.zero, +) / Double(corners.count)
        let at = corners[1] + (middle - corners[1]) * 0.05
        XCTAssertTrue(chart.holds(at), "on a face of the control cage's chart")
        assertRefused(member(seams: path, art: post("[\(at.x), \(at.y)]")), says: ["past the edge of its smoothed surface"])
    }

    func testALockOverACageIsRefusedWhereWrittenWrong() throws {
        assertRefused(member(art: post("[0, 0]")), says: ["names `skin`, a cage with no chart: a mesh grows from a cage at a place on its chart"])
        assertRefused(member(seams: path, art: post("[100000, 0]")), says: ["falls on no face of the cage's chart: a mesh grows from a place on the chart"])
        assertRefused(member(seams: path, art: post("\"nose\"")), says: ["address` names `nose`, which is no point of the cage"])
        assertRefused(member(seams: path, art: post("[0, 0]", extra: "meld = 2\n")), says: ["a mesh grown from a cage is not shaded into it"])
        let named = member(seams: path, art: post("\"five\"")).replacingOccurrences(of: "[20, -20, 20]", with: "{ name = \"five\", at = [20, -20, 20] }")
        assertRefused(named, says: ["names `five`, a point a seam runs through"])
    }

    // MARK: A pattern on its surface

    func testAWeaveOnTheSurfaceIsRefusedWithNoChartAndDrawnWithOne() throws {
        let weave = "{ kind = \"weave\", weave = \"twill\", twill_count = 3, pitch = 5, warp_color = \"#2c3e66\", weft_color = \"#e8e2d0\", profile = 0.3, bump = 0.6, seed = 3 }"
        assertRefused(member(lit: weave), says: ["is a cage, which has no `lay`", "`seams`"])
        let s = try scene(member: member(seams: path, lit: weave))
        let n = try index(s)
        let finish = try XCTUnwrap(s.litFinish(n, try XCTUnwrap(s.actors[n].shape as? MeshShape)))
        XCTAssertEqual(finish.pattern?.onSurface, true, "laid on its surface by its chart")
        let bare = try scene(member: member(seams: path).replacingOccurrences(of: "color = \"#cc8866\"\n", with: "color = \"#cc8866\"\nfinish = \"lit\"\n"))
        // How far each pixel of the cube's front face differs from its neighbor a thread over, the face standing
        // about the frame's middle: the threads draw it, and the smooth lit surface is nearly even.
        func busy(_ s: Scene) throws -> Double {
            let b = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
            func luma(_ x: Int, _ y: Int) -> Int {
                let i = (y * b.width + x) * 4
                return Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2])
            }
            var sum = 0, count = 0
            for y in 180 ..< 240 { for x in 170 ..< 230 { sum += abs(luma(x, y) - luma(x + 5, y)); count += 1 } }
            return Double(sum) / Double(count)
        }
        let woven = try busy(s), smooth = try busy(bare)
        XCTAssertGreaterThan(woven, smooth * 4 + 20, "the threads are drawn on the cage: \(woven) against \(smooth) on the smooth surface")
    }
}
