import CoreGraphics
import Foundation
@testable import LivenEngine
import Metal
import XCTest

/// Surfaces in the painter: plans built by hand and read at fixed pixels, through the engine's own API.
final class SurfacePainterTests: XCTestCase {
    /// The row is laid out as the shaders read it.
    func testTheSurfaceRowIsTheShadersOwn() {
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.stride, 192)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.place), 0)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.normals), 64)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.light), 128)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.color), 144)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.shade), 160)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.threshold), 176)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.depthScale), 180)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.depthOffset), 184)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.flags), 188)
        XCTAssertEqual(SurfaceMesh.vertexStride, 24)
    }

    // MARK: Helpers

    /// The camera the tests see by: 300 in front of the origin, looking at it, through a field of 60°.
    let camera = Camera(eye: Point3(0, 0, 300), target: Point3(0, 0, 0), lens: .perspective(fieldOfView: .pi / 3), near: 1, far: 1000)

    /// A 200 by 200 picture of the world, its items standing in the world itself.
    func deep(_ items: [FramePlan.Item]) -> FramePlan {
        FramePlan(width: 200, height: 200, pixels: (200, 200), items: items, camera: camera, space: .identity)
    }

    /// A 200 by 200 flat picture, its items in its pixels.
    func flat(_ items: [FramePlan.Item]) -> FramePlan {
        FramePlan(width: 200, height: 200, pixels: (200, 200), items: items)
    }

    /// Where the picture shows a point of the world, in its pixels.
    func projected(_ p: Point3) -> (Int, Int) {
        let h = camera.clip(aspect: 1).homogeneous(p)
        return (Int(100 * (h.x / h.w + 1)), Int(100 * (1 - h.y / h.w)))
    }

    /// The plan's picture as bytes, RGBA, with what the painter recorded of it.
    func paint(_ plan: FramePlan) throws -> (at: (_ x: Int, _ y: Int) -> [Int], record: PaintTiming.Picture) {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        var record = PaintTiming.Picture()
        let image = try MetalPainter.shared.paint(plan, store: PaintStore(), timing: &record)
        let data = try XCTUnwrap(image.dataProvider?.data) as Data
        let row = image.bytesPerRow
        return ({ x, y in (0 ..< 4).map { Int(data[y * row + x * 4 + $0]) } }, record)
    }

    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
    let green = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1), white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)

    /// Whether a pixel is wholly the color whose channel is `channel`: 0 red, 1 green, 2 blue.
    func assertShows(_ got: [Int], _ channel: Int, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        for c in 0 ..< 3 where abs(got[c] - (c == channel ? 255 : 0)) > 2 {
            XCTFail("\(what) is \(got)", file: file, line: line)
            return
        }
    }

    /// Quads as one surface, each four corners in order round it, two triangles a quad.
    func quads(_ each: [[Point3]]) -> SurfaceMesh {
        var positions: [SIMD3<Float>] = [], indices: [UInt32] = []
        for corners in each {
            let base = UInt32(positions.count)
            positions += corners.map { SIMD3(Float($0.x), Float($0.y), Float($0.z)) }
            indices += [base, base + 1, base + 2, base, base + 2, base + 3]
        }
        return SurfaceMesh(positions: positions, normals: Array(repeating: SIMD3(0, 0, 1), count: positions.count), indices: indices)
    }

    /// A quad across x and y from `low` to `high`, its z worked out at each corner.
    func quad(_ low: (Double, Double), _ high: (Double, Double), z: (Double, Double) -> Double) -> [Point3] {
        [(low.0, low.1), (high.0, low.1), (high.0, high.1), (low.0, high.1)].map { Point3($0.0, $0.1, z($0.0, $0.1)) }
    }

    func surface(_ mesh: SurfaceMesh, _ color: CGColor, band: Int = 0, opacity: Double = 1, place: Transform3 = .identity) -> FramePlan.Item {
        FramePlan.Item(source: .shape(0), place: place, ops: [.surface(mesh, SurfacePaint(color: color, band: band))], opacity: opacity, route: .direct)
    }

    func card(_ side: Double, _ color: CGColor, at place: Transform3) -> FramePlan.Item {
        let path = CGPath(rect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side), transform: nil)
        return FramePlan.Item(source: .shape(1), place: place, ops: [.fill(path, rule: .winding, ink: .color(color), box: CGSize(width: side, height: side))], route: .direct)
    }

    // MARK: Seen through a camera

    /// Two surfaces that cross at the origin each show where they are nearer, in either listing order: each writes
    /// its depth as it paints.
    func testTwoCrossingSurfacesEachShowWhereNearer() throws {
        let leaning = surface(quads([quad((-80, -60), (80, 60)) { x, _ in 0.5 * x }]), red)
        let falling = surface(quads([quad((-80, -60), (80, 60)) { x, _ in -0.5 * x }]), blue)
        for items in [[leaning, falling], [falling, leaning]] {
            let at = try paint(deep(items)).at
            let (lx, ly) = projected(Point3(-40, 0, 20)), (rx, ry) = projected(Point3(40, 0, 20))
            assertShows(at(lx, ly), 2, "left of the crossing, where the falling one is nearer")
            assertShows(at(rx, ry), 0, "right of the crossing, where the leaning one is nearer")
        }
    }

    /// A surface hides a flat card behind it and is hidden by one in front of it, in either order.
    func testASurfaceHidesWhatIsBehindItAndAFlatCardInFrontOfItShows() throws {
        let wall = surface(quads([quad((-50, -50), (50, 50)) { _, _ in 0 }]), red)
        let behind = card(160, blue, at: .move(Direction3(0, 0, -50)))
        let front = card(30, green, at: .move(Direction3(0, 0, 50)))
        for items in [[wall, behind, front], [front, behind, wall], [behind, front, wall]] {
            let at = try paint(deep(items)).at
            let center = projected(Point3(0, 0, 50))
            assertShows(at(center.0, center.1), 1, "the card in front")
            let onWall = projected(Point3(35, 35, 0))
            assertShows(at(onWall.0, onWall.1), 0, "the surface over the card behind it")
            let past = projected(Point3(70, 0, -50))
            assertShows(at(past.0, past.1), 2, "the card behind, past the surface")
        }
    }

    /// A picture of surfaces alone is painted, through a camera and flat: the painter has no vertices of its own
    /// to draw from, and draws the surface from its own.
    func testAPictureOfSurfacesAloneIsPainted() throws {
        let mesh = quads([quad((-40, -40), (40, 40)) { _, _ in 0 }])
        assertShows(try paint(deep([surface(mesh, red)])).at(100, 100), 0, "the surface seen through a camera")
        let square = quads([quad((60, 60), (140, 140)) { _, _ in 0 }])
        assertShows(try paint(flat([surface(square, red)])).at(100, 100), 0, "the surface in a flat picture")
    }

    /// A group holding a surface is not drawn again into depth when it ends: the surface wrote its depth as it
    /// painted, and the picture counts the one draw it made.
    func testASurfaceIsNotDrawnAgainIntoDepth() throws {
        let wall = surface(quads([quad((-50, -50), (50, 50)) { _, _ in 0 }]), red)
        let front = card(30, green, at: .move(Direction3(0, 0, 50)))
        let painted = try paint(deep([wall, front]))
        XCTAssertEqual(painted.record.surfaces, 1)
        assertShows(painted.at(100, 100), 1, "the card in front")
    }

    /// A faded surface shows no far side through itself: it is painted into depth first and then in color where
    /// it is nearest, so the center is red laid once over white at half, whichever of its sides its triangles
    /// list first.
    func testAFadedSurfaceShowsNoFarSide() throws {
        let near = quad((-40, -40), (40, 40)) { _, _ in 20 }, far = quad((-40, -40), (40, 40)) { _, _ in -20 }
        let ground = card(180, white, at: .move(Direction3(0, 0, -100)))
        for sides in [[far, near], [near, far]] {
            let painted = try paint(deep([ground, surface(quads(sides), red, opacity: 0.5)]))
            let got = painted.at(100, 100)
            XCTAssertLessThanOrEqual(abs(got[0] - 255), 2, "\(got)")
            XCTAssertLessThanOrEqual(abs(got[1] - 128), 2, "\(got): red laid once over white at half")
            XCTAssertLessThanOrEqual(abs(got[2] - 128), 2, "\(got)")
            XCTAssertEqual(painted.record.surfaces, 2)
        }
    }

    // MARK: In a flat picture

    /// Surfaces of different bands keep their listed order where they overlap, the later over the earlier even where
    /// it stands behind, and a flat mark listed after both is over them.
    func testInAFlatPlanBandsKeepTheirListedOrder() throws {
        let first = surface(quads([quad((20, 60), (120, 140)) { _, _ in 10 }]), red, band: 0)
        let second = surface(quads([quad((80, 60), (180, 140)) { _, _ in -10 }]), blue, band: 1)
        let mark = card(10, green, at: Transform3(CGAffineTransform(translationX: 100, y: 130)))
        let at = try paint(flat([first, second, mark])).at
        assertShows(at(100, 100), 2, "the later band where the two overlap")
        assertShows(at(40, 100), 0, "the earlier band alone")
        assertShows(at(100, 130), 1, "the flat mark listed after both")
    }

    /// Surfaces of one band settle by depth in a flat picture: the nearer shows where they overlap, in either
    /// listing order.
    func testInAFlatPlanOneBandIsSettledByDepth() throws {
        let near = surface(quads([quad((20, 60), (120, 140)) { _, _ in 10 }]), red)
        let behind = surface(quads([quad((80, 60), (180, 140)) { _, _ in -10 }]), blue)
        for items in [[near, behind], [behind, near]] {
            let at = try paint(flat(items)).at
            assertShows(at(100, 100), 0, "the nearer of one band where the two overlap")
            assertShows(at(160, 100), 2, "the one behind, past the nearer")
        }
    }

    /// A flat picture is the same bytes whether or not the painter has painted surfaces meanwhile.
    func testAFlatPlanIsUnchangedByASurfaceOne() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        let path = CGPath(ellipseIn: CGRect(x: 40, y: 50, width: 120, height: 90), transform: nil)
        let plain = flat([FramePlan.Item(source: .shape(0), ops: [.fill(path, rule: .winding, ink: .color(green), box: CGSize(width: 120, height: 90))], route: .direct)])
        func bytes() throws -> Data {
            var record = PaintTiming.Picture()
            let image = try MetalPainter.shared.paint(plain, store: PaintStore(), timing: &record)
            return try XCTUnwrap(image.dataProvider?.data) as Data
        }
        let before = try bytes()
        _ = try paint(deep([surface(quads([quad((-40, -40), (40, 40)) { x, _ in 0.3 * x }]), red, opacity: 0.5)]))
        _ = try paint(flat([surface(quads([quad((60, 60), (140, 140)) { _, _ in 0 }]), blue)]))
        XCTAssertEqual(try bytes(), before)
    }

    // MARK: The tone step

    /// A sphere of `radius` about the origin, from latitude and longitude, 48 round by 24 from pole to pole, each
    /// vertex's normal pointing straight out. Longitude 90° faces the camera.
    func sphere(radius: Float) -> SurfaceMesh {
        let around = 48, down = 24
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
    }

    func toned(_ mesh: SurfaceMesh, light: Direction3, place: Transform3 = .identity) -> FramePlan.Item {
        let paint = SurfacePaint(color: red, shade: blue, threshold: 0, toWorld: place, light: light)
        return FramePlan.Item(source: .shape(0), place: place, ops: [.surface(mesh, paint)], route: .direct)
    }

    /// Lit from the left, a sphere is its color left of its middle and its shade right of it, split down its middle.
    func testASphereSplitsWhereABallSplits() throws {
        let at = try paint(deep([toned(sphere(radius: 80), light: Direction3(-1, 0, 0))])).at
        assertShows(at(80, 100), 0, "20 left of the center, toward the light")
        assertShows(at(120, 100), 2, "20 right of the center, away from it")
        let split = try XCTUnwrap((60 ... 140).first { at($0, 100)[2] > 127 })
        XCTAssertLessThanOrEqual(abs(split - 100), 1, "the split's column")
    }

    /// Lit from behind, the sphere's middle is its shade however it is turned: its far side, which faces the light,
    /// never shows through its near side.
    func testASurfaceHidesItsOwnFarSide() throws {
        let mesh = sphere(radius: 80)
        for k in 0 ..< 8 {
            let turned = Transform3.turn(.y(Double(k) * .pi / 4))
            assertShows(try paint(deep([toned(mesh, light: Direction3(0, 0, -1), place: turned)])).at(100, 100), 2, "the center at heading \(k)")
        }
    }

    /// A sphere stretched to twice its width along x takes its normals through the inverse transpose, so its step
    /// falls where the stretched surface turns square to the light, not where the sphere's would.
    func testATurnOfTheMeshTurnsItsNormalsWithIt() throws {
        let light = Direction3(-1, 0, 1)
        let at = try paint(deep([toned(sphere(radius: 50), light: light, place: .scale(2, 1, 1))])).at
        // On the middle row, a point (100 cos φ, 0, 50 sin φ) has the normal (cos φ / 2, 0, sin φ), square to the
        // light where tan φ is 1/2.
        let phi = atan(0.5)
        let expected = projected(Point3(100 * cos(phi), 0, 50 * sin(phi))).0
        let split = try XCTUnwrap((100 ... 199).first { at($0, 100)[2] > 127 })
        XCTAssertLessThanOrEqual(abs(split - expected), 2, "the split's column, \(split) against \(expected)")
    }
}
