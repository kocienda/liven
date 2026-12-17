import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A cage through every door a surface goes through: its shadow on its use's floor, `liven measure`'s reading, and
/// a cage as the source a wrap wraps, a ring is landed on and a sheet is cast onto.
final class CageDoorsTests: XCTestCase {
    /// A cube's eight corners, 40 apart, as a cage in `body`.
    static let cube = """

    [[shape]]
    in = "body"
    id = "cage"
    kind = "mesh"
    color = "#cc8866"
    cage = { points = [
      [-20, -20, -20], [20, -20, -20], [20, 20, -20], [-20, 20, -20],
      [-20, -20, 20], [20, -20, 20], [20, 20, 20], [-20, 20, 20],
    ], faces = [
      [0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7],
    ] }
    """

    /// The cube in `body`, its joint `z` before the picture plane, with `more` beside it.
    func member(z: Double = 0, more: String = "", bingo: String = "") -> String {
        """
        \(bingo)

        [group.body]
        joint = [0, 0, \(z)]
        \(Self.cube)
        \(more)
        """
    }

    func movie(floor: Bool = false) -> String {
        """
        size = [400, 400]
        fps = 2
        end = 1

        [style]
        name = "neomod"

        [camera]

        \(floor ? "[light]\nsky = \"#b9dfea\"\nfrom = [1, 0, 1]\n\n[[shape]]\nkind = \"rect\"\nid = \"ground\"\nradius = 0\nat = [200, 200]\nsize = [400, 400]\ncolor = \"#e0b07a\"\n" : "")
        [[shape]]
        cast-member = "caged"
        id = "it"
        at = [200, 200]
        \(floor ? "floor = \"ground\"" : "")
        """
    }

    func scene(member: String, movie: String? = nil) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cage-doors-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/caged.toml"), atomically: true, encoding: .utf8)
        try (movie ?? self.movie()).write(to: folder.appendingPathComponent("caged.liven"), atomically: true, encoding: .utf8)
        return try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent("caged.liven")) as? Scene)
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    /// How far a point in the cage's part stands off the cage's surface as a source reads it, at step 1.
    func off(_ s: Scene) throws -> (SIMD3<Double>) -> Double {
        let read = try XCTUnwrap(s.sized(try index(s, "it/cage"), step: 1)).mesh
        let p = read.positions.map { SIMD3<Double>($0) }
        let rays = MeshRays(triangles: stride(from: 0, to: read.indices.count, by: 3).map { i in
            (p[Int(read.indices[i])], p[Int(read.indices[i + 1])], p[Int(read.indices[i + 2])])
        })
        return { rays.nearest(to: $0)!.distance }
    }

    // MARK: The floor

    func testACageCastsItsShadowOnItsUsesFloor() throws {
        // The cube's lowest point rests on the floor, so it casts a shadow and lays a patch.
        let s = try scene(member: member(z: 16), movie: movie(floor: true))
        let o = try XCTUnwrap(s.contactOwners.first)
        let shadows = try XCTUnwrap(s.meshShadows(o, at: 0))
        XCTAssertEqual(shadows.shadows.count, 1, "the cage's shadow on the floor")
        XCTAssertFalse(shadows.shadows[0].mesh.positions.isEmpty)
        XCTAssertEqual(try XCTUnwrap(s.meshPatches(o, at: 0)).patches.count, 1, "and its contact patch")
    }

    // MARK: A pattern

    /// A cage has no `lay`, so a pattern laid on its surface is refused naming it; one in space it takes.
    func testACageTakesAPatternInSpaceAndNoneOnItsSurface() throws {
        func lit(_ pattern: String) -> String {
            member().replacingOccurrences(of: "color = \"#cc8866\"\n", with: "color = \"#cc8866\"\nfinish = \"lit\"\npattern = \(pattern)\n")
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cage-pattern-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try lit("{ kind = \"weave\", pitch = 4 }").write(to: folder.appendingPathComponent("props/caged.toml"), atomically: true, encoding: .utf8)
        try movie().write(to: folder.appendingPathComponent("caged.liven"), atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try loadDrawing(scene: folder.appendingPathComponent("caged.liven"))) { error in
            XCTAssertTrue("\(error)".contains("is a cage, which has no `lay`"), "\(error)")
        }
        let s = try scene(member: lit("{ kind = \"weave\", place = \"space\", pitch = 4 }"))
        let n = try index(s, "it/cage")
        XCTAssertEqual(s.litFinish(n, try XCTUnwrap(s.actors[n].shape as? MeshShape))?.pattern?.onSurface, false)
        let cells = try scene(member: lit("{ kind = \"cells\", size = 6 }"))
        XCTAssertEqual(cells.litFinish(n, try XCTUnwrap(cells.actors[n].shape as? MeshShape))?.pattern?.kind, .cells)
    }

    // MARK: Measure

    func testMeasureReadsACageAsACage() throws {
        let s = try scene(member: member())
        let reading = s.surfaceReading(at: 0)
        let cage = try XCTUnwrap(reading.surfaces.first { $0.name == "it/cage" })
        XCTAssertEqual(cage.kind, "cage")
        XCTAssertFalse(cage.points.isEmpty, "each vertex with its point in the member's space")
        XCTAssertNil(cage.grid, "a cage has no grid of rows and columns")
        XCTAssertTrue(SurfaceListing.kinds.contains("cage"))
    }

    // MARK: The lit finish

    func testACageTakesTheLitFinish() throws {
        let lit = member().replacingOccurrences(of: "color = \"#cc8866\"\n", with: "color = \"#cc8866\"\nfinish = \"lit\"\n")
        XCTAssertNotEqual(lit, member())
        let s = try scene(member: lit), toned = try scene(member: member())
        let n = try index(s, "it/cage")
        XCTAssertNotNil(s.litFinish(n, try XCTUnwrap(s.actors[n].shape as? MeshShape)), "painted smooth in linear light")
        XCTAssertNil(toned.litFinish(n, try XCTUnwrap(toned.actors[n].shape as? MeshShape)))
        let picture = { (s: Scene) in try XCTUnwrap(try s.image(at: 0, scale: 1, ground: true).dataProvider?.data as Data?) }
        XCTAssertNotEqual(try picture(s), try picture(toned), "and drawn so")
    }

    // MARK: A source

    func testACageIsWrapped() throws {
        // The cube's limit surface meets the y axis at a face point, a vertex of the surface at every level.
        let bare = try scene(member: member())
        let n = try index(bare, "it/cage")
        let pole = try XCTUnwrap(bare.sized(n, step: 1)).mesh.positions.map { Double($0.y) }.max()!
        let skin = """

        [[shape]]
        in = "body"
        id = "skin"
        kind = "mesh"
        axis = [[0, \(-(pole + 4)), 0], [0, \(pole + 4), 0]]
        wrap = [{ mesh = "cage", depth = 4 }]
        stations = 16
        around = 32
        color = "#6688cc"
        """
        let s = try scene(member: member(more: skin))
        let made = try XCTUnwrap(s.rootedMeshes[try index(s, "it/skin")], "the wrap is made from the cage")
        let off = try off(s)
        // The skin stands its depth off the cage, the poles aside, which close at the axis's ends.
        let points = made.mesh.positions.map { SIMD3<Double>($0) }.filter { abs($0.y) < pole - 2 }
        XCTAssertFalse(points.isEmpty)
        for point in points {
            XCTAssertEqual(off(point), 4, accuracy: 0.5)
        }
    }

    /// A tube of rings in space 60 out round the y axis, from `y = -30` to `30`, with `keys`.
    func sheet(_ keys: String) -> String {
        """

        [[shape]]
        in = "body"
        id = "sheet"
        kind = "mesh"
        surface = "sheet"
        around = 32
        stations = 9
        color = "#6688cc"
        \(keys)
        """
    }
    let tube = "bingo = \"\"\"\nfn sheet(round, along) = [60 * sin(360 * round), 60 * along - 30, 60 * cos(360 * round)]\n\"\"\""

    func testARingIsLandedOnACage() throws {
        let s = try scene(member: member(more: sheet("land = [{ ring = \"last\", on = [{ mesh = \"cage\", depth = 5 }] }]"), bingo: tube))
        let free = try XCTUnwrap(s.rootedMeshes[try index(s, "it/sheet")]?.loft.spec.free)
        let off = try off(s)
        // The last ring, set down 5 off the cage.
        for point in free.points.points.suffix(free.around) {
            XCTAssertEqual(off(point), 5, accuracy: 0.05)
        }
    }

    func testASheetIsCastOntoACage() throws {
        let s = try scene(member: member(more: sheet("cast = [{ mesh = \"cage\", depth = 5 }]\nbehind = 70"), bingo: tube))
        let free = try XCTUnwrap(s.rootedMeshes[try index(s, "it/sheet")]?.loft.spec.free)
        let off = try off(s)
        // Each point whose ray met the cage stands its depth off it; the rest are left 60 out, as written.
        var cast = 0
        for point in free.points.points {
            let out = simd_length(SIMD2(point.x, point.z))
            if abs(out - 60) < 1e-6 { continue }
            cast += 1
            XCTAssertEqual(off(point), 5, accuracy: 0.3)
        }
        XCTAssertGreaterThan(cast, 0, "the sheet is set down on the cage")
    }
}
