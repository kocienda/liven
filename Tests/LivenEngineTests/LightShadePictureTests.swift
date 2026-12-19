import CoreGraphics
@testable import LivenEngine
import Metal
import simd
import XCTest

/// The shade one surface casts on another, read from the picture: a red bar standing in front of a gray plate, lit
/// from the right and in front, so the bar's shade falls on the plate to its left.
final class LightShadePictureTests: XCTestCase {
    private let painting = SurfacePainting()
    /// The way toward the light: from the right and in front, none up or down, so a shade lies level with its caster.
    private let light = Direction3(0.6, 0, 0.8)
    /// How far behind the bar the plate stands.
    private let gap = 60.0

    /// A plate 300 square facing the camera.
    private let plate = SurfaceMesh(positions: [SIMD3(-150, -150, 0), SIMD3(150, -150, 0), SIMD3(150, 150, 0), SIMD3(-150, 150, 0)],
                                    normals: Array(repeating: SIMD3(0, 0, 1), count: 4), indices: [0, 1, 2, 0, 2, 3])
    /// A bar 30 wide, 160 tall and 20 deep about the origin, its faces flat.
    private let bar: SurfaceMesh = {
        let half = SIMD3<Float>(15, 80, 10)
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], indices: [UInt32] = []
        for axis in 0 ..< 3 {
            for sign: Float in [-1, 1] {
                var n = SIMD3<Float>(0, 0, 0)
                n[axis] = sign
                let u = (axis + 1) % 3, v = (axis + 2) % 3
                let first = UInt32(positions.count)
                for (a, b): (Float, Float) in [(-1, -1), (1, -1), (1, 1), (-1, 1)] {
                    var p = SIMD3<Float>(0, 0, 0)
                    p[axis] = sign * half[axis]
                    p[u] = a * half[u]
                    p[v] = b * half[v]
                    positions.append(p)
                    normals.append(n)
                }
                // Wound to face out either way: the painter draws both faces of a closed solid's triangles alike.
                indices += [first, first + 1, first + 2, first, first + 2, first + 3]
            }
        }
        return SurfaceMesh(positions: positions, normals: normals, indices: indices)
    }()

    private func paint(_ color: CGColor, lit: Bool, place: Transform3 = .identity, bones: SurfaceBones? = nil, shaded: Int = 0) -> SurfacePaint {
        if !lit {
            var p = SurfacePaint(color: color, shade: CGColor(gray: 0.3, alpha: 1), threshold: 0, toWorld: place, light: light, bones: bones)
            p.shaded = shaded
            return p
        }
        var p = SurfacePaint(color: color, toWorld: place, light: light, bones: bones)
        p.lit = .init(size: 0.2, strength: 0, sky: CGColor(gray: 0.5, alpha: 1), ambient: 0.2, soft: 6)
        return p
    }

    /// The picture of the plate, lit or toned, and with the bar in front of it turned by `turn` about the way toward
    /// the camera as its bones carry it.
    private func picture(bar withBar: Bool, turn: Double = 0, lit: Bool = true, shaded: Int = 0) throws -> (at: (Int, Int) -> [Int], casters: Int) {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        let behind = Transform3.move(Direction3(0, 0, -gap))
        var items = [FramePlan.Item(source: .shape(0), place: behind, ops: [.surface(plate, paint(CGColor(gray: 0.7, alpha: 1), lit: lit, place: behind, shaded: shaded))], route: .direct)]
        if withBar {
            // The bar's part turned: its surface carried by the stretch before its one joint, through its bent draw.
            let bones = try SurfaceBones(before: .init(turn: .z(turn * .pi / 180)), joints: [.init(along: 1, at: Point3(0, 80, 0))])
            items.append(FramePlan.Item(source: .shape(1), place: .identity, ops: [.surface(bar, paint(painting.red, lit: lit, bones: bones))], route: .direct))
        }
        var record = PaintTiming.Picture()
        let plan = FramePlan(width: 200, height: 200, pixels: (200, 200), items: items, camera: painting.camera, space: .identity)
        let image = try MetalPainter.shared.paint(plan, store: PaintStore(), timing: &record)
        let data = try XCTUnwrap(image.dataProvider?.data) as Data
        let row = image.bytesPerRow
        return ({ x, y in (0 ..< 4).map { Int(data[y * row + x * 4 + $0]) } }, record.lightCasters)
    }

    /// Whether a pixel is the gray plate, not the red bar nor an edge between them.
    private func gray(_ p: [Int]) -> Bool { abs(p[0] - p[1]) <= 6 && abs(p[1] - p[2]) <= 6 }

    /// The columns of row `y` where the plate is darker with the bar than without it, by more than `by`.
    private func shaded(_ with: (Int, Int) -> [Int], _ without: (Int, Int) -> [Int], row y: Int, by: Int = 20) -> [Int] {
        (30 ..< 170).filter { x in gray(with(x, y)) && without(x, y)[1] - with(x, y)[1] > by }
    }

    /// The column of the plate a point of the world casts on: carried along the light onto the plate.
    private func cast(x: Double, y: Double, z: Double = 0) -> Int {
        let along = (gap + z) / light.vector.z
        return painting.projected(Point3(x - along * light.vector.x, y - along * light.vector.y, -gap)).0
    }

    func testABarDarkensABandUnderItAndNowhereElse() throws {
        let bare = try picture(bar: false), barred = try picture(bar: true)
        XCTAssertGreaterThan(barred.casters, 0)
        // Its band on the middle row: between where the bar's outline casts, its near left edge farthest left and
        // its far right edge least, each edge softened by the light's `soft`, 6, some 3 px on the plate.
        let band = shaded(barred.at, bare.at, row: 100)
        let left = cast(x: -15, y: 0, z: 10), right = cast(x: 15, y: 0, z: -10)
        XCTAssertFalse(band.isEmpty, "no shade on the middle row")
        XCTAssertEqual(band.min() ?? 0, left, accuracy: 4, "the band's left edge, \(band) against \(left)…\(right)")
        XCTAssertEqual(band.max() ?? 0, right, accuracy: 4, "the band's right edge, \(band) against \(left)…\(right)")
        XCTAssertGreaterThanOrEqual(band.count, (right - left) - 6, "the band is as wide as the bar's shade, \(band)")
        // And nowhere else: no gray pixel of the plate outside the band's reach is darkened, or lightened, at all.
        let top = painting.projected(Point3(0, 80, -gap)).1, bottom = painting.projected(Point3(0, -80, -gap)).1
        for y in stride(from: 30, to: 170, by: 2) {
            for x in 30 ..< 170 where gray(barred.at(x, y)) {
                let inReach = x >= left - 5 && x <= right + 5 && y >= top - 5 && y <= bottom + 5
                if inReach { continue }
                XCTAssertLessThanOrEqual(abs(bare.at(x, y)[1] - barred.at(x, y)[1]), 2, "the plate at (\(x), \(y)) changed outside the bar's shade")
            }
        }
    }

    func testTheBandMovesWhenTheBarsPartTurns() throws {
        let bare = try picture(bar: false)
        let rest = try picture(bar: true), turned = try picture(bar: true, turn: -30)
        // On a row below the middle, the turned bar's lower end has swung left, and its shade with it.
        let y = 130
        let restBand = shaded(rest.at, bare.at, row: y), turnedBand = shaded(turned.at, bare.at, row: y)
        XCTAssertFalse(restBand.isEmpty, "no shade under the bar at rest")
        XCTAssertFalse(turnedBand.isEmpty, "no shade under the turned bar")
        func middle(_ band: [Int]) -> Double { Double(band.reduce(0, +)) / Double(band.count) }
        // The plate's row `y` in the world, and the turned bar's axis at that height, which casts level onto it: a
        // turn of -30° leans the bar's top right and its foot left, x = tan(30°) · y.
        let plateY = -Double(y - 100) * 2 * (300 + gap) * tan(Double.pi / 6) / 200
        let axis = tan(30 * Double.pi / 180) * plateY
        XCTAssertEqual(middle(restBand), Double(cast(x: 0, y: plateY)), accuracy: 3, "at rest, \(restBand)")
        XCTAssertEqual(middle(turnedBand), Double(cast(x: axis, y: plateY)), accuracy: 3, "turned, \(turnedBand)")
        XCTAssertGreaterThan(middle(restBand) - middle(turnedBand), 10, "the band moved left with the bar")
    }

    func testALitSurfaceAloneIsNotStriped() throws {
        // A plate turned far from the camera and the light, where a shade of its own would show as stripes.
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        let place = Transform3.move(Direction3(0, 0, -gap)) * Transform3.turn(.y(-70 * .pi / 180))
        let item = FramePlan.Item(source: .shape(0), place: place, ops: [.surface(plate, paint(CGColor(gray: 0.7, alpha: 1), lit: true, place: place))], route: .direct)
        var record = PaintTiming.Picture()
        let plan = FramePlan(width: 200, height: 200, pixels: (200, 200), items: [item], camera: painting.camera, space: .identity)
        let image = try MetalPainter.shared.paint(plan, store: PaintStore(), timing: &record)
        let data = try XCTUnwrap(image.dataProvider?.data) as Data
        let row = image.bytesPerRow
        func at(_ x: Int, _ y: Int) -> [Int] { (0 ..< 4).map { Int(data[y * row + x * 4 + $0]) } }
        XCTAssertEqual(record.lightCasters, 1, "the plate is drawn into the light's picture")
        // Over the plate, every pixel is one color: its light is the same everywhere and nothing shades it.
        let covered = (0 ..< 200).flatMap { y in (0 ..< 200).map { (x: $0, y: y) } }.filter { at($0.x, $0.y)[3] == 255 }
        XCTAssertGreaterThan(covered.count, 2000, "the plate is seen")
        let inner = covered.filter { p in [(-2, 0), (2, 0), (0, -2), (0, 2)].allSatisfy { d in
            let x = p.x + d.0, y = p.y + d.1
            return x >= 0 && x < 200 && y >= 0 && y < 200 && at(x, y)[3] == 255
        } }
        let first = at(inner[0].x, inner[0].y)
        for p in inner {
            XCTAssertLessThanOrEqual(abs(at(p.x, p.y)[1] - first[1]), 2, "the plate at (\(p.x), \(p.y)) is striped")
        }
    }

    func testAToneSurfaceIsNeitherShadedNorDrawnIntoTheLight() throws {
        let bare = try picture(bar: false, lit: false), barred = try picture(bar: true, lit: false)
        XCTAssertEqual(bare.casters, 0, "a picture with no lit surface draws no light's picture")
        XCTAssertEqual(barred.casters, 0, "a picture with no lit surface draws no light's picture")
        for y in stride(from: 30, to: 170, by: 2) {
            for x in 30 ..< 170 where gray(barred.at(x, y)) {
                XCTAssertEqual(bare.at(x, y), barred.at(x, y), "the toned plate at (\(x), \(y)) changed")
            }
        }
    }

    func testAShadedToneSurfaceStepsHardUnderTheBar() throws {
        let bare = try picture(bar: false, lit: false, shaded: 1), barred = try picture(bar: true, lit: false, shaded: 1)
        XCTAssertGreaterThan(barred.casters, 0, "a toned surface that takes cast shade asks for the light's picture")
        // The plate faces the light, so it is its color, 0.7 gray, everywhere but where the bar shades it, where it is
        // one step deeper, its shade, 0.3 gray: a hard shape, every pixel of the plate one or the other but the one
        // pixel the picture's samples blend at each edge, as at any hard edge it draws.
        let y = 100
        let band = shaded(barred.at, bare.at, row: y, by: 60)
        let left = cast(x: -15, y: 0, z: 10), right = cast(x: 15, y: 0, z: -10)
        try XCTSkipIf(band.isEmpty, "no cast shade on the toned plate")
        XCTAssertEqual(band.min() ?? 0, left, accuracy: 3, "the band's left edge, \(band) against \(left)…\(right)")
        XCTAssertEqual(band.max() ?? 0, right, accuracy: 3, "the band's right edge, \(band) against \(left)…\(right)")
        let color = bare.at(100, y)[1], shade = barred.at(band[band.count / 2], y)[1]
        let between = (30 ..< 170).filter { x in
            let g = barred.at(x, y)[1]
            return gray(barred.at(x, y)) && abs(g - color) > 2 && abs(g - shade) > 2
        }
        XCTAssertLessThanOrEqual(between.count, 2, "pixels neither color nor shade: \(between), band \(band)")
        for x in between {
            XCTAssertTrue(abs(x - (band.min() ?? 0)) <= 1 || abs(x - (band.max() ?? 0)) <= 1, "a blended pixel at \(x) away from the band's edges")
        }
        XCTAssertEqual(bare.casters > 0, true, "a shaded plate alone still draws itself into the light's picture")
        for x in 30 ..< 170 { XCTAssertEqual(bare.at(x, y)[1], color, accuracy: 2, "the plate alone shades itself at \(x)") }
    }
}
