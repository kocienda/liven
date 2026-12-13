import XCTest
import simd
import LivenEngine
@testable import LivenKit

/// The wrapped pair, `Fixtures/wrap/`: a skin wrapped over two overlapping balls, one in a jaw, held by numbers. Each
/// skin is read at its ring vertices, each station's share at each of its `around` angles on the made loft, and the
/// cover is cast through `MeshRays` from the loft's own ring frame over the sources as the scene placed them.
final class WrapFixtureTests: XCTestCase {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/wrap")
    static let movie = folder.appendingPathComponent("wrap.liven")

    nonisolated(unsafe) static var loaded: Scene?
    static func scene() throws -> Scene {
        if let s = loaded { return s }
        guard let s = try loadDrawing(scene: movie) as? Scene else { throw LivenError("not a scene") }
        loaded = s
        return s
    }

    /// One use's skin: its loft, the sources placed as it read them and a caster over each.
    struct Skin {
        var loft: Loft
        var mesh: SurfaceMesh
        var placed: [WrapSource]
        /// The cover: every source grown by its depth.
        var cover: MeshRays
        /// The sources' bare triangles.
        var bare: MeshRays
        var use: Int

        var shares: [Double] { loft.spec.stations.map(\.at) }
        var around: Int { loft.spec.around }

        /// Whether station `k` closes at a point.
        func closed(_ k: Int) -> Bool {
            if case .ellipse(let w, let d) = loft.spec.stations[k].ring { return w == 0 && d == 0 }
            return false
        }

        func direction(_ along: Double, _ degrees: Double) -> (center: SIMD3<Double>, way: SIMD3<Double>) {
            let f = loft.ringFrame(along: along), θ = degrees * .pi / 180
            return (f.center, sin(θ) * f.across + cos(θ) * f.front)
        }

        /// The ring vertex of station `k` at ray `j`.
        func vertex(_ k: Int, _ j: Int) -> SIMD3<Double> {
            loft.point(at: SurfaceAddress(shares[k], 360 * Double(j) / Double(around))).vector
        }

        /// How far the skin stands from the axis at a share and an angle, measured along that angle's ray.
        func radius(_ along: Double, _ degrees: Double) -> Double {
            let (c, way) = direction(along, degrees)
            return simd_dot(loft.point(at: SurfaceAddress(along, degrees)).vector - c, way)
        }

        /// The cover's distance along the ray at a share and an angle; nil where it meets nothing.
        func coverRadius(_ along: Double, _ degrees: Double) -> Double? {
            let (c, way) = direction(along, degrees)
            return Wrap.cover(cover, ray: Ray(from: Point3(c), along: Direction3(way))!)
        }
    }

    static func skin(_ s: Scene, _ use: String) throws -> Skin {
        let n = try XCTUnwrap(s.actors.indices.first { s.named["\(use)/skin"] == .shape($0) }, use)
        let rooted = try XCTUnwrap(s.rootedMeshes[n])
        let depths = try XCTUnwrap((s.actors[n].shape as? MeshShape)?.wrap).sources.map(\.depth)
        let placed = try XCTUnwrap(Scene.wrapPlaced(n, sources: try XCTUnwrap(s.wrapSources[n]), depths: depths, actors: s.actors, places: s.formPlaces,
                                                    useRigs: s.useRigs, out: s.rootedMeshes))
        // The sources bare: a source the wrap reads by its smooth surface cut again within a fiftieth of a px, so a
        // distance to its triangles is a distance to the surface the skin was laid on.
        let bare = try placed.map { source -> WrapSource in
            guard let smooth = source.smooth else { return WrapSource(positions: source.positions, indices: source.indices, depth: 0) }
            let fine = Scene.sampled(Scene.Rooted(loft: smooth.loft, mesh: try SurfaceCache.shared.mesh(for: smooth.loft.spec).1), tolerance: 0.02)
            return WrapSource(mesh: fine.mesh, place: smooth.place, depth: 0)
        }
        return Skin(loft: rooted.loft, mesh: rooted.mesh, placed: placed, cover: Wrap.caster(placed), bare: Wrap.caster(bare),
                    use: try XCTUnwrap(s.formPlaces[n]).use)
    }

    /// At depth 0 and no bridge the skin lies on its sources.
    func testAtNoDepthTheSkinLiesOnItsSources() throws {
        let skin = try Self.skin(try Self.scene(), "bare")
        var worst = 0.0
        for k in skin.shares.indices {
            for j in 0..<skin.around {
                let d = try XCTUnwrap(skin.bare.nearestDistance(to: skin.vertex(k, j), within: 2), "station \(k) ray \(j)")
                worst = max(worst, d)
            }
        }
        XCTAssertLessThanOrEqual(worst, 0.25)
    }

    /// At depth `d` and no bridge the skin stands `d` off the nearest source triangle.
    func testAtADepthTheSkinStandsThatFarOff() throws {
        let skin = try Self.skin(try Self.scene(), "grown")
        var low = Double.infinity, high = 0.0
        for k in skin.shares.indices {
            for j in 0..<skin.around {
                let d = try XCTUnwrap(skin.bare.nearestDistance(to: skin.vertex(k, j), within: 10), "station \(k) ray \(j)")
                low = min(low, d)
                high = max(high, d)
            }
        }
        XCTAssertEqual(low, 4, accuracy: 0.25)
        XCTAssertEqual(high, 4, accuracy: 0.25)
    }

    /// Bridged, the skin is never inside the cover: not at a ring vertex by more than 0.05 px, and not at any vertex of
    /// its mesh by more than 0.25 px, the cover cast at the vertex's own address and the shortfall along that ray
    /// measured square to the skin there. Near a pole the surface lies nearly square to the axis, so the ray meets it
    /// at a graze and a shortfall along the ray is many times the depth the vertex lies under the cover.
    func testABridgedSkinIsNeverInsideTheCover() throws {
        let skin = try Self.skin(try Self.scene(), "bridged")
        var worst = 0.0
        for k in skin.shares.indices where !skin.closed(k) {
            for j in 0..<skin.around {
                let degrees = 360 * Double(j) / Double(skin.around)
                guard let cover = skin.coverRadius(skin.shares[k], degrees) else { continue }
                worst = max(worst, cover - skin.radius(skin.shares[k], degrees))
            }
        }
        XCTAssertLessThanOrEqual(worst, 0.05, "the ring vertices")

        var deepest = 0.0, at = SIMD2<Float>.zero
        for (v, a) in zip(skin.mesh.positions, skin.mesh.addresses) {
            let along = Double(a.x), degrees = Double(a.y)
            guard let cover = skin.coverRadius(along, degrees) else { continue }
            let (c, way) = skin.direction(along, degrees)
            let square = abs(simd_dot(skin.loft.normal(at: SurfaceAddress(along, degrees)).vector, way))
            let inside = (cover - simd_dot(SIMD3<Double>(v) - c, way)) * square
            if inside > deepest { (deepest, at) = (inside, a) }
        }
        XCTAssertLessThanOrEqual(deepest, 0.25, "the mesh's vertices, deepest at \(at)")
    }

    /// Where the bridge's ball rests on the upper ball's crown, the skin is the cover.
    func testABridgedSkinTouchesTheCoverAtTheCrown() throws {
        let skin = try Self.skin(try Self.scene(), "bridged")
        let k = skin.shares.indices.last { !skin.closed($0) }!
        for j in 0..<skin.around {
            let degrees = 360 * Double(j) / Double(skin.around)
            let cover = try XCTUnwrap(skin.coverRadius(skin.shares[k], degrees))
            XCTAssertEqual(skin.radius(skin.shares[k], degrees), cover, accuracy: 0.25, "ray \(j)")
        }
    }

    /// The crease between the balls is spanned: at the height of the rolled ball's center the skin's least radius is
    /// the one geometry gives for the two balls grown by 4 and a ball of 30 rolled over them.
    func testABridgedSkinSpansTheCrease() throws {
        let skin = try Self.skin(try Self.scene(), "bridged")
        // The upper ball 60 about y 40, the lower 50 about y -60, each grown by 4; the ball of 30 rests on both.
        let (ya, ra, yb, rb) = (40.0, 64.0 + 30, -60.0, 54.0 + 30)
        let y = ((rb * rb - ra * ra) + (ya * ya - yb * yb)) / (2 * (ya - yb))
        let waist = (ra * ra - (y - ya) * (y - ya)).squareRoot() - 30
        let axis = skin.loft.spec.axis
        let share = (y - axis[0].y) / (axis[1].y - axis[0].y)
        let least = (0..<360).map { skin.radius(share, Double($0)) }.min()!
        XCTAssertEqual(least, waist, accuracy: 0.5)
        XCTAssertLessThan(least, (ra - 30) - 5, "the waist is narrower than the balls")
    }

    /// The ridge of relief on the upper ball shows in the skin grown off it, by its rise.
    func testAReliefOnASourceShowsInTheSkin() throws {
        let skin = try Self.skin(try Self.scene(), "grown")
        let axis = skin.loft.spec.axis
        let equator = (40 - axis[0].y) / (axis[1].y - axis[0].y)
        let k = skin.shares.indices.min { abs(skin.shares[$0] - equator) < abs(skin.shares[$1] - equator) }!
        let over = skin.radius(skin.shares[k], 0), beside = skin.radius(skin.shares[k], 180)
        XCTAssertEqual(over - beside, 6, accuracy: 0.5)
    }

    /// The jaw is read at rest: the lower ball is placed by the jaw's joint, the skin that opens its jaw in time is the
    /// skin that does not, and the jaw does turn.
    func testTheJawIsReadAtRest() throws {
        let s = try Self.scene()
        let opening = try Self.skin(s, "opening"), still = try Self.skin(s, "bridged")
        let lowest = opening.placed[1].positions.map(\.y).min()!
        XCTAssertEqual(lowest, -110, accuracy: 0.5, "the lower ball stands at the jaw's joint")
        XCTAssertEqual(opening.loft.spec.stations, still.loft.spec.stations)
        let start = try XCTUnwrap(s.skeleton(of: opening.use, at: 0)), end = try XCTUnwrap(s.skeleton(of: opening.use, at: 2))
        XCTAssertNotEqual(start.worlds.map(\.matrix), end.worlds.map(\.matrix), "the jaw turns in time")
    }

    /// The wrapped pair's load holds a processor-time bound several times over what it takes.
    func testTheFixtureLoadsInBoundedTime() throws {
        let (_, seconds) = try cpuSeconds { try loadDrawing(scene: Self.movie) }
        XCTAssertLessThan(seconds, 8)
    }

    /// [Q01]'s reading: the largest stray, over the fixture's bridged skin worked at 256 round, of a chord between two
    /// neighboring columns from the cover cast at the chord's middle.
    func testTheChordStrayAt256Round() throws {
        let skin = try Self.skin(try Self.scene(), "bridged")
        let m = 256
        let result = try Wrap.rings(axis: skin.loft.spec.axis, front: skin.loft.spec.front, stations: skin.shares.count, around: m,
                                    bridge: 30, sources: skin.placed)
        var spec = skin.loft.spec
        spec.stations = result.stations
        spec.around = m
        let loft = try SurfaceCache.shared.mesh(for: spec).0
        let wide = Skin(loft: loft, mesh: skin.mesh, placed: skin.placed, cover: skin.cover, bare: skin.bare, use: skin.use)
        var worst = 0.0
        for k in wide.shares.indices where !wide.closed(k) {
            for j in 0..<m {
                let a = wide.vertex(k, j), b = wide.vertex(k, (j + 1) % m)
                let degrees = 360 * (Double(j) + 0.5) / Double(m)
                guard let cover = wide.coverRadius(wide.shares[k], degrees) else { continue }
                let (c, way) = wide.direction(wide.shares[k], degrees)
                worst = max(worst, cover - simd_dot((a + b) / 2 - c, way))
            }
        }
        print("wrap chord stray at \(m) round: \(String(format: "%.3f", worst)) px")
        XCTAssertLessThan(worst, 1)
    }
}
