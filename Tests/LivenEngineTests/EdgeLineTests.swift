import CoreGraphics
import Foundation
@testable import LivenEngine
import Metal
import simd
import XCTest

/// The edge line as painted: found in the picture from the surface numbers and the kept depth, centered on a crossing
/// and outside the nearer surface at a step, drawn between surfaces of one tone and one use unless asked otherwise.
/// Plans built by hand, under a perspective and an orthographic camera, read at fixed pixels.
final class EdgeLineTests: XCTestCase {
    let perspective = Camera(eye: Point3(0, 0, 300), target: Point3(0, 0, 0), lens: .perspective(fieldOfView: .pi / 3), near: 1, far: 1000)
    let orthographic = Camera(eye: Point3(0, 0, 300), target: Point3(0, 0, 0), lens: .orthographic(height: 240), near: 1, far: 1000)
    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
    let green = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1), black = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
    let side = 200

    /// A picture of a plan, read at a point of the world as its RGBA bytes.
    struct Picture {
        let bytes: [UInt8]
        let side: Int
        let camera: Camera

        func pixel(_ x: Int, _ y: Int) -> SIMD4<Int> {
            let i = (y * side + x) * 4
            return SIMD4(Int(bytes[i]), Int(bytes[i + 1]), Int(bytes[i + 2]), Int(bytes[i + 3]))
        }

        func at(_ p: Point3) -> SIMD4<Int> {
            let (x, y) = projected(p)
            return pixel(x, y)
        }

        func projected(_ p: Point3) -> (Int, Int) {
            let h = camera.clip(aspect: 1).homogeneous(p)
            let s = Double(side) / 2
            return (Int(s * (h.x / h.w + 1)), Int(s * (1 - h.y / h.w)))
        }

        /// How many pixels of a row are dark: the line, where the picture is otherwise red, blue or green.
        func dark(row y: Int, from x0: Int, to x1: Int) -> Int {
            (x0...x1).filter { let c = pixel($0, y); return c.w > 128 && max(c.x, c.y, c.z) < 128 }.count
        }
    }

    func picture(_ items: [FramePlan.Item], camera: Camera) throws -> Picture {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        let plan = FramePlan(width: Double(side), height: Double(side), pixels: (side, side), items: items, camera: camera, space: .identity)
        var timing = PaintTiming.Picture()
        let image = try MetalPainter.shared.paint(plan, store: PaintStore(), timing: &timing)
        let data = try XCTUnwrap(image.dataProvider?.data as Data?)
        return Picture(bytes: [UInt8](data), side: side, camera: camera)
    }

    func quad(_ low: (Double, Double), _ high: (Double, Double), z: (Double, Double) -> Double) -> SurfaceMesh {
        let corners = [(low.0, low.1), (high.0, low.1), (high.0, high.1), (low.0, high.1)].map { SIMD3(Float($0.0), Float($0.1), Float(z($0.0, $0.1))) }
        return SurfaceMesh(positions: corners, normals: Array(repeating: SIMD3(0, 0, 1), count: 4), indices: [0, 1, 2, 0, 2, 3])
    }

    func surface(_ mesh: SurfaceMesh, _ color: CGColor, line: SurfacePaint.EdgeLine? = nil, band: Int = 0) -> FramePlan.Item {
        var paint = SurfacePaint(color: color, band: band)
        paint.edgeLine = line
        return FramePlan.Item(source: .shape(0), place: .identity, ops: [.surface(mesh, paint)], route: .direct)
    }

    func card(_ side: Double, _ color: CGColor, at place: Transform3) -> FramePlan.Item {
        let path = CGPath(rect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side), transform: nil)
        return FramePlan.Item(source: .shape(1), place: place, ops: [.fill(path, rule: .winding, ink: .color(color), box: CGSize(width: side, height: side))], route: .direct)
    }

    var leaning: SurfaceMesh { quad((-80, -60), (80, 60)) { x, _ in 0.5 * x } }
    var falling: SurfaceMesh { quad((-80, -60), (80, 60)) { x, _ in -0.5 * x } }

    /// The width a line of `width` units of the world is drawn at, in the picture's pixels, at a distance.
    func drawn(_ width: Double, camera: Camera, distance: Double) -> Double {
        switch camera.lens {
        case .orthographic(let height): width * Double(side) / height
        case .perspective(let fieldOfView): width * (Double(side) / 2) / tan(fieldOfView / 2) / distance
        }
    }

    /// Two surfaces of one tone that cross, only one asking: a line centered on the crossing, its written width
    /// within a pixel, and none away from it or round the pair against the ground, under either lens.
    func testACrossingOfOneToneIsLinedAtItsWidth() throws {
        let width = 6.0
        for camera in [perspective, orthographic] {
            let p = try picture([surface(leaning, red, line: .init(width: width, color: black)), surface(falling, red)], camera: camera)
            let (cx, cy) = p.projected(Point3(0, 20, 0))
            let c = p.pixel(cx, cy)
            XCTAssertLessThan(max(c.x, c.y, c.z), 80, "the crossing is lined, \(camera.lens)")
            let dark = Double(p.dark(row: cy, from: cx - 20, to: cx + 20))
            XCTAssertEqual(dark, drawn(width, camera: camera, distance: 300), accuracy: 1.5, "the line is its width, \(camera.lens)")
            XCTAssertEqual(p.at(Point3(-40, 0, 20)), SIMD4(255, 0, 0, 255), "away from the crossing the surface is its color")
            let (ex, ey) = p.projected(Point3(80, 0, 40))
            XCTAssertEqual(p.pixel(ex + 3, ey).w, 0, "no line round the pair against the ground")
        }
    }

    /// A surface of the same tone and use in front of the pair: its line is outside its outline, over the pair, its
    /// whole width, and none of it inside the surface that asks.
    func testAStepIsLinedOutsideTheNearerSurface() throws {
        let width = 6.0
        for camera in [perspective, orthographic] {
            let front = quad((-20, -20), (20, 20)) { _, _ in 60 }
            let p = try picture([surface(leaning, red), surface(falling, red), surface(front, red, line: .init(width: width, color: black))], camera: camera)
            let (ix, iy) = p.projected(Point3(19, -10, 60))
            let (ox, _) = p.projected(Point3(20, -10, 60))
            XCTAssertEqual(p.pixel(ix - 1, iy), SIMD4(255, 0, 0, 255), "inside the nearer surface there is no line, \(camera.lens)")
            let outside = p.pixel(ox + 1, iy)
            XCTAssertLessThan(max(outside.x, outside.y, outside.z), 80, "just outside it is the line, \(camera.lens)")
            let dark = Double(p.dark(row: iy, from: ox - 5, to: ox + 20))
            XCTAssertEqual(dark, drawn(width, camera: camera, distance: 240), accuracy: 1.5, "the line is its width, \(camera.lens)")
        }
    }

    /// Two tones meeting draw no line under the default rule, and do under `always`.
    func testTwoTonesAreLinedOnlyWhenAlways() throws {
        for always in [false, true] {
            let line = SurfacePaint.EdgeLine(width: 6, color: black, always: always)
            let p = try picture([surface(leaning, red, line: line), surface(falling, blue, line: line)], camera: perspective)
            let c = p.at(Point3(0, 20, 0))
            if always {
                XCTAssertLessThan(max(c.x, c.y, c.z), 80, "always: lined between two tones")
            } else {
                XCTAssertGreaterThan(max(c.x, c.y, c.z), 120, "one tone only: no line between red and blue")
            }
        }
    }

    /// Two surfaces of different uses draw no line where they cross; `outline` draws one against anything, the
    /// ground included.
    func testOtherUsesAndTheGroundAreLinedOnlyByOutline() throws {
        let apart = try picture([surface(leaning, red, line: .init(width: 6, color: black), band: 1), surface(falling, red, band: 2)], camera: perspective)
        let c = apart.at(Point3(0, 20, 0))
        XCTAssertGreaterThan(max(c.x, c.y, c.z), 120, "no line against another use")
        let outlined = try picture([surface(leaning, red, line: .init(width: 6, color: black, outline: true), band: 1), surface(falling, red, band: 2)], camera: perspective)
        let o = outlined.at(Point3(0, 20, 0))
        XCTAssertLessThan(max(o.x, o.y, o.z), 80, "outline: lined against another use")
        let (ex, ey) = outlined.projected(Point3(80, 0, 40))
        let g = outlined.pixel(ex + 2, ey)
        XCTAssertGreaterThan(g.w, 128, "outline: lined against the ground")
        XCTAssertLessThan(max(g.x, g.y, g.z), 80)
    }

    /// Where a crossing runs off the pair's edge, its line stops there: none of it spreads onto the ground beyond,
    /// which only `outline` draws on.
    func testALineStopsAtTheGround() throws {
        let width = 12.0
        for camera in [perspective, orthographic] {
            let p = try picture([surface(leaning, red, line: .init(width: width, color: black)), surface(falling, red)], camera: camera)
            let (cx, top) = p.projected(Point3(0, 60, 0))
            let below = p.pixel(cx, top + 2)
            XCTAssertLessThan(max(below.x, below.y, below.z), 80, "the crossing is lined up to the edge, \(camera.lens)")
            for dy in 1...3 {
                XCTAssertEqual(p.pixel(cx, top - dy).w, 0, "no line on the ground \(dy) px past the edge, \(camera.lens)")
            }
        }
    }

    /// A flat card in front of the crossing hides the line where it stands, and nothing is drawn over it.
    func testACardInFrontHidesTheLine() throws {
        let p = try picture([surface(leaning, red, line: .init(width: 6, color: black)), surface(falling, red), card(40, green, at: .move(Direction3(0, 0, 80)))], camera: perspective)
        XCTAssertEqual(p.at(Point3(0, 0, 80)), SIMD4(0, 255, 0, 255), "the card over the crossing")
        let c = p.at(Point3(0, 50, 0))
        XCTAssertLessThan(max(c.x, c.y, c.z), 80, "the crossing lined beside the card")
    }
}
