import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// The held ball of `Fixtures/cage-held/`: a lofted ball in a part that swings, holding a member whose raised patch,
/// written as a cage, is landed on the ball as `holder/ball` and shaded into it by `into = "holder/ball"`, joined above
/// and plain below. Read from the meshes, in the cage's own space: each landed border point stands its depth off the
/// ball at rest, swung, with the held use scaled and two levels down; the patch two levels down is the patch held
/// directly; and no point of a joined patch stands where a plain one's does not. Read from the picture: across the
/// patch's lit border the light steps by little joined and plainly plain, at rest and swung. And a warm load after the
/// ball is edited is the cold one.
final class HeldCageFixtureTests: XCTestCase {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/cage-held")

    /// The fixture's movies, each loaded once.
    static let movies = ["held", "swung", "scaled", "deep"]
    static let loaded: [String: Result<Scene, Error>] = Dictionary(uniqueKeysWithValues: movies.map { name in
        (name, Result {
            guard let s = try loadDrawing(scene: folder.appendingPathComponent("\(name).liven")) as? Scene else { throw LivenError("not a scene") }
            return s
        })
    })

    func scene(_ name: String) throws -> Scene { try Self.loaded[name]!.get() }

    /// The points of the patch written with a `land`, each landed 1 px off the ball.
    static let border = [0, 1, 2, 3, 4, 7, 8, 11, 12, 13, 14, 15]

    /// The cage `mesh`, `joined` or `plain`, in the top-level use `use`, however deep it is held there.
    func cage(_ s: Scene, _ use: String, _ mesh: String) throws -> Int {
        let found = s.named.compactMap { name, target -> Int? in
            guard case .shape(let n) = target, name.hasPrefix(use + "/"), name.hasSuffix("/" + mesh),
                  (s.actors[n].shape as? MeshShape)?.cage != nil else { return nil }
            return n
        }
        XCTAssertEqual(Set(found).count, 1, "\(use) \(mesh): \(found)")
        return try XCTUnwrap(found.first, "\(use) \(mesh)")
    }

    /// The ball of the use `use`.
    func ball(_ s: Scene, _ use: String) throws -> Int {
        guard case .shape(let n)? = s.named["\(use)/ball"] else { throw LivenError("no ball in `\(use)`") }
        return n
    }

    /// How far a point of cage `n`'s space stands off the ball `m`, the ball lofted finely and set down in the cage's
    /// part's space at rest across the holder chain.
    func off(_ s: Scene, ball m: Int, cage n: Int) throws -> (SIMD3<Double>) -> Double {
        let mesh = try XCTUnwrap(s.actors[m].shape as? MeshShape), loft = try XCTUnwrap(mesh.loft)
        let read = Scene.sampled(Scene.Rooted(loft: loft, mesh: mesh.mesh), tolerance: 0.005).mesh
        let between = try XCTUnwrap(Scene.restBetween(s.formPlaces[m]!, into: s.formPlaces[n]!, useRigs: s.useRigs))
        let p = read.positions.map { between.place.moved(Point3(SIMD3<Double>($0))).vector }
        let rays = MeshRays(triangles: stride(from: 0, to: read.indices.count, by: 3).map { i in
            (p[Int(read.indices[i])], p[Int(read.indices[i + 1])], p[Int(read.indices[i + 2])])
        })
        return { rays.nearest(to: $0)!.distance }
    }

    /// The cage's points as they rest, in its part's space.
    func points(_ s: Scene, _ n: Int) throws -> [SIMD3<Double>] {
        try XCTUnwrap(s.rootedMeshes[n]?.cage?.cage.points.map(\.vector))
    }

    // MARK: The landing

    func testEachBorderPointStandsItsDepthOffTheBall() throws {
        for movie in Self.movies {
            let s = try scene(movie)
            for (use, mesh) in [("joined", "joined"), ("plain", "plain")] {
                let n = try cage(s, use, mesh)
                let distance = try off(s, ball: try ball(s, use), cage: n)
                let at = try points(s, n)
                for k in Self.border {
                    XCTAssertEqual(distance(at[k]), 1, accuracy: 0.05, "\(movie) \(use) point \(k) at \(at[k])")
                }
                // The inner points stand proud of the ball, where they were written.
                for k in [5, 6, 9, 10] { XCTAssertGreaterThan(distance(at[k]), 5, "\(movie) \(use) point \(k)") }
            }
        }
    }

    func testTheScaledUseLandsInItsOwnPx() throws {
        // A `depth` is px of the cage's own member: drawn at 1.5 times, its points stand 1.5 px of the holder's off it.
        let s = try scene("scaled"), n = try cage(s, "joined", "joined"), m = try ball(s, "joined")
        let between = try XCTUnwrap(Scene.restBetween(s.formPlaces[n]!, into: s.formPlaces[m]!, useRigs: s.useRigs))
        for k in Self.border {
            let p = between.place.moved(Point3(try points(s, n)[k])).vector
            XCTAssertEqual(simd_length(p), 61.5, accuracy: 0.1, "point \(k)")
        }
    }

    func testTwoLevelsDownIsOneLevelDown() throws {
        let one = try scene("held"), two = try scene("deep")
        for use in ["joined", "plain"] {
            let a = try points(one, try cage(one, use, use)), b = try points(two, try cage(two, use, use))
            XCTAssertEqual(a.count, b.count)
            for (p, q) in zip(a, b) { XCTAssertLessThan(simd_distance(p, q), 1e-6, use) }
        }
    }

    func testTheSwungPatchRestsAsTheOneAtRest() throws {
        // The landing is worked at rest with every turn none, and rides the cage's own part.
        let rest = try scene("held"), swung = try scene("swung")
        let a = try points(rest, try cage(rest, "joined", "joined")), b = try points(swung, try cage(swung, "joined", "joined"))
        for (p, q) in zip(a, b) { XCTAssertLessThan(simd_distance(p, q), 1e-9) }
    }

    func testNoPointMoves() throws {
        for movie in Self.movies {
            let s = try scene(movie)
            let joined = try XCTUnwrap(s.rootedMeshes[try cage(s, "joined", "joined")])
            let plain = try XCTUnwrap(s.rootedMeshes[try cage(s, "plain", "plain")])
            XCTAssertNotNil(joined.cage?.joining, movie)
            XCTAssertNil(plain.cage?.joining, movie)
            XCTAssertEqual(joined.cage?.cage.points, plain.cage?.cage.points, movie)
            XCTAssertEqual(joined.mesh.positions, plain.mesh.positions, movie)
            XCTAssertNotEqual(joined.mesh.normals, plain.mesh.normals, movie)
        }
    }

    // MARK: The picture

    /// A movie's picture at 0 as rows of luminance, 0 to 255.
    func picture(_ name: String) throws -> [[Double]] {
        let image = try scene(name).image(at: 0, panels: [])
        let w = image.width, h = image.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        guard let context = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw LivenError("no context")
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return (0 ..< h).map { y in
            (0 ..< w).map { x -> Double in
                let k = (y * w + x) * 4
                return 0.2126 * Double(bytes[k]) + 0.7152 * Double(bytes[k + 1]) + 0.0722 * Double(bytes[k + 2])
            }
        }
    }

    /// The largest step in light between neighboring pixels along a line out from the ball's middle at `(cx, cy)`,
    /// across one of the patch's borders: the way out `toward` degrees counter-clockwise on the picture from its left, from 16
    /// to 40 px out, moved `along` px along the border. With the luminance along it.
    func step(_ rows: [[Double]], cx: Double, cy: Double, toward: Double, along: Double) -> (most: Double, seen: [Int]) {
        let a = toward * .pi / 180
        // Out toward the light, and along the border, in the picture's axes, y down.
        let out = SIMD2<Double>(-cos(a), sin(a)), side = SIMD2<Double>(sin(a), cos(a))
        let line = (16 ... 40).map { t -> Double in
            let p = SIMD2<Double>(cx, cy) + Double(t) * out + along * side
            return rows[Int(p.y.rounded())][Int(p.x.rounded())]
        }
        let most = zip(line, line.dropFirst()).map { abs($1 - $0) }.max() ?? 0
        return (most, line.map { Int($0.rounded()) })
    }

    func testTheJoinedBorderStepsLittleAndThePlainOnePlainly() throws {
        // The border facing the light, the patch's left edge: at rest out to the picture's left; swung 40 degrees
        // clockwise as the viewer sees it, up and to the left, where it meets the light at a slant and steps less.
        for (movie, toward, floor) in [("held", 0.0, 5.0), ("swung", -40.0, 4.0)] {
            let rows = try picture(movie)
            // Joined, no two neighbors across the border differ by more than the ball's own light does a few px
            // apart; plain, the border steps by the floor or more where it is crossed square, and by half again the
            // most the joined border steps at the same crossing.
            var joinedMost = 0.0
            for along in [-12.0, 0, 12] {
                let joined = step(rows, cx: 400, cy: 110, toward: toward, along: along)
                XCTAssertLessThanOrEqual(joined.most, 3, "\(movie) joined, \(along) along: \(joined.seen)")
                joinedMost = max(joinedMost, joined.most)
            }
            for along in [0.0, 12] {
                let plain = step(rows, cx: 400, cy: 330, toward: toward, along: along)
                XCTAssertGreaterThanOrEqual(plain.most, floor, "\(movie) plain, \(along) along: \(plain.seen)")
                XCTAssertGreaterThanOrEqual(plain.most, 1.5 * joinedMost, "\(movie) plain, \(along) along: \(plain.seen), joined \(joinedMost)")
            }
        }
    }

    // MARK: Cost and kept work

    func testTheFixtureLoadsInBoundedTime() throws {
        let (s, seconds) = try cpuSeconds { try loadDrawing(scene: Self.folder.appendingPathComponent("held.liven")) }
        XCTAssertNotNil(s as? Scene)
        XCTAssertLessThan(seconds, 5, "loading the held ball costs \(seconds) s of processor time")
    }

    func testAWarmLoadAfterTheBallIsEditedIsTheColdOne() throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("cage-held-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: scratch) }
        try FileManager.default.copyItem(at: Self.folder, to: scratch)
        let url = scratch.appendingPathComponent("held.liven"), member = scratch.appendingPathComponent("props/held-ball.toml")
        let text = try String(contentsOf: url, encoding: .utf8)
        let memory = LoadMemory()
        _ = try loadDrawing(text: text, at: url, memory: memory)
        // The ball 10 px wider at its waist.
        let ball = try String(contentsOf: member, encoding: .utf8)
        let edited = ball.replacingOccurrences(of: "size = [120.00, 120.00]", with: "size = [130.00, 130.00]")
        XCTAssertNotEqual(edited, ball)
        try edited.write(to: member, atomically: true, encoding: .utf8)
        let warm = try XCTUnwrap(try loadDrawing(text: text, at: url, memory: memory) as? Scene)
        let cold = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        let was = try scene("held")
        var cages = 0
        for (n, made) in cold.rootedMeshes where made.cage != nil {
            cages += 1
            XCTAssertEqual(warm.rootedMeshes[n]?.cage?.cage.points, made.cage?.cage.points)
            XCTAssertEqual(warm.rootedMeshes[n]?.cage?.joining, made.cage?.joining)
            XCTAssertEqual(warm.rootedMeshes[n]?.mesh.normals, made.mesh.normals)
            // The edit reached the landing.
            XCTAssertNotEqual(was.rootedMeshes[n]?.cage?.cage.points, made.cage?.cage.points)
        }
        XCTAssertEqual(cages, 2)
        let a = try XCTUnwrap(try warm.image(at: 0, panels: []).dataProvider?.data as Data?)
        let b = try XCTUnwrap(try cold.image(at: 0, panels: []).dataProvider?.data as Data?)
        XCTAssertEqual(a, b)
    }
}
