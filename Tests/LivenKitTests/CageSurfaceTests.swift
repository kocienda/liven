import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A cage made when the movie is read and drawn: smoothed to the level its drawn size needs, carried by the parts its
/// landed points go with, kept as any resting surface when nothing moves it, and smoothed again in each frame from the
/// points a `frame.points` gives, by the map its level keeps.
final class CageSurfaceTests: XCTestCase {
    /// A cube's eight corners as a cage in `body`, with `more` beside it.
    func member(more: String = "") -> String {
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
        cage = { points = [
          [-20, -20, -20], [20, -20, -20], [20, 20, -20], [-20, 20, -20],
          [-20, -20, 20], [20, -20, 20], [20, 20, 20], [-20, 20, 20],
        ], faces = [
          [0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7],
        ] }
        \(more)
        """
    }

    /// The cube's first corner moved out along x by the param `wide`, in each frame.
    static let moving = """
    frame.points = "= [[-$wide, -20, -20], [20, -20, -20], [20, 20, -20], [-20, 20, -20], [-20, -20, 20], [20, -20, 20], [20, 20, 20], [-20, 20, 20]]"
    """

    func movie(with: String = "") -> String {
        "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"caged\"\nid = \"it\"\nat = [150, 200]\n\(with)\n"
    }

    /// A folder holding the member and the movie, removed when the test ends.
    func folder(member: String, movie: String) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cage-surface-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/caged.toml"), atomically: true, encoding: .utf8)
        try movie.write(to: folder.appendingPathComponent("caged.liven"), atomically: true, encoding: .utf8)
        return folder.appendingPathComponent("caged.liven")
    }

    func scene(member: String, movie: String? = nil, memory: LoadMemory? = nil) throws -> Scene {
        let url = try folder(member: member, movie: movie ?? self.movie())
        let drawing = try loadDrawing(scene: url, memory: memory)
        return try XCTUnwrap(drawing as? Scene)
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    /// The cage's surface as it is drawn at `t`, in its part's space.
    func drawn(_ s: Scene, _ n: Int, at t: Double) throws -> SurfaceMesh {
        let (p, _) = try XCTUnwrap(s.framePose(s.actors[n], t))
        let form = try XCTUnwrap(s.formDrawn(n, p, at: t, lens: s.formLens(at: t)))
        return try XCTUnwrap(form.surface?.mesh)
    }

    // MARK: Made and sized

    func testAStillCageIsMadeAndSmoothedFinerForALargerDrawnSize() throws {
        let s = try scene(member: member())
        let n = try index(s, "it/skin")
        let made = try XCTUnwrap(s.rootedMeshes[n])
        XCTAssertNil(made.loft, "a cage has no loft")
        let cage = try XCTUnwrap(made.cage)
        XCTAssertFalse(made.mesh.positions.isEmpty, "made at level one when the movie is read")
        let small = try XCTUnwrap(s.sized(n, step: 1)), large = try XCTUnwrap(s.sized(n, step: 64))
        XCTAssertLessThan(cage.level(step: 1), cage.level(step: 64), "a larger drawn size needs more levels")
        XCTAssertGreaterThan(large.mesh.positions.count, small.mesh.positions.count)
        // A closed cube smooths to a rounded solid inside its cage, about its middle.
        for p in large.mesh.positions {
            XCTAssertLessThanOrEqual(simd_reduce_max(simd_abs(SIMD3<Double>(p))), 20 + 1e-6)
            XCTAssertGreaterThan(simd_length(SIMD3<Double>(p)), 10)
        }
        XCTAssertNil(made.carried, "a cage none of whose points goes with another part is carried by none")
    }

    func testAStillCageIsDrawnAsItRestsAtEveryMoment() throws {
        let s = try scene(member: member())
        let n = try index(s, "it/skin")
        let first = try drawn(s, n, at: 0), last = try drawn(s, n, at: 1)
        XCTAssertFalse(first.positions.isEmpty)
        XCTAssertEqual(first.positions, last.positions)
        XCTAssertNil(s.framedCagePoints(n, try XCTUnwrap(s.framePose(s.actors[n], 0)).0), "no `frame.points`, no points in the frame")
    }

    // MARK: Moving

    func testACageWhosePointsReadAMovingParamIsSmoothedAgainInEachFrame() throws {
        // The exact path, which a cage whose points are a straight blend of its params takes only with morphing
        // withheld; `CageMorphTests` holds the blend to it.
        let s = try CageMorphing.withheld { try scene(member: member(more: Self.moving), movie: movie(with: "with = { wide = \"= 20 + 10 * t\" }")) }
        let n = try index(s, "it/skin")
        let still = try XCTUnwrap(s.sized(n, step: 1))
        let atRest = try drawn(s, n, at: 0), moved = try drawn(s, n, at: 1)
        XCTAssertEqual(atRest.positions.count, moved.positions.count, "the same level, the kept map applied to other points")
        XCTAssertEqual(atRest.indices, moved.indices)
        XCTAssertNotEqual(atRest.positions, moved.positions, "the first corner moved out by 10 px")
        // At 0 the param is 20 and the points are the cage's as written.
        let level = try XCTUnwrap(s.rootedMeshes[n]?.cage).level(step: s.drawnStep(of: n, at: 0, lens: s.formLens(at: 0)))
        let written = try XCTUnwrap(s.rootedMeshes[n]?.cage).mesh(step: s.drawnStep(of: n, at: 0, lens: s.formLens(at: 0)))
        XCTAssertEqual(atRest.positions, written.positions, "at level \(level), drawn from its points as written")
        XCTAssertFalse(still.mesh.positions.isEmpty)
        // At 1 the corner stands at x = -30: the surface reaches further out toward it, and nowhere else past the cube.
        XCTAssertLessThan(moved.positions.map { Double($0.x) }.min()!, atRest.positions.map { Double($0.x) }.min()! - 1)
        XCTAssertEqual(moved.positions.map { Double($0.x) }.max()!, atRest.positions.map { Double($0.x) }.max()!, accuracy: 1)
    }

    func testFramePointsAreOneInDepthForEachPointTheCageWrites() throws {
        let short = "frame.points = \"= [[-$wide, -20, -20], [20, -20, -20]]\""
        XCTAssertThrowsError(try scene(member: member(more: short), movie: movie(with: "with = { wide = \"= 20 + 10 * t\" }"))) { error in
            XCTAssertTrue("\(error)".contains("2 points for `frame.points`, and the cage writes 8"), "\(error)")
        }
        let flat = "frame.points = \"= [[1, 2], [3, 4]]\""
        XCTAssertThrowsError(try scene(member: member(more: flat))) { error in
            XCTAssertTrue("\(error)".contains("a list of points in depth"), "\(error)")
        }
    }

    func testFramePointsAreRefusedOnAMeshThatIsNoCage() throws {
        let loft = """
        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "skin"
        kind = "mesh"
        color = "#cc8866"
        axis = [[0, -20, 0], [0, 20, 0]]
        rings = [{ at = 0, size = [0, 0] }, { at = 0.5, size = [30, 30] }, { at = 1, size = [0, 0] }]
        frame.points = "= [[0, 0, 0]]"
        """
        XCTAssertThrowsError(try scene(member: loft)) { error in
            XCTAssertTrue("\(error)".contains("frame.points` moves the points of a mesh written as a `cage`, and this mesh has none"), "\(error)")
        }
    }

    // MARK: Carried

    func testALandedCageIsCarriedByThePartsItsPointsLandedOn() throws {
        let landing = CageLandingTests()
        let s = try scene(member: landing.member(), movie: landing.movie)
        let n = try index(s, "it/skin")
        let made = try XCTUnwrap(s.rootedMeshes[n])
        XCTAssertNotNil(made.carried, "points landed on the arm go with it")
        let surface = try drawn(s, n, at: 0)
        let carried = try XCTUnwrap(surface.carried, "each vertex carries its shares to the painter")
        XCTAssertEqual(carried.count, surface.positions.count)
        // Every face touches a point on the arm, so the shares run from little of the arm by the ball to most of it by
        // the bar.
        let arm = carried.map { Double($0.share[0]) }
        XCTAssertLessThan(arm.min()!, 0.25, "by the ball the surface goes mostly with the body")
        XCTAssertGreaterThan(arm.max()!, 0.75, "by the bar it goes mostly with the arm")
    }

    // MARK: Loads

    func testAWarmLoadMakesTheCageTheColdOneMakes() throws {
        let landing = CageLandingTests()
        let url = try folder(member: landing.member(), movie: landing.movie)
        let memory = LoadMemory()
        let cold = try XCTUnwrap(try loadDrawing(scene: url, memory: memory) as? Scene)
        let warm = try XCTUnwrap(try loadDrawing(scene: url, memory: memory) as? Scene)
        let n = try index(cold, "it/skin")
        XCTAssertEqual(cold.rootedMeshes[n]?.cage?.cage, warm.rootedMeshes[n]?.cage?.cage)
        XCTAssertEqual(cold.sized(n, step: 16)?.mesh.positions, warm.sized(n, step: 16)?.mesh.positions)
        XCTAssertEqual(cold.sized(n, step: 16)?.mesh.carried?.count, warm.sized(n, step: 16)?.mesh.carried?.count)
    }
}
