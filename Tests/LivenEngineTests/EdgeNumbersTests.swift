import CoreGraphics
import Foundation
@testable import LivenEngine
import Metal
import simd
import XCTest

/// Which surface each sample of a picture is, the first half of the edge line: numbered in a picture seen through a
/// camera in which a surface asks for a line, and in no other. Plans built by hand and read at fixed pixels.
final class EdgeNumbersTests: XCTestCase {
    let camera = Camera(eye: Point3(0, 0, 300), target: Point3(0, 0, 0), lens: .perspective(fieldOfView: .pi / 3), near: 1, far: 1000)
    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
    let green = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1)
    let line = SurfacePaint.EdgeLine(width: 1)

    func deep(_ items: [FramePlan.Item]) -> FramePlan {
        FramePlan(width: 200, height: 200, pixels: (200, 200), items: items, camera: camera, space: .identity)
    }

    /// Where the picture shows a point of the world, in its pixels.
    func projected(_ p: Point3) -> (Int, Int) {
        let h = camera.clip(aspect: 1).homogeneous(p)
        return (Int(100 * (h.x / h.w + 1)), Int(100 * (1 - h.y / h.w)))
    }

    /// The numbers of a plan's picture, read at a pixel of the picture; nil where it numbers nothing.
    func numbers(_ plan: FramePlan) throws -> ((_ p: Point3) -> UInt32)? {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        guard let read = try MetalPainter.shared.numbers(plan, store: PaintStore()) else { return nil }
        let by = read.width / 200
        return { p in
            let (x, y) = self.projected(p)
            return read.values[(y * by) * read.width + x * by]
        }
    }

    func quad(_ low: (Double, Double), _ high: (Double, Double), z: (Double, Double) -> Double) -> SurfaceMesh {
        let corners = [(low.0, low.1), (high.0, low.1), (high.0, high.1), (low.0, high.1)].map { SIMD3(Float($0.0), Float($0.1), Float(z($0.0, $0.1))) }
        return SurfaceMesh(positions: corners, normals: Array(repeating: SIMD3(0, 0, 1), count: 4), indices: [0, 1, 2, 0, 2, 3])
    }

    func surface(_ mesh: SurfaceMesh, _ paint: SurfacePaint) -> FramePlan.Item {
        FramePlan.Item(source: .shape(0), place: .identity, ops: [.surface(mesh, paint)], route: .direct)
    }

    func asking(_ color: CGColor) -> SurfacePaint {
        var paint = SurfacePaint(color: color)
        paint.edgeLine = line
        return paint
    }

    func card(_ side: Double, _ color: CGColor, at place: Transform3) -> FramePlan.Item {
        let path = CGPath(rect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side), transform: nil)
        return FramePlan.Item(source: .shape(1), place: place, ops: [.fill(path, rule: .winding, ink: .color(color), box: CGSize(width: side, height: side))], route: .direct)
    }

    func testTheNumberRidesTheRowWhereTheShadersReadIt() {
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.offset(of: \.number), 824)
        XCTAssertEqual(MemoryLayout<PaintSurfaceRow>.stride, 1024)
        XCTAssertEqual(PaintSurfaceRow().number, 0, "a row as made is no numbered surface")
    }

    /// Two surfaces that cross each hold their own number where each is the nearer, and the ground holds none, in
    /// either listing order, though only one of them asks for a line.
    func testTwoCrossingSurfacesEachHoldTheirNumberWhereNearer() throws {
        let leaning = surface(quad((-80, -60), (80, 60)) { x, _ in 0.5 * x }, asking(red))
        let falling = surface(quad((-80, -60), (80, 60)) { x, _ in -0.5 * x }, SurfacePaint(color: red))
        for items in [[leaning, falling], [falling, leaning]] {
            let at = try XCTUnwrap(try numbers(deep(items)))
            let left = at(Point3(-40, 0, 20)), right = at(Point3(40, 0, 20))
            XCTAssertNotEqual(left, 0)
            XCTAssertNotEqual(right, 0)
            XCTAssertNotEqual(left, right, "each side of the crossing is the surface nearer there")
            XCTAssertEqual(at(Point3(-60, -40, 30)), left, "the same surface all along its near side")
            XCTAssertEqual(at(Point3(0, 100, 0)), 0, "the ground is no surface")
        }
    }

    /// A flat card in front of a surface is no surface in the numbers, though it is listed last and its group would
    /// write no depth in a picture that numbers nothing; beside it the surface holds its number.
    func testAFlatCardInFrontOfASurfaceHoldsNone() throws {
        let wall = surface(quad((-50, -50), (50, 50)) { _, _ in 0 }, asking(red))
        let front = card(30, green, at: .move(Direction3(0, 0, 50)))
        for items in [[wall, front], [front, wall]] {
            let at = try XCTUnwrap(try numbers(deep(items)))
            XCTAssertEqual(at(Point3(0, 0, 50)), 0, "the card in front")
            XCTAssertNotEqual(at(Point3(35, 35, 0)), 0, "the surface beside it")
        }
    }

    /// Art laid on a surface is its host in the numbers: it writes no depth and is never numbered.
    func testArtIsItsHost() throws {
        let hostMesh = quad((-50, -50), (50, 50)) { _, _ in 0 }
        var art = SurfacePaint(color: blue, art: true)
        art.host = [hostMesh]
        let host = surface(hostMesh, asking(red))
        let laid = surface(quad((-10, -10), (10, 10)) { _, _ in 0.25 }, art)
        let at = try XCTUnwrap(try numbers(deep([host, laid])))
        let hostNumber = at(Point3(35, 35, 0))
        XCTAssertNotEqual(hostNumber, 0)
        XCTAssertEqual(at(Point3(0, 0, 0.25)), hostNumber, "the art's samples hold its host's number")
    }

    /// A picture in which no surface asks numbers nothing and keeps nothing for it; one in which a surface asks is
    /// the same picture, byte for byte, where its line has nothing of its use to stand against; and a flat picture
    /// numbers nothing whatever it asks.
    func testAPictureThatAsksNothingNumbersNothing() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        let mesh = quad((-50, -50), (50, 50)) { x, _ in 0.3 * x }
        let front = card(30, green, at: .move(Direction3(0, 0, 50)))
        let plain = deep([surface(mesh, SurfacePaint(color: red)), front])
        let asked = deep([surface(mesh, asking(red)), front])
        XCTAssertNil(try numbers(plain))
        var record = PaintTiming.Picture()
        let a = try MetalPainter.shared.paint(plain, store: PaintStore(), timing: &record)
        XCTAssertEqual(record.edgeSurfaces, 0)
        let b = try MetalPainter.shared.paint(asked, store: PaintStore(), timing: &record)
        XCTAssertEqual(record.edgeSurfaces, 1, "the one surface drawn into the numbers")
        XCTAssertEqual(a.dataProvider?.data as Data?, b.dataProvider?.data as Data?, "a lone surface draws no line against the ground or a card")
        let flat = FramePlan(width: 200, height: 200, pixels: (200, 200), items: [surface(mesh, asking(red))])
        XCTAssertNil(try numbers(flat), "a flat picture draws no line")
    }
}
