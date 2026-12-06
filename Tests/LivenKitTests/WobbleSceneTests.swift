import XCTest
@testable import LivenKit

/// Tooled's wobble in scenes: an outline true at rest and redrawn by a hand while its thing moves, held for each
/// redraw, the same on every render.
final class WobbleSceneTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A scene in `tooled` of the shapes given, or the same scene drawn by a hand that never strays.
    func scene(_ shapes: String, wobble: Double? = nil, end: Double = 2) throws -> Scene {
        let drawing = wobble.map { "[style.drawing]\nwobble = \($0)\n" } ?? ""
        let text = "size = [480, 320]\nfps = 30\nend = \(end)\n\n[style]\nname = \"\(TooledPreset.name)\"\n\(drawing)\n" + shapes
        return try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    func pixels(_ s: Scene, _ t: Double) throws -> Data {
        try XCTUnwrap(try s.image(at: t, panels: []).dataProvider?.data) as Data
    }

    /// A blob that travels from the left to the right over the first second and rests to the end.
    let flying = """
        [[shape]]
        kind = "path"
        d = "M 0 20 C 10 0 50 0 60 20 C 70 40 30 60 0 40 Z"
        box = [60, 60]
        size = [120, 120]
        color = "cobalt"
        stroke = "line"
        stroke_width = "line"
        at = [100, 160]
        move = { at = 0, dur = 1, to = [380, 160] }
        """

    func testTrueAtRestAndBentInFlight() throws {
        let hand = try scene(flying), still = try scene(flying, wobble: 0)
        XCTAssertEqual(try pixels(hand, 1.5), try pixels(still, 1.5), "at rest the outline is true")
        XCTAssertNotEqual(try pixels(hand, 0.5), try pixels(still, 0.5), "in flight it is bent")
        XCTAssertNil(still.wobble(0, at: 0.5, memo: nil), "a hand of 0 is no hand at all")
        XCTAssertEqual(try XCTUnwrap(hand.wobble(0, at: 1.5, memo: nil)).amplitude, 0)
    }

    /// The bend is held for a redraw, four frames at 30 fps, and the next redraw bends it anew.
    func testHeldForARedraw() throws {
        let s = try scene(flying)
        let a = try XCTUnwrap(s.wobble(0, at: 12.0 / 30, memo: nil))
        let b = try XCTUnwrap(s.wobble(0, at: 15.0 / 30, memo: nil))
        let c = try XCTUnwrap(s.wobble(0, at: 16.0 / 30, memo: nil))
        XCTAssertGreaterThan(a.amplitude, 0)
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a.step, c.step)
    }

    /// A slow drift strays a little; a brisk flight strays the style's whole value.
    func testTheFasterTheMoreUpToTheStylesValue() throws {
        func amplitude(_ to: Double) throws -> Double {
            let s = try scene("""
                [[shape]]
                kind = "disc"
                size = 60
                at = [60, 160]
                move = { at = 0, dur = 2, to = [\(60 + to), 160], ease = "linear" }
                """)
            return try XCTUnwrap(s.wobble(0, at: 1, memo: nil)).amplitude
        }
        let slow = try amplitude(20), brisk = try amplitude(1200)
        XCTAssertGreaterThan(slow, 0)
        XCTAssertLessThan(slow, brisk)
        XCTAssertEqual(brisk, 3, accuracy: 1e-12)
    }

    /// The shapes of a cast member's use are redrawn as one thing, each part of its rig as a thing of its own, each shape by the
    /// style's value at the scale its lines are drawn.
    func testACastMembersPartsStrayByTheirLines() throws {
        let s = try scene("""
            [[shape]]
            cast-member = "rooster"
            size = 96
            at = [60, 160]
            move = { at = 0, dur = 1, to = [420, 160], ease = "linear" }
            """)
        var checked = 0
        for (n, a) in s.actors.enumerated() where a.shape is Outlined {
            guard let (p, _) = s.framePose(a, 0.5) else { continue }
            let hand = try XCTUnwrap(s.wobble(n, at: 0.5, memo: nil))
            XCTAssertEqual(hand.amplitude, 3 * s.lineScale(a, p, 0.5).handed, accuracy: 1e-9, a.name)
            checked += 1
        }
        XCTAssertGreaterThan(checked, 3)
        XCTAssertEqual(Set(s.actors.indices.compactMap { s.wobbleThing[$0] }).count, 11, "each of the rooster's eleven parts, every shape of the use in one")
    }

    func testATurnAndAGrowthAreMotion() throws {
        let spin = try scene("""
            [[shape]]
            kind = "rect"
            size = [120, 60]
            at = [240, 160]
            move = { at = 0, dur = 1, tilt = 360 }
            """)
        XCTAssertGreaterThan(try XCTUnwrap(spin.wobble(0, at: 0.5, memo: nil)).amplitude, 0)
        let grow = try scene("""
            [[shape]]
            kind = "rect"
            size = [120, 60]
            at = [240, 160]
            appear = { at = 0, dur = 1, scale = 0.2 }
            """)
        XCTAssertGreaterThan(try XCTUnwrap(grow.wobble(0, at: 0.6, memo: nil)).amplitude, 0)
    }

    func testTheSameOnEveryRender() throws {
        XCTAssertEqual(try pixels(try scene(flying), 0.5), try pixels(try scene(flying), 0.5))
        let s = try scene(flying)
        XCTAssertEqual(try pixels(s, 0.5), try pixels(s, 0.5))
    }

    /// The frame at `t` as RGBA bytes in sRGB, its first row the top, and how many pixels a scene pixel is across.
    func rgba(_ s: Scene, _ t: Double) throws -> (data: [UInt8], w: Int, h: Int, scale: Int) {
        let image = try s.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return (data, w, h, w / 480)
    }

    /// The scene's points, at pixel centers, whose color is exactly `rgb`.
    func points(_ s: Scene, _ t: Double, _ rgb: (UInt8, UInt8, UInt8)) throws -> Set<Int> {
        let f = try rgba(s, t)
        var out: Set<Int> = []
        for i in stride(from: 0, to: f.data.count, by: 4) where f.data[i] == rgb.0 && f.data[i + 1] == rgb.1 && f.data[i + 2] == rgb.2 {
            out.insert(i / 4)
        }
        return out
    }

    /// One shape of `kind` in a group that crosses the frame over the first second and rests to the end.
    func inMovingGroup(_ shape: String) -> String {
        """
        [group.g]
        at = [0, 0]
        move = { at = 0, dur = 1, to = [200, 0] }

        [[shape]]
        in = "g"
        \(shape)
        """
    }

    func testEveryOutlinedKindIsTrueAtRestAndBentInFlight() throws {
        let kinds = [
            "kind = \"rect\"\nat = [140, 160]\nsize = [140, 90]\ncolor = \"cobalt\"\nstroke = \"line\"\nstroke_width = \"line\"",
            "kind = \"disc\"\nat = [140, 160]\nsize = [140, 90]\ncolor = \"barn\"",
            "kind = \"line\"\nfrom = [60, 120]\nto = [220, 200]\nstroke = \"line\"\nstroke_width = 6",
            "kind = \"arc\"\nat = [140, 160]\nsize = [160, 160]\nangles = [0, 270]\nstroke = \"line\"\nstroke_width = 6",
            "kind = \"polygon\"\nat = [140, 160]\nsize = [160, 160]\nsides = 6\ncolor = \"leaf\"",
            "kind = \"star\"\nat = [140, 160]\nsize = [160, 160]\npoints = 5\ncolor = \"sun\"",
            "kind = \"disc\"\nid = \"d\"\nat = [140, 160]\nsize = [160, 160]\nhide = true\n\n[[shape]]\nin = \"g\"\nkind = \"star\"\nid = \"s\"\npoints = 5\nat = [140, 160]\nsize = [120, 120]\nhide = true\n\n[[shape]]\nkind = \"path\"\nop = \"subtract\"\nof = [\"d\", \"s\"]\ncolor = \"barn\"",
        ]
        for kind in kinds {
            let body = inMovingGroup(kind)
            let hand = try scene(body), still = try scene(body, wobble: 0)
            XCTAssertEqual(try pixels(hand, 1.5), try pixels(still, 1.5), "at rest: \(kind)")
            XCTAssertNotEqual(try pixels(hand, 0.5), try pixels(still, 0.5), "in flight: \(kind)")
        }
    }

    /// A text is drawn from its outline in a look a hand may redraw, so it is compared with itself at rest: its
    /// outline is the one written, and two frames of it at rest in two redraws are the same.
    func testTextIsTrueAtRestAndBentInFlight() throws {
        for extra in ["", "draw = { at = 0, dur = 0.2, pen = \"hand\" }"] {
            let body = inMovingGroup("kind = \"text\"\ntext = \"Hand\"\nat = [140, 160]\nsize = 80\ncolor = \"cobalt\"\n\(extra)")
            let hand = try scene(body), still = try scene(body, wobble: 0)
            let n = try XCTUnwrap(hand.actors.firstIndex { $0.kind == "text" })
            let bent = try XCTUnwrap(hand.frameOutline(n, 1.5, wobbled: true)?.path)
            let true_ = try XCTUnwrap(hand.frameOutline(n, 1.5)?.path)
            XCTAssertEqual(bent, true_, "at rest \(extra)")
            XCTAssertNotEqual(Wobble.step(at: 1.5, fps: 30), Wobble.step(at: 1.7, fps: 30))
            XCTAssertEqual(try pixels(hand, 1.5), try pixels(hand, 1.7), "two rests in two redraws \(extra)")
            XCTAssertNotEqual(try pixels(hand, 0.5), try pixels(still, 0.5), "in flight \(extra)")
        }
    }

    /// The light edge is the body's own bent outline, placed in the frame.
    func testTheEdgeBendsWithTheBody() throws {
        let s = try scene(inMovingGroup("kind = \"disc\"\nat = [140, 160]\nsize = [140, 90]\ncolor = \"barn\"\nedge = true"))
        let n = try XCTUnwrap(s.actors.firstIndex { $0.kind == "disc" })
        let t = 0.5
        let hand = try XCTUnwrap(s.wobble(n, at: t, memo: nil))
        XCTAssertGreaterThan(hand.amplitude, 0)
        let (p, _) = try XCTUnwrap(s.framePose(s.actors[n], t))
        let local = try XCTUnwrap(s.actors[n].shape as? Outlined).outline(w: p.w, h: p.h, geometry: s.lineScale(s.actors[n], p, t).geometry)
        var place = p.isPlain ? CGAffineTransform(translationX: p.x, y: p.y).rotated(by: p.tilt * .pi / 180) : p.frameMatrix(group: false)
        let expected = try XCTUnwrap(hand.displace(local).copy(using: &place))
        let edge = try XCTUnwrap(s.frameOutline(n, t, wobbled: true)?.path)
        XCTAssertEqual(edge, expected)
        XCTAssertNotEqual(edge, try XCTUnwrap(s.frameOutline(n, t)?.path))
    }

    /// The core is run down the stroke it is given, so it bends with the line.
    func testTheCoreBendsWithTheLine() throws {
        let body = inMovingGroup("kind = \"path\"\nd = \"M 0 30 C 40 0 120 60 160 30\"\nbox = [160, 60]\nat = [140, 160]\nsize = [160, 60]\nfill = false\nstroke = \"#000000\"\nstroke_width = 20\ncore = \"#00ff00\"\ncore_width = 10")
        let hand = try scene(body), still = try scene(body, wobble: 0)
        let bent = try points(hand, 0.5, (0, 255, 0)), straight = try points(still, 0.5, (0, 255, 0))
        XCTAssertGreaterThan(bent.count, 50)
        XCTAssertNotEqual(bent, straight)
    }

    /// A shape clipped to a moving disc is drawn inside the disc as the hand bends it.
    func testAClipBendsWithItsShape() throws {
        let s = try scene("""
            [group.g]
            at = [0, 0]
            move = { at = 0, dur = 1, to = [200, 0] }

            [[shape]]
            in = "g"
            kind = "disc"
            id = "d"
            at = [140, 160]
            size = [160, 160]
            hide = true

            [[shape]]
            kind = "rect"
            at = [240, 160]
            size = [480, 320]
            radius = 0
            color = "#ff0000"
            clip = "d"
            """)
        let d = try XCTUnwrap(s.actors.firstIndex { $0.kind == "disc" })
        let t = 0.5
        let bent = try XCTUnwrap(s.frameOutline(d, t, wobbled: true)?.path)
        XCTAssertNotEqual(bent, try XCTUnwrap(s.frameOutline(d, t)?.path))
        let f = try rgba(s, t)
        let near = bent.copy(strokingWithWidth: 3, lineCap: .round, lineJoin: .round, miterLimit: 10)
        var red = 0, outside = 0
        for y in 0..<f.h {
            for x in 0..<f.w {
                let i = (y * f.w + x) * 4
                guard f.data[i] > 200, f.data[i + 1] < 40, f.data[i + 2] < 40 else { continue }
                red += 1
                let point = CGPoint(x: (Double(x) + 0.5) / Double(f.scale), y: (Double(y) + 0.5) / Double(f.scale))
                if !bent.contains(point) && !near.contains(point) { outside += 1 }
            }
        }
        XCTAssertGreaterThan(red, 1000)
        XCTAssertEqual(outside, 0)
    }

    /// A text a hand may redraw is painted from its outline even standing still, and one with no hand is not.
    func testATextAHandMayRedrawIsPaintedFromItsOutline() throws {
        let s = try scene("[[shape]]\nkind = \"text\"\ntext = \"Hand\"\nat = [240, 160]\nsize = 60\ncolor = \"cobalt\"\n")
        let word = try XCTUnwrap(s.actors[0].shape as? Word)
        var f = ShapeFrame(w: 200, h: 60, alpha: 1, morph: 0, sinceLand: 0, t: 0, land: 0, gone: .infinity, restW: 200, typed: nil)
        XCTAssertFalse(word.outlined(f, word.painted(f)))
        f.wobble = Wobble(amplitude: 0, seed: 0, step: 0)
        XCTAssertTrue(word.outlined(f, word.painted(f)))
    }

    // MARK: kept true

    /// Every sampled frame of `body` equals the frame of the same scene drawn by a hand that never strays.
    func assertTrueThroughout(_ body: String, _ message: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let hand = try scene(body), still = try scene(body, wobble: 0)
        for t in [0.1, 0.3, 0.5, 0.7, 0.9, 1.5] {
            XCTAssertEqual(try pixels(hand, t), try pixels(still, t), "\(message) at \(t)", file: file, line: line)
        }
    }

    func testAShapeThatSaysWobbleFalseFliesTrue() throws {
        try assertTrueThroughout(flying + "\nwobble = false", "a flying path kept true")
        XCTAssertNotEqual(try pixels(try scene(flying), 0.5), try pixels(try scene(flying, wobble: 0), 0.5), "without the key it bends")
    }

    func testAGroupOrACastMemberUseThatSaysWobbleFalseKeepsAllInItTrue() throws {
        try assertTrueThroughout("""
            [group.g]
            at = [0, 0]
            wobble = false
            move = { at = 0, dur = 1, to = [200, 0] }

            [[shape]]
            in = "g"
            kind = "rect"
            at = [120, 120]
            size = [80, 60]
            stroke = "line"

            [[shape]]
            in = "g"
            kind = "disc"
            at = [120, 220]
            size = 60
            stroke = "line"
            """, "a group kept true")
        try assertTrueThroughout("""
            [[shape]]
            cast-member = "rooster"
            wobble = false
            at = [60, 160]
            move = { at = 0, dur = 1, to = [420, 160], ease = "linear" }
            """, "a cast member's use kept true")
    }

    /// A part kept true in a moving thing is drawn true while the part beside it bends.
    func testOnePartKeptTrueWhileItsSiblingBends() throws {
        let s = try scene("""
            [group.g]
            at = [0, 0]
            move = { at = 0, dur = 1, to = [200, 0] }

            [[shape]]
            in = "g"
            kind = "rect"
            at = [120, 120]
            size = [80, 60]
            stroke = "line"
            wobble = false

            [[shape]]
            in = "g"
            kind = "rect"
            at = [120, 220]
            size = [80, 60]
            stroke = "line"
            """)
        let t = 0.5
        XCTAssertNil(s.wobble(0, at: t, memo: nil))
        XCTAssertEqual(try XCTUnwrap(s.frameOutline(0, t, wobbled: true)?.path), try XCTUnwrap(s.frameOutline(0, t)?.path), "the part kept true")
        XCTAssertGreaterThan(try XCTUnwrap(s.wobble(1, at: t, memo: nil)).amplitude, 0)
        XCTAssertNotEqual(try XCTUnwrap(s.frameOutline(1, t, wobbled: true)?.path), try XCTUnwrap(s.frameOutline(1, t)?.path), "its sibling bent")
    }

    func testWobbleIsTrueOrFalse() throws {
        let text = "size = [480, 320]\nfps = 30\nend = 2\n\n[style]\nname = \"\(TooledPreset.name)\"\n\n" + flying + "\nwobble = 3"
        XCTAssertThrowsError(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml"))) { error in
            XCTAssertTrue("\(error)".contains("wobble") && "\(error)".contains("must be true or false"), "\(error)")
        }
    }

    /// A thing a simulation moves is redrawn as it falls, and the same on every render.
    func testAFallingBodyWobbles() throws {
        let s = try scene("""
            [physics]
            gravity = [0, 600]

            [[shape]]
            kind = "disc"
            size = 40
            color = "barn"
            at = [240, 40]
            physics = { mass = 1 }
            """)
        XCTAssertGreaterThan(try XCTUnwrap(s.wobble(0, at: 0.6, memo: nil)).amplitude, 0)
        XCTAssertEqual(try pixels(s, 0.6), try pixels(s, 0.6))
    }
}
