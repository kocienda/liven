import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A cage whose `frame.points` moves its points by its use's params, `Fixtures/cage-morph/`: found to be a straight
/// blend of them when the movie is read, its shapes baked once and blended on the GPU by their amounts in each frame,
/// and drawn as the same picture its points smoothed again in each frame draw; any other moving cage smoothed again,
/// with why.
final class CageMorphTests: XCTestCase {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/cage-morph")
    static let heads = ["rising-head", "easing-head", "swung-head", "tipped-head", "settling-head", "turned-head"]

    func load(_ movie: String, withheld: Bool = false, memory: LoadMemory? = nil) throws -> Scene {
        let url = Self.folder.appendingPathComponent("\(movie).liven")
        let drawing = withheld ? try CageMorphing.withheld { try loadDrawing(scene: url, memory: memory) } : try loadDrawing(scene: url, memory: memory)
        return try XCTUnwrap(drawing as? Scene)
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    func drawn(_ s: Scene, _ n: Int, at t: Double) throws -> Scene.FormDrawn {
        let (p, _) = try XCTUnwrap(s.framePose(s.actors[n], t))
        return try XCTUnwrap(s.formDrawn(n, p, at: t, lens: s.formLens(at: t)))
    }

    /// The cube member `member` and the movie `movie` in a folder of their own, loaded, the folder removed after.
    func scene(member: String, movie: String, withheld: Bool = false) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cage-morph-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/caged.toml"), atomically: true, encoding: .utf8)
        try movie.write(to: folder.appendingPathComponent("caged.liven"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("caged.liven")
        return try XCTUnwrap((withheld ? try CageMorphing.withheld { try loadDrawing(scene: url) } : try loadDrawing(scene: url)) as? Scene)
    }

    func picture(_ s: Scene, _ t: Double) throws -> LookBitmap {
        try LookBitmap(try s.image(at: t, scale: 1, ground: true))
    }

    // MARK: Found

    func testTheMorphHeadsSkinIsFoundAsTwoShapes() throws {
        let s = try load("morph")
        XCTAssertTrue(s.morphsCages)
        for head in Self.heads {
            let n = try index(s, "\(head)/skin")
            let morph = try XCTUnwrap(s.cageMorphs[n], "\(head): \(s.cageMorphReasons[n]?.text ?? "no reason")")
            // `swing` turns the neck part, so it is never among the points' inputs.
            XCTAssertEqual(morph.names, [Scene.MorphAmount(param: "bulge", component: 0), Scene.MorphAmount(param: "pinch", component: 0)], head)
            guard morph.shapes.count == 2 else { XCTFail("\(head): \(morph.shapes.count) shapes"); continue }
            XCTAssertEqual(morph.points.count, 41)
            // Bulge moves the crown alone, and pinch the hole's four corners alone.
            XCTAssertEqual(morph.shapes[0].indices.filter { simd_length(morph.shapes[0][$0]) > 1e-9 }, Array(0..<9), head)
            XCTAssertEqual(morph.shapes[1].indices.filter { simd_length(morph.shapes[1][$0]) > 1e-9 }, [1, 2, 9, 10], head)
        }
    }

    func testACurvedBlendIsSmoothedAgainInEachFrame() throws {
        let s = try load("curved")
        let n = try index(s, "curved-head/skin")
        XCTAssertNil(s.cageMorphs[n])
        XCTAssertEqual(s.cageMorphReasons[n], .notStraight)
        XCTAssertEqual(s.cageMorphReasons[n]?.text, "its points are not a straight blend of its params")
    }

    func testCheckSaysWhichPathEachMovingCageTakes() throws {
        let morph = try load("morph")
        XCTAssertEqual(morph.cageMorphNotes, Self.heads.map { "morph: \($0)/skin blended on the GPU, 2 shapes" })
        for line in morph.cageMorphNotes { XCTAssertTrue(morph.summary.contains(line), line) }
        let curved = try load("curved")
        XCTAssertEqual(curved.cageMorphNotes, ["morph: curved-head/skin rebuilt in each frame: its points are not a straight blend of its params"])
        XCTAssertTrue(curved.summary.contains(curved.cageMorphNotes[0]))
    }

    func testACageThatReadsTheTimeIsSmoothedAgainInEachFrame() throws {
        let cube = CageSurfaceTests()
        let timed = "frame.points = \"= [[-$wide - t, -20, -20], [20, -20, -20], [20, 20, -20], [-20, 20, -20], [-20, -20, 20], [20, -20, 20], [20, 20, 20], [-20, 20, 20]]\""
        let s = try scene(member: cube.member(more: timed), movie: cube.movie(with: "with = { wide = \"= 20 + 10 * t\" }"))
        let n = try index(s, "it/skin")
        XCTAssertNil(s.cageMorphs[n])
        XCTAssertEqual(s.cageMorphReasons[n]?.text, "it reads t or the clock")
    }

    func testACageThatReadsMoreThanSixteenAmountsIsSmoothedAgainInEachFrame() throws {
        let names = (0..<17).map { "a\($0)" }
        let params = "[params]\n" + names.map { "\($0) = 0" }.joined(separator: "\n") + "\n"
        let sum = names.map { "$\($0)" }.joined(separator: " - ")
        let member = """
        \(params)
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
        frame.points = "= [[-20 - \(sum), -20, -20], [20, -20, -20], [20, 20, -20], [-20, 20, -20], [-20, -20, 20], [20, -20, 20], [20, 20, 20], [-20, 20, 20]]"
        """
        let with = "with = { " + names.map { "\($0) = \"= t\"" }.joined(separator: ", ") + " }"
        let cube = CageSurfaceTests()
        let s = try scene(member: member, movie: cube.movie(with: with))
        let n = try index(s, "it/skin")
        XCTAssertNil(s.cageMorphs[n])
        XCTAssertEqual(s.cageMorphReasons[n], .tooMany(17))
        XCTAssertEqual(s.cageMorphReasons[n]?.text, "it reads 17 amounts, more than 16")
    }

    // MARK: Amounts

    func testTheAmountsAreTheParamsLessTheirValuesAtTheStart() throws {
        let s = try load("morph")
        let rising = try index(s, "rising-head/skin"), easing = try index(s, "easing-head/skin")
        XCTAssertEqual(s.cageMorphs[easing]?.base, [1, 0], "bulge starts at 1, pinch at 0")
        for t in [0.25, 1.0, 1.7] {
            let a = try XCTUnwrap(s.morphAmounts(rising, at: t)), b = try XCTUnwrap(s.morphAmounts(easing, at: t))
            XCTAssertEqual(Double(a[0]), 0.6 * t, accuracy: 1e-6)
            XCTAssertEqual(Double(a[1]), 0.4 * t, accuracy: 1e-6)
            XCTAssertEqual(Double(b[0]), -0.5 * t, accuracy: 1e-6)
            XCTAssertEqual(Double(b[1]), 0.5 * t, accuracy: 1e-6)
        }
    }

    // MARK: Drawn

    func testTheBlendIsDrawnAsTheSurfaceSmoothedAgainIs() throws {
        for movie in ["morph", "curved"] {
            let morphed = try load(movie), rebuilt = try load(movie, withheld: true)
            XCTAssertFalse(rebuilt.morphsCages)
            for t in [0.5, 1.0, 1.7] {
                let comparison = LookComparison.compare(try picture(morphed, t), try picture(rebuilt, t))
                XCTAssertTrue(comparison.passes, "\(movie) at \(t)")
            }
        }
    }

    /// The `$wide` cube `CageSurfaceTests` holds smoothed again in each frame, blended: at 1 s its one shape is
    /// blended to within a hundredth of a px of the surface smoothed again from its points, and reaches out past its
    /// rest surface as that one does.
    func testTheWideCubeIsBlendedAsItIsSmoothedAgain() throws {
        let cube = CageSurfaceTests()
        let member = cube.member(more: CageSurfaceTests.moving), movie = cube.movie(with: "with = { wide = \"= 20 + 10 * t\" }")
        let s = try scene(member: member, movie: movie)
        let exact = try scene(member: member, movie: movie, withheld: true)
        let n = try index(s, "it/skin")
        XCTAssertEqual(try XCTUnwrap(s.cageMorphs[n]).shapes.count, 1)
        let surface = try XCTUnwrap(try drawn(s, n, at: 1).surface)
        let morph = try XCTUnwrap(surface.morph, "painted from its shapes")
        XCTAssertTrue(surface.mesh === morph.base)
        let blended = morph.positions(amounts: surface.amounts)
        let smoothed = try XCTUnwrap(try drawn(exact, n, at: 1).surface?.mesh)
        XCTAssertNil(try drawn(exact, n, at: 1).surface?.morph, "withheld, smoothed again")
        XCTAssertEqual(blended.count, smoothed.positions.count)
        let far = zip(blended, smoothed.positions).map { Double(simd_length($0 - $1)) }.max()!
        XCTAssertLessThan(far, 0.01, "the blend stands \(far) px from the surface smoothed again")
        let rest = try drawn(exact, n, at: 0).surface!.mesh.positions.map { Double($0.x) }.min()!
        XCTAssertLessThan(blended.map { Double($0.x) }.min()!, rest - 1, "the corner reaches out")
    }

    func testTheBoxAndTheFloorFollowTheBlend() throws {
        let s = try load("morph"), exact = try load("morph", withheld: true)
        let n = try index(s, "turned-head/skin")
        let t = 1.7
        let form = try drawn(s, n, at: t), smoothed = try drawn(exact, n, at: t)
        let rest = try drawn(exact, n, at: 0)
        let surface = try XCTUnwrap(form.surface), morph = try XCTUnwrap(surface.morph)
        // The blend stands past the rest surface's box, and the drawn box holds it as the surface smoothed again is held.
        XCTAssertGreaterThan(smoothed.h, rest.h + 1, "the crown has bulged")
        XCTAssertGreaterThanOrEqual(form.w, smoothed.w - 0.01)
        XCTAssertGreaterThanOrEqual(form.h, smoothed.h - 0.01)
        // Its heights over the floor are the blended vertices', as the surface smoothed again gives them.
        let solid = try XCTUnwrap(form.solid)
        let plane = try XCTUnwrap(Plane(through: Point3(0, -200, 0), normal: Direction3(0, 1, 0)))
        let blended = try XCTUnwrap(Scene.heights(of: surface.mesh, bones: surface.bones, solid: solid, over: plane, morph: morph, amounts: surface.amounts))
        let base = try XCTUnwrap(Scene.heights(of: surface.mesh, bones: surface.bones, solid: solid, over: plane))
        let want = try XCTUnwrap(Scene.heights(of: smoothed.surface!.mesh, bones: smoothed.surface!.bones, solid: try XCTUnwrap(smoothed.solid), over: plane))
        XCTAssertEqual(blended.low, want.low, accuracy: 0.01)
        XCTAssertEqual(blended.high, want.high, accuracy: 0.01)
        XCTAssertGreaterThan(blended.high, base.high + 1, "and not the base's")
        // The patches laid on the floor, the skin's among the ball's and the stick's, are cut as those under the
        // surface smoothed again are.
        let owner = try XCTUnwrap(s.contactOwners.first { if case .group(let g) = $0 { s.groups[g].name == "turned-head" } else { false } })
        let patches = s.meshPatches(owner, at: t)?.patches ?? [], wanted = exact.meshPatches(owner, at: t)?.patches ?? []
        XCTAssertEqual(patches.count, wanted.count)
        XCTAssertTrue(s.meshShadows(owner, at: t)?.shadows.contains { $0.morph != nil } == true, "the skin's shadow is cast from its blend")
        for (a, b) in zip(patches, wanted) {
            XCTAssertEqual(a.cut.w, b.cut.w, accuracy: 0.01)
        }
    }

    // MARK: Loads

    func testAWarmLoadFindsTheShapesAColdOneFinds() throws {
        let memory = LoadMemory()
        let (cold, seconds) = try cpuSeconds { try load("morph", memory: memory) }
        let warm = try load("morph", memory: memory)
        XCTAssertEqual(cold.cageMorphs.count, 6)
        for (n, morph) in cold.cageMorphs {
            let other = try XCTUnwrap(warm.cageMorphs[n])
            XCTAssertEqual(morph.key, other.key)
            XCTAssertEqual(morph.names, other.names)
            XCTAssertEqual(morph.base, other.base)
            XCTAssertEqual(morph.shapes, other.shapes)
        }
        XCTAssertLessThan(seconds, 20, "loading the morph heads costs \(seconds) s of processor time")
    }
}
