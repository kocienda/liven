import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A ring of a mesh of rings in space set down on other meshes by `land`: the key's refusals, the meshes it may
/// name, where the landed ring stands and how its move is carried along the surface.
final class LandKeysTests: XCTestCase {
    static let around = 32, stations = 9
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A ball of `radius` about `center` in part `part`, lofted along y from rings at the cosine shares of a circle.
    func ball(id: String = "ball", part: String = "body", center: SIMD3<Double> = .zero, radius: Double = 40, more: String = "") -> String {
        let rings = (0 ... 32).map { k -> String in
            let angle = Double.pi * Double(k) / 32
            let at = k == 32 ? 1 : (1 - cos(angle)) / 2, size = k == 0 || k == 32 ? 0 : 2 * radius * sin(angle)
            return "  { at = \(at), size = [\(size), \(size)] },"
        }.joined(separator: "\n")
        return """

        [[shape]]
        in = "\(part)"
        id = "\(id)"
        kind = "mesh"
        axis = [[\(center.x), \(center.y - radius), \(center.z)], [\(center.x), \(center.y + radius), \(center.z)]]
        rings = [
        \(rings)
        ]
        color = "#cc8866"
        shade = "#884433"
        \(more)
        """
    }

    /// The band as written: a tube round the y axis in its part's space, its first ring 60 out at `y = -40 - lift`
    /// and its last on a sphere of radius 43 about `[0, -lift, 0]`, at `y = 20 - lift`.
    func written(lift: Double = 0) -> [SIMD3<Double>] {
        (0 ..< Self.stations).flatMap { r in
            (0 ..< Self.around).map { c in
                let round = Double(c) / Double(Self.around), along = Double(r) / Double(Self.stations - 1)
                let radius = 60 - (60 - 38.065733) * along
                return SIMD3(radius * sin(2 * .pi * round), -40 + 60 * along - lift, radius * cos(2 * .pi * round))
            }
        }
    }

    /// A member in depth with a part `lid` under `body`, a ball in `body` and the band, in `part`, with its `land`.
    func member(land: String, part: String = "body", lift: Double = 0, id: String = "band", more: String = "", lid: String = "") -> String {
        """
        bingo = \"\"\"
        fn radius(along) = 60 - (60 - 38.065733) * along
        fn band(round, along) = [radius(along) * sin(360 * round), 60 * along - 40 - \(lift), radius(along) * cos(360 * round)]
        \"\"\"

        [group.body]
        joint = [0, 0, 0]

        [group.lid]
        in = "body"
        joint = [0, 10, 0]
        \(lid)
        \(ball())

        [[shape]]
        in = "\(part)"
        id = "\(id)"
        kind = "mesh"
        surface = "band"
        around = \(Self.around)
        stations = \(Self.stations)
        color = "#6688cc"
        shade = "#334488"
        \(land)
        \(more)
        """
    }

    let last5 = "land = [{ ring = \"last\", on = [{ mesh = \"ball\", depth = 5 }] }]"
    let movie = "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"landed\"\nid = \"it\"\nat = [150, 200]\n"

    func scene(_ member: String) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("land-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try member.write(to: folder.appendingPathComponent("props/landed.toml"), atomically: true, encoding: .utf8)
        try movie.write(to: folder.appendingPathComponent("landed.liven"), atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: folder.appendingPathComponent("landed.liven")) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    /// The band's grid as the scene lofted it.
    func grid(_ s: Scene, _ name: String = "it/band") throws -> [SIMD3<Double>] {
        try XCTUnwrap(s.rootedMeshes[try index(s, name)]?.loft.spec.free, name).points.points
    }

    func row(_ points: [SIMD3<Double>], _ r: Int) -> ArraySlice<SIMD3<Double>> { points[r * Self.around ..< (r + 1) * Self.around] }

    func assertRefused(_ member: String, says words: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(member), file: file, line: line) { error in
            for w in words { XCTAssertTrue("\(error)".contains(w), "says \(w): \(error)", file: file, line: line) }
        }
    }

    // MARK: The key's refusals

    func testWhatLandDoesNotTakeIsRefusedAtItsPlace() {
        func refused(_ land: String, _ words: String..., file: StaticString = #filePath, line: UInt = #line) {
            assertRefused(member(land: land), says: words, file: file, line: line)
        }
        refused("land = 3", "shape[1].land`", "a list of the rings")
        refused("land = [3]", "shape[1].land[0]`", "a ring this mesh sets down")
        refused("land = [{ ring = \"last\", on = [{ mesh = \"ball\", depth = 5 }], way = \"out\" }]", "land[0]", "way")
        refused("land = [{ ring = \"middle\", on = [{ mesh = \"ball\", depth = 5 }] }]", "land[0].ring`", "\"first\" or \"last\"")
        refused("land = [{ on = [{ mesh = \"ball\", depth = 5 }] }]", "land[0].ring`")
        refused("land = [{ ring = \"last\", on = [{ mesh = \"ball\", depth = 5 }] }, { ring = \"last\", on = [{ mesh = \"ball\", depth = 2 }] }]",
                "land[1].ring`", "land[0]` lands already")
        refused("land = [{ ring = \"last\", on = [] }]", "land[0].on`", "one or more")
        refused("land = [{ ring = \"last\" }]", "land[0].on`", "one or more")
        refused("land = [{ ring = \"last\", on = [{ mesh = \"ball\", depth = -1 }] }]", "land[0].on[0].depth`", "0 or more")
        refused("land = [{ ring = \"last\", on = [{ mesh = \"ball\" }] }]", "land[0].on[0].depth`")
        refused("land = [{ ring = \"last\", on = [{ mesh = \"ball\", depth = 5, bridge = 2 }] }]", "land[0].on[0]", "bridge")
        refused("land = [{ ring = \"last\", on = [{ mesh = \"ball\", depth = 5 }], reach = 0 }]", "land[0].reach`", "more than 0 and at most 1")
        refused("land = [{ ring = \"last\", on = [{ mesh = \"ball\", depth = 5 }], reach = 1.5 }]", "land[0].reach`", "more than 0 and at most 1")
    }

    // MARK: The meshes it may name

    func testWhatARingMayNotBeLandedOnIsRefusedByName() {
        func on(_ name: String) -> String { "land = [{ ring = \"last\", on = [{ mesh = \"ball\", depth = 5 }, { mesh = \"\(name)\", depth = 5 }] }]" }
        assertRefused(member(land: on("nope")), says: ["land[0].on[1].mesh`", "`nope`", "no mesh's `id`"])
        assertRefused(member(land: on("band")), says: ["land[0].on[1].mesh`", "`band`", "the mesh itself"])
        let ridge = "\n[[shape]]\nin = \"body\"\nid = \"ridge\"\nkind = \"relief\"\nover = \"ball\"\naddress = [0.5, 0]\nd = \"M -10 0 L 10 0\"\nwidth = 6\nrise = 2\n"
        assertRefused(member(land: on("ridge"), more: ridge), says: ["land[0].on[1].mesh`", "`ridge`", "a relief", "name its host"])
        assertRefused(member(land: on("gone"), more: ball(id: "gone", more: "hide = \"= 1\"")), says: ["land[0].on[1].mesh`", "`gone`", "left out", "landed only on meshes the movie holds"])
        let skin = "\n[[shape]]\nin = \"body\"\nid = \"skin\"\nkind = \"mesh\"\naxis = [[0, -46, 0], [0, 46, 0]]\nwrap = [{ mesh = \"ball\", depth = 6 }]\ncolor = \"#cc8866\"\n"
        assertRefused(member(land: on("skin"), more: skin), says: ["land[0].on[1].mesh`", "`skin`", "a mesh that wraps others"])
        // A mesh of rings in space that itself lands a ring is made beside the wraps, so nothing is landed on it.
        let other = "\n[[shape]]\nin = \"body\"\nid = \"other\"\nkind = \"mesh\"\nsurface = \"band\"\n\(last5)\ncolor = \"#cc8866\"\n"
        assertRefused(member(land: on("other"), more: other), says: ["land[0].on[1].mesh`", "`other`", "a mesh of rings in space that lands a ring or is cast is made after the meshes it is landed on"])
    }

    /// A mesh that lands a ring is made after the meshes it is landed on, beside the wraps, so no wrap is made from it.
    func testAWrapNamingALandedMeshIsRefused() {
        let skin = "\n[[shape]]\nin = \"body\"\nid = \"skin\"\nkind = \"mesh\"\naxis = [[0, -46, 0], [0, 46, 0]]\nwrap = [{ mesh = \"band\", depth = 4 }]\ncolor = \"#cc8866\"\n"
        assertRefused(member(land: last5, more: skin), says: ["wrap[0].mesh", "`band`", "a mesh of rings in space that lands a ring or is cast is made after the meshes it is landed on or cast onto"])
    }

    func testAMeshIsNotShadedIntoALandedOne() {
        let stub = ball(id: "stub", center: SIMD3(0, 20, 43), radius: 6, more: "into = \"band\"\nmeld = 4")
        assertRefused(member(land: last5, more: stub), says: ["into`", "`band`", "a mesh is not shaded into a mesh that is landed yet"])
    }

    // MARK: Where the landed ring stands

    func testALandedRingStandsItsDepthOffAndItsMoveDiesAwayAlongTheSurface() throws {
        let s = try scene(member(land: last5))
        let mesh = try XCTUnwrap(s.actors[try index(s, "it/band")].shape as? MeshShape)
        XCTAssertNil(mesh.loft, "made by the scene")
        XCTAssertEqual(mesh.free?.landings, [MeshShape.FreeSurface.Land(last: true, sources: [.init(mesh: "ball", depth: 5)], reach: 1)])
        let was = written(), now = try grid(s)
        XCTAssertEqual(now.count, was.count)
        let end = Self.stations - 1
        for p in row(now, end) { XCTAssertEqual(simd_length(p), 45, accuracy: 0.05) }
        for (p, q) in zip(row(now, 0), row(was, 0)) { XCTAssertLessThan(simd_length(p - q), 1e-9) }
        for r in 0 ... end {
            let weight = Scene.landWeight(distance: Double(end - r) / Double(end), reach: 1)
            for c in 0 ..< Self.around {
                let move = now[end * Self.around + c] - was[end * Self.around + c]
                XCTAssertLessThan(simd_length(now[r * Self.around + c] - was[r * Self.around + c] - weight * move), 1e-9, "row \(r)")
            }
        }
        // The ring moved: it was written 3 px off the ball.
        XCTAssertEqual(simd_length(now[end * Self.around] - was[end * Self.around]), 2, accuracy: 0.05)
        XCTAssertFalse(try XCTUnwrap(s.rootedMeshes[try index(s, "it/band")]).mesh.indices.isEmpty)
        XCTAssertNoThrow(try s.image(at: 0, panels: []))
    }

    func testTheWeightIsAllAtTheRingAndNoneFromItsReach() {
        XCTAssertEqual(Scene.landWeight(distance: 0, reach: 1), 1)
        XCTAssertEqual(Scene.landWeight(distance: 1, reach: 1), 0)
        XCTAssertEqual(Scene.landWeight(distance: 0.5, reach: 1), 0.5, accuracy: 1e-12)
        XCTAssertEqual(Scene.landWeight(distance: 0.25, reach: 0.25), 0)
        XCTAssertEqual(Scene.landWeight(distance: 0.125, reach: 0.25), 0.5, accuracy: 1e-12)
    }

    func testAReachLeavesTheRowsPastItUnmoved() throws {
        let s = try scene(member(land: "land = [{ ring = \"last\", on = [{ mesh = \"ball\", depth = 5 }], reach = 0.25 }]"))
        let was = written(), now = try grid(s)
        let end = Self.stations - 1
        for p in row(now, end) { XCTAssertEqual(simd_length(p), 45, accuracy: 0.05) }
        for r in 0 ... end {
            let moved = zip(row(now, r), row(was, r)).map { simd_length($0 - $1) }.max()!
            if Double(end - r) / Double(end) >= 0.25 { XCTAssertLessThan(moved, 1e-9, "row \(r)") } else { XCTAssertGreaterThan(moved, 0.1, "row \(r)") }
        }
    }

    func testBothEndsLandedEachStandAtTheirOwnDepth() throws {
        let both = "land = [{ ring = \"first\", on = [{ mesh = \"ball\", depth = 30 }] }, { ring = \"last\", on = [{ mesh = \"ball\", depth = 5 }] }]"
        let now = try grid(try scene(member(land: both)))
        for p in row(now, 0) { XCTAssertEqual(simd_length(p), 70, accuracy: 0.05) }
        for p in row(now, Self.stations - 1) { XCTAssertEqual(simd_length(p), 45, accuracy: 0.05) }
    }

    func testAMeshInAnotherPartIsReadAtRest() throws {
        // The band in `lid`, 10 px above the body and turned by a pose: the ball stands 10 px below in its space.
        let s = try scene(member(land: last5, part: "lid", lift: 10, lid: "frame.turn = \"= [30, 0, 0]\""))
        let now = try grid(s)
        for p in row(now, Self.stations - 1) { XCTAssertEqual(simd_length(p + SIMD3(0, 10, 0)), 45, accuracy: 0.05) }
    }

    func testAReliefOverALandedMeshStandsOnTheLandedSurface() throws {
        let ridge = "\n[[shape]]\nin = \"body\"\nid = \"ridge\"\nkind = \"relief\"\nover = \"band\"\naddress = [1, 0]\nd = \"M -10 0 L 10 0\"\nwidth = 6\nrise = 2\n"
        let s = try scene(member(land: last5, more: ridge))
        let loft = try XCTUnwrap(s.rootedMeshes[try index(s, "it/band")]?.loft)
        XCTAssertEqual(loft.spec.reliefs.count, 1)
        for p in row(try XCTUnwrap(loft.spec.free).points.points, Self.stations - 1) { XCTAssertEqual(simd_length(p), 45, accuracy: 0.05) }
        // At the relief's middle the surface stands its rise off the landed ring, 45 px from the ball's center.
        let at = loft.point(at: SurfaceAddress(1, 0))
        XCTAssertEqual(simd_length(at.vector), 47, accuracy: 0.5)
        XCTAssertNoThrow(try s.image(at: 0, panels: []))
    }

    func testAMovieWithNoWrapAndNoLandedMeshIsMadeInOnePass() throws {
        for name in ["box-set.liven", "follow-in-depth.liven", "bounce-in-depth.liven"] {
            let s = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/\(name)")) as? Scene, name)
            XCTAssertTrue(s.wrapSources.isEmpty && s.landSources.isEmpty, name)
            XCTAssertTrue(Scene.wrapFamily(places: s.formPlaces, wraps: Set(s.wrapSources.keys).union(s.landSources.keys)).isEmpty, name)
        }
        // A mesh of rings in space that lands no ring is made where it is read, with the first pass.
        let s = try scene(member(land: ""))
        XCTAssertTrue(s.landSources.isEmpty)
        XCTAssertNotNil((s.actors[try index(s, "it/band")].shape as? MeshShape)?.loft)
    }
}
