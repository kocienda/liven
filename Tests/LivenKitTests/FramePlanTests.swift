import CoreGraphics
import Foundation
@testable import LivenKit
import LivenEngine
import Metal
import XCTest

final class FramePlanTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func scene(_ example: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/\(example)")) as? Scene)
    }

    /// The moments a movie is planned at: its named stills, and its start, middle and end.
    func moments(_ scene: Scene) -> [Double] {
        (scene.schedule.stills.map(\.time) + [0, scene.until / 2, scene.until]).sorted()
    }

    /// The shapes a frame draws at `t`, in the file's order, by the engine's rules: not hidden, in the shot, posed, not
    /// dark, and with something typed.
    func painted(_ scene: Scene, at t: Double) -> [Int] {
        scene.actors.indices.filter { n in
            let a = scene.actors[n]
            if scene.hidden(a) { return false }
            if let k = scene.shotOf.isEmpty ? nil : scene.shotOf[n], let shots = scene.env.shots, k != shots.shot(at: t) { return false }
            guard let (posed, _) = a.parent == nil ? scene.pose(a, t) : scene.framePose(a, t), scene.framedShape(a, posed) != nil else { return false }
            if a.blink != nil || a.parent != nil, scene.dark(a, t) { return false }
            return scene.typed(a, t) != 0
        }
    }

    func testAPlansShapesAreTheShapesPaintDrawsInItsOrder() throws {
        for example in ["hello.toml", "chirp.toml", "neomod.liven", "shots.liven", "beads.liven"] {
            let scene = try scene(example)
            var some = false
            for t in moments(scene) {
                let plan = try scene.plan(at: t, scale: 1, ground: true)
                let shapes = plan.items.compactMap { item -> Int? in
                    if case let .shape(n) = item.source { n } else { nil }
                }
                XCTAssertEqual(shapes, painted(scene, at: t), "\(example) at \(t)")
                some = some || !shapes.isEmpty
            }
            XCTAssertTrue(some, "\(example) plans no shape at any moment")
        }
    }

    func testAPlanIsOnThePicturesPixelsWithTheGroundFirstAndEveryShapesMarks() throws {
        for example in ["hello.toml", "chirp.toml", "neomod.liven"] {
            let scene = try scene(example)
            let plan = try scene.plan(at: scene.until / 2, scale: 1, ground: true)
            XCTAssertEqual(plan.pixels.width, Int(scene.env.width))
            XCTAssertEqual(plan.pixels.height, Int(scene.env.height))
            XCTAssertEqual(plan.routes.direct + plan.routes.layered, plan.items.count)
            XCTAssertEqual(plan.items.first?.source, .ground)
            // A shape that is in the frame at all says what it paints.
            for item in plan.items where item.opacity > 0 {
                if case .shape = item.source { XCTAssertFalse(item.ops.isEmpty, "\(example): \(item.source)") }
            }
        }
    }

    func testAScaledPlanIsOnTheScaledPixels() throws {
        let scene = try scene("hello.toml")
        let plan = try scene.plan(at: scene.until / 2, scale: 0.5, ground: false)
        XCTAssertEqual(plan.pixels.width, Int((scene.env.width * 0.5).rounded()))
        XCTAssertEqual(plan.pixels.height, Int((scene.env.height * 0.5).rounded()))
        // With no ground asked for and no shots, nothing stands in the ground's place.
        XCTAssertFalse(plan.items.contains { $0.source == .ground })
    }

    /// A movie of one shape, and the route its shape's item takes at `t`.
    func route(_ shape: String, style: String = TooledPreset.name, head: String = "", at t: Double = 0.5) throws -> String {
        let text = "size = [400, 300]\nend = 1\n[style]\nname = \"\(style)\"\n" + head + "[[shape]]\n" + shape
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
        let plan = try scene.plan(at: t, scale: 1, ground: false)
        let item = try XCTUnwrap(plan.items.last { if case .shape = $0.source { true } else { false } })
        switch item.route {
        case .direct: return "direct"
        case .layered: return "layered"
        case .glow: return "glow"
        }
    }

    func testAShapeIsPaintedDirectlyOnlyWhereALayerWouldChangeNothing() throws {
        let rect = "kind = \"rect\"\nat = [200, 150]\nsize = [100, 60]\n"
        let stroked = rect + "stroke = \"line\"\n"
        XCTAssertEqual(try route(rect), "direct")
        XCTAssertEqual(try route(rect + "opacity = 0.5\n"), "direct")
        XCTAssertEqual(try route(stroked), "direct")
        // Two marks that fade are flattened first.
        XCTAssertEqual(try route(stroked + "opacity = 0.5\n"), "layered")
        XCTAssertEqual(try route(rect + "color = { from = \"sun\", to = \"barn\" }\n"), "direct")
        // A look that casts a hard shadow: one mark casts it as itself, two are flattened to cast one. A shape
        // may say it casts none, and a soft shadow is always of a flattened thing.
        XCTAssertEqual(try route(rect, style: "neomod"), "direct")
        XCTAssertEqual(try route(stroked, style: "neomod"), "layered")
        XCTAssertEqual(try route(rect + "shadow = false\n", style: "neomod"), "direct")
        XCTAssertEqual(try route(stroked + "shadow = false\n", style: "neomod"), "direct")
        XCTAssertEqual(try route(rect, style: "tug"), "layered")
        XCTAssertEqual(try route(rect + "shadow = false\n", style: "tug"), "direct")
        // A clip is carried with the item, not a reason to draw it elsewhere.
        XCTAssertEqual(try route(rect + "clip = \"mask\"\n", head: "[[shape]]\nkind = \"disc\"\nid = \"mask\"\nat = [200, 150]\nsize = [80, 80]\nhide = true\n"), "direct")
        XCTAssertEqual(try route(rect + "in = \"box\"\n", head: "[[shape]]\nkind = \"disc\"\nid = \"mask\"\nat = [200, 150]\nsize = [80, 80]\nhide = true\n[group.box]\nat = [0, 0]\nclip = \"mask\"\n"), "direct")
        // A picture is one mark, and under a style's shadow it is flattened for the shadow to follow its alpha.
        let symbol = "kind = \"symbol\"\nname = \"star.fill\"\nat = [200, 150]\nsize = [100, 60]\n"
        XCTAssertEqual(try route(symbol), "direct")
        XCTAssertEqual(try route(symbol, style: "neomod"), "layered")
        // A line of type is its letters' outlines.
        XCTAssertEqual(try route("kind = \"text\"\ntext = \"hi\"\nat = [200, 150]\nsize = [100, 60]\n"), "direct")
    }

    func testRoutes() throws {
        let square = CGPath(rect: CGRect(x: 0, y: 0, width: 10, height: 10), transform: nil)
        let red = Fill.color(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
        let fill = PaintOp.fill(square, rule: .winding, ink: red, box: CGSize(width: 10, height: 10))
        let stroke = PaintOp.stroke(square, StrokeStyle(width: 2), ink: red, box: CGSize(width: 10, height: 10), lineSpace: nil)
        let hard = PaintShadow(dx: 0, dy: 6, blur: 0, color: SIMD4(0, 0, 0, 0.3))
        let soft = PaintShadow(dx: 0, dy: 10, blur: 30, color: SIMD4(0, 0, 0, 0.5))
        let clear = PaintShadow(dx: 0, dy: 6, blur: 12, color: SIMD4(0, 0, 0, 0))
        // One mark, at any opacity, with no shadow or a hard one.
        for op in [fill, stroke] {
            XCTAssertEqual(FramePlan.way([op], opacity: 1, shadow: nil), .direct)
            XCTAssertEqual(FramePlan.way([op], opacity: 0.4, shadow: nil), .direct)
            XCTAssertEqual(FramePlan.way([op], opacity: 0.4, shadow: hard), .direct)
        }
        // Several marks at an opacity of 1 with no shadow, and none at all.
        XCTAssertEqual(FramePlan.way([fill, stroke], opacity: 1, shadow: nil), .direct)
        XCTAssertEqual(FramePlan.way([], opacity: 0.5, shadow: hard), .direct)
        // Several marks below 1, whatever the shadow.
        XCTAssertEqual(FramePlan.way([fill, stroke], opacity: 0.5, shadow: nil), .layered)
        XCTAssertEqual(FramePlan.way([fill, stroke], opacity: 0.5, shadow: hard), .layered)
        // A soft shadow, whatever the marks.
        XCTAssertEqual(FramePlan.way([fill], opacity: 1, shadow: soft), .layered)
        XCTAssertEqual(FramePlan.way([fill, stroke], opacity: 1, shadow: soft), .layered)
        // Several marks under a hard shadow.
        XCTAssertEqual(FramePlan.way([fill, stroke], opacity: 1, shadow: hard), .layered)
        // A shadow of no color is no shadow.
        XCTAssertEqual(FramePlan.way([fill, stroke], opacity: 1, shadow: clear), .direct)
        // A gradient's shadow follows the gradient's alpha, so it is of the flattened mark.
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let colors = try XCTUnwrap(CGGradient(colorsSpace: space, colors: [CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 0)] as CFArray, locations: [0, 1]))
        let fading = PaintOp.fill(square, rule: .winding, ink: .gradient(Gradient(stops: [Gradient.Stop(at: 0, color: "#ff0000"), Gradient.Stop(at: 1, color: "#ff000000")], angle: 0), colors), box: CGSize(width: 10, height: 10))
        XCTAssertEqual(FramePlan.way([fading], opacity: 1, shadow: nil), .direct)
        XCTAssertEqual(FramePlan.way([fading], opacity: 1, shadow: hard), .layered)
        // A layer inside the marks is set down among them; the marks about it go by the rows above.
        let inner: [PaintOp] = [fill, .beginLayer(opacity: 0.5, shadow: soft), fill, stroke, .endLayer]
        XCTAssertEqual(FramePlan.way(inner, opacity: 1, shadow: nil), .direct)
        // Flattened, it would be a layer inside a layer, which no kind asks for and the painter refuses.
        XCTAssertEqual(FramePlan.way(inner, opacity: 0.5, shadow: nil), .layered)
        XCTAssertEqual(FramePlan.way(inner, opacity: 1, shadow: hard), .layered)
        // A picture alone is itself at any alpha, and its shadow follows its alpha.
        let picture = try XCTUnwrap(CGContext(data: nil, width: 2, height: 2, bitsPerComponent: 8, bytesPerRow: 8, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage())
        let mark = PaintOp.image(picture, in: CGRect(x: 0, y: 0, width: 2, height: 2), tint: nil, opacity: 1)
        XCTAssertEqual(FramePlan.way([mark], opacity: 0.5, shadow: nil), .direct)
        XCTAssertEqual(FramePlan.way([mark], opacity: 1, shadow: hard), .layered)
    }

    func testAShapesShadowIsTheStylesInThePicturesPixels() throws {
        func shadow(_ style: String, scale: Double, ground: Bool = true, shape: String = "") throws -> PaintShadow? {
            let text = "size = [400, 300]\nend = 1\n[style]\nname = \"\(style)\"\n[[shape]]\nkind = \"rect\"\nat = [200, 150]\nsize = [100, 60]\n" + shape
            let scene = try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
            let plan = try scene.plan(at: 0.5, scale: scale, ground: ground)
            return try XCTUnwrap(plan.items.last { if case .shape = $0.source { true } else { false } }).shadow
        }
        // Neomod's falls 6 px below, which is down the picture, with no blur; at twice the size, twice as far.
        let hard = try XCTUnwrap(try shadow("neomod", scale: 1))
        XCTAssertEqual(hard.dx, 0)
        XCTAssertEqual(hard.dy, 6)
        XCTAssertEqual(hard.blur, 0)
        XCTAssertEqual(hard.color, SIMD4(0, 0, 0, 0.28))
        XCTAssertEqual(try shadow("neomod", scale: 2)?.dy, 12)
        let soft = try XCTUnwrap(try shadow("tug", scale: 0.5))
        XCTAssertEqual(soft.dy, 5)
        XCTAssertEqual(soft.blur, 15)
        // None where the look casts none, and none for a shape that says so.
        XCTAssertNil(try shadow(TooledPreset.name, scale: 1))
        XCTAssertNil(try shadow("neomod", scale: 1, shape: "shadow = false\n"))
    }

    func testALightEdgeIsOneStrokeMovedByTheStylesOffset() throws {
        let text = "size = [400, 300]\nend = 1\n[style]\nname = \"\(TooledPreset.name)\"\n[[shape]]\nkind = \"rect\"\nedge = true\nat = [200, 150]\nsize = [100, 60]\n"
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
        let plan = try scene.plan(at: 0.5, scale: 1, ground: false)
        XCTAssertEqual(plan.items.map(\.source), [.edge(0), .shape(0)])
        let edge = plan.items[0]
        guard case .direct = edge.route, edge.ops.count == 1, case let .stroke(path, style, _, _, _) = edge.ops[0] else { return XCTFail("\(edge)") }
        // The outline as it stands in the frame, and the shift beside it.
        XCTAssertEqual(path.boundingBoxOfPath, CGRect(x: 150, y: 120, width: 100, height: 60))
        let offset = scene.env.style.drawing.edgeOffset
        XCTAssertEqual(edge.place, Transform3(CGAffineTransform(translationX: offset[0], y: offset[1])))
        XCTAssertEqual(style.width, scene.env.style.drawing.edge)
        XCTAssertNotEqual(edge.place, .identity)
    }

    func testClips() throws {
        // A shape with a clip and a trace of its own, in a group with a clip, in a group with a trace.
        let head = "size = [400, 300]\nend = 2\n[style]\nname = \"\(TooledPreset.name)\"\n"
        let hidden = { (id: String, more: String) in "[[shape]]\nkind = \"disc\"\nid = \"\(id)\"\nat = [200, 150]\nsize = [80, 80]\nhide = true\n\(more)" }
        let line = { (id: String, more: String) in "[[shape]]\nkind = \"path\"\nid = \"\(id)\"\nd = \"M 0 50 L 200 50\"\nstroke_width = 10\ncap = \"butt\"\nat = [200, 150]\nsize = [200, 100]\nhide = true\n\(more)" }
        let text = head
            + hidden("own", "") + hidden("inner", "") + line("pen", "") + line("outer", "draw = { at = 0, dur = 2, ease = \"linear\" }\n")
            + "[group.far]\nat = [0, 0]\ntrace = \"outer\"\ntrace_width = 40\n[group.near]\nin = \"far\"\nat = [0, 0]\nclip = \"inner\"\n"
            + "[[shape]]\nkind = \"rect\"\nin = \"near\"\nat = [200, 150]\nsize = [100, 60]\nclip = \"own\"\ntrace = \"pen\"\ntrace_width = 30\n"
            + "[[shape]]\nkind = \"rect\"\nin = \"near\"\nat = [220, 150]\nsize = [100, 60]\nclip = \"own\"\ntrace = \"pen\"\ntrace_width = 30\n"
            + "[[shape]]\nkind = \"rect\"\nin = \"near\"\nat = [220, 150]\nsize = [100, 60]\n"
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
        let plan = try scene.plan(at: 1, scale: 1, ground: false)
        XCTAssertEqual(plan.items.map(\.source), [.shape(4), .shape(5), .shape(6)])
        // The outlines, its own and then the group's, then the lines, its own and then the far group's.
        let first = plan.items[0]
        XCTAssertEqual(first.clips.map(\.shape), [0, 1, 2, 3])
        XCTAssertEqual(first.clips.map(\.width), [nil, nil, 30, 40])
        XCTAssertEqual(first.clipMoment, 1)
        XCTAssertEqual(first.clips[0].box, CGRect(x: 160, y: 110, width: 80, height: 80))
        // A whole line 200 long stroked 30 wide, and half of one stroked 40 wide.
        XCTAssertEqual(first.clips[2].box, CGRect(x: 100, y: 135, width: 200, height: 30))
        let half = first.clips[3].box
        XCTAssertEqual(half.minX, 100, accuracy: 0.01)
        XCTAssertEqual(half.width, 100, accuracy: 0.5)
        XCTAssertEqual(half.height, 40, accuracy: 0.01)
        // Its neighbor is inside the same masks, and the group's other shape inside fewer.
        XCTAssertTrue(FramePlan.sameClips(first, plan.items[1]))
        XCTAssertEqual(plan.items[2].clips.map(\.shape), [1, 3])
        XCTAssertFalse(FramePlan.sameClips(first, plan.items[2]))
        // Before any of the far group's line is drawn there is nothing to be under, so nothing is in the plan.
        XCTAssertEqual(try scene.plan(at: 0, scale: 1, ground: false).items.count, 0)
        // A mask that is not in the frame leaves its shape out too.
        let gone = head + "[group.away]\nat = [0, 0]\nappear = { at = 1.5, dur = 0.1 }\n" + "[[shape]]\nkind = \"disc\"\nid = \"late\"\nin = \"away\"\nat = [200, 150]\nsize = [80, 80]\n"
            + "[[shape]]\nkind = \"rect\"\nat = [200, 150]\nsize = [100, 60]\nclip = \"late\"\n"
        let later = try XCTUnwrap(try loadDrawing(text: gone, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
        let masked = { (t: Double) in try later.plan(at: t, scale: 1, ground: false).items.map(\.source) }
        if later.frameOutline(0, 1, wobbled: true) == nil { XCTAssertEqual(try masked(1), []) }
        XCTAssertEqual(try masked(1.9), [.shape(0), .shape(1)])
    }

    func testKeep() throws {
        // One thing that rests, one that flies in, and one drawn inside the one that flies.
        let text = "size = [400, 300]\nend = 2\n[style]\nname = \"\(TooledPreset.name)\"\n"
            + "[[shape]]\nkind = \"rect\"\nat = [100, 150]\nsize = [60, 60]\n"
            + "[[shape]]\nkind = \"disc\"\nid = \"flier\"\nat = [300, 150]\nsize = [80, 80]\nfly = { land = 1, from = [0, -200], flight = 0.5 }\n"
            + "[[shape]]\nkind = \"rect\"\nat = [300, 150]\nsize = [100, 40]\nclip = \"flier\"\n"
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
        let keeps = { (t: Double) -> [Int: Bool] in
            var out: [Int: Bool] = [:]
            for item in try scene.plan(at: t, scale: 1, ground: false).items {
                if case let .shape(n) = item.source { out[n] = item.keep != nil }
            }
            return out
        }
        for t in [0.0, 0.75, 1.5, 2] { XCTAssertEqual(try keeps(t)[0], true, "the resting shape at \(t)") }
        // In flight the flier is in the plan and not kept, nor is what is drawn inside it.
        let flying = try keeps(0.75)
        XCTAssertEqual(flying[1], false)
        XCTAssertEqual(flying[2], false)
        let landed = try keeps(1.5)
        XCTAssertEqual(landed[1], true)
        XCTAssertEqual(landed[2], true)
        // A plan told what the store holds plans a kept shape as stored, with none of its marks.
        _ = try scene.image(at: 1.5, scale: 1, ground: false)
        let stored = try scene.plan(at: 1.6, scale: 1, ground: false, store: scene.paintStore).items
        XCTAssertEqual(stored.map(\.stored), [true, true, true])
        XCTAssertTrue(stored.allSatisfy { $0.ops.isEmpty })
        XCTAssertEqual(try scene.plan(at: 0.75, scale: 1, ground: false, store: scene.paintStore).items.map(\.stored), [true, false, false])
    }

    /// A movie of things at the frame's middle, the first of which a `frame.z` puts in front for the first second.
    func ordered(_ shapes: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: "size = [400, 400]\nfps = 30\nend = 2\n" + shapes, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    func disc(_ id: String, _ color: String, _ more: String = "") -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"\(id)\"\ncolor = \"\(color)\"\nsize = 100\nat = [200, 200]\nshadow = false\n\(more)\n"
    }

    func sources(_ scene: Scene, at t: Double) throws -> [FramePlan.Source] {
        try scene.plan(at: t, scale: 1, ground: false).items.map(\.source)
    }

    /// A frame a `frame.z` reorders is planned in that order, and so painted: the
    /// thing in front is the one seen, cold and from what is kept.
    func testAPlanFollowsTheFramesOrder() throws {
        let scene = try ordered(disc("red", "#ff0000", "frame = { z = \"= if t < 1 then 1 else -1\" }") + disc("blue", "#0000ff"))
        XCTAssertEqual(scene.drawOrder(at: 0.5), [1, 0])
        XCTAssertEqual(try sources(scene, at: 0.5), [.shape(1), .shape(0)])
        XCTAssertEqual(try sources(scene, at: 1.5), [.shape(0), .shape(1)])
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        func middle(_ t: Double) throws -> [UInt8] {
            let picture = try LookBitmap(try scene.image(at: t, scale: 1, ground: true))
            let i = (200 * picture.width + 200) * 4
            return Array(picture.bytes[i ..< i + 3])
        }
        // Late first, so the early frame is painted from what the late one kept.
        XCTAssertEqual(try middle(1.5), [0, 0, 255])
        XCTAssertEqual(try middle(0.5), [255, 0, 0])
        XCTAssertEqual(try middle(1.5), [0, 0, 255])
    }

    /// A group's light edges and its echo are planned before its first shape in the frame's order, which a
    /// `frame.z` changes.
    func testEdgesAndEchoesStartAtTheFirstShapePlanned() throws {
        let group = "\n[group.pair]\nat = [0, 0]\n"
        let edged = try ordered(group + disc("a", "#ff0000", "in = \"pair\"\nedge = true")
                                + disc("b", "#0000ff", "in = \"pair\"\nedge = true\nframe = { z = \"= if t < 1 then 0 else -1\" }"))
        XCTAssertEqual(try sources(edged, at: 0.5), [.edge(0), .edge(1), .shape(0), .shape(1)])
        XCTAssertEqual(try sources(edged, at: 1.5), [.edge(1), .edge(0), .shape(1), .shape(0)])

        let echoed = try ordered("\n[group.pair]\nat = [0, 0]\necho = { count = 1, gap = 0.1 }\n"
                                 + disc("a", "#ff0000", "in = \"pair\"\nframe = { z = \"= if t < 1 then 1 else -1\" }") + disc("b", "#0000ff", "in = \"pair\""))
        XCTAssertEqual(try sources(echoed, at: 0.5), [.echo(1, 1), .echo(0, 1), .shape(1), .shape(0)])
        XCTAssertEqual(try sources(echoed, at: 1.5), [.echo(0, 1), .echo(1, 1), .shape(0), .shape(1)])
    }

    /// A flat plan's world is its scale to the pixels, every point laid at a depth of one half.
    func testAFlatPlansWorldIsItsPixelsAtHalfDepth() {
        let plan = FramePlan(width: 100, height: 50, pixels: (200, 100), toPixels: CGAffineTransform(scaleX: 2, y: 2))
        let p = plan.world.applied(to: Point3(3, 4, 0))
        XCTAssertEqual(p, Point3(6, 8, 0.5))
        XCTAssertEqual(plan.focal, 1)
    }

    /// A flat plan paints its items as listed. Under a camera the items of one plane are one group at the first's
    /// place, the groups go far to near, and groups at one depth keep their listed order.
    func testGroupsGoFarToNearAndAPlaneHoldsTogether() {
        func item(_ plane: Int?, z: Double = 0) -> FramePlan.Item {
            let path = CGPath(rect: CGRect(x: -10, y: -10, width: 20, height: 20), transform: nil)
            return FramePlan.Item(source: .shape(0), place: .move(Direction3(0, 0, z)), ops: [.fill(path, rule: .winding, ink: .color(CGColor(gray: 0, alpha: 1)), box: CGSize(width: 20, height: 20))], route: .direct, plane: plane)
        }
        let flat = FramePlan(width: 200, height: 200, pixels: (200, 200), items: [item(1), item(nil), item(1)])
        XCTAssertEqual(flat.groups(world: flat.world), [[0], [1], [2]])
        let camera = Camera(eye: Point3(0, 0, 300), target: Point3(0, 0, 0), lens: .perspective(fieldOfView: .pi / 3), near: 1, far: 1000)
        let planes = FramePlan(width: 200, height: 200, pixels: (200, 200), items: [item(1), item(nil), item(1)], camera: camera, space: .identity)
        XCTAssertEqual(planes.groups(world: planes.world), [[0, 2], [1]])
        let depths = FramePlan(width: 200, height: 200, pixels: (200, 200), items: [item(nil, z: 50), item(nil, z: -50), item(nil, z: -50)], camera: camera, space: .identity)
        XCTAssertEqual(depths.groups(world: depths.world), [[1], [2], [0]])
    }

    /// What stands wholly behind the camera's eye can be placed nowhere on the picture, so its box is all of it.
    func testABoxBehindTheEyeIsTheWholePicture() {
        let camera = Camera(eye: Point3(0, 0, 300), target: Point3(0, 0, 0), lens: .perspective(fieldOfView: .pi / 3), near: 1, far: 1000)
        let plan = FramePlan(width: 200, height: 200, pixels: (200, 100), camera: camera, space: .identity)
        let behind = plan.world * Transform3.move(Direction3(0, 0, 400))
        XCTAssertEqual(plan.pixelBox(CGRect(x: -10, y: -10, width: 20, height: 20), through: behind), CGRect(x: 0, y: 0, width: 200, height: 100))
        // In front, a box is where its corners project: the origin at the picture's middle.
        let box = plan.pixelBox(CGRect(x: -1, y: -1, width: 2, height: 2), through: plan.world)
        XCTAssertEqual(box.midX, 100, accuracy: 1e-9)
        XCTAssertEqual(box.midY, 50, accuracy: 1e-9)
    }
}
