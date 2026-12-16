import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A cage's `into` worked when the movie is read: the meshes it names read as made, set down in its part's space
/// through the rest skeleton, and its painted normals blended toward theirs within its `meld`, no point moved. The
/// member is a ball of radius 40 about the origin in `body`, a bar of radius 6 along x in `arm`, whose joint stands at
/// `[0, -50, 0]`, and a flat patch of skin at `z = 45` over the ball's front, facing the viewer.
final class CageJoinLoadTests: XCTestCase {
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

    /// A flat patch of three by three points at `z`, its faces wound to face +z, joined as `joining` says.
    func patch(id: String, z: Double, joining: String) -> String {
        let points = (0 ..< 3).flatMap { row in (0 ..< 3).map { col in "[\(-20 + 20 * col), \(-20 + 20 * row), \(z)]" } }
        return """

        [[shape]]
        in = "body"
        id = "\(id)"
        kind = "mesh"
        color = "#cc8866"
        \(joining)
        cage = { points = [\(points.joined(separator: ", "))], faces = [[0, 1, 4, 3], [1, 2, 5, 4], [3, 4, 7, 6], [4, 5, 8, 7]] }
        """
    }

    func member(_ joining: String, extra: String = "") -> String {
        """
        [group.body]
        joint = [0, 0, 0]

        [group.arm]
        in = "body"
        joint = [0, -50, 0]
        \(patch(id: "skin", z: 45, joining: joining))
        \(ball + bar + extra)
        """
    }

    let movie = "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"caged\"\nid = \"it\"\nat = [150, 200]\n"

    /// The movie with `member` beside it, loaded, and `body` run inside the folder before it is removed.
    func withFolder<T>(_ member: String, _ body: (URL) throws -> T) throws -> T {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cage-join-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/caged.toml"), atomically: true, encoding: .utf8)
        return try body(folder.appendingPathComponent("caged.liven"))
    }

    func scene(_ member: String) throws -> Scene {
        try withFolder(member) { url in try XCTUnwrap(try loadDrawing(text: movie, at: url) as? Scene) }
    }

    func index(_ s: Scene, _ id: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named["it/" + id] == .shape($0) }, id)
    }

    func testJoinBlendsNormalsTowardTheBallAndMovesNoPoint() throws {
        let joined = try scene(member("into = \"ball\"\nmeld = 10"))
        let plain = try scene(member(""))
        let a = try XCTUnwrap(joined.rootedMeshes[try index(joined, "skin")]), b = try XCTUnwrap(plain.rootedMeshes[try index(plain, "skin")])
        let joining = try XCTUnwrap(a.cage?.joining)
        XCTAssertEqual(joining.joins.count, 1)
        XCTAssertEqual(joining.joins[0].reach, 10)
        XCTAssertNil(b.cage?.joining)
        XCTAssertEqual(a.mesh.positions, b.mesh.positions)
        var tilted = 0
        for (k, p) in a.mesh.positions.enumerated() {
            let was = SIMD3<Double>(b.mesh.normals[k]), now = SIMD3<Double>(a.mesh.normals[k])
            XCTAssertGreaterThan(was.z, 0.99, "the patch faces the viewer")
            let point = SIMD3<Double>(p)
            let distance = simd_length(point) - 40
            if distance >= 10 {
                XCTAssertEqual(simd_distance(now, was), 0, accuracy: 1e-5, "past the reach at \(point)")
            } else {
                // Toward the ball's own normal there, its way out from the center.
                let theirs = simd_normalize(point)
                XCTAssertGreaterThanOrEqual(simd_dot(now, theirs), simd_dot(was, theirs) - 1e-6, "\(point)")
                if abs(point.x) > 5, simd_dot(now, theirs) > simd_dot(was, theirs) + 0.01 { tilted += 1 }
            }
        }
        XCTAssertGreaterThan(tilted, 0, "some normal within the reach leans toward the ball")
        // Drawn at any size, the cage's sized surface takes the join too.
        let sized = try XCTUnwrap(joined.sizedBare(try index(joined, "skin"), step: 4)), unjoined = try XCTUnwrap(plain.sizedBare(try index(plain, "skin"), step: 4))
        XCTAssertEqual(sized.mesh.positions, unjoined.mesh.positions)
        XCTAssertNotEqual(sized.mesh.normals, unjoined.mesh.normals)
    }

    func testAMeshInAnotherPartIsSetDownThroughTheRestSkeleton() throws {
        let s = try scene(member("into = \"bar\"\nmeld = 10"))
        let joining = try XCTUnwrap(s.rootedMeshes[try index(s, "skin")]?.cage?.joining)
        // The bar stands along x by `arm`'s joint, at y = -50 in the body's space and not at the body's origin,
        // where it would stand were its part's rest place left out.
        let near = try XCTUnwrap(joining.joins[0].surface.nearest(to: SIMD3(0, -50, 0)))
        XCTAssertLessThan(near.distance, 12, "\(near.point)")
        XCTAssertEqual(near.point.y, -50, accuracy: 12, "\(near.point)")
        XCTAssertNil(joining.joins[0].surface.nearest(to: SIMD3(0, 0, 0), within: 20))
    }

    func testACageIsJoinedToAnotherCageAsItWasMade() throws {
        let other = patch(id: "lid", z: 50, joining: "into = \"skin\"\nmeld = 8")
        let s = try scene(member("into = [\"ball\", \"lid\"]\nmeld = 10", extra: other))
        let skin = try XCTUnwrap(s.rootedMeshes[try index(s, "skin")]?.cage?.joining)
        let lid = try XCTUnwrap(s.rootedMeshes[try index(s, "lid")]?.cage?.joining)
        XCTAssertEqual(skin.joins.count, 2)
        XCTAssertEqual(lid.joins.count, 1)
        // The lid reads the skin as made, before the skin's own join: its normals there face straight out.
        let near = try XCTUnwrap(lid.joins[0].surface.nearest(to: SIMD3(10, 10, 50)))
        XCTAssertEqual(near.distance, 5, accuracy: 1e-6)
        XCTAssertEqual(near.normal.z, 1, accuracy: 1e-6)
    }

    func testAWarmLoadIsTheColdOne() throws {
        let text = movie + "\n[[shape]]\ncast-member = \"caged\"\nid = \"two\"\nat = [100, 100]\n"
        try withFolder(member("into = [\"ball\", \"bar\"]\nmeld = 10")) { url in
            let memory = LoadMemory()
            _ = try loadDrawing(text: text, at: url, memory: memory)
            let edited = text.replacingOccurrences(of: "at = [100, 100]", with: "at = [110, 120]")
            XCTAssertNotEqual(edited, text)
            let warm = try XCTUnwrap(try loadDrawing(text: edited, at: url, memory: memory) as? Scene)
            let cold = try XCTUnwrap(try loadDrawing(text: edited, at: url) as? Scene)
            let a = try XCTUnwrap(warm.rootedMeshes[try index(warm, "skin")]), b = try XCTUnwrap(cold.rootedMeshes[try index(cold, "skin")])
            XCTAssertEqual(a.cage?.joining, b.cage?.joining)
            XCTAssertEqual(a.mesh.positions, b.mesh.positions)
            XCTAssertEqual(a.mesh.normals, b.mesh.normals)
            let pa = try XCTUnwrap(try warm.image(at: 0, panels: []).dataProvider?.data as Data?)
            let pb = try XCTUnwrap(try cold.image(at: 0, panels: []).dataProvider?.data as Data?)
            XCTAssertEqual(pa, pb)
        }
    }
}
