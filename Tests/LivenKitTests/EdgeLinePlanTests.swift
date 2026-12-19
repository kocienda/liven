import XCTest
import LivenEngine
@testable import LivenKit

/// The fact the edge line's reach rests on, pinned so a change to it is seen. A member in depth is not always seen by
/// a camera: in a movie with shots where one shot states a camera, a shot that states none is flat, and its surfaces
/// reach the painter in a flat plan, settled by bands and not by distance, so the line is a deep plan's alone.
final class EdgeLinePlanTests: XCTestCase {
    let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Examples")
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("edge-line-plan-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: examples.appendingPathComponent("props/ball.toml"), to: scratch.appendingPathComponent("props/ball.toml"))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func testAShotWithNoCameraPaintsASurfaceFlat() throws {
        let text = """
        size = [400, 400]
        [style]
        name = "neomod"
        [shots]
        shoot = "camera"
        [shot.one]
        kind = "graphic"
        length = 1
        [shot.two]
        kind = "graphic"
        length = 1
        [shot.one.camera]
        kind = "orthographic"

        [[shot.one.shape]]
        cast-member = "ball"
        with = { color = "red" }
        at = [200, 200]
        size = 120

        [[shot.two.shape]]
        cast-member = "ball"
        with = { color = "red" }
        at = [200, 200]
        size = 120

        """
        let at = scratch.appendingPathComponent("flat.liven")
        try Data(text.utf8).write(to: at)
        let scene = try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
        func surfaces(_ plan: FramePlan) -> Int {
            plan.items.flatMap(\.ops).filter { if case .surface = $0 { true } else { false } }.count
        }
        let seen = try scene.plan(at: 0.5, scale: 1, ground: true), flat = try scene.plan(at: 1.5, scale: 1, ground: true)
        XCTAssertTrue(seen.deep, "the shot that states a camera is seen through it")
        XCTAssertGreaterThan(surfaces(seen), 0)
        XCTAssertFalse(flat.deep, "the shot that states none is flat, though it holds a member in depth")
        XCTAssertGreaterThan(surfaces(flat), 0, "and its surfaces reach the painter in the flat plan")
    }
}
