import XCTest
@testable import LivenKit

/// A `frame.z` places a thing among the things beside it in each frame: the painter draws each frame in its own
/// order, kept on the sweep's row, while everything tied to the file (stagger, `clip`, `trace`, `op`, wobble) stays put.
final class DrawOrderInTimeTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-z-time-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    let head = "size = [400, 400]\nfps = 30\nend = 2\n"
    let swap = "= if t < 1 then 1 else -1"

    func scene(_ text: String, props: [String: String] = [:]) throws -> Scene {
        for (name, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(name).toml"))
        }
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func disc(_ id: String, _ color: String, _ more: String = "", size: Int = 100) -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"\(id)\"\ncolor = \"\(color)\"\nsize = \(size)\nat = [200, 200]\nshadow = false\n\(more)\n"
    }

    /// The color at a point of the frame drawn at `t`, as `#rrggbb`.
    func pixel(_ s: Scene, _ t: Double, x: Int = 200, y: Int = 200) throws -> String {
        let image = try s.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = w / 400
        let i = ((y * scale) * w + x * scale) * 4
        return String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2])
    }

    func index(_ s: Scene, _ name: String) -> Int {
        if case .shape(let n)? = s.named[name] { return n }
        XCTFail("no shape \(name)")
        return -1
    }

    /// The names in the order the frame at `t` draws them.
    func drawn(_ s: Scene, _ names: [String], at t: Double) -> [String] {
        let order = s.drawOrder(at: t) ?? Array(s.actors.indices)
        let place = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        return names.sorted { place[index(s, $0)]! < place[index(s, $1)]! }
    }

    /// A rigged member: a body and an arm, the arm's hand a slot.
    func figure(arm: String) -> String {
        """
        [group.body]
        joint = [0, 0]

        [group.arm]
        joint = [0, 0]
        \(arm)

        [slot.hand]
        at = [0, 0]
        size = [10, 10]
        in = "arm"

        [[shape]]
        kind = "disc"
        id = "torso"
        in = "body"
        color = "blue"
        size = 20
        at = [0, 0]

        [[shape]]
        kind = "disc"
        id = "upper"
        in = "arm"
        color = "red"
        size = 8
        at = [0, 0]

        [[shape]]
        kind = "disc"
        id = "belly"
        in = "body"
        color = "blue"
        size = 20
        at = [0, 0]

        [[shape]]
        kind = "disc"
        id = "fore"
        in = "arm"
        color = "red"
        size = 8
        at = [0, 0]
        """
    }

    let ball = """
    [[shape]]
    kind = "disc"
    id = "ball"
    color = "#ff0000"
    size = 100
    at = [0, 0]
    shadow = false
    """

    func testAnOrderThatSwaps() throws {
        let s = try scene(head + disc("red", "#ff0000", "frame = { z = \"\(swap)\" }") + disc("blue", "#0000ff"))
        XCTAssertEqual(try pixel(s, 0.5), "#ff0000")
        XCTAssertEqual(try pixel(s, 1.5), "#0000ff")
        XCTAssertEqual(s.drawOrder(at: 0.5), [1, 0])
        XCTAssertNil(s.drawOrder(at: 1.5), "the file's order again")
        // The layout says the same of its items, the shapes past the groups'.
        let layout = s.layout(at: 0.5)
        XCTAssertEqual(layout.drawOrder?.map { layout.items[$0].address }, ["shape[1]", "shape[0]"])
        XCTAssertNil(s.layout(at: 1.5).drawOrder)
        // Off the frames' grid the order is worked out from the poses.
        XCTAssertEqual(s.drawOrder(at: 0.51), [1, 0])
        XCTAssertEqual(try pixel(s, 0.51), "#ff0000")
    }

    func testASpritePassesAMoviesShape() throws {
        let s = try scene(head + "\n[[shape]]\ncast-member = \"ball\"\nid = \"b\"\nat = [200, 200]\nframe = { z = \"= if t < 1 then -1 else 1\" }\n"
                          + disc("table", "#0000ff"), props: ["ball": ball])
        XCTAssertEqual(try pixel(s, 0.5), "#0000ff", "the table is on top")
        XCTAssertEqual(try pixel(s, 1.5), "#ff0000", "the sprite has come in front")
    }

    func testAPartAndWhatItHoldsGoBehindTogether() throws {
        let s = try scene(head + "\n[[shape]]\ncast-member = \"fig\"\nid = \"f\"\nat = [200, 200]\n"
                          + disc("cup", "#00ff00", "in = \"f/hand\"", size: 6), props: ["fig": figure(arm: "frame = { z = \"\(swap)\" }")])
        let names = ["f/torso", "f/upper", "f/belly", "f/fore", "cup"]
        XCTAssertEqual(drawn(s, names, at: 0.5), ["f/torso", "f/belly", "f/upper", "f/fore", "cup"])
        XCTAssertEqual(drawn(s, names, at: 1.5), ["f/upper", "f/fore", "cup", "f/torso", "f/belly"])
    }

    func testNoZOrdersNothing() throws {
        let s = try scene(head + disc("red", "#ff0000", "frame = { at = \"= pose + [t, 0]\" }") + disc("blue", "#0000ff"))
        XCTAssertNil(s.depthOrder)
        for t in [0, 0.5, 1] { XCTAssertNil(s.drawOrder(at: t)) }
        XCTAssertNil(s.layout(at: 0.5).drawOrder, "the layout's own order")
    }

    func testPoseIsTheWrittenZ() throws {
        let s = try scene(head + disc("back", "#0000ff", "z = -1") + disc("framed", "#ff0000", "z = 3\nframe = { z = \"= pose - 5\" }"))
        XCTAssertEqual(drawn(s, ["back", "framed"], at: 0.5), ["framed", "back"], "3 - 5 is behind -1")
    }

    func testANonFiniteZIsRefused() {
        do {
            _ = try scene(head + disc("x", "#ff0000", "frame = { z = \"= 1 / (t - 1)\" }") + disc("y", "#0000ff"))
            XCTFail("not refused")
        } catch {
            XCTAssertTrue("\(error)".contains("frame.z"), "\(error)")
            XCTAssertTrue("\(error)".contains("a finite value"), "\(error)")
        }
    }

    func testTheKeptOrderIsTheWorkedOne() throws {
        let s = try scene(head + "\n[[shape]]\ncast-member = \"fig\"\nid = \"f\"\nat = [200, 200]\n"
                          + disc("cup", "#00ff00", "in = \"f/hand\"", size: 6) + disc("red", "#ff0000", "frame = { z = \"= sin(t * 6)\" }"),
                          props: ["fig": figure(arm: "frame = { z = \"= cos(t * 5)\" }")])
        let order = try XCTUnwrap(s.depthOrder)
        XCTAssertEqual(s.sweptFrames.count, 61)
        var swapped = 0
        for k in s.sweptFrames.indices {
            let t = Double(k) / 30
            let worked = order.frameOrder { thing in Scene.orderOf((try? s.posed(s.actor(Scene.target(thing)), t, strict: false))??.0) }
            XCTAssertEqual(s.sweptRow(t)?.order, worked, "frame \(k)")
            if worked != nil { swapped += 1 }
        }
        XCTAssertGreaterThan(swapped, 0)
    }

    func testOneWorkerAndManyGiveTheSameOrder() throws {
        let text = head + "\n[[shape]]\ncast-member = \"fig\"\nid = \"f\"\nat = [200, 200]\n"
            + disc("red", "#ff0000", "frame = { z = \"= sin(t * 6)\" }") + disc("blue", "#0000ff", "frame = { z = \"= cos(t * 4)\" }")
        let props = ["fig": figure(arm: "frame = { z = \"= sin(t * 3)\" }")]
        let one = try Cores.splitting(workers: 1) { try scene(text, props: props) }
        let many = try Cores.splitting(workers: 8, ignoringFloors: true) { try scene(text, props: props) }
        for k in 0...60 {
            let t = Double(k) / 30
            XCTAssertEqual(one.drawOrder(at: t), many.drawOrder(at: t), "frame \(k)")
        }
    }

    /// A group's light edges go before its first shape drawn in the frame: before `a` while `b` is in front, before
    /// `b` once its `frame.z` sends it behind.
    func testEdgesStartAtTheFirstShapeDrawn() throws {
        let group = "\n[group.pair]\nat = [0, 0]\n"
        let s = try scene(head + group + disc("a", "#ff0000", "in = \"pair\"\nedge = true")
                          + disc("b", "#0000ff", "in = \"pair\"\nedge = true\nframe = { z = \"= if t < 1 then 0 else -1\" }"))
        let a = index(s, "a"), b = index(s, "b")
        XCTAssertEqual(s.edgeStarts, [a: [a, b]])
        XCTAssertNil(s.drawOrder(at: 0.5))
        XCTAssertEqual(s.frameStarts(Array(s.actors.indices)).edge, [a: [a, b]])
        let late = try XCTUnwrap(s.drawOrder(at: 1.5))
        XCTAssertEqual(s.frameStarts(late).edge, [b: [b, a]], "behind `a` now, `b` is drawn first and so is its edge")
        XCTAssertEqual(drawn(s, ["a", "b"], at: 1.5), ["b", "a"])
    }

    /// A group's echo goes before its first shape drawn in the frame, which follows a swap.
    func testAnEchoStartsAtTheFirstShapeDrawn() throws {
        let group = "\n[group.pair]\nat = [0, 0]\necho = { count = 2, gap = 0.1 }\n"
        let s = try scene(head + group + disc("a", "#ff0000", "in = \"pair\"\nframe = { z = \"\(swap)\" }")
                          + disc("b", "#0000ff", "in = \"pair\""))
        let a = index(s, "a"), b = index(s, "b")
        XCTAssertEqual(s.echoStarts.keys.sorted(), [a])
        let early = try XCTUnwrap(s.drawOrder(at: 0.5))
        XCTAssertEqual(s.frameStarts(early).echo.keys.sorted(), [b], "`a` in front, so `b` is drawn first")
        XCTAssertNil(s.drawOrder(at: 1.5), "the file's order, and the kept starts, again")
        // The frame still draws: the echo's copies are behind both shapes.
        XCTAssertEqual(try pixel(s, 0.5), "#ff0000")
        XCTAssertEqual(try pixel(s, 1.5), "#0000ff")
    }

    /// Stagger, `clip`, `trace`, `op` and wobble are the file's: a `frame.z` moves none of them.
    func testWhatIsTiedToTheFileStaysPut() throws {
        func member(_ frame: String) -> String {
            """
            [[shape]]
            kind = "disc"
            id = "a"
            color = "red"
            size = 40
            at = [0, 0]
            \(frame)

            [[shape]]
            kind = "disc"
            id = "b"
            color = "blue"
            size = 40
            at = [10, 0]
            clip = "a"

            [[shape]]
            kind = "line"
            id = "c"
            from = [0, 0]
            to = [30, 0]
            stroke = "line"
            stroke_width = 4
            trace = "a"
            """
        }
        let text = head + "\n[style]\nname = \"\(TooledPreset.name)\"\n" + "\n[[shape]]\ncast-member = \"m\"\nid = \"u\"\nat = [200, 200]\nmove = { to = [240, 200], at = 0, dur = 2 }\n"
        let framed = try scene(text, props: ["m": member("frame = { z = \"\(swap)\" }")])
        let plain = try scene(text, props: ["m": member("")])
        XCTAssertNotNil(framed.drawOrder(at: 0.5), "the order does change")
        XCTAssertEqual(framed.actors.map(\.index), plain.actors.map(\.index))
        XCTAssertEqual(framed.actors.map(\.clip), plain.actors.map(\.clip))
        XCTAssertEqual(framed.actors.map { $0.trace?.shape }, plain.actors.map { $0.trace?.shape })
        XCTAssertEqual(framed.actors.map(\.operands), plain.actors.map(\.operands))
        XCTAssertEqual(framed.wobbleSeed, plain.wobbleSeed)
        XCTAssertFalse(framed.wobbleSeed.isEmpty, "tooled wobbles")
    }
}
