import XCTest
@testable import LivenKit

/// A `path` built by `op` and `of` from other shapes' outlines as they stand in each frame: each operation, an
/// operand that moves, the result's place on the canvas, what may clip to it, and what it refuses.
final class BooleanTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    private func scene(_ text: String) throws -> Drawing {
        try loadDrawing(text: "size = [400, 300]\nend = 5\n" + text, at: url)
    }

    private func pixels(_ d: Drawing, _ t: Double) throws -> (Int, Int) -> String {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = w / 400
        return { x, y in
            let i = ((y * scale) * w + x * scale) * 4
            return String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2])
        }
    }

    /// A hidden operand: a square `rect`, or a `disc`, named `id`.
    private func operand(_ id: String, _ kind: String = "rect", at: String, size: Int = 100, acts: String = "") -> String {
        "\n[[shape]]\nkind = \"\(kind)\"\nid = \"\(id)\"\n" + (kind == "rect" ? "radius = 0\n" : "") + "at = \(at)\nsize = [\(size), \(size)]\nhide = true\n\(acts)\n"
    }

    private func result(_ op: String, _ of: String, _ more: String = "") -> String {
        "\n[[shape]]\nkind = \"path\"\nid = \"made\"\nop = \"\(op)\"\nof = \(of)\ncolor = \"#ff0000\"\nshadow = false\n\(more)\n"
    }

    private let red = "#ff0000"

    func testEachOperationCombinesTheOutlinesInOrder() throws {
        // `a` covers x 100 to 200, `b` x 150 to 250, both y 100 to 200.
        let pair = operand("a", at: "[150, 150]") + operand("b", at: "[200, 150]")
        let ground = try pixels(try scene(""), 0)
        let left = (125, 150), both = (175, 150), right = (225, 150), outside = (300, 150)
        for (op, shows) in [("union", [true, true, true]), ("subtract", [true, false, false]),
                            ("intersect", [false, true, false]), ("exclude", [true, false, true])] {
            let px = try pixels(try scene(pair + result(op, "[\"a\", \"b\"]")), 0)
            for ((x, y), lit) in zip([left, both, right], shows) {
                XCTAssertEqual(px(x, y), lit ? red : ground(x, y), "\(op) at \(x)")
            }
            XCTAssertEqual(px(outside.0, outside.1), ground(outside.0, outside.1), op)
        }
        // A third operand is taken with the result of the first two: a disc bitten from the union's middle.
        let three = try pixels(try scene(pair + operand("hole", "disc", at: "[175, 150]", size: 20) + result("subtract", "[\"a\", \"hole\"]")), 0)
        XCTAssertEqual(three(175, 150), ground(175, 150))
        XCTAssertEqual(three(125, 150), red)
    }

    func testTheOperandsAreTakenAsTheyStandInEachFrame() throws {
        // A bite that slides off the plate: the plate's middle is missing at first and whole once it has gone.
        let s = try scene(operand("plate", at: "[200, 150]", size: 200)
            + operand("bite", "disc", at: "[200, 150]", size: 60, acts: "move = { at = 1, dur = 1, to = [400, 150] }")
            + result("subtract", "[\"plate\", \"bite\"]"))
        let ground = try pixels(try scene(""), 0)
        XCTAssertEqual(try pixels(s, 0.5)(200, 150), ground(200, 150))
        XCTAssertEqual(try pixels(s, 0.5)(120, 150), red)
        XCTAssertEqual(try pixels(s, 3)(200, 150), red)
        // The canvas finds it where its outline is, as big as it is.
        let layout = (s as! Scene).layout(at: 0.5)
        let o = try XCTUnwrap(layout.items[try XCTUnwrap(layout.index(of: try SceneFile.Address(parsing: "shape[2]")))].outline)
        XCTAssertEqual(o.x, 200, accuracy: 1e-6)
        XCTAssertEqual(o.w, 200, accuracy: 1e-6)
        XCTAssertEqual(o.h, 200, accuracy: 1e-6)
    }

    func testItFadesInStrokesAndClips() throws {
        let pair = operand("a", at: "[150, 150]") + operand("b", at: "[200, 150]")
        let s = try scene(pair + result("union", "[\"a\", \"b\"]", "appear = { at = 1 }"))
        let ground = try pixels(try scene(""), 0)
        XCTAssertEqual(try pixels(s, 0.5)(150, 150), ground(150, 150))
        XCTAssertEqual(try pixels(s, 3)(150, 150), red)
        // It draws on a stroke along its outline, and another shape may clip to it.
        _ = try scene(pair + result("union", "[\"a\", \"b\"]", "stroke = \"#00ff00\"\ndraw = { at = 1 }"))
        let cover = "\n[[shape]]\nkind = \"rect\"\nradius = 0\ncolor = \"#0000ff\"\nat = [200, 150]\nsize = [400, 300]\nshadow = false\nclip = \"made\"\n"
        let clipped = try pixels(try scene(pair + result("union", "[\"a\", \"b\"]", "hide = true") + cover), 0)
        XCTAssertEqual(clipped(125, 150), "#0000ff")
        XCTAssertEqual(clipped(300, 150), ground(300, 150))
    }

    func testARadiusRoundsTheCombinedOutlinesCorners() throws {
        // `a` covers x 100 to 200 and `b` x 150 to 250, both y 100 to 200; their union's top left corner is (100, 100).
        let pair = operand("a", at: "[150, 150]") + operand("b", at: "[200, 150]")
        let sharp = try pixels(try scene(pair + result("union", "[\"a\", \"b\"]")), 0)
        let round = try pixels(try scene(pair + result("union", "[\"a\", \"b\"]", "radius = 20")), 0)
        let ground = try pixels(try scene(""), 0)
        XCTAssertEqual(sharp(103, 103), red)
        XCTAssertEqual(round(103, 103), ground(103, 103))
        XCTAssertEqual(round(110, 110), red)
        XCTAssertEqual(round(200, 150), red)
        // The notch where the two squares' edges meet is not a corner of the union: its edges run straight on.
        XCTAssertEqual(round(175, 103), red)
    }

    func testWhatABooleanPathRefuses() {
        func message(_ text: String) -> String {
            do { _ = try scene(text); return "" } catch { return "\(error)" }
        }
        let pair = operand("a", at: "[150, 150]") + operand("b", at: "[200, 150]")
        XCTAssertEqual(message(pair + result("union", "[\"a\", \"b\"]", "at = [1, 1]")),
                       "`shape[2].at`: a path built by `op` stands where its operands do, so it takes no `at`; place and move them")
        XCTAssertEqual(message(pair + result("union", "[\"a\", \"b\"]", "move = { at = 1, to = [1, 1] }")),
                       "`shape[2].move`: a path built by `op` stands where its operands do, so it takes no `move`; place and move them")
        XCTAssertEqual(message(pair + result("join", "[\"a\", \"b\"]")),
                       "`shape[2].op` is one of union, subtract, intersect, exclude, not `join`")
        XCTAssertEqual(message(pair + result("union", "[\"a\"]")),
                       "`shape[2].of` is a list of two or more shapes' `id`s, combined in order")
        XCTAssertEqual(message(pair + result("union", "[\"a\", \"b\"]", "d = \"M 0 0 H 9\"")),
                       "`shape[2].op` beside `d`: a path is written with `d` or built with `op` and `of`")
        XCTAssertEqual(message(pair + "\n[[shape]]\nkind = \"path\"\nd = \"M 0 0 H 9\"\nat = [0, 0]\nsize = [9, 9]\nof = [\"a\", \"b\"]\n"),
                       "`shape[2].of` needs `op`: union, subtract, intersect or exclude")
        XCTAssertEqual(message(pair + result("union", "[\"a\", \"nowhere\"]")),
                       "`shape[2].of[1]` names `nowhere`, which no shape's `id` is (there are: a, b, made)")
        XCTAssertEqual(message(pair + result("union", "[\"a\", \"made\"]")),
                       "`shape[2].of[1]` names this path itself: a path is built from other shapes")
        XCTAssertEqual(message(pair + "\n[[shape]]\nkind = \"symbol\"\nid = \"word\"\nname = \"star.fill\"\nat = [0, 0]\nsize = 20\n" + result("union", "[\"a\", \"word\"]")),
                       "`shape[3].of[1]` names `word`, a `symbol`, which has no outline; a shape with an outline has one (`liven shapes`)")
        let loop = pair + result("union", "[\"a\", \"other\"]") + "\n[[shape]]\nkind = \"path\"\nid = \"other\"\nop = \"union\"\nof = [\"b\", \"made\"]\n"
        XCTAssertEqual(message(loop), "`shape[2].of` is built, through another path built by `op`, from itself")
        XCTAssertEqual(message(pair + result("union", "[\"a\", \"b\"]") + "\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [5, 5]\nmove = { at = 1, along = \"made\" }\n"),
                       "`shape[3].move.along` names `made`, a path built by `op`: a move travels along a path written with `d`")
    }

    // MARK: In a group and a cast member

    /// The bytes of the frame at `t`.
    private func bytes(_ d: Drawing, _ t: Double = 0) throws -> Data {
        try XCTUnwrap(try d.image(at: t, panels: []).dataProvider?.data as Data?)
    }

    func testAnOpPathInAGroupStandsWhereItsOperandsDo() throws {
        // Two discs in a group scaled by half and turned 30 degrees, and the path that takes the second from the first.
        let grouped = "\n[group.g]\nat = [300, 200]\nscale = 0.5\ntilt = 30\n"
            + operand("a", "disc", at: "[0, 0]", size: 160, acts: "in = \"g\"")
            + operand("b", "disc", at: "[60, 0]", size: 120, acts: "in = \"g\"")
            + result("subtract", "[\"a\", \"b\"]", "in = \"g\"")
        // The same discs placed in the frame by hand, where the group puts them, and the path in no group.
        let r = 30 * Double.pi / 180
        let bx: Double = 300 + 0.5 * (60 * cos(r)), by: Double = 200 + 0.5 * (60 * sin(r))
        let placed = operand("a", "disc", at: "[300, 200]", size: 80, acts: "tilt = 30")
            + operand("b", "disc", at: "[\(bx), \(by)]", size: 60, acts: "tilt = 30")
            + result("subtract", "[\"a\", \"b\"]")
        let inGroup = try scene(grouped), byHand = try scene(placed)
        XCTAssertEqual(try bytes(inGroup), try bytes(byHand))
        // And it is drawn: the first disc's far side is red, the bite out of it is the ground.
        let px = try pixels(inGroup, 0), ground = try pixels(try scene(""), 0)
        XCTAssertEqual(px(300 - 30, 200), red)
        XCTAssertEqual(px(Int(bx.rounded()), Int(by.rounded())), ground(Int(bx.rounded()), Int(by.rounded())))
    }

    func testAnOpPathInACastMemberUse() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-op-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        // Two squares that overlap in the middle; `exclude` keeps their two ends and leaves the middle out.
        let castMember = operand("a", at: "[-30, 0]") + operand("b", at: "[30, 0]") + result("exclude", "[\"a\", \"b\"]")
        try castMember.write(to: folder.appendingPathComponent("props/tile.toml"), atomically: true, encoding: .utf8)
        let text = "size = [400, 300]\nend = 5\n\n[[shape]]\ncast-member = \"tile\"\nat = [100, 150]\n\n[[shape]]\ncast-member = \"tile\"\nat = [300, 150]\n"
        let d = try loadDrawing(text: text, at: folder.appendingPathComponent("scene.toml"))
        let px = try pixels(d, 0), ground = try pixels(try scene(""), 0)
        for x in [100, 300] {
            XCTAssertEqual(px(x - 50, 150), red, "the left end of the use at \(x)")
            XCTAssertEqual(px(x + 50, 150), red, "the right end of the use at \(x)")
            XCTAssertEqual(px(x, 150), ground(x, 150), "the middle of the use at \(x)")
        }
        // `liven check`'s summary lists the path of each use, in its use.
        let summary = d.summary
        for use in ["tile#1", "tile#2"] {
            XCTAssertEqual(summary.filter { $0.hasPrefix("  path") && $0.contains("(in \(use))") }.count, 1, "\(use): \(summary)")
        }
    }

    func testAGroupsFadeAndHideReachAnOpPath() throws {
        let pair = operand("a", at: "[150, 150]", acts: "in = \"g\"") + operand("b", at: "[200, 150]", acts: "in = \"g\"")
        let made = result("union", "[\"a\", \"b\"]", "in = \"g\"")
        let fading = try scene("\n[group.g]\nat = [0, 0]\nappear = { at = 0, dur = 2, scale = 1 }\n" + pair + made)
        let half = try pixels(fading, 1)(150, 150)
        // Red over the ground at about half: each channel about half way from the ground's to red's.
        let ground = try pixels(try scene(""), 0)(150, 150)
        func channels(_ h: String) -> [Double] { [1, 3, 5].map { Double(Int(h.dropFirst($0).prefix(2), radix: 16)!) } }
        for (got, (from, to)) in zip(channels(half), zip(channels(ground), channels(red))) where from != to {
            XCTAssertEqual((got - from) / (to - from), 0.5, accuracy: 0.25, "faded \(half) over \(ground)")
        }
        XCTAssertEqual(try pixels(fading, 3)(150, 150), red)
        let hidden = try scene("\n[group.g]\nat = [0, 0]\nhide = true\n" + pair + made)
        XCTAssertEqual(try bytes(hidden), try bytes(try scene("")))
    }
}
