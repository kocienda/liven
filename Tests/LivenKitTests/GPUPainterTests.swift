import CoreGraphics
import CoreVideo
import Foundation
import IOSurface
@testable import LivenKit
import Metal
import XCTest

final class GPUPainterTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    override func setUpWithError() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
    }

    /// A picture of one color, premultiplied as a canvas holds it.
    func solid(_ width: Int, _ height: Int, _ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) throws -> CGImage {
        let ctx = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.setFillColor(CGColor(srgbRed: r, green: g, blue: b, alpha: a))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        return try XCTUnwrap(ctx.makeImage())
    }

    func item(_ image: CGImage, at rect: CGRect, opacity: Double = 1) -> FramePlan.Item {
        FramePlan.Item(source: .pile(0), ops: [.image(image, in: rect, tint: nil, opacity: 1)], opacity: opacity, route: .direct)
    }

    /// The plan's picture as bytes, RGBA, read straight from what the painter gives.
    func paint(_ plan: FramePlan) throws -> (_ x: Int, _ y: Int) -> [Int] {
        var record = PaintTiming.Picture()
        let image = try MetalPainter.shared.paint(plan, store: PaintStore(), timing: &record)
        XCTAssertEqual(image.width, plan.pixels.width)
        XCTAssertEqual(image.height, plan.pixels.height)
        XCTAssertEqual(image.alphaInfo, .premultipliedLast)
        let data = try XCTUnwrap(image.dataProvider?.data) as Data
        let row = image.bytesPerRow
        return { x, y in (0 ..< 4).map { Int(data[y * row + x * 4 + $0]) } }
    }

    func assertNear(_ got: [Int], _ want: [Int], _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        for (g, w) in zip(got, want) where abs(g - w) > 1 {
            XCTFail("\(what) is \(got), not \(want)", file: file, line: line)
            return
        }
    }

    func testFlatQuad() throws {
        var plan = FramePlan(width: 16, height: 16, pixels: (16, 16))
        // Half a pixel short at its top, so its first row is half covered.
        plan.items = [item(try solid(8, 8, 1, 0, 0), at: CGRect(x: 4, y: 4.5, width: 8, height: 7.5))]
        let at = try paint(plan)
        XCTAssertEqual(at(8, 8), [255, 0, 0, 255])
        XCTAssertEqual(at(4, 5), [255, 0, 0, 255])
        XCTAssertEqual(at(11, 11), [255, 0, 0, 255])
        XCTAssertEqual(at(3, 8), [0, 0, 0, 0])
        XCTAssertEqual(at(12, 8), [0, 0, 0, 0])
        XCTAssertEqual(at(8, 12), [0, 0, 0, 0])
        XCTAssertEqual(at(8, 3), [0, 0, 0, 0])
        XCTAssertEqual(at(0, 0), [0, 0, 0, 0])
        for x in 4 ..< 12 { assertNear(at(x, 4), [128, 0, 0, 128], "the half-covered row at \(x)") }
    }

    func testOrder() throws {
        var plan = FramePlan(width: 16, height: 16, pixels: (16, 16))
        plan.items = [
            item(try solid(8, 8, 1, 0, 0), at: CGRect(x: 0, y: 0, width: 8, height: 8)),
            item(try solid(8, 8, 0, 0, 1), at: CGRect(x: 4, y: 4, width: 8, height: 8)),
            item(try solid(4, 4, 0, 1, 0), at: CGRect(x: 0, y: 0, width: 4, height: 4), opacity: 0.5),
            item(try solid(4, 4, 0, 1, 0, 0.5), at: CGRect(x: 12, y: 12, width: 4, height: 4)),
        ]
        let at = try paint(plan)
        // The later item is on top.
        XCTAssertEqual(at(6, 6), [0, 0, 255, 255])
        XCTAssertEqual(at(2, 6), [255, 0, 0, 255])
        XCTAssertEqual(at(10, 10), [0, 0, 255, 255])
        // Half a green over red: source over, on the encoded values.
        assertNear(at(1, 1), [128, 128, 0, 255], "half green over red")
        // A half-clear picture over nothing is itself.
        assertNear(at(13, 13), [0, 128, 0, 128], "half green over nothing")
    }

    func testAnItemPastThePicturesEdgeIsCutThere() throws {
        var plan = FramePlan(width: 8, height: 8, pixels: (8, 8))
        var half = item(try solid(8, 8, 1, 1, 1), at: CGRect(x: 0, y: 0, width: 8, height: 8))
        half.scissor = CGRect(x: 0, y: 0, width: 4, height: 8)
        plan.items = [half, item(try solid(8, 8, 0, 0, 1), at: CGRect(x: 6, y: 6, width: 8, height: 8))]
        let at = try paint(plan)
        XCTAssertEqual(at(3, 3), [255, 255, 255, 255])
        XCTAssertEqual(at(4, 3), [0, 0, 0, 0])
        XCTAssertEqual(at(7, 7), [0, 0, 255, 255])
        XCTAssertEqual(at(5, 7), [0, 0, 0, 0])
    }

    func testAnEmptyPlanIsAClearPicture() throws {
        let at = try paint(FramePlan(width: 4, height: 4, pixels: (4, 4)))
        XCTAssertEqual(at(0, 0), [0, 0, 0, 0])
        XCTAssertEqual(at(3, 3), [0, 0, 0, 0])
    }

    func testMoved() throws {
        let scene = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/chirp.toml")) as? Scene)
        let t = scene.until
        func kept() throws -> [PaintStore.Kept?] { try XCTUnwrap(try scene.plan(at: t, scale: 1, ground: true, store: scene.paintStore).view).shapes }
        func data(_ image: CGImage) throws -> Data { try XCTUnwrap(image.dataProvider?.data as Data?) }
        // Twice, so everything that rests is kept and its masks' cells are published.
        _ = try Painter.during(.gpu) { try scene.image(at: t, scale: 1, ground: true) }
        let still = try data(Painter.during(.gpu) { try scene.image(at: t, scale: 1, ground: true) })
        let before = try kept()
        // A kept shape the file writes, or one in a group the file writes.
        func address(_ n: Int) -> SceneFile.Address? {
            if let a = scene.actors[n].address { return a }
            var up = scene.actors[n].parent
            while let i = up {
                if let a = scene.groups[i].address { return a }
                up = scene.groups[i].parent
            }
            return nil
        }
        let n = try XCTUnwrap(before.indices.first { before[$0]?.marks != nil && address($0) != nil })
        let moved = [try XCTUnwrap(address(n)): CGAffineTransform(translationX: 40, y: 0)]
        let timing = PaintTiming()
        let shifted = try data(PaintTiming.during(timing) { try scene.image(at: t, moved: moved) })
        XCTAssertNotEqual(shifted, still)
        XCTAssertEqual(try XCTUnwrap(timing.pictures.first).tessellate, 0, accuracy: 0.5)
        // Nothing kept was built again: every kept shape's marks lie where they lay.
        let after = try kept()
        for i in before.indices {
            XCTAssertEqual(after[i]?.marks?.draws.map(\.first), before[i]?.marks?.draws.map(\.first))
            XCTAssertEqual(after[i]?.marks?.draws.map(\.count), before[i]?.marks?.draws.map(\.count))
            XCTAssertEqual(after[i]?.marks?.slots, before[i]?.marks?.slots)
        }
        // And with nothing moved the frame is the bytes it was.
        XCTAssertEqual(try data(scene.image(at: t, moved: [:])), still)
    }

    func testSurface() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/chirp.toml"))
        let t = drawing.until / 2
        XCTAssertNil(try Painter.during(.coreGraphics) { try drawing.surface(at: t) })
        let image = try Painter.during(.gpu) { try drawing.image(at: t, scale: 1, ground: true) }
        let surface = try XCTUnwrap(Painter.during(.gpu) { try drawing.surface(at: t) })
        XCTAssertEqual(surface.width, image.width)
        XCTAssertEqual(surface.height, image.height)
        XCTAssertEqual(surface.pixelFormat, kCVPixelFormatType_32BGRA)
        XCTAssertNotNil(surface.attachment(forKey: kIOSurfaceColorSpace as String))
        let rgba = try XCTUnwrap(image.dataProvider?.data as Data?)
        surface.lock(options: .readOnly, seed: nil)
        defer { surface.unlock(options: .readOnly, seed: nil) }
        let bgra = surface.baseAddress.assumingMemoryBound(to: UInt8.self), row = surface.bytesPerRow
        var differing = 0
        for y in 0 ..< image.height {
            for x in 0 ..< image.width {
                let p = y * image.bytesPerRow + x * 4, q = y * row + x * 4
                if rgba[p] != bgra[q + 2] || rgba[p + 1] != bgra[q + 1] || rgba[p + 2] != bgra[q] || rgba[p + 3] != bgra[q + 3] { differing += 1 }
            }
        }
        XCTAssertEqual(differing, 0)
    }

    func testMatchesCoreGraphics() throws {
        for example in ["hello.toml", "chirp.toml", "neomod.liven"] {
            let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/\(example)"))
            let scene = try XCTUnwrap(drawing as? Scene)
            let t = scene.schedule.stills.first?.time ?? scene.until / 2
            let reference = try LookBitmap(Painter.during(.coreGraphics) { try drawing.image(at: t, scale: 1, ground: true) })
            let timing = PaintTiming()
            let now = try LookBitmap(PaintTiming.during(timing) { try Painter.during(.gpu) { try drawing.image(at: t, scale: 1, ground: true) } })
            switch LookComparison.compare(reference, now, tolerance: .standard) {
            case .identical, .within: break
            case let other: XCTFail("\(example) at \(t): \(other)")
            }
            let picture = try XCTUnwrap(timing.pictures.first)
            XCTAssertGreaterThan(picture.draws, 0)
            XCTAssertGreaterThanOrEqual(picture.triangles, picture.slots)
        }
    }

    func testAScaledPictureWithNoGroundMatchesCoreGraphics() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/neomod.liven"))
        let t = drawing.until / 2
        let reference = try LookBitmap(Painter.during(.coreGraphics) { try drawing.image(at: t, scale: 0.5, ground: false) })
        let now = try LookBitmap(Painter.during(.gpu) { try drawing.image(at: t, scale: 0.5, ground: false) })
        switch LookComparison.compare(reference, now, tolerance: .standard) {
        case .identical, .within: break
        case let other: XCTFail("neomod at half size: \(other)")
        }
    }

    func testPanelsMatchCoreGraphics() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/chirp.toml"))
        let panels = [Panel(t: 1, scale: 0.5, from: 540, to: 300), Panel(t: drawing.until, scale: 0.5, from: 540, to: 800)]
        let reference = try LookBitmap(Painter.during(.coreGraphics) { try drawing.image(at: 0, panels: panels) })
        let now = try LookBitmap(Painter.during(.gpu) { try drawing.image(at: 0, panels: panels) })
        switch LookComparison.compare(reference, now, tolerance: .standard) {
        case .identical, .within: break
        case let other: XCTFail("chirp in two panels: \(other)")
        }
    }

    // MARK: Native marks

    /// A plan of marks alone on a `side` by `side` picture.
    func plan(_ side: Int, _ items: [FramePlan.Item]) -> FramePlan {
        var plan = FramePlan(width: Double(side), height: Double(side), pixels: (side, side))
        plan.items = items
        return plan
    }

    func mark(_ ops: [PaintOp], transform: CGAffineTransform = .identity, opacity: Double = 1) -> FramePlan.Item {
        FramePlan.Item(source: .shape(0), transform: transform, ops: ops, opacity: opacity, route: .direct)
    }

    func fill(_ rect: CGRect, _ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> PaintOp {
        .fill(CGPath(rect: rect, transform: nil), rule: .winding, ink: .color(CGColor(srgbRed: r, green: g, blue: b, alpha: a)), box: rect.size)
    }

    func testAFlatFillIsItsColorInsideItsOutline() throws {
        // Half a pixel short at its top, so its first row is half covered.
        let at = try paint(plan(16, [mark([fill(CGRect(x: 4, y: 4.5, width: 8, height: 7.5), 1, 0, 0)])]))
        XCTAssertEqual(at(8, 8), [255, 0, 0, 255])
        XCTAssertEqual(at(4, 5), [255, 0, 0, 255])
        XCTAssertEqual(at(11, 11), [255, 0, 0, 255])
        XCTAssertEqual(at(3, 8), [0, 0, 0, 0])
        XCTAssertEqual(at(12, 8), [0, 0, 0, 0])
        XCTAssertEqual(at(8, 12), [0, 0, 0, 0])
        for x in 4 ..< 12 { assertNear(at(x, 4), [128, 0, 0, 128], "the half-covered row at \(x)") }
    }

    func testAMarkStandsWhereItsTransformPutsIt() throws {
        // A 4 by 4 square about its origin, twice the size and moved to the picture's middle.
        let m = CGAffineTransform(translationX: 8, y: 8).scaledBy(x: 2, y: 2)
        let at = try paint(plan(16, [mark([fill(CGRect(x: -2, y: -2, width: 4, height: 4), 0, 1, 0)], transform: m)]))
        XCTAssertEqual(at(4, 4), [0, 255, 0, 255])
        XCTAssertEqual(at(11, 11), [0, 255, 0, 255])
        XCTAssertEqual(at(3, 8), [0, 0, 0, 0])
        XCTAssertEqual(at(12, 8), [0, 0, 0, 0])
    }

    func testAMarksOpacityAndItsColorsAlphaBothFadeIt() throws {
        let under = mark([fill(CGRect(x: 0, y: 0, width: 16, height: 16), 1, 0, 0)])
        let half = mark([fill(CGRect(x: 0, y: 0, width: 8, height: 16), 0, 1, 0)], opacity: 0.5)
        let clear = mark([fill(CGRect(x: 8, y: 0, width: 8, height: 16), 0, 0, 1, 0.5)])
        let at = try paint(plan(16, [under, half, clear]))
        assertNear(at(4, 8), [128, 128, 0, 255], "half green over red")
        assertNear(at(12, 8), [128, 0, 128, 255], "a half-clear blue over red")
    }

    func testAStrokeIsAsWideAsItSays() throws {
        let line = CGMutablePath()
        line.move(to: CGPoint(x: 2, y: 8))
        line.addLine(to: CGPoint(x: 14, y: 8))
        let stroke = PaintOp.stroke(line, StrokeStyle(width: 4, cap: .butt), ink: .color(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)), box: .zero, lineSpace: nil)
        let at = try paint(plan(16, [mark([stroke])]))
        for y in 6 ..< 10 { XCTAssertEqual(at(8, y), [255, 255, 255, 255], "row \(y)") }
        XCTAssertEqual(at(8, 5), [0, 0, 0, 0])
        XCTAssertEqual(at(8, 10), [0, 0, 0, 0])
        XCTAssertEqual(at(1, 8), [0, 0, 0, 0])
        XCTAssertEqual(at(14, 8), [0, 0, 0, 0])
    }

    func testAdjacentMarksAreOneDraw() throws {
        var record = PaintTiming.Picture()
        let items = (0 ..< 8).map { mark([fill(CGRect(x: Double($0) * 2, y: 0, width: 2, height: 16), 1, 1, 1)]) }
        _ = try MetalPainter.shared.paint(plan(16, items), store: PaintStore(), timing: &record)
        XCTAssertEqual(record.direct, 8)
        XCTAssertEqual(record.slots, 8)
        XCTAssertEqual(record.triangles, 16)
        XCTAssertEqual(record.draws, 1)
    }

    func testNativeFills() throws {
        for (movie, most) in [("fills", 20), ("strokes", 24), ("gradients", 24), ("clips", 16)] {
            let drawing = try loadDrawing(scene: package.appendingPathComponent("Looks/painter/\(movie).liven"))
            let scene = try XCTUnwrap(drawing as? Scene)
            let plan = try scene.plan(at: 1, scale: 1, ground: true)
            XCTAssertEqual(plan.items.first?.source, .ground, movie)
            XCTAssertEqual(plan.routes.layered, 0, movie)
            XCTAssertGreaterThanOrEqual(plan.routes.direct, most, movie)
            XCTAssertTrue(plan.items.contains { if case .edge = $0.source { true } else { false } } == ["strokes", "clips"].contains(movie), movie)
            for (scale, ground) in [(1.0, true), (0.5, false)] {
                let reference = try LookBitmap(Painter.during(.coreGraphics) { try drawing.image(at: 1, scale: scale, ground: ground) })
                let now = try LookBitmap(Painter.during(.gpu) { try drawing.image(at: 1, scale: scale, ground: ground) })
                switch LookComparison.compare(reference, now, tolerance: .standard) {
                case .identical, .within: break
                case let other: XCTFail("\(movie) at \(scale): \(other)")
                }
            }
        }
    }

    /// The pixels of a movie of `text` on a 256 by 64 frame with no ground, painted on the GPU.
    func painted(_ text: String, ground: Bool = false) throws -> (gpu: LookBitmap, reference: LookBitmap, plan: FramePlan) {
        let scene = try XCTUnwrap(try loadDrawing(text: "size = [256, 64]\nend = 1\n[style]\nname = \"tooled\"\n" + text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
        let gpu = try LookBitmap(Painter.during(.gpu) { try scene.image(at: 0.5, scale: 1, ground: ground) })
        let reference = try LookBitmap(Painter.during(.coreGraphics) { try scene.image(at: 0.5, scale: 1, ground: ground) })
        return (gpu, reference, try scene.plan(at: 0.5, scale: 1, ground: ground))
    }

    func testGradients() throws {
        // Black to white across the frame's whole width: each pixel is how far across it is.
        let rect = "[[shape]]\nkind = \"rect\"\nradius = 0\nat = [128, 32]\nsize = [256, 64]\n"
        let linear = try painted(rect + "color = { from = \"#000000\", to = \"#ffffff\" }\n")
        for x in [0, 64, 128, 192, 255] {
            let p = (32 * 256 + x) * 4
            let want = (Double(x) + 0.5) / 256 * 255
            for c in 0 ..< 3 { XCTAssertEqual(Double(linear.gpu.bytes[p + c]), want, accuracy: 2, "at \(x)") }
            XCTAssertEqual(linear.gpu.bytes[p + 3], 255)
        }
        // Down the frame, the row decides and the column does not.
        let down = try painted(rect + "color = { from = \"#000000\", to = \"#ffffff\", angle = 90 }\n")
        for (y, x) in [(0, 10), (16, 200), (32, 128), (63, 40)] {
            XCTAssertEqual(Double(down.gpu.bytes[(y * 256 + x) * 4]), (Double(y) + 0.5) / 64 * 255, accuracy: 2, "at row \(y)")
        }
        // From the center out, reaching the last color on the ellipse the box holds and keeping it past there.
        let radial = try painted(rect + "color = { from = \"#ffffff\", to = \"#000000\", radial = true }\n")
        func red(_ x: Int, _ y: Int) -> Double { Double(radial.gpu.bytes[(y * 256 + x) * 4]) }
        XCTAssertEqual(red(128, 32), 255, accuracy: 4)
        XCTAssertEqual(red(64, 32), 127.5, accuracy: 3)
        // The pixel's middle is 15.5 of the 32 px up from the center.
        XCTAssertEqual(red(128, 16), 255 * (1 - 15.5 / 32), accuracy: 3)
        XCTAssertEqual(red(1, 32), 0, accuracy: 3)
        XCTAssertEqual(red(2, 2), 0, accuracy: 1)
        // A clear stop is clear, and the item's opacity is over the stops' own.
        let clear = try painted(rect + "opacity = 0.5\ncolor = { from = \"#ffffffff\", to = \"#ffffff00\" }\n")
        XCTAssertEqual(Double(clear.gpu.bytes[(32 * 256 + 2) * 4 + 3]), 127.5, accuracy: 3)
        XCTAssertEqual(Double(clear.gpu.bytes[(32 * 256 + 128) * 4 + 3]), 63.75, accuracy: 3)
        XCTAssertEqual(Double(clear.gpu.bytes[(32 * 256 + 254) * 4 + 3]), 0, accuracy: 3)
        // A gradient down a stroke is the gradient of the shape's box, where the stroke is.
        let stroke = try painted("[[shape]]\nkind = \"line\"\nfrom = [0, 32]\nto = [256, 32]\ncap = \"butt\"\nstroke_width = 20\nstroke = { from = \"#000000\", to = \"#ffffff\" }\n")
        XCTAssertEqual(Double(stroke.gpu.bytes[(32 * 256 + 192) * 4]), 192.5 / 256 * 255, accuracy: 2)
        XCTAssertEqual(stroke.gpu.bytes[(4 * 256 + 192) * 4 + 3], 0)
        for (name, pair) in [("linear", linear), ("down", down), ("radial", radial), ("clear", clear), ("stroke", stroke)] {
            switch LookComparison.compare(pair.reference, pair.gpu, tolerance: .standard) {
            case .identical, .within: break
            case let other: XCTFail("\(name): \(other)")
            }
        }
    }

    func testTheGroundIsItsOwnMarks() throws {
        // A ground from one color down to another under dots, a grid, and no ground at all.
        let grounds = [
            "dots": "[style.ground]\ncolor = \"#203040\"\nto = \"#c08040\"\npattern = \"dots\"\npitch = 16\n",
            "grid": "[style.ground]\ncolor = \"#203040\"\npattern = \"grid\"\npitch = 16\nline = \"#ffffff\"\nline_width = 2\n",
            "plain": "[style.ground]\ncolor = \"#203040\"\npattern = \"plain\"\n",
            "none": "[style.ground]\npattern = \"none\"\n",
        ]
        for (name, text) in grounds.sorted(by: { $0.key < $1.key }) {
            let pair = try painted(text, ground: true)
            XCTAssertEqual(pair.plan.items.map(\.source), [.ground], name)
            XCTAssertEqual(pair.plan.items[0].ops.count, ["dots": 2, "grid": 2, "plain": 1, "none": 0][name], name)
            switch LookComparison.compare(pair.reference, pair.gpu, tolerance: .standard) {
            case .identical, .within: break
            case let other: XCTFail("\(name): \(other)")
            }
        }
        let plain = try painted(grounds["plain"]!, ground: true)
        XCTAssertEqual(Array(plain.gpu.bytes[0 ..< 4]), [0x20, 0x30, 0x40, 0xff])
        let none = try painted(grounds["none"]!, ground: true)
        XCTAssertEqual(Array(none.gpu.bytes[0 ..< 4]), [0, 0, 0, 0])
    }

    func clipped(_ ops: [PaintOp], by masks: [CGRect], scissor: CGRect? = nil) -> FramePlan.Item {
        var item = mark(ops)
        item.clips = masks.enumerated().map { FramePlan.Mask(shape: $0.offset, path: CGPath(rect: $0.element, transform: nil), rule: .winding) }
        item.scissor = scissor
        return item
    }

    func testAMarkIsDrawnOnlyInsideEveryOneOfItsMasks() throws {
        let whole = CGRect(x: 0, y: 0, width: 16, height: 16)
        // Red inside two masks that share the square from 4 to 8, then green with no mask at the right edge, then
        // blue inside one mask a pixel and a half wide, whose second column is half covered.
        let red = clipped([fill(whole, 1, 0, 0)], by: [CGRect(x: 2, y: 2, width: 6, height: 6), CGRect(x: 4, y: 4, width: 6, height: 6)])
        let green = mark([fill(CGRect(x: 14, y: 0, width: 2, height: 16), 0, 1, 0)])
        let blue = clipped([fill(whole, 0, 0, 1)], by: [CGRect(x: 10, y: 10, width: 1.5, height: 4)])
        var record = PaintTiming.Picture()
        let picture = plan(16, [red, green, blue])
        _ = try MetalPainter.shared.paint(picture, store: PaintStore(), timing: &record)
        let at = try paint(picture)
        XCTAssertEqual(at(4, 4), [255, 0, 0, 255])
        XCTAssertEqual(at(7, 7), [255, 0, 0, 255])
        XCTAssertEqual(at(3, 3), [0, 0, 0, 0])
        XCTAssertEqual(at(8, 8), [0, 0, 0, 0])
        XCTAssertEqual(at(15, 8), [0, 255, 0, 255])
        XCTAssertEqual(at(10, 12), [0, 0, 255, 255])
        assertNear(at(11, 12), [0, 0, 128, 128], "a mask's half-covered column")
        // The first masks are gone by the time the third is counted.
        XCTAssertEqual(at(5, 5), [255, 0, 0, 255])
        XCTAssertEqual(at(12, 12), [0, 0, 0, 0])
        // Two sets of masks, painted apart, and the three marks in one draw.
        XCTAssertEqual(record.clips, 2)
        XCTAssertEqual(record.draws, 1)
    }

    func testItemsInsideTheSameMasksShareThem() throws {
        let mask = [CGRect(x: 2, y: 2, width: 12, height: 12)]
        let items = (0 ..< 4).map { clipped([fill(CGRect(x: Double($0) * 4, y: 0, width: 4, height: 16), 1, 1, 1)], by: mask) }
        var record = PaintTiming.Picture()
        let picture = plan(16, items)
        _ = try MetalPainter.shared.paint(picture, store: PaintStore(), timing: &record)
        // One set of masks and one draw of all four.
        XCTAssertEqual(record.clips, 1)
        XCTAssertEqual(record.draws, 1)
        let at = try paint(picture)
        XCTAssertEqual(at(2, 2), [255, 255, 255, 255])
        XCTAssertEqual(at(13, 13), [255, 255, 255, 255])
        XCTAssertEqual(at(1, 8), [0, 0, 0, 0])
        XCTAssertEqual(at(14, 8), [0, 0, 0, 0])
    }

    func testAClipInsideAnItemsMarksEndsWhereItSays() throws {
        let whole = CGRect(x: 0, y: 0, width: 16, height: 16)
        // Inside the item's own mask: red inside a clip the marks open, then green after it ends.
        let ops: [PaintOp] = [
            .beginClip(CGPath(rect: CGRect(x: 0, y: 0, width: 8, height: 8), transform: nil), rule: .winding),
            fill(whole, 1, 0, 0),
            .endClip,
            fill(CGRect(x: 0, y: 12, width: 16, height: 4), 0, 1, 0),
        ]
        let at = try paint(plan(16, [clipped(ops, by: [CGRect(x: 4, y: 0, width: 12, height: 16)])]))
        XCTAssertEqual(at(6, 6), [255, 0, 0, 255])
        XCTAssertEqual(at(2, 6), [0, 0, 0, 0])
        XCTAssertEqual(at(10, 6), [0, 0, 0, 0])
        XCTAssertEqual(at(6, 10), [0, 0, 0, 0])
        XCTAssertEqual(at(10, 14), [0, 255, 0, 255])
        XCTAssertEqual(at(2, 14), [0, 0, 0, 0])
    }

    func testAScissorCutsAMarkAndItsMasks() throws {
        let whole = CGRect(x: 0, y: 0, width: 16, height: 16)
        let left = CGRect(x: 0, y: 0, width: 8, height: 16)
        let at = try paint(plan(16, [
            clipped([fill(whole, 1, 0, 0)], by: [], scissor: left),
            clipped([fill(whole, 0, 0, 1)], by: [CGRect(x: 4, y: 4, width: 8, height: 8)], scissor: left),
            mark([fill(CGRect(x: 10, y: 6, width: 2, height: 2), 0, 1, 0)]),
        ]))
        XCTAssertEqual(at(2, 8), [255, 0, 0, 255])
        XCTAssertEqual(at(6, 8), [0, 0, 255, 255])
        XCTAssertEqual(at(9, 8), [0, 0, 0, 0])
        // Nothing of the mask is left where the scissor kept it from being counted, or where it was.
        XCTAssertEqual(at(10, 6), [0, 255, 0, 255])
    }

    func testAClipAlongTheEdgeOfWhatIsUnderIt() throws {
        // A dark disc inside a light disc's outline, covering its right edge: the clip's edge and the light
        // disc's are one line, where Core Graphics lets the light disc show round the dark one, since it
        // applies a clip by how much of a pixel it covers. So does the GPU painter, on any ground and on none.
        let discs = "[[shape]]\nkind = \"disc\"\nid = \"body\"\ncolor = \"#f4ead2\"\nat = [128, 32]\nsize = [56, 56]\n"
            + "[[shape]]\nkind = \"disc\"\ncolor = \"#101418\"\nat = [150, 32]\nsize = [56, 56]\nclip = \"body\"\n"
        for (name, color) in [("a dark ground", "#20242c"), ("a light ground", "#e8e4da"), ("no ground", "")] {
            let pair = try painted(color.isEmpty ? discs : "[style.ground]\ncolor = \"\(color)\"\npattern = \"plain\"\n" + discs, ground: !color.isEmpty)
            switch LookComparison.compare(pair.reference, pair.gpu, tolerance: .standard) {
            case .identical, .within: break
            case let other: XCTFail("\(name): \(other)")
            }
            // Along the shared line no pixel is far from Core Graphics' own.
            for y in 0 ..< 64 {
                for x in 129 ..< 256 {
                    let p = (y * 256 + x) * 4
                    for c in 0 ..< 4 { XCTAssertEqual(Double(pair.gpu.bytes[p + c]), Double(pair.reference.bytes[p + c]), accuracy: 24, "\(name) at \(x), \(y)") }
                }
            }
        }
    }

    func testClips() throws {
        // A split's half is a scissor, at a moment inside each example's splits, with the cards and without.
        for (example, times) in [("shots.liven", [15.0, 20.0]), ("shot-kinds.liven", [18.0, 24.0])] {
            for cards in [false, true] {
                let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/\(example)"), cards: cards)
                for t in times {
                    let scene = try XCTUnwrap(drawing as? Scene)
                    let shots = try XCTUnwrap(scene.env.shots)
                    XCTAssertEqual(shots.shots[shots.shot(at: t)].kind, .split, "\(example) at \(t)")
                    let plan = try scene.plan(at: t, scale: 1, ground: true)
                    XCTAssertTrue(plan.items.allSatisfy { $0.scissor != nil || $0.source == .ground || $0.source == .window }, "\(example) at \(t)")
                    let reference = try LookBitmap(Painter.during(.coreGraphics) { try drawing.image(at: t, scale: 1, ground: true) })
                    let now = try LookBitmap(Painter.during(.gpu) { try drawing.image(at: t, scale: 1, ground: true) })
                    switch LookComparison.compare(reference, now, tolerance: .standard) {
                    case .identical, .within: break
                    case let other: XCTFail("\(example) at \(t), cards \(cards): \(other)")
                    }
                }
            }
        }
    }

    // MARK: Layers and shadows

    func layered(_ ops: [PaintOp], opacity: Double = 1, shadow: PaintShadow? = nil) -> FramePlan.Item {
        FramePlan.Item(source: .shape(0), ops: ops, opacity: opacity, shadow: shadow, route: .layered)
    }

    func outline(_ rect: CGRect, width: Double, _ r: Double, _ g: Double, _ b: Double) -> PaintOp {
        .stroke(CGPath(rect: rect, transform: nil), StrokeStyle(width: width), ink: .color(CGColor(srgbRed: r, green: g, blue: b, alpha: 1)), box: rect.size, lineSpace: nil)
    }

    func testLayers() throws {
        // A red square under its own blue line, 8 px wide, at half opacity: where the line lies over the fill
        // it is the line alone at a half, not the line at a half over the fill at a half.
        let square = CGRect(x: 16, y: 16, width: 32, height: 32)
        let at = try paint(plan(64, [layered([fill(square, 1, 0, 0), outline(square, width: 8, 0, 0, 1)], opacity: 0.5)]))
        for (x, y) in [(18, 32), (32, 18), (45, 32), (32, 45)] {
            for (got, want) in zip(at(x, y), [0, 0, 128, 128]) { XCTAssertEqual(Double(got), Double(want), accuracy: 2, "the line over the fill at \(x), \(y)") }
        }
        for (got, want) in zip(at(32, 32), [128, 0, 0, 128]) { XCTAssertEqual(Double(got), Double(want), accuracy: 2, "the fill") }
        for (got, want) in zip(at(14, 32), [0, 0, 128, 128]) { XCTAssertEqual(Double(got), Double(want), accuracy: 2, "the line outside the fill") }
        XCTAssertEqual(at(8, 32), [0, 0, 0, 0])
        XCTAssertEqual(at(32, 56), [0, 0, 0, 0])

        // The look's movie: its fading things are flattened, and both painters
        // make one picture of it, at its own size and at others.
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Looks/painter/layers.liven"))
        let scene = try XCTUnwrap(drawing as? Scene)
        let plan = try scene.plan(at: 1, scale: 1, ground: true)
        XCTAssertGreaterThanOrEqual(plan.routes.layered, 8)
        for (scale, ground) in [(1.0, true), (0.5, false), (2.0, true)] {
            let reference = try LookBitmap(Painter.during(.coreGraphics) { try drawing.image(at: 1, scale: scale, ground: ground) })
            let now = try LookBitmap(Painter.during(.gpu) { try drawing.image(at: 1, scale: scale, ground: ground) })
            switch LookComparison.compare(reference, now, tolerance: .standard) {
            case .identical, .within: break
            case let other: XCTFail("layers at \(scale): \(other)")
            }
        }
    }

    func testALayerInsideAnItemsMarksIsSetDownAmongThem() throws {
        // A green ground mark, then a layer at a half of a red square and its blue line, then a white bar over
        // all of it.
        let square = CGRect(x: 16, y: 16, width: 32, height: 32)
        let ops: [PaintOp] = [
            fill(CGRect(x: 0, y: 0, width: 64, height: 64), 0, 1, 0),
            .beginLayer(opacity: 0.5, shadow: nil), fill(square, 1, 0, 0), outline(square, width: 8, 0, 0, 1), .endLayer,
            fill(CGRect(x: 0, y: 28, width: 64, height: 8), 1, 1, 1),
        ]
        var record = PaintTiming.Picture()
        _ = try MetalPainter.shared.paint(plan(64, [mark(ops)]), store: PaintStore(), timing: &record)
        let at = try paint(plan(64, [mark(ops)]))
        assertNear(at(4, 4), [0, 255, 0, 255], "the mark before the layer")
        for (got, want) in zip(at(32, 20), [128, 128, 0, 255]) { XCTAssertEqual(Double(got), Double(want), accuracy: 2, "the layer's fill over it") }
        for (got, want) in zip(at(18, 20), [0, 128, 128, 255]) { XCTAssertEqual(Double(got), Double(want), accuracy: 2, "the layer's line over it") }
        assertNear(at(32, 32), [255, 255, 255, 255], "the mark after the layer")
        // A layer inside a flattened item is not painted yet, and says so.
        XCTAssertThrowsError(try MetalPainter.shared.paint(plan(64, [layered(ops, opacity: 0.5)]), store: PaintStore(), timing: &record)) {
            XCTAssertTrue("\($0)".contains("a layer inside a layer"), "\($0)")
        }
    }

    func testAHardShadowIsTheMarkAgainMoved() throws {
        // A white square at a half, casting black at a half 4 px down and 2 px across.
        let square = CGRect(x: 16, y: 16, width: 32, height: 32)
        let shadow = PaintShadow(dx: 2, dy: 4, blur: 0, color: SIMD4(0, 0, 0, 0.5))
        var cast = mark([fill(square, 1, 1, 1)], opacity: 0.5)
        cast.shadow = shadow
        var at = try paint(plan(64, [cast]))
        // Below and beside the square the shadow alone, as dark as the square is solid.
        assertNear(at(32, 50), [0, 0, 0, 64], "the shadow below")
        assertNear(at(49, 32), [0, 0, 0, 64], "the shadow beside")
        XCTAssertEqual(at(32, 52), [0, 0, 0, 0])
        XCTAssertEqual(at(17, 17), [128, 128, 128, 128], "the square where no shadow is under it")
        // Inside, the square over its own shadow.
        assertNear(at(32, 32), [128, 128, 128, 160], "the square over its shadow")

        // Two marks cast one shadow: flattened, the shadow is of both together, never one's darkening the other's.
        at = try paint(plan(64, [layered([fill(square, 1, 1, 1), outline(square, width: 8, 1, 0, 0)], shadow: shadow)]))
        assertNear(at(32, 54), [0, 0, 0, 128], "the shadow of the line below")
        assertNear(at(32, 50), [255, 0, 0, 255], "the line")
        assertNear(at(53, 32), [0, 0, 0, 128], "the shadow of the line beside")
        XCTAssertEqual(at(32, 57), [0, 0, 0, 0])
        XCTAssertEqual(at(32, 8), [0, 0, 0, 0])
    }

    func testASoftShadowSpreadsAsCoreGraphicsSpreadsOne() throws {
        // A square on a light ground under a shadow of each blur: down a column through the shadow's lower
        // edge and along a row through its side, no pixel is far from Core Graphics' own. This is what
        // `MetalPainter.shadowSigma` was set by.
        for (blur, scale) in [(8.0, 1.0), (20.0, 1.0), (40.0, 1.0), (20.0, 2.0), (20.0, 0.5)] {
            let text = "size = [256, 256]\nend = 1\n[style]\nname = \"tug\"\n[style.ground]\ncolor = \"#e8e4da\"\npattern = \"plain\"\n[style.shadow]\ndy = -10\nblur = \(blur)\nalpha = 0.7\n"
                + "[[shape]]\nkind = \"rect\"\nradius = 0\ncolor = \"#2f7dd1\"\nat = [128, 110]\nsize = [100, 80]\n"
            let scene = try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
            let plan = try scene.plan(at: 0.5, scale: scale, ground: true)
            XCTAssertEqual(plan.routes.layered, 1)
            let gpu = try LookBitmap(Painter.during(.gpu) { try scene.image(at: 0.5, scale: scale, ground: true) })
            let reference = try LookBitmap(Painter.during(.coreGraphics) { try scene.image(at: 0.5, scale: scale, ground: true) })
            switch LookComparison.compare(reference, gpu, tolerance: .standard) {
            case .identical, .within: break
            case let other: XCTFail("blur \(blur) at \(scale): \(other)")
            }
            let side = Int(256 * scale)
            var worst = 0.0
            for i in 0 ..< side {
                for p in [(i * side + side / 2) * 4, (Int(120 * scale) * side + i) * 4] {
                    worst = max(worst, abs(Double(gpu.bytes[p]) - Double(reference.bytes[p])))
                }
            }
            XCTAssertLessThanOrEqual(worst, 6, "blur \(blur) at \(scale)")
        }
    }

    func testShadows() throws {
        // The looks' movie in a look with a hard shadow and in one with a soft one, at three sizes.
        for style in ["neomod", "tug"] {
            let drawing = try loadDrawing(scene: package.appendingPathComponent("Looks/painter/shadows.liven"), style: style)
            let scene = try XCTUnwrap(drawing as? Scene)
            let plan = try scene.plan(at: 1, scale: 1, ground: true)
            XCTAssertGreaterThanOrEqual(plan.routes.layered, style == "tug" ? 17 : 3, style)
            XCTAssertGreaterThanOrEqual(plan.items.filter { $0.shadow != nil }.count, 17, style)
            for scale in [1.0, 2.0, 0.5] {
                let reference = try LookBitmap(Painter.during(.coreGraphics) { try drawing.image(at: 1, scale: scale, ground: true) })
                let now = try LookBitmap(Painter.during(.gpu) { try drawing.image(at: 1, scale: scale, ground: true) })
                switch LookComparison.compare(reference, now, tolerance: .standard) {
                case .identical, .within: break
                case let other: XCTFail("shadows in \(style) at \(scale): \(other)")
                }
            }
        }
        // Neomod's own example across its length.
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/neomod.liven"))
        let scene = try XCTUnwrap(drawing as? Scene)
        for t in [0.4, 1.0, 1.6, 2.0] {
            let plan = try scene.plan(at: t, scale: 1, ground: true)
            XCTAssertTrue(plan.items.contains { $0.shadow != nil }, "\(t)")
            let reference = try LookBitmap(Painter.during(.coreGraphics) { try drawing.image(at: t, scale: 1, ground: true) })
            let now = try LookBitmap(Painter.during(.gpu) { try drawing.image(at: t, scale: 1, ground: true) })
            switch LookComparison.compare(reference, now, tolerance: .standard) {
            case .identical, .within: break
            case let other: XCTFail("neomod at \(t): \(other)")
            }
        }
    }

    // MARK: Text and cards

    func assertSame(_ drawing: Drawing, at t: Double, scale: Double = 1, _ what: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let reference = try LookBitmap(Painter.during(.coreGraphics) { try drawing.image(at: t, scale: scale, ground: true) })
        let now = try LookBitmap(Painter.during(.gpu) { try drawing.image(at: t, scale: scale, ground: true) })
        switch LookComparison.compare(reference, now, tolerance: .standard) {
        case .identical, .within: break
        case let other: XCTFail("\(what) at \(t), \(scale): \(other)", file: file, line: line)
        }
    }

    func testText() throws {
        // The looks' movie as lines of type and, in Tooled, from their outlines. The line that holds an emoji
        // carries it as a picture where it is set as a line of type, and only there.
        for (style, pictures) in [("neomod", 1), ("tooled", 0)] {
            let drawing = try loadDrawing(scene: package.appendingPathComponent("Looks/painter/text.liven"), style: style)
            let scene = try XCTUnwrap(drawing as? Scene)
            let plan = try scene.plan(at: 1, scale: 1, ground: true)
            XCTAssertEqual(plan.items.reduce(0) { $0 + $1.ops.filter { if case .image = $0 { true } else { false } }.count }, pictures, style)
            XCTAssertGreaterThanOrEqual(plan.items.count, 18, style)
            for scale in [1.0, 2.0, 0.5] { try assertSame(drawing, at: 1, scale: scale, "text in \(style)") }
            // The lines being written, early and late.
            for t in [0.3, 1.7] { try assertSame(drawing, at: t, "text in \(style)") }
        }
        let words = try loadDrawing(scene: package.appendingPathComponent("Examples/words.liven"))
        let all = try XCTUnwrap(words as? Scene)
        let still = all.schedule.stills.first?.time ?? all.until / 2
        try assertSame(words, at: still, "words")
    }

    func testCards() throws {
        // Every shot of the two examples with the cards on, at its middle: a camera's card, a footage shot's, a
        // split's beside its ground, an overlay's under its scrim and a pip's in its window are the painter's
        // own marks.
        for example in ["shots.liven", "shot-kinds.liven"] {
            let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/\(example)"), cards: true)
            let scene = try XCTUnwrap(drawing as? Scene)
            var windows = 0
            for shot in try XCTUnwrap(scene.env.shots).shots {
                let t = (shot.start + shot.end) / 2
                let plan = try scene.plan(at: t, scale: 1, ground: true)
                for item in plan.items where item.source == .ground || item.source == .window {
                    if item.source == .window { windows += 1 }
                    if shot.kind != .graphic, shot.kind != .pip || item.source == .window {
                        // A card: clipped, with its ground, its rule and at least its name and its length.
                        XCTAssertGreaterThanOrEqual(item.ops.count, 6, "\(example), \(shot.name)")
                    }
                }
                try assertSame(drawing, at: t, "\(example), \(shot.name)")
            }
            XCTAssertEqual(windows, example == "shot-kinds.liven" ? 1 : 0, example)
            try assertSame(drawing, at: 1, scale: 0.5, example)
        }
    }

    func testACellsLightIsALineUnderItsGlow() throws {
        // A cell lights as its thing tucks into it: the light is planned as its line and the line's white
        // shadow, flattened, and the two painters make one picture of it, coming up, lit and going down.
        let text = "size = [400, 300]\nclear = 9\n[style]\nname = \"tug\"\nground = { pattern = \"plain\" }\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nshadow = false\nat = [200, 150]\nsize = [160, 90]\n"
            + "tuck = { cell = [120, 105, 160, 90], at = 1, dur = 0.5, light = true }\n"
        let drawing = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml"))
        let scene = try XCTUnwrap(drawing as? Scene)
        var lit = 0
        for (t, scale) in [(0.5, 1.0), (1.45, 1.0), (1.5, 1.0), (1.5, 2.0), (1.6, 1.0), (1.7, 0.5)] {
            let plan = try scene.plan(at: t, scale: scale, ground: true)
            for light in plan.items {
                guard case .light = light.source else { continue }
                lit += 1
                guard case .layered = light.route else { return XCTFail("\(light.route)") }
                XCTAssertEqual(light.shadow?.blur, Scene.lightBlur * scale)
                XCTAssertEqual(light.shadow?.dy, 0)
                XCTAssertEqual(light.ops.count, 1)
            }
            let reference = try LookBitmap(Painter.during(.coreGraphics) { try drawing.image(at: t, scale: scale, ground: true) })
            let now = try LookBitmap(Painter.during(.gpu) { try drawing.image(at: t, scale: scale, ground: true) })
            switch LookComparison.compare(reference, now, tolerance: .standard) {
            case .identical, .within: break
            case let other: XCTFail("the light at \(t), \(scale): \(other)")
            }
        }
        XCTAssertGreaterThanOrEqual(lit, 4)
    }

    func testKinds() throws {
        // The look's movie: every other kind, at rest and in its act, at its own size and at others.
        let kinds = try loadDrawing(scene: package.appendingPathComponent("Looks/painter/kinds.liven"))
        let scene = try XCTUnwrap(kinds as? Scene)
        let plan = try scene.plan(at: 1, scale: 1, ground: true)
        // The six copies of the echo stand behind their disc, none casting a shadow.
        let echoes = plan.items.filter { if case .echo = $0.source { true } else { false } }
        XCTAssertEqual(echoes.count, 6)
        XCTAssertTrue(echoes.allSatisfy { $0.shadow == nil })
        // A picture casts its shadow from a layer, as a symbol does.
        XCTAssertGreaterThanOrEqual(plan.items.filter { item in
            guard case .layered = item.route else { return false }
            return item.ops.contains { if case .image = $0 { true } else { false } }
        }.count, 4)
        for scale in [1.0, 2.0, 0.5] { try assertSame(kinds, at: 1, scale: scale, "kinds") }
        for t in [0.2, 0.7, 1.6] { try assertSame(kinds, at: t, "kinds") }

        // The pile: in flight, piled, squeezing, snapping to its slots over the tray, numbered, and fading.
        var bindings = Bindings()
        for i in 0..<4 { bindings.cells["slots.\(i)"] = [Double(i) * 260 + 20, 470, 250, 520] }
        bindings.cells["tray"] = [0, 430, 1080, 607.5]
        let pile = try loadDrawing(scene: package.appendingPathComponent("Tests/LivenKitTests/Fixtures/vids/short-layout.toml"), styles: package.appendingPathComponent("Looks/shorts"), bindings: bindings)
        XCTAssertTrue(pile is Pile)
        for t in [0.2, 1.7, 3.3, 3.9, 4.1, 4.3, 5.0] { try assertSame(pile, at: t, "the pile") }
        try assertSame(pile, at: 5, scale: 0.5, "the pile")

        // A crop of a capture, over its own shadow: landed, and fading out.
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-crop-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        let ctx = try makeCanvas(200, 200)
        ctx.setFillColor(CGColor(srgbRed: 0.9, green: 0.4, blue: 0.1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
        ctx.setFillColor(CGColor(srgbRed: 0.1, green: 0.3, blue: 0.8, alpha: 1))
        ctx.fill(CGRect(x: 30, y: 30, width: 60, height: 40))
        let frame = try XCTUnwrap(ctx.makeImage())
        for f in 0...30 { try writePNG(frame, to: scratch.appendingPathComponent(String(format: "capture-%04d.png", f))) }
        var capture = Bindings()
        capture.source = scratch.appendingPathComponent("capture-%04d.png").path
        let text = "size = [400, 300]\nend = 2\n[style]\nname = \"tug\"\nground = { pattern = \"plain\", color = \"#808080\" }\n"
            + "[[shape]]\nkind = \"crop\"\ncrop = [20, 20, 160, 90]\nspan = [0, 0.5]\nat = [200, 150]\nsize = 220\ntilt = 4\nmove = { at = 1, dur = 0.6, fade = 0, gone = true }\n"
        let crop = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml"), bindings: capture)
        for (t, scale) in [(0.5, 1.0), (0.5, 2.0), (1.3, 1.0)] { try assertSame(crop, at: t, scale: scale, "the crop") }
    }

    func testPanels() throws {
        // A poster of two panels: each panel's things at its own time, under its own transform.
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/chirp.toml"))
        let scene = try XCTUnwrap(drawing as? Scene)
        let H = scene.env.height
        let panels = [Panel(t: scene.until * 0.3, scale: 0.5, from: H / 2, to: H / 4), Panel(t: scene.until * 0.7, scale: 0.5, from: H / 2, to: H * 3 / 4)]
        let reference = try LookBitmap(Painter.during(.coreGraphics) { try drawing.image(at: 0, panels: panels) })
        let now = try LookBitmap(Painter.during(.gpu) { try drawing.image(at: 0, panels: panels) })
        switch LookComparison.compare(reference, now, tolerance: .standard) {
        case .identical, .within: break
        case let other: XCTFail("two panels: \(other)")
        }
    }
}
