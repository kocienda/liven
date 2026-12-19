import CoreGraphics
import Foundation
@testable import LivenEngine
import Metal
import simd
import XCTest

/// Surfaces in the painter: plans built by hand and read at fixed pixels, through the engine's own API.
final class SurfacePainterTests: XCTestCase {
    /// The row is laid out as the shaders read it.
    func testTheSurfaceRowIsTheShadersOwn() {
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.stride, 1024)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.fills), 768)
        XCTAssertEqual(MemoryLayout<PaintFillLight>.stride, 32)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.place), 0)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.normals), 64)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.light), 128)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.color), 144)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.shade), 160)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.threshold), 176)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.depthScale), 180)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.depthOffset), 184)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.flags), 188)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.deeper0), 192)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.deeper2), 224)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.deeper9), 336)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.shine), 352)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.pattern0), 368)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.pattern4), 432)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.pattern11), 544)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.tones), 560)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.shineEdge), 564)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.patternKind), 568)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.patternCount), 572)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.patternTurn), 576)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.press), 580)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.pressShare), 588)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.clip), 592)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.clipAt), 608)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.cut), 624)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.floor), 640)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.sky), 656)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.scatter), 672)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.highlight), 688)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.world), 704)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.variation), 784)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.grainWay), 800)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.seed), 816)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.wet), 820)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.sheen), 832)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.restToMember), 848)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.patternLit), 912)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.patternWords), 924)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.patternWeights), 928)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.patternLay), 944)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.polish), 960)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.mirror), 976)
        XCTAssertEqual(SurfaceMesh.vertexStride, 52)
    }

    /// The eye a pass is told of: a perspective camera's point with w 1, and an orthographic camera's way toward the
    /// viewer with w 0, the flat lens's straight out of the frame where a plan has no camera.
    func testTheEyeIsAPointUnderPerspectiveAndAWayOtherwise() {
        XCTAssertEqual(PaintPicture.eye(of: nil), SIMD4<Float>(0, 0, 1, 0))
        let flat = Camera.flat(width: 1920, height: 1080)
        let way = PaintPicture.eye(of: flat)
        XCTAssertEqual(way.w, 0)
        XCTAssertEqual(way.z, 1, accuracy: 1e-6)
        XCTAssertEqual(way.x, 0, accuracy: 1e-6)
        XCTAssertEqual(way.y, 0, accuracy: 1e-6)
        let seen = Camera(eye: Point3(100, 200, 900), target: Point3(0, 0, 0), lens: .perspective(fieldOfView: 0.6), near: 1, far: 2000)
        XCTAssertEqual(PaintPicture.eye(of: seen), SIMD4<Float>(100, 200, 900, 1))
        XCTAssertEqual(PaintSurfaceRow().world, matrix_identity_float4x4)
    }

    /// A row made as it is paints two tones and nothing more: the tones the shader steps through are two, no normal
    /// reaches the shine's edge and there is no pattern.
    func testARowAsMadeIsTwoTonesAlone() {
        let row = PaintSurfaceRow()
        XCTAssertEqual(row.tones, 2)
        XCTAssertGreaterThan(row.shineEdge, 1)
        XCTAssertEqual(row.patternKind, 0)
        XCTAssertEqual(row.flags & PaintSurfaceRow.smooth, 0)
        XCTAssertEqual(row.flags & PaintSurfaceRow.lit, 0, "a row as made is in its tones, not the lit finish")
    }

    /// A surface's vertices go to the GPU with their addresses, how far each is sunk, its open share, its lay and its
    /// bend, thirteen floats a vertex; a surface made with none carries zeros, and an open share of 1.
    func testAVertexCarriesItsAddress() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice(), "no Metal device")
        let mesh = SurfaceMesh(positions: [SIMD3(1, 2, 3), SIMD3(4, 5, 6), SIMD3(7, 8, 9)], normals: Array(repeating: SIMD3(0, 0, 1), count: 3),
                               indices: [0, 1, 2], addresses: [SIMD2(0, 0), SIMD2(0.5, 90), SIMD2(1, 360)],
                               lay: [SIMD2(0, 0), SIMD2(12, 34), SIMD2(5, 6)], bend: [0, 0.25, 0])
        let vertices = try mesh.buffers(on: device).vertices
        XCTAssertEqual(vertices.length, 3 * SurfaceMesh.vertexStride)
        let floats = vertices.contents().bindMemory(to: Float.self, capacity: 39)
        XCTAssertEqual((0 ..< 13).map { floats[13 + $0] }, [4, 5, 6, 0, 0, 1, 0.5, 90, 0, 1, 12, 34, 0.25])
        XCTAssertEqual(floats[32], 1)
        XCTAssertEqual(floats[33], 360)
        let deep = SurfaceMesh(positions: mesh.positions, normals: mesh.normals, indices: [0, 1, 2], addresses: mesh.addresses, sunk: [0, 1.5, 3])
        let depths = try deep.buffers(on: device).vertices.contents().bindMemory(to: Float.self, capacity: 39)
        XCTAssertEqual([depths[8], depths[21], depths[34]], [0, 1.5, 3], "and how far it is sunk")
        XCTAssertEqual([depths[10], depths[11], depths[23], depths[24]], [0, 0, 0, 0], "and no lay where it has none")
        let shut = deep.opened([1, 0.5, 0.25])
        XCTAssertEqual(shut.sunk, deep.sunk, "an opened mesh keeps the rest of its vertex")
        let shares = try shut.buffers(on: device).vertices.contents().bindMemory(to: Float.self, capacity: 39)
        XCTAssertEqual([shares[9], shares[22], shares[35]], [1, 0.5, 0.25], "and its open share")
        let bare = SurfaceMesh(positions: [SIMD3(1, 2, 3)], normals: [SIMD3(0, 0, 1)], indices: [0, 0, 0])
        XCTAssertEqual(bare.addresses, [SIMD2(0, 0)])
        let joined = SurfaceJoins.shared.joined([mesh, bare])
        XCTAssertEqual(joined.addresses, mesh.addresses + [SIMD2(0, 0)], "a join keeps each vertex's address")
        XCTAssertNil(joined.openShare, "a join of surfaces with no open share carries none")
        let half = SurfaceJoins.shared.joined([shut, bare])
        XCTAssertEqual(half.openShare, [1, 0.5, 0.25, 1], "a join carries each open share, a surface with none open")
    }

    /// The lit finish darkens its diffuse light and sky by each vertex's open share at its row's strength; a toned
    /// row, a strength of 0 and a surface with no share are painted as they were.
    func testTheLitFinishIsDarkenedByTheOpenShare() throws {
        let painting = SurfacePainting()
        let white = CGColor(srgbRed: 0.8, green: 0.8, blue: 0.8, alpha: 1)
        func quad(_ x: Double, open: Float?) -> SurfaceMesh {
            let p: [SIMD3<Float>] = [SIMD3(Float(x) - 30, -30, 0), SIMD3(Float(x) + 30, -30, 0), SIMD3(Float(x) + 30, 30, 0), SIMD3(Float(x) - 30, 30, 0)]
            return SurfaceMesh(positions: p, normals: Array(repeating: SIMD3(0, 0, 1), count: 4), indices: [0, 1, 2, 0, 2, 3],
                               openShare: open.map { Array(repeating: $0, count: 4) })
        }
        func pair(strength: Double, lit: Bool = true) throws -> (Int, Int) {
            var paint = SurfacePaint(color: white, shade: lit ? nil : painting.red, light: Direction3(0.3, 0.3, 1))
            if lit {
                paint.lit = SurfacePaint.Lit(size: 0, strength: 0, sky: white, ambient: 0.3, occlusion: strength)
            }
            let items = [quad(-50, open: nil), quad(50, open: 0.25)].enumerated().map { k, mesh in
                FramePlan.Item(source: .shape(k), place: .identity, ops: [.surface(mesh, paint)], route: .direct)
            }
            let picture = try painting.paint(items)
            let (lx, ly) = painting.projected(Point3(-50, 0, 0)), (rx, ry) = painting.projected(Point3(50, 0, 0))
            return (picture.at(lx, ly)[1], picture.at(rx, ry)[1])
        }
        let full = try pair(strength: 1)
        XCTAssertGreaterThan(full.0, 100)
        XCTAssertLessThan(full.1, full.0 * 3 / 4, "a quarter open is darkened")
        let halfway = try pair(strength: 0.5)
        XCTAssertEqual(halfway.0, full.0, "a surface with no share is open")
        XCTAssertGreaterThan(halfway.1, full.1)
        XCTAssertLessThan(halfway.1, halfway.0)
        let off = try pair(strength: 0)
        XCTAssertEqual(off.0, off.1, "a strength of 0 darkens nothing")
        let toned = try pair(strength: 1, lit: false)
        XCTAssertEqual(toned.0, toned.1, "a toned row reads no share")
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

    // MARK: Tones, shine and pattern

    /// Which of `colors`, each RGB, a pixel is nearest.
    func nearest(_ got: [Int], _ colors: [[Int]]) -> Int {
        colors.indices.min { a, b in
            (0 ..< 3).reduce(0) { $0 + (got[$1] - colors[a][$1]) * (got[$1] - colors[a][$1]) }
                < (0 ..< 3).reduce(0) { $0 + (got[$1] - colors[b][$1]) * (got[$1] - colors[b][$1]) }
        }!
    }

    func sphere(_ paint: SurfacePaint) -> FramePlan.Item {
        FramePlan.Item(source: .shape(0), place: .identity, ops: [.surface(sphere(radius: 80), paint)], route: .direct)
    }

    /// Lit from the left, a sphere of four tones runs from its color through its shade and two deeper across its
    /// middle row, each in turn, and its first edge stands where two tones put it, down its middle.
    func testFourTonesStepAcrossTheSphereInTurn() throws {
        let paint = SurfacePaint(color: red, shade: blue, threshold: 0, deeper: [green, white], light: Direction3(-1, 0, 0))
        let at = try self.paint(deep([sphere(paint)])).at
        var seen: [Int] = []
        for x in 0 ..< 200 where at(x, 100)[3] > 250 {
            let k = nearest(at(x, 100), [[255, 0, 0], [0, 0, 255], [0, 255, 0], [255, 255, 255]])
            if seen.last != k { seen.append(k) }
        }
        XCTAssertEqual(seen, [0, 1, 2, 3], "color, shade, then the two deeper, left to right")
        let split = try XCTUnwrap((60 ... 140).first { at($0, 100)[2] > 127 })
        XCTAssertLessThanOrEqual(abs(split - 100), 1, "the first edge's column")
        // The further edges evenly spread: where the normal is a third and two thirds of the way turned away.
        for (third, tone) in [(1.0 / 6, 1), (3.0 / 6, 2), (5.0 / 6, 3)] {
            let (x, y) = projected(Point3(80 * third, 0, 80 * (1 - third * third).squareRoot()))
            XCTAssertEqual(nearest(at(x, y), [[255, 0, 0], [0, 0, 255], [0, 255, 0], [255, 255, 255]]), tone, "the normal turned \(third) away")
        }
    }

    /// Smooth, two tones blend across a span about the edge: half and half at the edge, the color alone well toward
    /// the light, and the red falling steadily across the row.
    func testSmoothBlendsTheTonesAcrossTheEdge() throws {
        let paint = SurfacePaint(color: red, shade: blue, threshold: 0, smooth: true, light: Direction3(-1, 0, 0))
        let at = try self.paint(deep([sphere(paint)])).at
        let middle = at(100, 100)
        XCTAssertTrue((90 ... 165).contains(middle[0]) && (90 ... 165).contains(middle[2]), "the edge is half and half: \(middle)")
        let (x, y) = projected(Point3(-64, 0, 48))
        assertShows(at(x, y), 0, "a normal turned 0.8 toward the light")
        let reds = (0 ..< 200).filter { at($0, 100)[3] > 250 }.map { at($0, 100)[0] }
        XCTAssertEqual(reds, reds.sorted(by: >), "the red never rises across the row")
    }

    /// Lit from the eye, a cap of shine stands where the sphere most faces the light, and the color around it.
    func testTheShineIsACapAboutTheLight() throws {
        let paint = SurfacePaint(color: red, shade: blue, threshold: 0, shine: .init(color: white, width: 0.3), light: Direction3(0, 0, 1))
        let at = try self.paint(deep([sphere(paint)])).at
        XCTAssertEqual(Array(at(100, 100).prefix(3)), [255, 255, 255], "the cap, facing the light")
        let (x, y) = projected(Point3(48, 0, 64))
        assertShows(at(x, y), 0, "a normal turned 0.6 from it, past the cap")
        let none = SurfacePaint(color: red, shade: blue, threshold: 0, shine: .init(color: white, width: 0), light: Direction3(0, 0, 1))
        assertShows(try self.paint(deep([sphere(none)])).at(100, 100), 0, "no cap at a width of 0")
    }

    /// An upright cylinder 100 across and 120 tall, its front toward the camera.
    func cylinder() throws -> SurfaceMesh {
        let ring = LoftSpec.Ring.ellipse(w: 100, d: 100)
        return try Loft(LoftSpec(axis: [Point3(0, -60, 0), Point3(0, 60, 0)], stations: [.init(at: 0, ring: ring), .init(at: 1, ring: ring)],
                                 around: 32, steps: 1)).mesh()
    }

    func patterned(_ pattern: SurfacePaint.Pattern, shade: CGColor? = nil, light: Direction3 = Direction3(0, 0, 1)) throws -> FramePlan.Item {
        let paint = SurfacePaint(color: red, shade: shade, threshold: 0, pattern: pattern, light: light)
        return FramePlan.Item(source: .shape(0), place: .identity, ops: [.surface(try cylinder(), paint)], route: .direct)
    }

    /// One stripe runs along the axis from the back round to the front, the other half the cylinder's own color,
    /// and a turn slides it round.
    func testStripesRunAlongTheAxisAndTurnRound() throws {
        let at = try paint(deep([try patterned(.init(kind: .stripes, count: 1, ramp: [blue]))])).at
        let (rx, ry) = projected(Point3(30, 0, 40)), (lx, ly) = projected(Point3(-30, 0, 40))
        assertShows(at(rx, ry), 0, "from the front round to the right, the color")
        assertShows(at(lx, ly), 2, "from the back round to the front on the left, the stripe")
        let turned = try paint(deep([try patterned(.init(kind: .stripes, count: 1, turn: 180, ramp: [blue]))])).at
        assertShows(turned(rx, ry), 2, "turned half round, the stripe on the right")
        assertShows(turned(lx, ly), 0, "and the color on the left")
    }

    /// A stripe turned to stand across the front, where the address closes on itself, is whole: no sliver of the
    /// other color where the ring's last column meets its first.
    func testAStripeAcrossTheSeamIsWhole() throws {
        let at = try paint(deep([try patterned(.init(kind: .stripes, count: 1, turn: 90, ramp: [blue]))])).at
        for x in 80 ... 120 { assertShows(at(x, 100), 0, "column \(x) of the front") }
    }

    /// Bands ring the axis, and toned, the pattern steps in its own tones where the cylinder steps in its own.
    func testBandsRingTheAxisInTheirOwnTones() throws {
        let at = try paint(deep([try patterned(.init(kind: .bands, count: 2, ramp: [blue, green]), shade: white, light: Direction3(-1, 0, 0))])).at
        func near(_ p: Point3) -> Int {
            let (x, y) = projected(p)
            return nearest(at(x, y), [[255, 0, 0], [255, 255, 255], [0, 0, 255], [0, 255, 0]])
        }
        XCTAssertEqual(near(Point3(-30, 15, 40)), 0, "lit, between the bands: the color")
        XCTAssertEqual(near(Point3(30, 15, 40)), 1, "turned away, between the bands: the shade")
        XCTAssertEqual(near(Point3(-30, -15, 40)), 2, "lit, on a band: the pattern's color")
        XCTAssertEqual(near(Point3(30, -15, 40)), 3, "turned away, on a band: the pattern's shade")
    }

    /// Checks are a stripe's cells and a band's together: a cell's neighbors round and along are the other color.
    func testChecksAlternateRoundAndAlong() throws {
        let at = try paint(deep([try patterned(.init(kind: .checks, count: 1, ramp: [blue]))])).at
        func near(_ p: Point3) -> Int {
            let (x, y) = projected(p)
            return nearest(at(x, y), [[255, 0, 0], [0, 0, 255]])
        }
        XCTAssertEqual(near(Point3(30, -30, 40)), 0)
        XCTAssertEqual(near(Point3(30, 30, 40)), 1)
        XCTAssertEqual(near(Point3(-30, -30, 40)), 1)
        XCTAssertEqual(near(Point3(-30, 30, 40)), 0)
    }
}
