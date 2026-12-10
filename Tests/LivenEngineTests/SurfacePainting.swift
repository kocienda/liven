import CoreGraphics
@testable import LivenEngine
import Metal
import XCTest

/// A surface painted through the shaders and read back by its pixels: a picture 200 square seen by one camera, the
/// surface in red, and where a point of the world lands in it. The bent and the carried surfaces are both read so.
struct SurfacePainting {
    /// The camera the picture is seen by: 300 in front of the origin, looking at it, through a field of 60°.
    let camera = Camera(eye: Point3(0, 0, 300), target: Point3(0, 0, 0), lens: .perspective(fieldOfView: .pi / 3), near: 1, far: 1000)

    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)

    /// The pixel a point of the world lands on.
    func projected(_ p: Point3) -> (Int, Int) {
        let h = camera.clip(aspect: 1).homogeneous(p)
        return (Int(100 * (h.x / h.w + 1)), Int(100 * (1 - h.y / h.w)))
    }

    func paint(_ items: [FramePlan.Item]) throws -> (at: (_ x: Int, _ y: Int) -> [Int], record: PaintTiming.Picture, bytes: Data) {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        var record = PaintTiming.Picture()
        let plan = FramePlan(width: 200, height: 200, pixels: (200, 200), items: items, camera: camera, space: .identity)
        let image = try MetalPainter.shared.paint(plan, store: PaintStore(), timing: &record)
        let data = try XCTUnwrap(image.dataProvider?.data) as Data
        let row = image.bytesPerRow
        return ({ x, y in (0 ..< 4).map { Int(data[y * row + x * 4 + $0]) } }, record, data)
    }

    func item(_ mesh: SurfaceMesh, bones: SurfaceBones?, shape: Int = 0) -> FramePlan.Item {
        FramePlan.Item(source: .shape(shape), place: .identity, ops: [.surface(mesh, SurfacePaint(color: red, bones: bones))], route: .direct)
    }
}
