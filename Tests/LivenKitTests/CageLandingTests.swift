import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A cage's points set down on other meshes of its member by their own `land`, and the parts each point goes with:
/// its written `shares`, else the part of the mesh it landed on, else the mesh's own part. The cage stands in `body`
/// beside a ball of radius 40 about the origin; a bar of radius 6 along x at `y = -50` stands in `arm`, under it.
final class CageLandingTests: XCTestCase {
    /// A closed loft of `radius` about `center`, lofted from `from` to `to` through `rings`.
    func loft(id: String, part: String, axis: String, rings: [(at: Double, size: Double)]) -> String {
        """

        [[shape]]
        in = "\(part)"
        id = "\(id)"
        kind = "mesh"
        axis = \(axis)
        rings = [
        \(rings.map { "  { at = \($0.at), size = [\($0.size), \($0.size)] }," }.joined(separator: "\n"))
        ]
        color = "#cc8866"
        """
    }

    var ball: String {
        loft(id: "ball", part: "body", axis: "[[0, -40, 0], [0, 40, 0]]", rings: (0 ... 32).map { k in
            let angle = Double.pi * Double(k) / 32
            return (k == 32 ? 1 : (1 - cos(angle)) / 2, k == 0 || k == 32 ? 0 : 80 * sin(angle))
        })
    }

    var bar: String {
        loft(id: "bar", part: "arm", axis: "[[-60, 0, 0], [60, 0, 0]]", rings: [(0, 0), (0.02, 12), (0.98, 12), (1, 0)])
    }

    /// The cage's points, each with its `land` and `shares`, and three faces over them.
    static let points = """
      { at = [0, 60, 0], land = [{ mesh = "ball", depth = 3 }] },
      { at = [30, 60, 0], land = [{ mesh = "ball", depth = 3 }] },
      { at = [0, -70, 10], land = [{ mesh = "bar", depth = 2 }] },
      { at = [30, -70, 10], land = [{ mesh = "bar", depth = 2 }] },
      [-30, 0, 60],
      { at = [-30, 30, 60], land = [{ mesh = "ball", depth = 3 }], shares = { arm = 0.25 } },
      { name = "crease", at = [0, -45, 2], land = [{ mesh = "ball", depth = 3 }, { mesh = "bar", depth = 3 }] },
      { at = [-30, -70, 10], land = [{ mesh = "bar", depth = 2 }], shares = { body = 1 } },
    """

    func member(points: String = points) -> String {
        """
        [group.body]
        joint = [0, 0, 0]

        [group.arm]
        in = "body"
        joint = [0, -50, 0]

        [[shape]]
        in = "body"
        id = "skin"
        kind = "mesh"
        color = "#cc8866"
        cage = { points = [
        \(points)
        ], faces = [[0, 2, 3, 1], [0, 5, 4, 2], [2, 4, 6], [2, 6, 7]] }
        \(ball + bar)
        """
    }

    let movie = "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"caged\"\nid = \"it\"\nat = [150, 200]\n"

    func scene(member: String) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cage-land-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/caged.toml"), atomically: true, encoding: .utf8)
        try movie.write(to: folder.appendingPathComponent("caged.liven"), atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: folder.appendingPathComponent("caged.liven")) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    /// The cage's points as they rest, with the rig's index of `body` and of `arm`.
    func landed(_ s: Scene) throws -> (points: Scene.CagePoints, body: Int, arm: Int) {
        let n = try index(s, "it/skin")
        let sources = try XCTUnwrap(s.cageSources[n])
        let made = try XCTUnwrap(try Scene.cagePoints(n, sources: sources, actors: s.actors, places: s.formPlaces, useRigs: s.useRigs, out: s.rootedMeshes))
        let rig = try XCTUnwrap(s.useRigs[s.formPlaces[n]!.use])
        return (made, try XCTUnwrap(rig.names.firstIndex(of: "body")), try XCTUnwrap(rig.names.firstIndex(of: "arm")))
    }

    /// How far a point stands off a mesh's surface as it is lofted, sampled finely, in the cage's part's space: the
    /// ball's stands in that part, and the bar's part stands 50 px below it.
    func off(_ s: Scene, _ name: String) throws -> (SIMD3<Double>) -> Double {
        let n = try index(s, name)
        let mesh = try XCTUnwrap(s.actors[n].shape as? MeshShape), loft = try XCTUnwrap(mesh.loft)
        let read = Scene.sampled(Scene.Rooted(loft: loft, mesh: mesh.mesh), tolerance: 0.005).mesh
        let lift = name.hasSuffix("bar") ? SIMD3<Double>(0, -50, 0) : .zero
        let p = read.positions.map { SIMD3<Double>($0) + lift }
        let rays = MeshRays(triangles: stride(from: 0, to: read.indices.count, by: 3).map { i in
            (p[Int(read.indices[i])], p[Int(read.indices[i + 1])], p[Int(read.indices[i + 2])])
        })
        return { rays.nearest(to: $0)!.distance }
    }

    func assertRefused(_ member: String, says words: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(member: member), file: file, line: line) { error in
            for w in words { XCTAssertTrue("\(error)".contains(w), "says \(w): \(error)", file: file, line: line) }
        }
    }

    // MARK: Where the points stand

    func testEachLandedPointStandsItsDepthOffItsMesh() throws {
        let s = try scene(member: member())
        let (made, _, _) = try landed(s)
        let offBall = try off(s, "it/ball"), offBar = try off(s, "it/bar")
        for k in [0, 1, 5] { XCTAssertEqual(offBall(made.points[k]), 3, accuracy: 0.05, "point \(k) on the ball") }
        for k in [2, 3, 7] { XCTAssertEqual(offBar(made.points[k]), 2, accuracy: 0.05, "point \(k) on the bar") }
        XCTAssertEqual(made.points[4], SIMD3(-30, 0, 60), "a point not landed stands where it is written")
        // Set down along the way out of the ball from where it was written.
        XCTAssertLessThan(simd_distance(simd_normalize(made.points[1]), simd_normalize(SIMD3<Double>(30, 60, 0))), 1e-3)
    }

    func testAPointInTheCreaseStandsItsDepthOffBoth() throws {
        let s = try scene(member: member())
        let (made, _, _) = try landed(s)
        let offBall = try off(s, "it/ball"), offBar = try off(s, "it/bar")
        XCTAssertEqual(offBall(made.points[6]), 3, accuracy: 0.05)
        XCTAssertEqual(offBar(made.points[6]), 3, accuracy: 0.05)
    }

    // MARK: What each point goes with

    func testEachPointGoesWithThePartItLandedOnOrItsWrittenShares() throws {
        let (made, body, arm) = try landed(try scene(member: member()))
        let carried = try XCTUnwrap(made.carried)
        XCTAssertEqual(carried.part, body)
        XCTAssertEqual(carried.parts, [arm], "only `arm` carries: the ball is the mesh's own part")
        let shares = try XCTUnwrap(made.shares)
        XCTAssertEqual(shares.count, 8)
        func share(_ k: Int) -> Float { shares[k].share[0] }
        XCTAssertEqual(share(0), 0, "landed on the ball, in the mesh's own part")
        XCTAssertEqual(share(1), 0)
        XCTAssertEqual(share(2), 1, "landed on the bar, so wholly with `arm`")
        XCTAssertEqual(share(3), 1)
        XCTAssertEqual(shares[2].index[0], 0, "`arm`, the first of the cage's carriers")
        XCTAssertEqual(share(4), 0, "not landed, so with the mesh's own part")
        XCTAssertEqual(share(5), 0.25, "written shares win over where it landed")
        XCTAssertEqual(share(6), 0.5, "in the crease of the ball and the bar, half with each part")
        XCTAssertEqual(share(7), 0, "written wholly to `body`, though landed on the bar")
        XCTAssertTrue(shares.allSatisfy { $0.share[1] == 0 && $0.share[2] == 0 && $0.share[3] == 0 })
    }

    func testACageWhosePointsGoWithItsOwnPartAloneHasNoCarriers() throws {
        let points = Self.points.replacingOccurrences(of: "\"bar\"", with: "\"ball\"").replacingOccurrences(of: "{ arm = 0.25 }", with: "{ body = 0.5 }")
        let s = try scene(member: member(points: points))
        let (made, _, _) = try landed(s)
        XCTAssertNil(made.shares)
        XCTAssertNil(made.carried)
        XCTAssertEqual(try off(s, "it/ball")(made.points[2]), 2, accuracy: 0.05)
    }

    func testAPointWithNoLandOrSharesReadsAsWritten() throws {
        let s = try scene(member: member())
        let n = try index(s, "it/skin")
        let sources = try XCTUnwrap(s.cageSources[n])
        XCTAssertEqual(sources.lands[4], [])
        XCTAssertNil(sources.written[4])
        XCTAssertEqual(sources.lands[6].count, 2)
        XCTAssertEqual(try XCTUnwrap(sources.written[5]).map(\.share), [0.25])
        XCTAssertTrue((s.actors[n].shape as! MeshShape).cage!.waits)
    }

    // MARK: Refusals

    func testWhatAPointMayNotSay() {
        func with(_ point: String) -> String { member(points: Self.points.replacingOccurrences(of: "[-30, 0, 60],", with: point + ",")) }
        assertRefused(with("{ at = [-30, 0, 60], land = [{ mesh = \"nose\", depth = 3 }] }"),
                      says: ["shape[0].cage.points[4].land[0].mesh`", "`nose`", "no mesh's `id`"])
        assertRefused(with("{ at = [-30, 0, 60], land = [{ mesh = \"skin\", depth = 3 }] }"), says: ["the mesh itself", "a cage's point is landed on other meshes"])
        assertRefused(with("{ at = [-30, 0, 60], land = [{ mesh = \"ball\" }] }"), says: ["depth"])
        assertRefused(with("{ at = [-30, 0, 60], land = [{ mesh = \"ball\", depth = -1 }] }"), says: ["0 or more"])
        assertRefused(with("{ at = [-30, 0, 60], land = [] }"), says: ["shape[0].cage.points[4].land`", "one or more"])
        assertRefused(with("{ at = [-30, 0, 60], land = [{ mesh = \"ball\", depth = 3, rim = 1 }] }"), says: ["rim"])
        assertRefused(with("{ at = [-30, 0, 60], shares = { leg = 0.5 } }"), says: ["shape[0].cage.points[4].shares`", "`leg`", "no part", "`arm`"])
        assertRefused(with("{ at = [-30, 0, 60], shares = { arm = 0.75, body = 0.5 } }"), says: ["adds to 1.25", "at most 1"])
        assertRefused(with("{ at = [-30, 0, 60], shares = { arm = 0 } }"), says: ["shape[0].cage.points[4].shares.arm`", "more than 0"])
        assertRefused(with("{ at = [-30, 0, 60], shares = { } }"), says: ["`{ <part> = <share>, … }`"])
        assertRefused(with("{ at = [-30, 0, 60], spin = 1 }"), says: ["spin"])
    }

    func testACagesPointLandsOnNoOtherCage() {
        let other = """

        [[shape]]
        in = "body"
        id = "other"
        kind = "mesh"
        color = "#cc8866"
        cage = { points = [{ at = [0, 0, 90], land = [{ mesh = "skin", depth = 1 }] }, [10, 0, 90], [0, 10, 90]], faces = [[0, 1, 2]] }
        """
        assertRefused(member() + other, says: ["shape[3].cage.points[0].land[0].mesh`", "`skin`, a cage", "landed on no other cage"])
    }
}
