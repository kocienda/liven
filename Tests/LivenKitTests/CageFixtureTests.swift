import XCTest
import CoreGraphics
import simd
import LivenEngine
@testable import LivenKit

/// The cage head, `Fixtures/cage/`: one skin written as a cage, its named points set down on a ball in the part `head`
/// and a stick in the part `neck` under it, with a hole in its front, held by numbers. Its points are read where the
/// scene landed them, its surface as the scene made it, and its pictures by their pixels.
final class CageFixtureTests: XCTestCase {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/cage")
    /// The points set down on the ball, by their place in `points`: `top` and the `n`, `e` and `s` rings.
    static let onBall = 0 ..< 25
    /// The points set down on the stick: the `c` and `b` rings.
    static let onStick = 25 ..< 41

    nonisolated(unsafe) static var loaded: [String: Scene] = [:]
    static func scene(_ movie: String) throws -> Scene {
        if let s = loaded[movie] { return s }
        guard let s = try loadDrawing(scene: folder.appendingPathComponent("\(movie).liven")) as? Scene else { throw LivenError("not a scene") }
        loaded[movie] = s
        return s
    }

    /// One use of the member in a scene.
    struct Use {
        let s: Scene
        let name: String

        func index(_ id: String) throws -> Int {
            guard case .shape(let n)? = s.named["\(name)/\(id)"] else { throw LivenError("no shape `\(name)/\(id)`") }
            return n
        }

        var skin: Int { get throws { try index("skin") } }

        /// The skin's points as they rest, landed, with what carries them.
        func points() throws -> Scene.CagePoints {
            let n = try skin
            let sources = try XCTUnwrap(s.cageSources[n])
            return try XCTUnwrap(try Scene.cagePoints(n, sources: sources, actors: s.actors, places: s.formPlaces, useRigs: s.useRigs, out: s.rootedMeshes))
        }

        /// The rig's index of a part.
        func part(_ name: String) throws -> Int {
            let rig = try XCTUnwrap(s.useRigs[try XCTUnwrap(s.formPlaces[try skin]).use])
            return try XCTUnwrap(rig.names.firstIndex(of: name), name)
        }

        /// The neck in the head's space, the skin's own, as the use's skeleton stands.
        func neckInHead() throws -> Transform3 {
            let pose = try XCTUnwrap(s.skeleton(of: try XCTUnwrap(s.formPlaces[try skin]).use, at: 0))
            return try XCTUnwrap(pose.worlds[try part("head")].inverse) * pose.worlds[try part("neck")]
        }

        /// How far a point in the head's space stands off a mesh's surface as it is lofted, sampled finely: the
        /// ball's stands in the head, and the neck's joint 55 px below the head's.
        func off(_ id: String) throws -> (SIMD3<Double>) -> Double {
            let n = try index(id)
            let mesh = try XCTUnwrap(s.actors[n].shape as? MeshShape), loft = try XCTUnwrap(mesh.loft)
            let read = Scene.sampled(Scene.Rooted(loft: loft, mesh: mesh.mesh), tolerance: 0.005).mesh
            let lift = id == "stick" ? SIMD3<Double>(0, -55, 0) : .zero
            let p = read.positions.map { SIMD3<Double>($0) + lift }
            let rays = MeshRays(triangles: stride(from: 0, to: read.indices.count, by: 3).map { i in
                (p[Int(read.indices[i])], p[Int(read.indices[i + 1])], p[Int(read.indices[i + 2])])
            })
            return { rays.nearest(to: $0)!.distance }
        }
    }

    static func use(_ movie: String, _ name: String) throws -> Use { Use(s: try scene(movie), name: name) }

    // MARK: Where the points stand

    /// Each point stands its depth off the mesh it lands on, within a twentieth of a px: 16 px off the ball and 3 off
    /// the stick, in every one of the sixteen uses alike.
    func testEachLandedPointStandsItsDepthOffItsMesh() throws {
        let use = try Self.use("cage", "h0")
        let made = try use.points()
        XCTAssertEqual(made.points.count, 41)
        let offBall = try use.off("ball"), offStick = try use.off("stick")
        for k in Self.onBall { XCTAssertEqual(offBall(made.points[k]), 16, accuracy: 0.05, "point \(k) on the ball") }
        for k in Self.onStick { XCTAssertEqual(offStick(made.points[k]), 3, accuracy: 0.05, "point \(k) on the stick") }
        // Set down along the way out of the ball from where it was written.
        XCTAssertLessThan(simd_distance(simd_normalize(made.points[0]), SIMD3(0, 1, 0)), 1e-3, "`top` straight above the ball")
        for name in ["h90", "high-h225"] {
            XCTAssertEqual(try Self.use("cage", name).points().points, made.points, "\(name) lands its points where `h0` does")
        }
    }

    /// The faces and creases name the points by name; the cage is read as written, its hole one face short of a
    /// closed skin with an open foot round the stick.
    func testTheNamedPointsReadAsTheirPlaces() throws {
        let use = try Self.use("cage", "h0")
        let caged = try XCTUnwrap((use.s.actors[try use.skin].shape as? MeshShape)?.cage)
        XCTAssertEqual(caged.names.first, "top")
        XCTAssertEqual(caged.names[Self.onStick.lowerBound], "c0")
        XCTAssertEqual(caged.names.last, "b7")
        XCTAssertEqual(caged.cage.arrangement.faces.count, 39)
        // The hole's corners are `n0`, `e0`, `e1` and `n1`; no face holds all four.
        let hole = Set(["n0", "e0", "e1", "n1"].map { caged.names.firstIndex(of: $0)! })
        XCTAssertFalse(caged.cage.arrangement.faces.contains { Set($0) == hole })
        XCTAssertTrue(caged.cage.arrangement.faces.contains { Set($0) == Set(["n1", "e1", "e2", "n2"].map { caged.names.firstIndex(of: $0)! }) })
    }

    // MARK: The hole

    static let headings = (0 ..< 8).map { $0 * 45 }
    /// Whether a pixel shows the ball: it is green and nothing else of the member or the ground is.
    static func showsBall(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Bool { Int(g) - max(Int(r), Int(b)) > 30 }

    /// For each of a picture's sixteen views, upper row then lower, how many of its pixels show the ball. Each use
    /// stands in a cell 190 px wide and 210 tall.
    static func ballSeen(_ s: Scene) throws -> [String: Int] {
        let bitmap = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        var out: [String: Int] = [:]
        for (row, prefix) in ["", "high-"].enumerated() {
            for (k, h) in headings.enumerated() {
                var count = 0
                for y in row * 210 ..< (row + 1) * 210 {
                    for x in k * 190 ..< (k + 1) * 190 {
                        let i = (y * bitmap.width + x) * 4
                        if showsBall(bitmap.bytes[i], bitmap.bytes[i + 1], bitmap.bytes[i + 2]) { count += 1 }
                    }
                }
                out["\(prefix)h\(h)"] = count
            }
        }
        return out
    }

    /// The hole is open: where it faces the viewer the ball is seen through it, from either row, and where the skin's
    /// back is turned to the viewer none of the ball is seen.
    func testTheBallShowsThroughTheHoleAndNowhereElse() throws {
        let seen = try Self.ballSeen(try Self.scene("cage"))
        XCTAssertEqual(seen.count, 16)
        for prefix in ["", "high-"] {
            for h in [0, 45, 315] { XCTAssertGreaterThan(seen["\(prefix)h\(h)"]!, 50, "\(prefix)h\(h): the hole faces the viewer, \(seen)") }
            for h in [135, 180, 225] { XCTAssertEqual(seen["\(prefix)h\(h)"]!, 0, "\(prefix)h\(h): the hole is turned away, \(seen)") }
        }
        XCTAssertGreaterThan(seen["h0"]!, seen["h45"]!, "seen straight on, the hole is widest")
    }

    /// The count can fail: with the hole's face written, the skin closes and none of the ball is seen from any view.
    func testWithTheHoleClosedTheBallIsCovered() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cage-fixture-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        let member = try String(contentsOf: Self.folder.appendingPathComponent("props/cage-head.toml"), encoding: .utf8)
        let closed = member.replacingOccurrences(of: "[\"n1\", \"e1\", \"e2\", \"n2\"],", with: "[\"n0\", \"e0\", \"e1\", \"n1\"], [\"n1\", \"e1\", \"e2\", \"n2\"],")
        XCTAssertNotEqual(closed, member)
        try closed.write(to: folder.appendingPathComponent("props/cage-head.toml"), atomically: true, encoding: .utf8)
        let movie = folder.appendingPathComponent("cage.liven")
        try FileManager.default.copyItem(at: Self.folder.appendingPathComponent("cage.liven"), to: movie)
        let s = try XCTUnwrap(try loadDrawing(scene: movie) as? Scene)
        let seen = try Self.ballSeen(s)
        XCTAssertEqual(seen.count, 16)
        for (view, count) in seen { XCTAssertEqual(count, 0, "\(view): px of the ball seen through a closed skin") }
    }

    // MARK: What carries it

    /// The rings set down on the stick go wholly with the neck, and every other point with the head, the skin's own
    /// part, which carries nothing.
    func testThePointsOnTheStickGoWithTheNeck() throws {
        let use = try Self.use("swung", "swung")
        let made = try use.points()
        let carried = try XCTUnwrap(made.carried)
        XCTAssertEqual(carried.part, try use.part("head"))
        XCTAssertEqual(carried.parts, [try use.part("neck")])
        let shares = try XCTUnwrap(made.shares)
        for k in Self.onStick { XCTAssertEqual(shares[k].share[0], 1, "point \(k) on the stick") }
        for k in Self.onBall { XCTAssertEqual(shares[k].share[0], 0, "point \(k) on the ball") }
        XCTAssertEqual(made.points, try Self.use("swung", "rest").points().points, "made with the neck at rest, however it is swung")
    }

    /// Swung, the skin's surface goes with the neck where its points do: each vertex wholly the neck's stands where the
    /// neck's turn puts it, each the head's stays, and those between go partly.
    func testTheSkinsFootGoesWithTheSwungNeck() throws {
        let swung = try Self.use("swung", "swung"), rest = try Self.use("swung", "rest")
        let neck = try swung.neckInHead() * XCTUnwrap(try rest.neckInHead().inverse)
        XCTAssertGreaterThan(simd_distance(neck.moved(Point3(0, -100, 0)).vector, SIMD3(0, -100, 0)), 20, "the neck is swung")
        let n = try swung.skin
        let rooted = try XCTUnwrap(swung.s.rootedMeshes[n])
        let pose = try XCTUnwrap(swung.s.skeleton(of: try XCTUnwrap(swung.s.formPlaces[n]).use, at: 0))
        let bones = try XCTUnwrap(Scene.surfaceBones(rooted, pose: pose))
        let mesh = try XCTUnwrap(swung.s.sized(n, step: 4)).mesh
        XCTAssertEqual(mesh.positions, try XCTUnwrap(rest.s.sized(try rest.skin, step: 4)).mesh.positions, "made at rest alike")
        let shares = try XCTUnwrap(mesh.carried)
        var whole = 0, none = 0, part = 0
        for (i, v) in mesh.positions.enumerated() {
            let p = Point3(Double(v.x), Double(v.y), Double(v.z))
            let share = Double(shares[i].share[0])
            let moved = bones.carried(p, along: 0, shares: shares[i])
            if share == 1 {
                whole += 1
                XCTAssertLessThan(moved.distance(to: neck.moved(p)), 1e-3, "vertex \(i), wholly the neck's")
            } else if share == 0 {
                none += 1
                XCTAssertLessThan(moved.distance(to: p), 1e-3, "vertex \(i), wholly the head's")
            } else {
                part += 1
                XCTAssertGreaterThan(moved.distance(to: p), 0, "vertex \(i), partly the neck's")
            }
        }
        XCTAssertGreaterThan(whole, 50)
        XCTAssertGreaterThan(none, 200)
        XCTAssertGreaterThan(part, 50, "the skin between the ball and the stick stretches")
    }

    // MARK: Cost and kept work

    /// Loading the sixteen views, one landing and one cage shared by sixteen uses, holds a processor-time bound
    /// several times what it takes: 1.1 s cold by `liven timing --load`, nearly all of it the cage smoothed to the
    /// sixth level, which its crown of eight neighbors asks at every drawn size, since the sag falls by 0.61 a level
    /// there.
    func testTheFixtureLoadsInBoundedTime() throws {
        let (s, seconds) = try cpuSeconds { try loadDrawing(scene: Self.folder.appendingPathComponent("cage.liven")) }
        XCTAssertNotNil(s as? Scene)
        XCTAssertLessThan(seconds, 5, "loading the cage head costs \(seconds) s of processor time")
    }

    /// A load that takes what the load before it kept makes the cage a cold load makes, moved and swung otherwise.
    func testAWarmLoadEqualsAColdOne() throws {
        let url = Self.folder.appendingPathComponent("swung.liven")
        let text = try String(contentsOf: url, encoding: .utf8)
        let memory = LoadMemory()
        _ = try loadDrawing(text: text, at: url, memory: memory)
        for (was, now) in [("at = [95, 70]", "at = [100, 75]"), ("at = [285, 70]\nsize = 150\nwith = { swing = 1 }", "at = [285, 70]\nsize = 150\nwith = { swing = 0.5 }")] {
            let edited = text.replacingOccurrences(of: was, with: now)
            XCTAssertNotEqual(edited, text)
            let warm = try XCTUnwrap(try loadDrawing(text: edited, at: url, memory: memory) as? Scene)
            let cold = try XCTUnwrap(try loadDrawing(text: edited, at: url) as? Scene)
            for name in ["rest", "swung", "swung-three"] {
                let a = Use(s: warm, name: name), b = Use(s: cold, name: name)
                XCTAssertEqual(warm.rootedMeshes[try a.skin]?.cage?.cage, cold.rootedMeshes[try b.skin]?.cage?.cage, name)
                XCTAssertEqual(try a.points().points, try b.points().points, name)
            }
            let a = try XCTUnwrap(try warm.image(at: 0, panels: []).dataProvider?.data as Data?)
            let b = try XCTUnwrap(try cold.image(at: 0, panels: []).dataProvider?.data as Data?)
            XCTAssertEqual(a, b, now)
        }
    }
}
