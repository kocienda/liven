import XCTest
@testable import LivenKit

/// The box a shape says holds everything it draws (`Shape.extent`), which the engine sizes its layer by, and frames
/// drawn on several threads at once, which the app does to fill its cache.
final class ExtentTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func scene(_ shapes: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: "size = [900, 600]\nend = 1\n" + shapes, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    /// The bytes of an image's pixels.
    func pixels(_ image: CGImage) throws -> Data {
        try XCTUnwrap(image.dataProvider?.data) as Data
    }

    /// The shape drawn alone about the middle of a canvas, with no layer about it, leaves no mark outside its extent.
    func assertInside(_ shape: String, w: Double, h: Double, wobble: Wobble? = nil, file: StaticString = #filePath, line: UInt = #line) throws {
        let s = try scene("[[shape]]\n\(shape)\nat = [450, 300]\n")
        let actor = s.actors[0]
        let kind = try XCTUnwrap(actor.shape, file: file, line: line)
        var frame = ShapeFrame(w: w, h: h, alpha: 1, morph: 0, sinceLand: 0, t: 0, land: 0, gone: .infinity, restW: w, typed: nil)
        frame.wobble = wobble
        let box = try XCTUnwrap(kind.extent(frame, s.env), "no extent", file: file, line: line)
        let ctx = try makeCanvas(900, 600)
        ctx.translateBy(x: 450, y: 300)
        try kind.draw(ctx, frame, s.env)
        let image = try XCTUnwrap(ctx.makeImage(), file: file, line: line)
        let data = try pixels(image)
        let row = image.bytesPerRow
        var marks = 0, outside = 0
        data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            for y in 0..<image.height {
                for x in 0..<image.width where bytes[y * row + x * 4 + 3] != 0 {
                    marks += 1
                    // The pixel's own box about the shape's origin, top-down as the shape draws.
                    let pixel = CGRect(x: Double(x) - 450, y: Double(y) - 300, width: 1, height: 1)
                    if !box.insetBy(dx: -1, dy: -1).contains(pixel) { outside += 1 }
                }
            }
        }
        XCTAssertGreaterThan(marks, 0, "nothing was drawn", file: file, line: line)
        XCTAssertEqual(outside, 0, "pixels drawn outside \(box)", file: file, line: line)
        XCTAssertLessThan(box.width, 900, "the extent is smaller than the frame", file: file, line: line)
    }

    func testAShapeDrawsNothingOutsideItsExtent() throws {
        try assertInside("kind = \"rect\"\ncolor = \"blue\"\nsize = [300, 120]", w: 300, h: 120)
        try assertInside("kind = \"rect\"\ncolor = \"blue\"\nstroke = \"white\"\nstroke_width = 30\njoin = \"miter\"\nradius = 0\nsize = [300, 120]", w: 300, h: 120)
        try assertInside("kind = \"disc\"\ncolor = \"pink\"\nstroke = \"white\"\nstroke_width = 18\nsize = [200, 140]", w: 200, h: 140)
        // A sharp corner's miter reaches several widths past the outline.
        try assertInside("kind = \"path\"\nd = \"M 0 0 L 200 12 L 0 24\"\nbox = [200, 24]\nstroke = \"white\"\nstroke_width = 14\njoin = \"miter\"\ncap = \"square\"\nsize = [200, 24]", w: 200, h: 24)
        try assertInside("kind = \"path\"\nd = \"M 0 0 L 40 15 L 0 30 Z\"\nbox = [40, 30]\ncolor = \"blue\"\nsize = [120, 90]", w: 120, h: 90)
        try assertInside("kind = \"text\"\ntext = \"fjord Qyg Ålesund\"\nsize = 90", w: 600, h: 90)
        try assertInside("kind = \"text\"\ntext = \"Wave\"\ntracking = 200\nalign = \"left\"\nstroke = \"white\"\nstroke_width = 16\nsize = 120", w: 600, h: 120)
        try assertInside("kind = \"text\"\ntext = \"typing\"\nalign = \"right\"\nsize = 70", w: 600, h: 70)
        try assertInside("kind = \"symbol\"\nname = \"checkmark.circle.fill\"\nsize = [200, 200]", w: 200, h: 200)
        try assertInside("kind = \"wave\"\nsize = 160", w: 160 * Wave.across, h: 160)
        try assertInside("kind = \"window\"\nsize = [300, 200]", w: 300, h: 200)
        // A pill's word is centered in its room, and one too long for it runs past the capsule at both ends.
        try assertInside("kind = \"pill\"\nword = \"a word a good deal wider than its pill\"\nsize = [220, 80]", w: 220, h: 80)
        // An outline a hand bends strays no farther than its extent says.
        let hand = Wobble(amplitude: 8, seed: 3, step: 5)
        try assertInside("kind = \"rect\"\ncolor = \"blue\"\nstroke = \"white\"\nstroke_width = 12\nsize = [300, 120]", w: 300, h: 120, wobble: hand)
        try assertInside("kind = \"disc\"\ncolor = \"pink\"\nsize = [200, 140]", w: 200, h: 140, wobble: hand)
        try assertInside("kind = \"path\"\nd = \"M 0 0 L 40 15 L 0 30 Z\"\nbox = [40, 30]\ncolor = \"blue\"\nsize = [120, 90]", w: 120, h: 90, wobble: hand)
        try assertInside("kind = \"text\"\ntext = \"fjord Qyg Ålesund\"\nsize = 90", w: 600, h: 90, wobble: hand)
        try assertInside("kind = \"star\"\npoints = 5\ncolor = \"blue\"\nsize = [200, 200]", w: 200, h: 200, wobble: hand)
    }

    /// `frames` of a drawing drawn on many threads at once, each `times` over, are the frames drawn alone.
    func assertAtOnce(_ drawing: Drawing, _ name: String, frames: [Double], times: Int, file: StaticString = #filePath, line: UInt = #line) throws {
        let alone = try frames.map { try pixels(try drawing.image(at: $0, panels: [])) }
        var wrong: Set<Int> = []
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: frames.count * times) { n in
            let k = n % frames.count
            if let data = try? self.pixels(try drawing.image(at: frames[k], panels: [])), data == alone[k] { return }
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
        for name in ["bounce.liven", "fireworks.liven", "chirp.toml", "beads.liven", "spinner.liven", "walk.liven", "chart.liven", "leaderboard.liven", "narration.liven", "tooled.liven", "default.liven", "neomod.liven", "wobble.liven", "corners.liven", "ride.liven", "words.liven", "frame-keys.liven", "animals.liven", "flora.liven", "garden.liven"] {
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
            name = "tooled"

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

    /// A shadow is drawn right while another thread fills translucent shapes under a clip, which Core Graphics does
    /// not see to by itself (`ShadowGate`): a laptop's shadow beside a window, two moments of it many times over.
    func testAShadowIsDrawnRightBesideAClippedTranslucentFill() throws {
        let s = try scene("""
            [[shape]]
            kind = "laptop"
            color = "gray"
            at = [450, 300]
            size = [700, 500]

            [[shape]]
            kind = "window"
            color = "gray"
            shadow = false
            at = [450, 300]
            size = [300, 200]
            fly = { land = 0.8, from = [-300, 0], flight = 0.8 }
            """)
        try assertAtOnce(s, "a laptop and a window", frames: [0.2, 0.5], times: 300)
    }
}
