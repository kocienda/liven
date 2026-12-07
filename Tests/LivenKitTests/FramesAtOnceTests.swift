import XCTest
@testable import LivenKit

/// Frames drawn on several threads at once, which the app does to fill its cache, are the frames drawn alone.
final class FramesAtOnceTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// The bytes of an image's pixels.
    func pixels(_ image: CGImage) throws -> Data {
        try XCTUnwrap(image.dataProvider?.data) as Data
    }

    /// `frames` of a drawing drawn on many threads at once, each `times` over, are the frames drawn alone: the same
    /// bytes, or with `byLook`, pictures that look the same by `LookTolerance.standard`.
    func assertAtOnce(_ drawing: Drawing, _ name: String, frames: [Double], times: Int, byLook: Bool = false, file: StaticString = #filePath, line: UInt = #line) throws {
        let alone = try frames.map { try drawing.image(at: $0, panels: []) }
        let aloneBytes = try alone.map { try pixels($0) }
        let aloneLooks = try byLook ? alone.map { try LookBitmap($0) } : []
        var wrong: Set<Int> = []
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: frames.count * times) { n in
            let k = n % frames.count
            if let image = try? drawing.image(at: frames[k], panels: []) {
                if byLook {
                    if let now = try? LookBitmap(image), LookComparison.compare(aloneLooks[k], now).passes { return }
                } else if let data = try? self.pixels(image), data == aloneBytes[k] {
                    return
                }
            }
            lock.lock()
            wrong.insert(k)
            lock.unlock()
        }
        for k in wrong.sorted() {
            XCTFail("\(name) at \(frames[k]) s: drawn beside other frames it is not the frame drawn alone", file: file, line: line)
        }
    }

    /// Every frame of a scene drawn on many threads at once is the frame drawn alone.
    func testFramesDrawnAtOnceAreTheFramesDrawnOneAtATime() throws {
        for name in ["bounce.liven", "fireworks.liven", "chirp.toml", "beads.liven", "spinner.liven", "walk.liven", "chart.liven", "leaderboard.liven", "narration.liven", "tooled.liven", "neomod.liven", "wobble.liven", "corners.liven", "ride.liven", "words.liven", "frame-keys.liven", "animals.liven", "flora.liven", "garden.liven"] {
            let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples").appendingPathComponent(name))
            let frames = stride(from: 0, to: drawing.frames, by: max(1, drawing.frames / 24)).map { Double($0) / drawing.env.fps }
            // Each frame three times over, so the same moment is also drawn by two threads together.
            try assertAtOnce(drawing, name, frames: frames, times: 3)
        }
    }

    /// A Tooled scene's moving outlines, bent by a hand, are the same drawn beside other frames as drawn alone.
    func testAWobblingSceneDrawnAtOnceIsTheSceneDrawnAlone() throws {
        let text = """
            size = [480, 320]
            fps = 30
            end = 2

            [style]
            name = "\(TooledPreset.name)"

            [[shape]]
            kind = "path"
            d = "M 0 20 C 10 0 50 0 60 20 C 70 40 30 60 0 40 Z"
            box = [60, 60]
            size = [120, 120]
            color = "cobalt"
            stroke = "line"
            at = [100, 160]
            move = { at = 0, dur = 1, to = [380, 160] }

            [[shape]]
            cast-member = "rooster"
            size = 96
            at = [60, 80]
            move = { at = 0.2, dur = 1.2, to = [420, 80], tilt = 30 }

            """
        let drawing = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml"))
        let frames = stride(from: 0, to: drawing.frames, by: 3).map { Double($0) / drawing.env.fps }
        try assertAtOnce(drawing, "wobble", frames: frames, times: 3)
    }

    /// A movie seen by a camera that moves and turns by a formula is the same drawn beside other frames as alone.
    func testAMovingCameraDrawnAtOnceIsTheSceneDrawnAlone() throws {
        let text = """
            size = [480, 320]
            fps = 30
            end = 2

            [style]
            name = "neomod"

            [[shape]]
            kind = "rect"
            at = [240, 160]
            size = [160, 100]
            color = "red"
            stroke = "cream"
            stroke_width = 6

            [[shape]]
            kind = "disc"
            at = [120, 90]
            size = [60, 60]
            color = "yellow"
            move = { at = 0.2, dur = 1, to = [380, 240] }

            [camera]
            at = [240, 160, 700]
            move = [{ at = 0, dur = 1.2, to = [420, 220, 420], look = [200, 160, 0], lens = 28 }, { at = 1.2, dur = 0.6, roll = 20 }]

            [camera.frame]
            look = "= pose + [0, 12 * sin(4 * t), 0]"

            """
        let drawing = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml"))
        let frames = stride(from: 0, to: drawing.frames, by: 3).map { Double($0) / drawing.env.fps }
        try assertAtOnce(drawing, "moving camera", frames: frames, times: 3)
    }

    /// Under a camera that pushes in and out, a frame drawn beside others may differ from the frame drawn alone in a
    /// few bytes, since the painter keeps triangles cut for a neighboring scale step: performance over pixel-perfect
    /// frames. It never differs in how it looks.
    func testACameraPushDrawnAtOnceLooksLikeTheSceneDrawnAlone() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/camera-push.liven"))
        let frames = stride(from: 0, to: drawing.frames, by: max(1, drawing.frames / 24)).map { Double($0) / drawing.env.fps }
        try assertAtOnce(drawing, "camera-push.liven", frames: frames, times: 3, byLook: true)
    }
}
