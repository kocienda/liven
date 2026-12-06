import AppKit
import XCTest
@testable import LivenKit

/// A drawing's image at a scale, with or without the ground: at scale 1 with the ground it is the frame a render
/// writes; without the ground nothing of the ground is drawn; and a 2× image is the 1× image with twice the pixels
/// a side, its shadows included, which a scaled space alone would not give.
final class StillImageTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-still-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func hello() throws -> Drawing {
        try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml"))
    }

    func drawing(_ toml: String, bindings: Bindings = Bindings()) throws -> Drawing {
        let url = scratch.appendingPathComponent("\(UUID().uuidString).toml")
        try toml.write(to: url, atomically: true, encoding: .utf8)
        return try loadDrawing(scene: url, bindings: bindings)
    }

    func pile() throws -> Drawing {
        var bindings = Bindings()
        for i in 0..<4 { bindings.cells["slots.\(i)"] = [Double(i) * 260 + 20, 470, 250, 520] }
        bindings.cells["tray"] = [0, 430, 1080, 607.5]
        return try drawing("choreography = \"pile\"\nlands = [0.35, 1.0, 1.6, 2.1, 2.75, 3.25]\nsnap = 3.96\nuntil = 6.4\nfade = 0.35\n", bindings: bindings)
    }

    /// A rect standing on a plain ground with the style's shadow under it.
    func shadowed() throws -> Drawing {
        try drawing("""
        size = [400, 300]
        end = 1
        [style]
        ground = { pattern = "plain", color = "#808080" }
        [[shape]]
        kind = "rect"
        color = "blue"
        at = [200, 150]
        size = [160, 90]
        """)
    }

    /// A shape arrived on its cell with the cell's light up around it.
    func lit() throws -> Drawing {
        try drawing("""
        size = [400, 300]
        clear = 9
        [style]
        ground = { pattern = "plain" }
        [[shape]]
        kind = "rect"
        color = "blue"
        shadow = false
        at = [200, 150]
        size = [160, 90]
        tuck = { cell = [120, 105, 160, 90], at = 1, dur = 0.5, light = true }
        """)
    }

    /// A crop of a capture, which casts its own shadow.
    func cropped() throws -> Drawing {
        let ctx = try makeCanvas(200, 200)
        ctx.setFillColor(CGColor(srgbRed: 0.9, green: 0.4, blue: 0.1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
        let frame = try XCTUnwrap(ctx.makeImage())
        for f in 0...30 { try writePNG(frame, to: scratch.appendingPathComponent(String(format: "capture-%04d.png", f))) }
        var bindings = Bindings()
        bindings.source = scratch.appendingPathComponent("capture-%04d.png").path
        return try drawing("""
        size = [400, 300]
        end = 1
        [style]
        ground = { pattern = "plain", color = "#808080" }
        [[shape]]
        kind = "crop"
        crop = [20, 20, 160, 90]
        span = [0, 0.5]
        at = [200, 150]
        size = 160
        """, bindings: bindings)
    }

    /// An image's pixels as premultiplied RGBA, whatever it was drawn in.
    func pixels(_ image: CGImage) throws -> (bytes: [UInt8], width: Int, height: Int) {
        let w = image.width, h = image.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        try bytes.withUnsafeMutableBytes { buffer in
            let ctx = try XCTUnwrap(CGContext(
                data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            ctx.setBlendMode(.copy)
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return (bytes, w, h)
    }

    /// How many pixels of the 1× image differ, in any channel by more than `levels`, from the 2× image with each
    /// two by two pixels averaged into one.
    func halvedDifference(_ d: Drawing, at t: Double, over levels: Int = 6) throws -> Int {
        var count = 0
        let one = try pixels(try d.image(at: t, scale: 1, ground: true))
        let two = try pixels(try d.image(at: t, scale: 2, ground: true))
        XCTAssertEqual(two.width, 2 * one.width)
        XCTAssertEqual(two.height, 2 * one.height)
        for y in 0..<one.height {
            for x in 0..<one.width {
                var most = 0
                for c in 0..<4 {
                    var sum = 0
                    for (dx, dy) in [(0, 0), (1, 0), (0, 1), (1, 1)] {
                        sum += Int(two.bytes[((2 * y + dy) * two.width + 2 * x + dx) * 4 + c])
                    }
                    most = max(most, abs(Int(one.bytes[(y * one.width + x) * 4 + c]) - (sum + 2) / 4))
                }
                if most > levels { count += 1 }
            }
        }
        return count
    }

    func testAtScaleOneWithTheGroundItIsTheFrameARenderWrites() throws {
        for (name, d, t) in [("hello", try hello(), 2.6), ("pile", try pile(), 5.0)] {
            let frame = scratch.appendingPathComponent("\(name)-frame.png"), still = scratch.appendingPathComponent("\(name)-still.png")
            try d.writeFrame(at: t, to: frame)
            try d.writeFrame(at: t, scale: 1, ground: true, to: still)
            XCTAssertEqual(try Data(contentsOf: frame), try Data(contentsOf: still), name)
            let whole = try pixels(try d.image(at: t, panels: [])), scaled = try pixels(try d.image(at: t, scale: 1, ground: true))
            XCTAssertEqual(whole.bytes, scaled.bytes, name)
        }
        // A scene's frame is its image as a PNG, so the image at scale 1 is the frame's own bytes.
        let d = try hello()
        let frame = scratch.appendingPathComponent("frame.png"), image = scratch.appendingPathComponent("image.png")
        try d.writeFrame(at: 2.6, to: frame)
        try writePNG(try d.image(at: 2.6, scale: 1, ground: true), to: image)
        XCTAssertEqual(try Data(contentsOf: frame), try Data(contentsOf: image))
    }

    func testWithoutTheGroundNoGroundPixelIsDrawn() throws {
        // Nothing stands in an empty scene: with the ground every pixel is covered, without it none is touched.
        let empty = try drawing("size = [120, 80]\n")
        for scale in [1.0, 2.0] {
            let with = try pixels(try empty.image(at: 0, scale: scale, ground: true))
            XCTAssertTrue(stride(from: 3, to: with.bytes.count, by: 4).allSatisfy { with.bytes[$0] == 255 })
            let without = try pixels(try empty.image(at: 0, scale: scale, ground: false))
            XCTAssertTrue(without.bytes.allSatisfy { $0 == 0 })
        }
        // A shape stands as it stood; the ground around it is gone.
        let d = try shadowed()
        let with = try pixels(try d.image(at: 0, scale: 1, ground: true)), without = try pixels(try d.image(at: 0, scale: 1, ground: false))
        let center = (150 * 400 + 200) * 4
        XCTAssertEqual(Array(with.bytes[center..<center + 4]), Array(without.bytes[center..<center + 4]))
        XCTAssertEqual(with.bytes[3], 255)
        XCTAssertEqual(Array(without.bytes[0..<4]), [0, 0, 0, 0])
        // The pile stands on black, which is its ground.
        let p = try pile()
        XCTAssertEqual(try pixels(try p.image(at: 5, scale: 1, ground: true)).bytes[3], 255)
        XCTAssertEqual(Array(try pixels(try p.image(at: 5, scale: 1, ground: false)).bytes[0..<4]), [0, 0, 0, 0])
    }

    func testAScaleMultipliesThePixelsASide() throws {
        for d in [try hello(), try pile()] {
            let two = try d.image(at: 1, scale: 2, ground: true)
            XCTAssertEqual([two.width, two.height], [2160, 3840])
            let half = try d.image(at: 1, scale: 0.5, ground: false)
            XCTAssertEqual([half.width, half.height], [540, 960])
            XCTAssertThrowsError(try d.image(at: 1, scale: 0, ground: true))
            XCTAssertThrowsError(try d.image(at: 1, scale: -.infinity, ground: true))
        }
        // A scale that lands between pixels takes the nearest.
        let d = try drawing("size = [1080, 1920]\n")
        let odd = try d.pixels(scale: 1000.0 / 1080.0)
        XCTAssertEqual([odd.width, odd.height], [1000, 1778])
    }

    func testAStillsSizeIsAScaleOrOneSideWithTheOtherFollowing() throws {
        let d = try drawing("size = [1080, 1920]\n")
        func pixels(_ size: StillSize) throws -> [Int] {
            let px = try d.pixels(scale: try d.scale(for: size))
            return [px.width, px.height]
        }
        XCTAssertEqual(try pixels(.scale(1)), [1080, 1920])
        XCTAssertEqual(try pixels(.scale(2)), [2160, 3840])
        XCTAssertEqual(try pixels(.width(540)), [540, 960])
        XCTAssertEqual(try pixels(.height(960)), [540, 960])
        // The side that is typed is the side that is written, and the other follows to the nearest pixel.
        XCTAssertEqual(try pixels(.width(1000)), [1000, 1778])
        XCTAssertEqual(try pixels(.height(1000)), [563, 1000])
        for px in [1, 7, 333, 1081, 4097, 9000] { XCTAssertEqual(try pixels(.width(px))[0], px) }
        // The frame's own side is the frame as a render writes it.
        XCTAssertEqual(try d.scale(for: .width(1080)), 1)
        XCTAssertEqual(try d.scale(for: .height(1920)), 1)
        // To 16,384 a side, whichever side gets there.
        XCTAssertEqual(try pixels(.height(16384)), [9216, 16384])
        XCTAssertThrowsError(try d.scale(for: .height(16385)))
        XCTAssertThrowsError(try d.scale(for: .width(9217))) { XCTAssertTrue("\($0)".contains("at most 16384 pixels a side, and this one would be 9217 × 16386")) }
        XCTAssertThrowsError(try d.scale(for: .scale(9)))
        for size in [StillSize.scale(0), .scale(-1), .scale(.nan), .scale(.infinity), .width(0), .height(-4)] {
            XCTAssertThrowsError(try d.scale(for: size), "\(size)")
        }
    }

    func testAStillsNameIsItsTime() throws {
        let d = try drawing("end = 3\n[beats]\nland = 1\n[stills]\nmid = \"land+0.5\"\nopen = 0\n")
        XCTAssertEqual(try d.time(ofStill: "mid"), 1.5)
        XCTAssertEqual(try d.time(ofStill: "open"), 0)
        XCTAssertThrowsError(try d.time(ofStill: "close")) { XCTAssertTrue("\($0)".contains("no still `close` (the movie has: mid, open)")) }
        XCTAssertThrowsError(try hello().time(ofStill: "mid")) { XCTAssertTrue("\($0)".contains("(the movie has: none)")) }
        XCTAssertThrowsError(try pile().time(ofStill: "mid")) { XCTAssertTrue("\($0)".contains("only a movie keeps `[stills]`")) }
    }

    /// A shadow's offset and blur do not follow a scaled space, so each of the four the engine casts is multiplied
    /// by the scale. Left unmultiplied, a 2× image halved differs from the 1× image by more than six levels in
    /// thousands of pixels where the shadow falls (5,928, 11,432 and 9,292 in these three scenes, 106,807 in the
    /// pile); multiplied, only along the shapes' own edges, where the GPU's coverage of an edge at 1× is not the
    /// average of its coverage at 2× (51, 82 and 5 pixels in the three scenes, each a few levels past six), which
    /// is held here to under 300, and in the pile along its windows' turned edges, held to under a tenth of a
    /// percent of its 2,073,600 pixels.
    func testATwiceSizeImageHalvedIsTheImageWhereShadowsFall() throws {
        XCTAssertLessThan(try halvedDifference(try shadowed(), at: 0), 300, "a shape's shadow")
        XCTAssertLessThan(try halvedDifference(try lit(), at: 1.51), 300, "a cell's light")
        XCTAssertLessThan(try halvedDifference(try cropped(), at: 0.2), 300, "a crop's shadow")
        XCTAssertLessThan(try halvedDifference(try pile(), at: 3), 2073, "the pile's windows")
    }
}
