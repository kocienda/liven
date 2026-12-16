@testable import LivenEngine
import CoreGraphics
import Metal
import simd
import XCTest

/// The light's view the shade one surface casts on another is drawn through, by numbers.
final class LightShadeTests: XCTestCase {
    private func seen(_ view: LightShade.View, _ p: SIMD3<Double>) -> SIMD3<Double> {
        let h = view.toPicture * SIMD4(p, 1)
        return SIMD3(h.x, h.y, h.z) / h.w
    }

    func testEveryCasterFallsInsideThePictureAndItsDepth() throws {
        let balls: [(center: SIMD3<Double>, radius: Double)] = [(SIMD3(0, 0, 0), 10), (SIMD3(100, 40, -30), 5)]
        let view = try XCTUnwrap(LightShade.View.fitted(light: SIMD3(-0.3, 0.15, 0.8), balls: balls, side: 2048))
        for b in balls {
            for d in [SIMD3<Double>(1, 0, 0), SIMD3(0, 1, 0), SIMD3(0, 0, 1)] {
                for s in [-1.0, 1.0] {
                    let q = seen(view, b.center + s * b.radius * d)
                    XCTAssert(q.x >= 0 && q.x <= 2048 && q.y >= 0 && q.y <= 2048, "\(q) is off the light's picture")
                    XCTAssert(q.z > 0 && q.z < 1, "\(q) is outside the light's depth")
                }
            }
        }
    }

    func testNearerTheLightIsLessDeep() throws {
        let light = simd_normalize(SIMD3<Double>(0.2, 0.9, 0.3))
        let view = try XCTUnwrap(LightShade.View.fitted(light: light, balls: [(SIMD3(0, 0, 0), 50)], side: 1024))
        let near = seen(view, light * 20), far = seen(view, -light * 20)
        XCTAssertLessThan(near.z, far.z)
        // Along the light's way a point stays on one texel.
        XCTAssertEqual(near.x, far.x, accuracy: 1e-9)
        XCTAssertEqual(near.y, far.y, accuracy: 1e-9)
    }

    func testTexelsAreSquare() throws {
        let view = try XCTUnwrap(LightShade.View.fitted(light: SIMD3(0, 0, 1), balls: [(SIMD3(0, 0, 0), 1), (SIMD3(300, 0, 0), 1)], side: 1000))
        let a = seen(view, SIMD3(0, 0, 0)), b = seen(view, SIMD3(10, 0, 0)), c = seen(view, SIMD3(0, 10, 0))
        // Two lengths square to the light's way are one length on the picture, whichever way across they run.
        let ab = simd_length(SIMD2(b.x - a.x, b.y - a.y)), ac = simd_length(SIMD2(c.x - a.x, c.y - a.y))
        XCTAssertEqual(ab, ac, accuracy: 1e-9)
        XCTAssertGreaterThan(ab, 0)
    }

    // MARK: Keeping the light's picture

    /// A lit plate 100 behind the origin, square to the camera, and a lit ball over it at `x`, lit from the right
    /// and in front, so the ball's shade falls on the plate to its left.
    private func shaded(ballAt x: Double) -> FramePlan {
        let painting = SurfacePainting()
        func lit(_ color: CGColor, at place: Transform3) -> SurfacePaint {
            var paint = SurfacePaint(color: color, toWorld: place, light: Direction3(0.6, 0, 0.8))
            paint.lit = .init(size: 0.2, strength: 0.5, sky: CGColor(gray: 0.5, alpha: 1), ambient: 0.2, soft: 6)
            return paint
        }
        let behind = Transform3.move(Direction3(0, 0, -100)), over = Transform3.move(Direction3(x, 0, 0))
        let items = [
            FramePlan.Item(source: .shape(0), place: behind, ops: [.surface(plate, lit(CGColor(gray: 0.9, alpha: 1), at: behind))], route: .direct),
            FramePlan.Item(source: .shape(1), place: over, ops: [.surface(ball, lit(painting.red, at: over))], route: .direct),
        ]
        return FramePlan(width: 200, height: 200, pixels: (200, 200), items: items, camera: painting.camera, space: .identity)
    }

    /// One plate and one ball for every picture, as a resting surface is one mesh from the cache.
    private let plate = SurfaceMesh(positions: [SIMD3(-150, -150, 0), SIMD3(150, -150, 0), SIMD3(150, 150, 0), SIMD3(-150, 150, 0)],
                                    normals: Array(repeating: SIMD3(0, 0, 1), count: 4), indices: [0, 1, 2, 0, 2, 3])
    private let ball: SurfaceMesh = {
        let around = 32, down = 16, radius: Float = 40
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], indices: [UInt32] = []
        for i in 0 ... down {
            let lat = Float.pi * (Float(i) / Float(down) - 0.5)
            for j in 0 ... around {
                let lon = 2 * Float.pi * Float(j) / Float(around)
                let n = SIMD3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
                normals.append(n)
                positions.append(radius * n)
            }
        }
        let row = UInt32(around + 1)
        for i in 0 ..< UInt32(down) {
            for j in 0 ..< UInt32(around) {
                let a = i * row + j, b = a + 1, c = a + row + 1, d = a + row
                indices += [a, b, c, a, c, d]
            }
        }
        return SurfaceMesh(positions: positions, normals: normals, indices: indices)
    }()

    private func paint(_ plan: FramePlan, store: PaintStore) throws -> (bytes: Data, casters: Int) {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        var record = PaintTiming.Picture()
        let image = try MetalPainter.shared.paint(plan, store: store, timing: &record)
        return (try XCTUnwrap(image.dataProvider?.data) as Data, record.lightCasters)
    }

    func testAWarmPictureDrawsNoLightAndMatchesACold() throws {
        let store = PaintStore()
        let cold = try paint(shaded(ballAt: 0), store: store)
        XCTAssertEqual(cold.casters, 2, "the plate and the ball are drawn into the light's picture")
        let warm = try paint(shaded(ballAt: 0), store: store)
        XCTAssertEqual(warm.casters, 0, "nothing the light sees has stirred: its picture is kept")
        XCTAssertEqual(warm.bytes, cold.bytes)
        XCTAssertEqual(try paint(shaded(ballAt: 0), store: PaintStore()).bytes, warm.bytes, "a cold store paints the warm picture")
    }

    func testACasterThatStirsDrawsTheLightAgain() throws {
        let store = PaintStore()
        let first = try paint(shaded(ballAt: 0), store: store)
        let moved = try paint(shaded(ballAt: 30), store: store)
        XCTAssertEqual(moved.casters, 2, "the ball moved: the light's picture is drawn again")
        XCTAssertNotEqual(moved.bytes, first.bytes)
        XCTAssertEqual(moved.bytes, try paint(shaded(ballAt: 30), store: PaintStore()).bytes, "the drawn-again picture is the cold one")
    }

    func testNoLightOrNoCasterIsNoView() {
        XCTAssertNil(LightShade.View.fitted(light: SIMD3(0, 0, 0), balls: [(SIMD3(0, 0, 0), 1)], side: 64))
        XCTAssertNil(LightShade.View.fitted(light: SIMD3(0, 0, 1), balls: [], side: 64))
    }
}
