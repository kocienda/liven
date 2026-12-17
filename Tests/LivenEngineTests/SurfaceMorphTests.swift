import XCTest
import CoreGraphics
import simd
@testable import LivenEngine

/// A cage's shapes baked as differences of its limit surface, by numbers: blended at any amounts, the surface stands
/// where the cage smoothed again at the blended points stands, its smooth normals exactly and its fan normals close,
/// its box holds it, and the cache keeps one morph a key and level.
final class SurfaceMorphTests: XCTestCase {
    /// A rough shape: each control point moved by a fixed pseudo-random step of at most `amount` on each axis.
    private func shape(_ count: Int, by amount: Double, seed: UInt64) -> [SIMD3<Double>] {
        CageShapes.jostled([Point3](repeating: .origin, count: count), by: amount, seed: seed).map(\.vector)
    }

    /// A moderate shape, the kind a model writes, a bulge or a stretch: a smooth field over where each point stands,
    /// `amount` across, with a little roughness on it.
    private func smooth(_ points: [Point3], by amount: Double, seed: UInt64) -> [SIMD3<Double>] {
        let rough = shape(points.count, by: amount / 8, seed: seed), k = Double(seed % 5) + 1
        return points.indices.map { i in
            let p = points[i]
            return amount * SIMD3(sin(0.7 * p.y + k), cos(0.6 * p.x), sin(0.5 * (p.x + p.z) + k)) + rough[i]
        }
    }

    /// The cages blended: a cube with one creased edge, and an open sheet with a hole, whose border is sharp.
    private func cages() throws -> [(name: String, cage: Cage)] {
        let cube = try Cage(points: CageShapes.cubePoints, faces: CageShapes.cubeFaces, creases: [Cage.Edge(4, 5)])
        let (points, faces) = CageShapes.sheet(4, leaving: [6])
        let sheet = try Cage(points: CageShapes.jostled(points, by: 0.1).map { Point3($0.x, $0.y, $0.z + 0.3 * sin($0.x)) },
                             faces: faces)
        return [("creased cube", cube), ("sheet with a hole", sheet)]
    }

    private func degrees(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Double {
        let d = Double(simd_dot(simd_normalize(a), simd_normalize(b)))
        return acos(min(1, max(-1, d))) * 180 / .pi
    }

    func testTheBlendStandsWhereTheRebuiltSurfaceStands() throws {
        var fans = 0
        for (name, cage) in try cages() {
            let shapes = [smooth(cage.points, by: 0.1, seed: 3), smooth(cage.points, by: 0.1, seed: 19)]
            for levels in 1...3 {
                let surface = CageSurface(subdividing: cage.arrangement, levels: levels)
                let morph = surface.morph(base: cage.points, shapes: shapes)
                XCTAssertEqual(morph.count, 2)
                var worstFan = 0.0
                for amounts: [Float] in [[0, 0], [1, 0], [0.4, -0.7], [2.5, 1.5]] {
                    let points = cage.points.indices.map { k in
                        Point3(cage.points[k].vector + Double(amounts[0]) * shapes[0][k] + Double(amounts[1]) * shapes[1][k])
                    }
                    let rebuilt = surface.mesh(for: points)
                    let placed = morph.positions(amounts: amounts), normals = morph.normals(amounts: amounts)
                    let box = morph.bounds(amounts: amounts)
                    for v in placed.indices {
                        let at = "\(name) level \(levels) amounts \(amounts) vertex \(v)"
                        XCTAssertEqual(simd_distance(placed[v], rebuilt.positions[v]), 0, accuracy: 0.01, at)
                        XCTAssertTrue(box.contains(Point3(SIMD3<Double>(placed[v]))), "\(at): outside its box")
                        let turn = degrees(normals[v], rebuilt.normals[v])
                        if morph.fan[v] {
                            worstFan = max(worstFan, turn)
                            fans += 1
                        } else {
                            XCTAssertLessThan(turn, 0.1, at)
                        }
                    }
                }
                XCTAssertLessThan(worstFan, 3, "\(name) level \(levels): a fan normal turned \(worstFan)° from the rebuilt one")
            }
        }
        // A hole's corner is a fan of three faces, which blends to first order.
        XCTAssertGreaterThan(fans, 0, "some vertex's normal is a fan of three faces or more")
    }

    func testAtRestTheNormalsAreTheRestMeshs() throws {
        for (name, cage) in try cages() {
            let surface = CageSurface(subdividing: cage.arrangement, levels: 3)
            let morph = surface.morph(base: cage.points, shapes: [shape(cage.points.count, by: 0.2, seed: 5)])
            let normals = morph.normals(amounts: [0])
            for v in normals.indices {
                XCTAssertEqual(simd_distance(normals[v], morph.base.normals[v]), 0, accuracy: 1e-6, "\(name) vertex \(v)")
            }
            XCTAssertEqual(morph.positions(amounts: [0]), morph.base.positions, name)
        }
    }

    func testParallelTangentsGiveAZeroNormalNeverANaN() {
        let mesh = SurfaceMesh(positions: [.zero, SIMD3(1, 0, 0), SIMD3(0, 1, 0)],
                               normals: [SIMD3(0, 0, 1), SIMD3(0, 0, 1), SIMD3(0, 0, 1)], indices: [0, 1, 2])
        let x = SIMD3<Float>(1, 0, 0), y = SIMD3<Float>(0, 1, 0), none = [SIMD3<Float>](repeating: .zero, count: 3)
        // The first vertex's two tangents lie along one line at rest and stay so; the others cross.
        let morph = SurfaceMorph(base: mesh, restA: [x, x, x], restB: [2 * x, y, y], fan: [false, false, false],
                                 dPosition: [none], dA: [none], dB: [none])
        for amounts: [Float] in [[0], [1]] {
            let normals = morph.normals(amounts: amounts)
            XCTAssertEqual(normals[0], .zero)
            XCTAssertFalse(normals.contains { $0.x.isNaN || $0.y.isNaN || $0.z.isNaN })
            XCTAssertEqual(normals[1], SIMD3(0, 0, 1))
        }
    }

    /// A sheet of six by six quads, 10 px each, joined at its left edge to a wall leaning up out of it, and a bulge
    /// that raises its middle.
    private func joinedSheet() throws -> (cage: Cage, joining: CageJoining, bulge: [SIMD3<Double>]) {
        let s = CageShapes.sheet(6)
        let cage = try Cage(points: s.points.map { Point3($0.vector * 10) }, faces: s.faces)
        let n = simd_normalize(SIMD3<Float>(-1, 0, 1))
        let wall = SurfaceMesh(positions: [SIMD3(0, -20, -20), SIMD3(0, 80, -20), SIMD3(0, 80, 20), SIMD3(0, -20, 20)],
                               normals: [n, n, n, n], indices: [0, 1, 2, 0, 2, 3])
        let joining = CageJoining(rest: cage.points, joins: [CageJoin(surface: PaintedNearness(wall), reach: 12)])
        let bulge = cage.points.map { p in SIMD3<Double>(0, 0, 4 * sin(.pi * p.x / 60) * sin(.pi * p.y / 60)) }
        return (cage, joining, bulge)
    }

    func testAPulledBlendIsTheRebuiltJoinedSurface() throws {
        let cache = SurfaceCache()
        let (cage, joining, bulge) = try joinedSheet()
        for levels in 1...3 {
            let pull = cache.cagePull(for: cage.arrangement, levels: levels, joining: joining)
            XCTAssertFalse(pull.isEmpty)
            let morph = CageSurface(subdividing: cage.arrangement, levels: levels).morph(base: cage.points, shapes: [bulge]).pulled(pull)
            XCTAssertNotNil(morph.pull)
            var pulled = 0
            for amounts: [Float] in [[0], [1], [2.5], [-0.6]] {
                let moved = try Cage(points: cage.points.indices.map { Point3(cage.points[$0].vector + Double(amounts[0]) * bulge[$0]) },
                                     faces: cage.arrangement.faces)
                let rebuilt = cache.mesh(for: moved, levels: levels, joining: joining)
                let bare = cache.mesh(for: moved, levels: levels)
                let normals = morph.normals(amounts: amounts)
                for v in normals.indices {
                    let at = "level \(levels) amounts \(amounts) vertex \(v)"
                    let turn = degrees(normals[v], rebuilt.normals[v])
                    XCTAssertLessThan(turn, morph.fan[v] ? 3 : 0.1, at)
                    if degrees(rebuilt.normals[v], bare.normals[v]) > 1 { pulled += 1 }
                }
            }
            XCTAssertGreaterThan(pulled, 4, "level \(levels): the join turns some normals")
        }
    }

    func testAMorphJoinedToNothingCarriesNoPull() throws {
        let cache = SurfaceCache()
        let (cage, joining, bulge) = try joinedSheet()
        let morph = CageSurface(subdividing: cage.arrangement, levels: 2).morph(base: cage.points, shapes: [bulge])
        XCTAssertNil(morph.pull)
        XCTAssertEqual(morph.counts.z, 0)
        // A wall 40 px past the sheet's edge, out of its 12 px reach, pulls no vertex.
        let n = SIMD3<Float>(0, 0, 1)
        let away = SurfaceMesh(positions: [SIMD3(-40, -20, -20), SIMD3(-40, 80, -20), SIMD3(-40, 80, 20), SIMD3(-40, -20, 20)],
                               normals: [n, n, n, n], indices: [0, 1, 2, 0, 2, 3])
        let far = CageJoining(rest: cage.points, joins: [CageJoin(surface: PaintedNearness(away), reach: 12)])
        let none = morph.pulled(cache.cagePull(for: cage.arrangement, levels: 2, joining: far))
        XCTAssertTrue(none === morph, "a pull that pulls no vertex gives the morph back")
        let pulled = morph.pulled(cache.cagePull(for: cage.arrangement, levels: 2, joining: joining))
        XCTAssertEqual(pulled.counts.z, 1)
        XCTAssertEqual(pulled.opened([Float](repeating: 0.5, count: pulled.base.positions.count)).pull, pulled.pull,
                       "the open shares keep the pull")
        let buffers = try pulled.buffers(on: try MetalPainter.shared.device)
        XCTAssertEqual(buffers.pull?.length, pulled.base.positions.count * SurfaceMorph.pullStride)
        XCTAssertNil(try morph.buffers(on: try MetalPainter.shared.device).pull)
    }

    func testTheCacheKeepsAMorphByItsKeyAndLevel() throws {
        let cache = SurfaceCache()
        let cage = try CageShapes.nose()
        let one = [shape(cage.points.count, by: 0.05, seed: 1)], other = [shape(cage.points.count, by: 0.05, seed: 2)]
        let key = SurfaceCache.MorphKey(cage: cage, shapes: one, shares: nil)
        func make(_ shapes: [[SIMD3<Double>]], _ levels: Int = 2) -> () -> SurfaceMorph {
            { cache.cageSurface(for: cage.arrangement, levels: levels).morph(base: cage.points, shapes: shapes) }
        }
        let first = cache.morph(for: key, levels: 2, make: make(one))
        let again = cache.morph(for: SurfaceCache.MorphKey(cage: cage, shapes: one, shares: nil), levels: 2, make: make(one))
        XCTAssertTrue(first === again, "the same key at the same level is the morph kept")
        XCTAssertEqual(cache.morphsMade, 1)
        let otherShapes = cache.morph(for: SurfaceCache.MorphKey(cage: cage, shapes: other, shares: nil), levels: 2, make: make(other))
        XCTAssertFalse(first === otherShapes, "other shapes are another morph")
        let otherLevel = cache.morph(for: key, levels: 1, make: make(one, 1))
        XCTAssertFalse(first === otherLevel, "another level is another morph")
        XCTAssertEqual(cache.morphsMade, 3)
    }

    func testTheShapesBuffersAreLaidOutAsTheShadersReadThem() throws {
        XCTAssertEqual(MemoryLayout<PaintMorphRest>.stride, SurfaceMorph.restStride)
        XCTAssertEqual(MemoryLayout<PaintMorphDelta>.stride, SurfaceMorph.deltaStride)
        XCTAssertEqual(MemoryLayout<PaintMorphRest>.offset(of: \.fan), 24)
        // Making the painter compiles the shaders and builds every pipeline, the shapes' among them.
        let painter = try MetalPainter.shared
        let kinds: [PaintPicture.SurfaceVertex] = [.plain, .bent, .carried, .morph, .morphCarried]
        for kind in kinds {
            for shaded in [false, true] {
                for depthOnly in [false, true] {
                    XCTAssertNotNil(painter.surfacePipeline(kind, shaded: shaded, depthOnly: depthOnly).device)
                }
            }
            XCTAssertNotNil(painter.lightCasting.pipeline(kind).device)
        }
        XCTAssertFalse(painter.morphPaint === painter.carriedPaint)
        XCTAssertFalse(painter.shaded.morphCarriedPaint === painter.shaded.carriedPaint)
    }

    func testAnItemReachesAsFarAsItsShapesTakeIt() throws {
        let cage = try CageShapes.nose()
        let shapes = [smooth(cage.points, by: 0.4, seed: 3)]
        let morph = CageSurface(subdividing: cage.arrangement, levels: 2).morph(base: cage.points, shapes: shapes)
        let rest = morph.base.bounds
        var paint = SurfacePaint(color: CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        paint.morph = morph
        paint.amounts = [3]
        let corners = FramePlan.corners(of: [.surface(morph.base, paint)])
        let held = try XCTUnwrap(Box3(holding: corners))
        // Grown by a rounding of the floats the vertices are blended in.
        let drawn = Box3(Point3(held.min.vector - 1e-4), Point3(held.max.vector + 1e-4))
        let blended = morph.positions(amounts: [3])
        XCTAssertTrue(blended.contains { !rest.contains(Point3(SIMD3<Double>($0))) }, "the shape takes the surface past its rest box")
        for p in blended {
            XCTAssertTrue(drawn.contains(Point3(SIMD3<Double>(p))), "the item's corners hold every blended vertex")
        }
        paint.amounts = [0]
        let still = try XCTUnwrap(Box3(holding: FramePlan.corners(of: [.surface(morph.base, paint)])))
        XCTAssertEqual(still.min.vector, rest.min.vector)
        XCTAssertEqual(still.max.vector, rest.max.vector)
    }
}
