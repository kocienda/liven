import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The forms of a member in depth, each drawn by the outline the camera sees: a limb between two joints that draws
/// today's flat limb under the flat camera, a ball that is a circle of its radius at the projection's scale, a block
/// that is a rect face on and a hexagon turned; nearer forms drawn in front, a `frame.z` keeping its own order; and
/// what a form is refused.
final class FormsTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-forms-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String, props: [String: String]) throws -> Scene {
        for (member, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(member).toml"))
        }
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        let drawing = try loadDrawing(scene: at)
        return try XCTUnwrap(drawing as? Scene)
    }

    func assertRefused(_ text: String, props: [String: String], says words: String, line: UInt = #line) {
        do {
            _ = try scene(text, props: props)
            XCTFail("not refused", line: line)
        } catch {
            XCTAssertTrue("\(error)".contains(words), "refused with: \(error)", line: line)
        }
    }

    /// The shape a name gives.
    func shape(_ s: Scene, _ name: String, line: UInt = #line) throws -> Int {
        guard case .shape(let n)? = s.named[name] else {
            XCTFail("no shape `\(name)`", line: line)
            throw LivenError("no shape")
        }
        return n
    }

    /// Form `name` of `s` as it is drawn at `t`.
    func drawn(_ s: Scene, _ name: String, at t: Double = 0, line: UInt = #line) throws -> Scene.FormDrawn {
        let n = try shape(s, name, line: line)
        let p = try XCTUnwrap(s.framePose(s.actors[n], t), line: line).0
        return try XCTUnwrap(s.formDrawn(n, p, at: t, lens: s.formLens(at: t)), "not drawn", line: line)
    }

    /// Every point a path's elements name, in order, curves' controls among them.
    func points(_ path: CGPath) -> [CGPoint] {
        var out: [CGPoint] = []
        path.applyWithBlock { e in
            let k: Int
            switch e.pointee.type {
            case .moveToPoint, .addLineToPoint: k = 1
            case .addQuadCurveToPoint: k = 2
            case .addCurveToPoint: k = 3
            default: k = 0
            }
            for i in 0..<k { out.append(e.pointee.points[i]) }
        }
        return out
    }

    /// The color at a pixel of a frame, `(r, g, b)`.
    func pixel(_ d: Drawing, _ x: Int, _ y: Int, at t: Double = 0) throws -> (UInt8, UInt8, UInt8) {
        let image = try d.image(at: t, panels: [])
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = try XCTUnwrap(CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let i = (y * image.width + x) * 4
        return (bytes[i], bytes[i + 1], bytes[i + 2])
    }

    /// A camera straight in front of the frame's middle, far enough back to see it.
    let camera = """
    [camera]
    at = [200, 200, 800]
    look = [200, 200, 0]
    lens = 50

    """

    /// A movie of one use of `member` at the frame's middle.
    func movie(_ member: String = "forms", camera: Bool = false, more: String = "") -> String {
        """
        size = [400, 400]
        end = 1
        \(camera ? self.camera : "")
        [[shape]]
        cast-member = "\(member)"
        id = "f"
        at = [200, 200]
        \(more)
        """
    }

    /// An arm in depth, its upper joint at the use's origin and its lower 60 px below, a limb between them.
    let arm = """
    about = "An arm in depth with a limb between its joints."

    [group.upper]
    joint = [0, 0, 0]

    [group.lower]
    in = "upper"
    joint = [0, -60, 0]

    [[shape]]
    in = "upper"
    id = "arm"
    kind = "limb"
    from = "upper"
    to = "lower"
    width = [20, 12]
    swell = 3
    color = "blue"
    """

    func testUnderTheFlatCameraALimbBetweenTwoJointsIsTodaysFlatLimbBetweenTheirPlaces() throws {
        let s = try scene(movie(), props: ["forms": arm])
        let d = try drawn(s, "f/arm")
        let limb = try XCTUnwrap(d.shape as? LimbShape)
        var m = d.transform
        let form = try XCTUnwrap(limb.outline(w: d.w, h: d.h).copy(using: &m))
        // The joints stand at the frame's (200, 200) and, 60 px down the member's y-up space, (200, 260).
        let flat = try scene("""
        size = [400, 400]
        end = 1

        [[shape]]
        id = "arm"
        kind = "limb"
        from = [200, 200]
        to = [200, 260]
        width = [20, 12]
        swell = 3
        color = "blue"
        """, props: [:])
        let outline = try XCTUnwrap(flat.frameOutline(try shape(flat, "arm"), 0)).path
        let a = points(form), b = points(outline)
        XCTAssertEqual(a.count, b.count)
        for (p, q) in zip(a, b) {
            XCTAssertEqual(p.x, q.x, accuracy: 1e-9)
            XCTAssertEqual(p.y, q.y, accuracy: 1e-9)
        }
    }

    /// One part with a ball at its joint, and another 40 px nearer and 40 px further, for the order.
    let balls = """
    about = "Balls in depth."

    [group.body]
    joint = [0, 0, 0]

    [[shape]]
    in = "body"
    id = "near"
    kind = "ball"
    at = [0, 0, 40]
    radius = 30
    color = "#ff0000"

    [[shape]]
    in = "body"
    id = "middle"
    kind = "ball"
    at = "body"
    radius = 30
    color = "#00ff00"

    [[shape]]
    in = "body"
    id = "far"
    kind = "ball"
    at = [0, 0, -40]
    radius = 30
    color = "#0000ff"
    """

    func testABallIsACircleOfItsRadiusAtTheProjectionsScale() throws {
        let s = try scene(movie(camera: true), props: ["forms": balls])
        let d = try drawn(s, "f/middle")
        let cam = try XCTUnwrap(s.camera(at: 0))
        let lens = s.formLens(at: 0)
        // The ball's center is the frame's middle, and a point 30 px across the line of sight from it falls its
        // drawn radius away on the picture.
        let c = Point3(200, 200, 0)
        let center = try XCTUnwrap(lens.seen(c)), edge = try XCTUnwrap(lens.seen(c + cam.axes.right * 30))
        XCTAssertEqual(d.transform.tx, 200, accuracy: 1e-9)
        XCTAssertEqual(d.transform.ty, 200, accuracy: 1e-9)
        XCTAssertEqual(d.w / 2, hypot(edge.point.x - center.point.x, edge.point.y - center.point.y), accuracy: 1e-9)
        // A 50 mm lens on 36 mm film across a square picture sees 36 mm at 50 mm: at 800 px back, 576 px across.
        XCTAssertEqual(d.w / 2, 30 * 400 / (2 * 800 * 18.0 / 50), accuracy: 1e-9)
        XCTAssertEqual(d.near, 800 - 30, accuracy: 1e-9)
        // Under the flat camera it is its radius.
        let flat = try scene(movie(), props: ["forms": balls])
        XCTAssertEqual(try drawn(flat, "f/middle").w, 60, accuracy: 1e-9)
    }

    func block(turn: String) -> String {
        """
        about = "A block in depth."

        [group.body]
        joint = [0, 0, 0]
        \(turn)

        [[shape]]
        in = "body"
        id = "box"
        kind = "block"
        size = [80, 40, 30]
        color = "blue"
        """
    }

    func testABlockSeenFaceOnIsARectAndTurnedAboutYAHexagon() throws {
        let face = try drawn(try scene(movie(camera: true), props: ["forms": block(turn: "")]), "f/box")
        let corners = points(try XCTUnwrap(face.path))
        XCTAssertEqual(corners.count, 4, "\(corners)")
        // The front face, the nearer, 15 px before the frame's plane, holds the hull.
        let k = Double(face.w) / 80
        XCTAssertEqual(face.h / k, 40, accuracy: 1e-9)
        let turned = try drawn(try scene(movie(camera: true), props: ["forms": block(turn: "turn = [0, 45, 0]")]), "f/box")
        XCTAssertEqual(points(try XCTUnwrap(turned.path)).count, 6)
    }

    func testNearerFormsDrawInFrontUnderBothPainters() throws {
        for withCamera in [false, true] {
            let s = try scene(movie(camera: withCamera), props: ["forms": balls])
            let order = try XCTUnwrap(s.drawOrder(at: 0), "forms are ordered in each frame")
            let near = try shape(s, "f/near"), middle = try shape(s, "f/middle"), far = try shape(s, "f/far")
            let place = { (n: Int) in order.firstIndex(of: n)! }
            XCTAssertTrue(place(far) < place(middle) && place(middle) < place(near), "camera \(withCamera): \(order)")
            // The nearest, red, covers the frame's middle.
            let (r, g, b) = try pixel(s, 200, 200)
            XCTAssertTrue(r > 200 && g < 50 && b < 50, "camera \(withCamera): \((r, g, b))")
        }
    }

    func testAFormWithAFrameZKeepsItsOwnOrder() throws {
        // The near ball told to stand behind the others by its `frame.z`, the far one in front by its own.
        let told = balls
            .replacingOccurrences(of: "id = \"near\"", with: "id = \"near\"\nframe.z = \"= -5\"")
            .replacingOccurrences(of: "id = \"far\"", with: "id = \"far\"\nframe.z = \"= 5000\"")
        for withCamera in [false, true] {
            let s = try scene(movie(camera: withCamera), props: ["forms": told])
            // Nil is the shapes' own order, which the told order is under the flat camera.
            let order = s.drawOrder(at: 0) ?? Array(s.actors.indices)
            let near = try shape(s, "f/near"), far = try shape(s, "f/far")
            XCTAssertLessThan(order.firstIndex(of: near)!, order.firstIndex(of: far)!, "camera \(withCamera)")
        }
        // The flat painter paints in that order; under a camera each form's sheet stands at its nearness, and the
        // depth buffer sets the nearer in front whatever the order.
        let flat = try scene(movie(), props: ["forms": told])
        let (r, g, b) = try pixel(flat, 200, 200)
        XCTAssertTrue(b > 200 && r < 50 && g < 50, "the far ball, told to the front, covers the middle: \((r, g, b))")
    }

    func testWhatAFormIsRefused() {
        // A ball in no member, or in a flat member's part.
        assertRefused("size = [400, 400]\n\n[[shape]]\nkind = \"ball\"\nradius = 10\n", props: [:], says: "stands in a part of a cast member whose joints give three numbers")
        assertRefused(movie(), props: ["forms": """
        [group.body]
        joint = [0, 0]

        [[shape]]
        in = "body"
        kind = "ball"
        radius = 10
        """], says: "stands in a part of a cast member whose joints give three numbers")
        // A key with no meaning in depth yet, and a `frame` key that places it.
        for (key, value) in [("wobble", "false"), ("tilt", "10"), ("edge", "true"), ("echo", "{ count = 2, gap = 0.1 }")] {
            assertRefused(movie(), props: ["forms": balls.replacingOccurrences(of: "id = \"near\"", with: "id = \"near\"\n\(key) = \(value)")], says: "takes no `\(key)`")
        }
        assertRefused(movie(), props: ["forms": balls.replacingOccurrences(of: "id = \"near\"", with: "id = \"near\"\nframe.at = \"= [1, 2]\"")], says: "frame.at")
        // A flat limb in a part in depth, and a block with two numbers for its size.
        assertRefused(movie(), props: ["forms": arm.replacingOccurrences(of: "from = \"upper\"\nto = \"lower\"", with: "from = [0, 0]\nto = [0, 60]")],
                      says: "its `from` and `to` are parts' names or three numbers")
        assertRefused(movie(), props: ["forms": block(turn: "").replacingOccurrences(of: "size = [80, 40, 30]", with: "size = [80, 40]")], says: "three numbers `[w, h, d]`")
        // `floor` on a use in depth.
        assertRefused(movie(more: "floor = \"ground\"\n\n[light]\nsky = \"#b9dfea\"\n\n[[shape]]\nid = \"ground\"\nkind = \"rect\"\nat = [200, 380]\nsize = [400, 40]\ncolor = \"blue\"\n"),
                      props: ["forms": balls], says: "a use of a member in depth takes no `floor`")
    }

    /// A block turned `heading` degrees about y, with a mark `side` on it (none: no `side`), written before it.
    func marked(heading: Double, side: String?) -> String {
        """
        about = "A block with a mark."

        [group.body]
        joint = [0, 0, 0]
        turn = [0, \(heading), 0]

        [[shape]]
        in = "body"
        id = "badge"
        kind = "rect"
        over = "box"
        \(side.map { "side = \"\($0)\"" } ?? "")
        at = [0, 0]
        size = [20, 10]
        color = "#ff0000"

        [[shape]]
        in = "body"
        id = "box"
        kind = "block"
        size = [80, 40, 30]
        color = "blue"
        """
    }

    /// Mark `f/badge` as drawn at 0, or nil where it is not.
    func mark(_ s: Scene) throws -> Scene.FormDrawn? {
        let n = try shape(s, "f/badge")
        let p = try XCTUnwrap(s.framePose(s.actors[n], 0)).0
        return s.formDrawn(n, p, at: 0, lens: s.formLens(at: 0))
    }

    func testABackMarkShowsOnlyFromBehindAndAMarkWithNoSideFromBoth() throws {
        for withCamera in [false, true] {
            let back0 = try scene(movie(camera: withCamera), props: ["forms": marked(heading: 0, side: "back")])
            XCTAssertNil(try mark(back0), "camera \(withCamera): a back mark is not shown face on")
            let back180 = try scene(movie(camera: withCamera), props: ["forms": marked(heading: 180, side: "back")])
            XCTAssertNotNil(try mark(back180), "camera \(withCamera): a back mark shows turned about")
            for heading in [0.0, 180] {
                let plain = try scene(movie(camera: withCamera), props: ["forms": marked(heading: heading, side: nil)])
                XCTAssertNotNil(try mark(plain), "camera \(withCamera), \(heading)°: a mark with no side shows from both")
            }
        }
        // Face on and under an orthographic camera, the flat lens's own projection, the front mark is its rect, 20 by
        // 10, at the block's middle. (A movie that states no camera sees a member in depth through a bare one, in
        // perspective, where the mark is that rect scaled by its nearness.)
        let front = try XCTUnwrap(try mark(try scene(movie() + "\n[camera]\nkind = \"orthographic\"\n", props: ["forms": marked(heading: 0, side: "front")])))
        XCTAssertEqual(front.w, 20, accuracy: 1e-6)
        XCTAssertEqual(front.h, 10, accuracy: 1e-6)
        XCTAssertEqual(front.transform.tx, 200, accuracy: 1e-6)
        XCTAssertEqual(front.transform.ty, 200, accuracy: 1e-6)
    }

    func testAMarkIsPaintedOverItsFormUnderBothPainters() throws {
        // A red badge on a blue block's front, at the middle of the picture: under a camera it lies on its form's sheet,
        // so the depth buffer never sets the block in front of it.
        for withCamera in [false, true] {
            let s = try scene(movie(camera: withCamera), props: ["forms": marked(heading: 0, side: "front")])
            let badge = try pixel(s, 200, 200), block = try pixel(s, 200, 212)
            XCTAssertTrue(badge.0 > 200 && badge.2 < 60, "camera \(withCamera): the badge \(badge)")
            XCTAssertTrue(block.2 > block.0, "camera \(withCamera): the block \(block)")
        }
    }

    func testAMarkIsPaintedOverAFormThatGivesAZ() throws {
        // The same badge on a block that writes a `z`: under a camera every form and mark of its use is set down on one
        // sheet and the draw order decides among them, so the badge, which writes none, still paints over its form.
        let lifted = marked(heading: 0, side: "front").replacingOccurrences(of: "kind = \"block\"\n", with: "kind = \"block\"\nz = 5\n")
        for withCamera in [false, true] {
            let s = try scene(movie(camera: withCamera), props: ["forms": lifted])
            let badge = try pixel(s, 200, 200), block = try pixel(s, 200, 212)
            XCTAssertTrue(badge.0 > 200 && badge.2 < 60, "camera \(withCamera): the badge \(badge)")
            XCTAssertTrue(block.2 > block.0, "camera \(withCamera): the block \(block)")
        }
    }

    func testAMarkIsNeverUnderItsForm() throws {
        for withCamera in [false, true] {
            for k in 0..<8 {
                let heading = Double(k) * 45
                let s = try scene(movie(camera: withCamera), props: ["forms": marked(heading: heading, side: nil)])
                let box = try shape(s, "f/box"), badge = try shape(s, "f/badge")
                // Nil is the shapes' own order.
                let order = s.drawOrder(at: 0) ?? Array(s.actors.indices)
                XCTAssertGreaterThan(order.firstIndex(of: badge)!, order.firstIndex(of: box)!, "camera \(withCamera), \(heading)°")
                let m = try XCTUnwrap(try mark(s)), d = try drawn(s, "f/box")
                XCTAssertLessThan(m.near, d.near, "camera \(withCamera), \(heading)°")
            }
        }
        // And the painter shows it: red at the block's middle, under both.
        for withCamera in [false, true] {
            let s = try scene(movie(camera: withCamera), props: ["forms": marked(heading: 0, side: "front")])
            let (r, g, b) = try pixel(s, 200, 200)
            XCTAssertTrue(r > 200 && g < 60 && b < 60, "camera \(withCamera): \((r, g, b))")
        }
    }

    /// A light from `from`, in the world, y up.
    func light(_ from: String) -> String { "\n[light]\nsky = \"#b9dfea\"\nfrom = \(from)\n" }

    func testALitLimbUnderALightFromTheLeftHasItsColorOnItsLeft() throws {
        let lit = arm.replacingOccurrences(of: "color = \"blue\"", with: "color = \"#ff0000\"\nshade = \"#0000ff\"\nlit = 0.5")
        for withCamera in [false, true] {
            let s = try scene(movie(camera: withCamera, more: light("[-1, 0, 0.3]")), props: ["forms": lit])
            let left = try pixel(s, 196, 225), right = try pixel(s, 204, 225)
            XCTAssertTrue(left.0 > 200 && left.2 < 60, "camera \(withCamera): left \(left)")
            XCTAssertTrue(right.2 > 200 && right.0 < 60, "camera \(withCamera): right \(right)")
        }
    }

    func testARestingLitLimbOrBlockIsKept() throws {
        let shaded = { (member: String) in
            member.replacingOccurrences(of: "color = \"blue\"", with: "color = \"#ff0000\"\nshade = \"#0000ff\"\nlit = 0.5")
        }
        let flat = "size = [400, 400]\nend = 1\n" + light("[-1, 0, 0.3]")
            + "\n[[shape]]\nkind = \"limb\"\nid = \"arm\"\nfrom = [150, 200]\nto = [250, 200]\nwidth = 40\ncolor = \"#ff0000\"\nshade = \"#0000ff\"\nlit = 0.5\n"
        var scenes = [("a flat limb", try scene(flat, props: [:]))]
        for withCamera in [false, true] {
            scenes.append(("an arm, camera \(withCamera)", try scene(movie(camera: withCamera, more: light("[-1, 0, 0.3]")), props: ["forms": shaded(arm)])))
            scenes.append(("a block, camera \(withCamera)", try scene(movie(camera: withCamera, more: light("[-1, 0.5, 0.3]")), props: ["forms": shaded(block(turn: "turn = [20, 30, 0]"))])))
        }
        for (what, s) in scenes {
            _ = try s.image(at: 0.5, scale: 1, ground: true)
            // A warm picture of it at rest paints it from what the store keeps, two plain fills and no clip.
            let timing = PaintTiming()
            _ = try PaintTiming.during(timing) { try s.image(at: 0.6, scale: 1, ground: true) }
            let picture = try XCTUnwrap(timing.pictures.first)
            XCTAssertGreaterThanOrEqual(picture.kept, 1, what)
            XCTAssertEqual(picture.clips, 0, what)
        }
    }

    func testABlockLitFromAbovePaintsItsTopInColor() throws {
        let lit = block(turn: "").replacingOccurrences(of: "color = \"blue\"", with: "color = \"#ff0000\"\nshade = \"#0000ff\"\nlit = 0.5")
        let above = """
        [camera]
        at = [200, 600, 800]
        look = [200, 200, 0]
        lens = 50

        """
        let text = movie(more: light("[0, 1, -0.2]")).replacingOccurrences(of: "end = 1\n", with: "end = 1\n" + above)
        let s = try scene(text, props: ["forms": lit])
        let lens = s.formLens(at: 0)
        // The block stands at the frame's middle, (200, 200) in the world: its top's middle 20 above, its front's 15 nearer.
        let top = try XCTUnwrap(lens.seen(Point3(200, 220, 0))).point, front = try XCTUnwrap(lens.seen(Point3(200, 200, 15))).point
        let t = try pixel(s, Int(top.x), Int(top.y)), f = try pixel(s, Int(front.x), Int(front.y))
        XCTAssertTrue(t.0 > 200 && t.2 < 60, "the top, turned to the light, in color: \(t)")
        XCTAssertTrue(f.2 > 200 && f.0 < 60, "the front, turned from it, in shade: \(f)")
    }

    func testFarTakesTheDeeperTonePastItsDistanceAndNotBefore() throws {
        /// A ball 100 px behind the root joint, its nearest point 90 px behind it.
        func behind(far: Int) -> String {
            """
            about = "A ball behind its root."

            [group.body]
            joint = [0, 0, 0]

            [[shape]]
            in = "body"
            id = "back"
            kind = "ball"
            at = [0, 0, -100]
            radius = 10
            color = "#ff0000"
            far = \(far)
            """
        }
        for withCamera in [false, true] {
            let past = try pixel(try scene(movie(camera: withCamera), props: ["forms": behind(far: 50)]), 200, 200)
            let before = try pixel(try scene(movie(camera: withCamera), props: ["forms": behind(far: 95)]), 200, 200)
            XCTAssertTrue(before.0 > 240, "camera \(withCamera): its own color short of its distance: \(before)")
            XCTAssertTrue(past.0 < before.0 - 20 && past.1 < 60, "camera \(withCamera): a step deeper past it: \(past) against \(before)")
        }
    }

    func testWhatAMarkIsRefused() {
        assertRefused(movie(), props: ["forms": marked(heading: 0, side: nil).replacingOccurrences(of: "over = \"box\"\n", with: "")], says: "name the form it lies on with `over`")
        assertRefused(movie(), props: ["forms": marked(heading: 0, side: nil).replacingOccurrences(of: "over = \"box\"", with: "over = \"lid\"")], says: "no form's `id` in the mark's own part")
        assertRefused(movie(), props: ["forms": marked(heading: 0, side: "inside")], says: "front, back, left, right, top or bottom")
        assertRefused(movie(), props: ["forms": marked(heading: 0, side: nil).replacingOccurrences(of: "over = \"box\"", with: "over = \"box\"\nwobble = false")], says: "takes no `wobble`")
        assertRefused("size = [400, 400]\n\n[[shape]]\nkind = \"rect\"\nat = [1, 1]\nsize = [2, 2]\nover = \"x\"\n", props: [:], says: "a mark lies on a form")
        assertRefused("size = [400, 400]\n\n[[shape]]\nkind = \"limb\"\nfrom = [1, 1]\nto = [2, 2]\nwidth = 2\nfar = 5\n", props: [:], says: "only in a part of a member in depth")
    }

    /// `at` and `size` of a form are refused when the movie is read: a form is drawn as its skeleton stands in depth,
    /// and its flat pose is not where it is drawn. The refusal says what reads where it is seen.
    func testAtAndSizeOfAFormAreRefusedNamingJointSeen() {
        for what in ["at", "size"] {
            let reader = movie("arm", camera: true) + """

            [[shape]]
            kind = "disc"
            at = [0, 0]
            size = [4, 4]
            frame.\(what) = "= \(what)('f/arm')"
            """
            let words = what == "at" ? "place" : "size"
            assertRefused(reader, props: ["arm": arm], says: "`\(what)('f/arm')`: `f/arm` is a `limb` drawn in depth, which has no flat \(words): read where its part is seen with `joint_seen('f/upper')`")
        }
    }

    func testTheFormKindsAreListed() {
        let names = ShapeKinds.all.map(\.name)
        XCTAssertTrue(names.contains("ball") && names.contains("block"))
        XCTAssertTrue(ShapeKinds.listing.contains("ball "))
        XCTAssertTrue(ShapeKinds.listing.contains("block "))
    }
}
