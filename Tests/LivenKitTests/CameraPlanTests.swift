import XCTest
import LivenEngine
@testable import LivenKit

/// Things that stand in the world, painted through a movie's camera: what is far is small, planes meet where they
/// meet in the world, what is near is in front, and a clip cuts on the plane of what it cuts.
final class CameraPlanTests: XCTestCase {
    var scratch: URL!
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-camera-plan-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func picture(_ s: Drawing, _ t: Double = 0) throws -> LookBitmap {
        try LookBitmap(try s.image(at: t, scale: 1, ground: true))
    }

    func pixel(_ b: LookBitmap, _ x: Int, _ y: Int) -> [UInt8] {
        let i = (y * b.width + x) * 4
        return Array(b.bytes[i..<i + 4])
    }

    func near(_ a: [UInt8], _ hex: String) -> Bool {
        guard let (rgb, _) = Shade.parse(hex) else { return false }
        let want = [rgb.x, rgb.y, rgb.z].map { Int(($0 * 255).rounded()) }
        return zip(a.prefix(3), want).allSatisfy { abs(Int($0) - $1) <= 3 }
    }

    /// A 400 by 400 movie in Neomod, three seconds long, under a camera with the keys given.
    func head(_ camera: String = "") -> String {
        "size = [400, 400]\nend = 3\n[style]\nname = \"neomod\"\n[camera]\n\(camera)\n"
    }

    /// A rect with no shadow.
    func rect(_ id: String, at: [Double], size: [Double], color: String, _ keys: String = "") -> String {
        "[[shape]]\nkind = \"rect\"\nid = \"\(id)\"\nat = [\(at[0]), \(at[1])]\nsize = [\(size[0]), \(size[1])]\ncolor = \"\(color)\"\nshadow = false\n\(keys)\n"
    }

    func testAFarCardIsDrawnSmaller() throws {
        // The default camera stands 400 · 50 / 36 back, so a square 600 behind the picture plane is drawn at
        // back / (back + 600) of its size, and as much nearer the picture's middle.
        let s = try scene(head() + rect("near", at: [100, 200], size: [100, 100], color: "red") + rect("far", at: [300, 200], size: [100, 100], color: "yellow", "depth = 600"))
        let p = try picture(s)
        let red = try s.env.style.hex("red"), yellow = try s.env.style.hex("yellow"), ground = try s.env.style.hex(s.env.style.ground.color)
        let back = 400 * 50.0 / 36, k = back / (back + 600)
        XCTAssertEqual(k * 100, 48.08, accuracy: 0.01)
        // The near one at its flat size.
        XCTAssertTrue(near(pixel(p, 53, 200), red) && near(pixel(p, 147, 200), red))
        XCTAssertTrue(near(pixel(p, 46, 200), ground) && near(pixel(p, 154, 200), ground))
        // The far one 48 px across about x = 248.
        XCTAssertTrue(near(pixel(p, 227, 200), yellow) && near(pixel(p, 269, 200), yellow), "\(pixel(p, 227, 200)) \(pixel(p, 269, 200))")
        XCTAssertTrue(near(pixel(p, 248, 179), yellow) && near(pixel(p, 248, 221), yellow))
        XCTAssertTrue(near(pixel(p, 221, 200), ground) && near(pixel(p, 275, 200), ground))
        XCTAssertTrue(near(pixel(p, 248, 173), ground) && near(pixel(p, 248, 227), ground))
    }

    func testAFloorAndAWallMeet() throws {
        // A floor through the frame's bottom edge, running 200 back and 200 forward, and a wall 200 back whose
        // foot is on it, seen from 200 above the frame's middle.
        let back = 400 * 50.0 / 36
        let s = try scene(head("at = [200, 400, \(back)]") + rect("floor", at: [200, 400], size: [400, 400], color: "yellow", "plane = \"up\"") + rect("wall", at: [200, 200], size: [400, 400], color: "red", "depth = 200"))
        let p = try picture(s)
        let camera = try XCTUnwrap(s.camera(at: 0))
        // Where the line they share, y = 0 at z = −200 in the world, falls in the picture.
        let clip = try XCTUnwrap(camera.clip(aspect: 1).applied(to: Point3(200, 0, -200)))
        let y = (1 - clip.y) / 2 * 400
        XCTAssertTrue(y > 100 && y < 380, "\(y)")
        let red = try s.env.style.hex("red"), yellow = try s.env.style.hex("yellow")
        XCTAssertTrue(near(pixel(p, 200, Int((y - 1.5).rounded(.down))), red), "the wall's foot is above the line, at \(y)")
        XCTAssertTrue(near(pixel(p, 200, Int((y + 1.5).rounded(.up))), yellow), "the floor's far edge is below the line, at \(y)")
        XCTAssertTrue(near(pixel(p, 120, Int((y - 1.5).rounded(.down))), red) && near(pixel(p, 120, Int((y + 1.5).rounded(.up))), yellow))
    }

    func testThingsOnOnePlaneKeepTheirOrder() throws {
        // Two squares that overlap on one plane, a group's: the later listed is painted over the earlier.
        let room = "[group.room]\nat = [0, 0]\ndepth = 100\n"
        let a = rect("a", at: [180, 200], size: [100, 100], color: "red", "in = \"room\""), b = rect("b", at: [220, 200], size: [100, 100], color: "yellow", "in = \"room\"")
        let first = try scene(head() + room + a + b), second = try scene(head() + room + b + a)
        XCTAssertTrue(near(pixel(try picture(first), 200, 200), try first.env.style.hex("yellow")))
        XCTAssertTrue(near(pixel(try picture(second), 200, 200), try second.env.style.hex("red")))
        let plan = try first.plan(at: 0, scale: 1, ground: true)
        XCTAssertEqual(plan.items.filter { if case .shape = $0.source { return true } else { return false } }.map(\.plane), [-1, -1])
    }

    func testANearerPlaneIsInFront() throws {
        // The red square stands on the picture plane and the yellow one 200 behind it, in either listed order.
        let a = rect("a", at: [200, 200], size: [100, 100], color: "red"), b = rect("b", at: [200, 200], size: [300, 300], color: "yellow", "depth = 200")
        for text in [a + b, b + a] {
            let s = try scene(head() + text)
            let p = try picture(s)
            XCTAssertTrue(near(pixel(p, 200, 200), try s.env.style.hex("red")), "the nearer square is in front")
            XCTAssertTrue(near(pixel(p, 200, 110), try s.env.style.hex("yellow")), "the farther one shows round it")
        }
        // And one that stands in front of the picture plane is over what is on it, listed first.
        let s = try scene(head() + rect("front", at: [200, 200], size: [60, 60], color: "yellow", "depth = -100") + a)
        XCTAssertTrue(near(pixel(try picture(s), 200, 200), try s.env.style.hex("yellow")))
    }

    func testAClipCutsOnItsPlane() throws {
        // A rect on a canted card, clipped to a smaller one on the same card, is the smaller rect on that card.
        let room = "[group.room]\nat = [200, 200]\nplane = [1, 0, 2]\ndepth = 80\n"
        let window = rect("window", at: [30, 0], size: [120, 90], color: "yellow", "in = \"room\"\nhide = true")
        let clipped = try scene(head() + room + window + rect("card", at: [0, 0], size: [260, 260], color: "red", "in = \"room\"\nclip = \"window\""))
        let alone = try scene(head() + room + rect("card", at: [30, 0], size: [120, 90], color: "red", "in = \"room\""))
        let p = try picture(clipped)
        XCTAssertTrue(LookComparison.compare(p, try picture(alone)).passes)
        // And not the picture of the same things on the picture plane.
        let unturned = try scene(head() + "[group.room]\nat = [200, 200]\n" + window + rect("card", at: [0, 0], size: [260, 260], color: "red", "in = \"room\"\nclip = \"window\""))
        XCTAssertFalse(LookComparison.compare(p, try picture(unturned)).passes)
        XCTAssertEqual(clipped.planeNotes, [])
        // A clip that stands on another plane is read as it lies on its own, in the frame's coordinates, and said.
        let apart = try scene(head() + rect("window", at: [230, 200], size: [120, 90], color: "yellow", "hide = true") + room + rect("card", at: [0, 0], size: [260, 260], color: "red", "in = \"room\"\nclip = \"window\""))
        XCTAssertTrue(LookComparison.compare(p, try picture(apart)).passes)
        XCTAssertEqual(apart.planeNotes.count, 1)
    }

    /// A truck across the picture at one distance, over a resting card and a resting billboard.
    func trucked() -> String {
        let back = 400 * 50.0 / 36
        return head("at = [200, 200, \(back)]\nmove = { at = 0.5, dur = 2, ease = \"linear\", to = [320, 200, \(back)], look = [320, 200, 0] }")
            + rect("card", at: [120, 200], size: [80, 120], color: "red", "depth = 150")
            + rect("post", at: [280, 220], size: [60, 140], color: "yellow", "stand = \"billboard\"\ndepth = 250")
    }

    func testAKeptBillboardStandsWhereAFreshOneDoes() throws {
        let s = try scene(trucked())
        // Kept at the start of the move, and painted warm across it.
        _ = try s.image(at: 0.2, scale: 1, ground: true)
        for t in [1.0, 1.7, 2.6] {
            let warm = try picture(s, t)
            let cold = try picture(try scene(trucked()), t)
            XCTAssertTrue(LookComparison.compare(warm, cold).passes, "at \(t)")
        }
        // The billboard's stored item is set down by the difference.
        let plan = try s.plan(at: 1.7, scale: 1, ground: true, store: s.paintStore)
        let post = try XCTUnwrap(plan.items.first { $0.source == .shape(1) })
        XCTAssertTrue(post.stored)
        XCTAssertNotNil(post.moved)
    }

    func testAKeptCardIsNotMoved() throws {
        let s = try scene(trucked())
        _ = try s.image(at: 0.2, scale: 1, ground: true)
        let plan = try s.plan(at: 1.5, scale: 1, ground: true, store: s.paintStore)
        let card = try XCTUnwrap(plan.items.first { $0.source == .shape(0) })
        XCTAssertTrue(card.stored)
        XCTAssertNil(card.moved)
    }

    func testAFreshBillboardKeptByAnotherPictureStandsWhereItsOwnPlanSays() throws {
        // Two plans made from one empty store before either is painted: both plan the billboard fresh, to be kept.
        let s = try scene(trucked())
        let painter = try MetalPainter.shared
        let first = try s.plan(at: 0.8, scale: 1, ground: true, store: s.paintStore)
        let second = try s.plan(at: 2.2, scale: 1, ground: true, store: s.paintStore)
        for plan in [first, second] {
            let post = try XCTUnwrap(plan.items.first { $0.source == .shape(1) })
            XCTAssertFalse(post.stored)
            XCTAssertNotNil(post.keep)
        }
        var timing = PaintTiming.Picture()
        _ = try painter.paint(first, store: s.paintStore, timing: &timing)
        let image = try painter.paint(second, store: s.paintStore, timing: &timing)
        XCTAssertTrue(LookComparison.compare(try LookBitmap(image), try picture(try scene(trucked()), 2.2)).passes)
    }

    func testACameraMoveAsksNoMeshOfWhatRests() throws {
        let s = try scene(trucked())
        _ = try s.image(at: 0.2, scale: 1, ground: true)
        // A warm picture before the move asks the meshes of what never rests, the ground's alone; each warm picture
        // of the move asks no more, so nothing that rests is cut again as the camera passes.
        let still = PaintTiming()
        _ = try PaintTiming.during(still) { try s.image(at: 0.3, scale: 1, ground: true) }
        let resting = try XCTUnwrap(still.pictures.first).meshes
        XCTAssertLessThanOrEqual(resting, 1)
        let timing = PaintTiming()
        try PaintTiming.during(timing) {
            for t in stride(from: 0.6, through: 2.4, by: 0.3) { _ = try s.image(at: t, scale: 1, ground: true) }
        }
        XCTAssertEqual(timing.pictures.map(\.meshes), Array(repeating: resting, count: timing.pictures.count))
        XCTAssertEqual(timing.pictures.map(\.kept), Array(repeating: 2, count: timing.pictures.count))
    }

    func testACameraPanCutsNothingBetweenScaleSteps() throws {
        let s = try scene(trucked())
        _ = try s.image(at: 0.2, scale: 1, ground: true)
        _ = try s.image(at: 0.3, scale: 1, ground: true)
        // Painted in order across the pan, a picture that brings nothing to another scale step finds every mesh it
        // asks for and cuts none, which is what `liven timing` prints as its cut.
        let times = Array(stride(from: 0.5, through: 2.6, by: 0.1))
        var steps = try scaleSteps(s, 0.3)
        var between: [Int] = []
        for (i, t) in times.enumerated() {
            let now = try scaleSteps(s, t)
            if now == steps { between.append(i) }
            steps = now
        }
        let timing = PaintTiming()
        try PaintTiming.during(timing) {
            for t in times { _ = try s.image(at: t, scale: 1, ground: true) }
        }
        XCTAssertFalse(between.isEmpty, "the pan crosses a step in every frame")
        for i in between {
            let picture = timing.pictures[i]
            XCTAssertEqual(picture.cut, 0, "cut at \(times[i])")
            XCTAssertEqual(picture.found, picture.meshes, "at \(times[i])")
        }
        let line = PaintTiming.line(at: times[between[0]], warm: true, timing.pictures[between[0]])
        XCTAssertTrue(line.contains("(0 cut, \(timing.pictures[between[0]].found) found)"), line)
    }

    /// The scale step each of a picture's items is cut at, as the painter chooses it: the power of two its most
    /// stretched corner falls in. Read from a plan made with no store, so every item says its marks.
    func scaleSteps(_ s: Scene, _ t: Double) throws -> [Double] {
        let plan = try s.plan(at: t, scale: 1, ground: true)
        return plan.items.map { Tessellator.tolerance(stretch: FramePlan.stretch(of: FramePlan.reach(of: $0.ops), through: plan.world * $0.place), deviceScale: 1) }
    }

    func testACameraPushCutsOnlyAtAScaleStep() throws {
        let url = package.appendingPathComponent("Examples/camera-push.liven")
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let fps = s.env.fps
        // The push runs from 1 s for 2.5 s; a frame before it warms the store and says what a resting picture asks.
        let frames = Array(Int(1.0 * fps) - 1...Int(3.5 * fps) + 1)
        func time(_ k: Int) -> Double { Double(k) / fps }
        _ = try s.image(at: time(frames[0] - 1), scale: 1, ground: true)
        let still = PaintTiming()
        _ = try PaintTiming.during(still) { try s.image(at: time(frames[0]), scale: 1, ground: true) }
        let resting = try XCTUnwrap(still.pictures.first).meshes

        // The frames at which the camera brings some thing to another scale step, worked out from the plans alone.
        // Each thing crosses its own steps at its own frames, so a room of many things crosses in many frames.
        var steps = try scaleSteps(s, time(frames[0]))
        var crossing = Set<Int>()
        for k in frames.dropFirst() {
            let now = try scaleSteps(s, time(k))
            XCTAssertEqual(now.count, steps.count)
            if now != steps { crossing.insert(k) }
            steps = now
        }
        let timing = PaintTiming()
        try PaintTiming.during(timing) {
            for k in frames.dropFirst() { _ = try s.image(at: time(k), scale: 1, ground: true) }
        }
        let asked = zip(frames.dropFirst(), timing.pictures).filter { $0.1.meshes > resting }.map(\.0)
        // A thing brought to another step is planned afresh and cut once, in that picture, so a warm frame cuts
        // a mesh only at a crossing: every frame between two crossings asks for no more than a resting picture
        // does, and the push never cuts in every frame.
        XCTAssertTrue(Set(asked).isSubset(of: crossing), "asked at \(asked), crossings at \(crossing.sorted())")
        XCTAssertFalse(asked.isEmpty, "a push to a closer view crosses a scale step")
        XCTAssertLessThan(asked.count, timing.pictures.count, "the push cuts in every frame")
        // And between crossings a picture cuts nothing: a contact shadow laid on the floor is the one outline
        // however the camera moves, so what a picture asks beyond a resting picture is found.
        let cutting = zip(frames.dropFirst(), timing.pictures).filter { $0.1.cut > 0 }.map(\.0)
        XCTAssertTrue(Set(cutting).isSubset(of: crossing), "cut at \(cutting), crossings at \(crossing.sorted())")
    }

    func testAHeldLinesWidthIsThePictures() throws {
        // A held ring, stroked 4 px wide, at two depths: its line is 4 px across in the picture each time.
        for depth in [0, 600] {
            let s = try scene(head() + "[[shape]]\nkind = \"rect\"\nid = \"ring\"\nat = [200, 200]\nsize = [160, 160]\nstroke = \"red\"\nstroke_width = 4\nshadow = false\nstand = \"held\"\ndepth = \(depth)\n")
            let p = try picture(s)
            let red = try s.env.style.hex("red")
            let across = (100...140).filter { near(pixel(p, $0, 200), red) }
            XCTAssertEqual(Double(across.count), 4, accuracy: 1, "at depth \(depth): \(across)")
            XCTAssertEqual(Double(across.first ?? 0), 118.5, accuracy: 2, "the ring's left side stands where its written size puts it")
            let plan = try s.plan(at: 0, scale: 1, ground: true)
            for item in plan.items where item.source == .shape(0) {
                for op in item.ops { if case .stroke(_, let style, _, _, _) = op { XCTAssertFalse(style.narrows) } }
            }
        }
    }

    func testACardMovingInDepthIsNotKeptUntilItStops() throws {
        let text = head() + rect("card", at: [200, 200], size: [100, 100], color: "red", "move = { at = 0.5, dur = 1, depth = 300 }")
        let s = try scene(text)
        func keep(_ t: Double) throws -> FramePlan.Keep? {
            let plan = try s.plan(at: t, scale: 1, ground: true, store: s.paintStore)
            return try XCTUnwrap(plan.items.first { if case .shape = $0.source { return true } else { return false } }).keep
        }
        XCTAssertNil(try keep(1.0), "a card is not kept while its depth moves")
        XCTAssertNotNil(try keep(2.0), "and is once it has stopped")
        // A warm picture after the move is the picture drawn cold.
        _ = try s.image(at: 2.0, scale: 1, ground: true)
        let warm = try picture(s, 2.2)
        let cold = try picture(try scene(text), 2.2)
        XCTAssertEqual(warm.bytes, cold.bytes)
        // It stands 300 back there: 100 · back / (back + 300) across.
        let red = try s.env.style.hex("red"), ground = try s.env.style.hex(s.env.style.ground.color)
        XCTAssertTrue(near(pixel(warm, 170, 200), red) && near(pixel(warm, 230, 200), red))
        XCTAssertTrue(near(pixel(warm, 164, 200), ground) && near(pixel(warm, 236, 200), ground))
    }
}
