import XCTest
@testable import LivenKit

/// A cast member whose lines follow the scale it is used at (`lines = "scale"`), held to the style's line at the height it
/// is drawn at where it states its own (`height`), and one whose lines stay in the frame's pixels.
final class LineScaleTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-lines-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// A scene on a white ground using the cast member `bar` once, with `use` written on the use.
    private func scene(castMember: String, use: String) throws -> Drawing {
        try castMember.write(to: scratch.appendingPathComponent("props/bar.toml"), atomically: true, encoding: .utf8)
        let text = "size = [400, 300]\nend = 2\n[style]\nground = { color = \"#ffffff\", pattern = \"plain\" }\npalette = { edge = \"#ff0000\" }\n\n[[shape]]\ncast-member = \"bar\"\nat = [200, 150]\n\(use)"
        return try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.toml"))
    }

    /// A horizontal line 200 wide in the cast member's space, stroked black with butt caps.
    private func line(_ head: String, stroke: String = "6", extra: String = "") -> String {
        "\(head)\n[[shape]]\nkind = \"path\"\nd = \"M 0 1 L 200 1\"\nbox = [200, 2]\nat = [0, 0]\nsize = [200, 2]\nstroke = \"#000000\"\nstroke_width = \(stroke)\ncap = \"butt\"\nshadow = false\n\(extra)"
    }

    /// The frame at `t`, and a reader of whether the pixel at a point (in the scene's pixels) is dark.
    private func dark(_ d: Drawing, at t: Double = 0) throws -> (width: Int, height: Int, scale: Int, dark: (Int, Int) -> Bool, bytes: Data) {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = w / 400
        // Dark is black, not the edge's red.
        return (w, h, scale, { x, y in data[(y * w + x) * 4] < 128 && data[(y * w + x) * 4 + 1] < 128 }, Data(data))
    }

    /// How thick the stroke is down the column at `x`, in the scene's pixels.
    private func thickness(_ d: Drawing, at t: Double = 0, x: Int = 200) throws -> Double {
        let f = try dark(d, at: t)
        let count = (0..<f.height).filter { f.dark(x * f.scale, $0) }.count
        return Double(count) / Double(f.scale)
    }

    func testAFrameLinesCastMemberKeepsItsWidth() throws {
        XCTAssertEqual(try thickness(try scene(castMember: line(""), use: "scale = 0.5\n")), 6, accuracy: 1)
    }

    func testAScaleCastMemberStrokesInCastMemberortionWithNoHeight() throws {
        let half = try scene(castMember: line("lines = \"scale\""), use: "scale = 0.5\n")
        XCTAssertEqual(try thickness(half), 3, accuracy: 1)
        // A dash follows too: as many dashes along the halved line as along the whole one.
        func dashes(_ d: Drawing) throws -> Int {
            let f = try dark(d)
            let row = 150 * f.scale
            var runs = 0, was = false
            for x in 0..<f.width { let now = f.dark(x, row); if now && !was { runs += 1 }; was = now }
            return runs
        }
        let dashed = line("lines = \"scale\"", extra: "dash = [20, 10]\n")
        let whole = try dashes(try scene(castMember: dashed, use: "scale = 1\n"))
        XCTAssertEqual(try dashes(try scene(castMember: dashed, use: "scale = 0.5\n")), whole)
        let framedDashes = try dashes(try scene(castMember: dashed.replacingOccurrences(of: "lines = \"scale\"", with: ""), use: "scale = 0.5\n"))
        XCTAssertEqual(Double(framedDashes), Double(whole) / 2, accuracy: 1, "a dash in the frame's pixels does not follow")
        // A rect's corners keep their shape: a radius of 40 at half scale is drawn as 20.
        let rect = "lines = \"scale\"\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [200, 200]\nradius = 40\ncolor = \"#000000\"\nshadow = false\n"
        let corner = try dark(try scene(castMember: rect, use: "scale = 0.5\n"))
        // The frame's rect is 150 to 250 across and 100 to 200 down; a corner of 20 leaves (158, 108) inside and
        // (153, 103) outside, where one of 40 would leave both outside.
        XCTAssertTrue(corner.dark(158 * corner.scale, 108 * corner.scale))
        XCTAssertFalse(corner.dark(153 * corner.scale, 103 * corner.scale))
        let framed = try dark(try scene(castMember: rect.replacingOccurrences(of: "lines = \"scale\"", with: ""), use: "scale = 0.5\n"))
        XCTAssertFalse(framed.dark(158 * framed.scale, 108 * framed.scale))
        // A polygon's radius keeps its shape the same way: a square on its corner, 200 across in the cast member and 100 in
        // the frame, its top corner at (200, 100). A radius of 40 at half scale is 20, whose arc tops out near 108;
        // one of 40 in the frame's pixels near 117.
        let polygon = "lines = \"scale\"\n[[shape]]\nkind = \"polygon\"\nsides = 4\nat = [0, 0]\nsize = [200, 200]\nradius = 40\ncolor = \"#000000\"\nshadow = false\n"
        let rounded = try dark(try scene(castMember: polygon, use: "scale = 0.5\n"))
        XCTAssertTrue(rounded.dark(200 * rounded.scale, 112 * rounded.scale))
        XCTAssertFalse(rounded.dark(200 * rounded.scale, 105 * rounded.scale))
        let flat = try dark(try scene(castMember: polygon.replacingOccurrences(of: "lines = \"scale\"", with: ""), use: "scale = 0.5\n"))
        XCTAssertFalse(flat.dark(200 * flat.scale, 112 * flat.scale))
    }

    func testAMoveAlongARoundedPathTravelsTheOutlineDrawn() throws {
        // A square 200 across with a radius of 80, drawn at half scale: its corners are 40 in the frame, and the
        // rounded outline starts where its closing corner's arc ends, 40 along the top of a 100 px square, which is
        // (-20, -100) about the center in the cast member's space. A track rounded by 80 in the frame's pixels would be held
        // to half the side and start at the top's middle, (0, -100).
        let castMember = "lines = \"scale\"\n[[shape]]\nkind = \"path\"\nid = \"track\"\nd = \"M 0 0 H 200 V 200 H 0 Z\"\nbox = [200, 200]\nradius = 80\nstroke = \"#000000\"\nat = [0, 0]\nsize = [200, 200]\n[[shape]]\nkind = \"disc\"\nid = \"dot\"\nsize = [10, 10]\nat = [0, 0]\nmove = { at = 0, dur = 1, along = \"track\", ease = \"linear\" }\n"
        let s = try scene(castMember: castMember, use: "id = \"half\"\nscale = 0.5\n")
        let run = try XCTUnwrap(s.run(of: .named("half/dot"), key: "at"))
        guard case .point(let x, let y)? = run.values.last ?? nil else { return XCTFail("\(run.values.last as Any)") }
        XCTAssertEqual(x, -20, accuracy: 0.01)
        XCTAssertEqual(y, -100, accuracy: 0.01)
    }

    func testTheFloorHolds() throws {
        let head = "lines = \"scale\"\nheight = 240"
        XCTAssertEqual(try thickness(try scene(castMember: line(head, stroke: "\"line\""), use: "scale = 0.4\n")), 4, accuracy: 1)
        XCTAssertEqual(try thickness(try scene(castMember: line(head, stroke: "6"), use: "scale = 0.4\n")), 4, accuracy: 1)
        // The numbers themselves: the line factor, and the edge's width and offset at 96 px.
        let s = try XCTUnwrap(try scene(castMember: line(head, extra: "edge = true\n"), use: "scale = 0.4\n") as? Scene)
        let n = try XCTUnwrap(s.actors.firstIndex { $0.shape != nil })
        let pose = try XCTUnwrap(s.framePose(s.actors[n], 0)).0
        let l = s.lineScale(s.actors[n], pose, 0)
        XCTAssertEqual(l.frame, 4.0 / 6, accuracy: 1e-12)
        XCTAssertEqual(l.edge, 2.5, accuracy: 1e-12)
        XCTAssertEqual(l.offset[0], 2, accuracy: 1e-12)
        XCTAssertEqual(l.offset[1], 2.5, accuracy: 1e-12)
        // Above its height the line follows the scale alone.
        let big = try XCTUnwrap(try scene(castMember: line(head), use: "scale = 2\n") as? Scene)
        let m = try XCTUnwrap(big.actors.firstIndex { $0.shape != nil })
        XCTAssertEqual(big.lineScale(big.actors[m], try XCTUnwrap(big.framePose(big.actors[m], 0)).0, 0).frame, 2, accuracy: 1e-12)
    }

    func testAnimatedScaleIsReadEachFrame() throws {
        let d = try scene(castMember: line("lines = \"scale\""), use: "move = { at = 0, dur = 1, scale = 0.5 }\n")
        XCTAssertEqual(try thickness(d, at: 0), 6, accuracy: 1)
        XCTAssertEqual(try thickness(d, at: 1.5), 3, accuracy: 1)
    }

    func testAFlippedUseStrokesAsAnUnflippedOne() throws {
        let castMember = line("lines = \"scale\"")
        XCTAssertEqual(try thickness(try scene(castMember: castMember, use: "scale = [-0.5, 0.5]\n")), 3, accuracy: 1)
        XCTAssertEqual(try thickness(try scene(castMember: castMember, use: "scale = [-0.5, 0.5]\n")), try thickness(try scene(castMember: castMember, use: "scale = 0.5\n")))
    }

    func testAScaleOneUseDrawsAsBefore() throws {
        let rect = "\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [200, 120]\nradius = 30\ncolor = \"#3366cc\"\nstroke = \"#000000\"\nstroke_width = 8\ndash = [12, 6]\nshadow = false\n"
        let follows = try dark(try scene(castMember: "lines = \"scale\"" + rect + line("", extra: ""), use: "scale = 1\n")).bytes
        let framed = try dark(try scene(castMember: "lines = \"frame\"" + rect + line("", extra: ""), use: "scale = 1\n")).bytes
        let plain = try dark(try scene(castMember: rect + line("", extra: ""), use: "scale = 1\n")).bytes
        XCTAssertEqual(follows, framed)
        XCTAssertEqual(framed, plain)
    }

    func testRefusals() {
        func refusal(_ head: String) -> String {
            do { _ = try scene(castMember: line(head), use: "scale = 1\n"); return "" } catch { return "\(error)" }
        }
        XCTAssertEqual(refusal("lines = \"wide\""), "cast member `bar`: `lines` is `scale`, its lines following the scale it is used at, or `frame`, their width in the frame's pixels")
        XCTAssertEqual(refusal("height = 0"), "cast member `bar`: `height` is the height in pixels it is drawn at, a number above 0")
    }

    // MARK: Forms, a use's size and shedding

    /// The widths the lines are written at, in the cast member's space, so a drawing says which it holds: an actor keeps
    /// its box, not its `id`.
    private let full = 200.0, small = 180.0, mark = 160.0, stitch = 120.0

    /// A line `width` wide with the id `id`, stroked at the style's line and edged, as a `[[shape]]` of `table`.
    private func formLine(_ table: String, id: String, width: Double = 200, extra: String = "") -> String {
        let w = CastMembers.written(width)
        return "\n[[\(table)]]\nkind = \"path\"\nid = \"\(id)\"\nd = \"M 0 1 L \(w) 1\"\nbox = [\(w), 2]\nat = [0, 0]\nsize = [\(w), 2]\nstroke = \"#000000\"\nstroke_width = \"line\"\ncap = \"butt\"\nedge = true\nshadow = false\n\(extra)"
    }

    /// Table T01's castMember: lines that follow its scale, drawn at 240, with a `small` form for a use under 80 and a
    /// `mark` form for one under 32, each one line named for its form.
    private var sized: String {
        "lines = \"scale\"\nheight = 240\n" + formLine("shape", id: "full", width: full)
            + "\n[form.small]\nheight = 48\nunder = 80\n" + formLine("form.small.shape", id: "small", width: small)
            + "\n[form.mark]\nheight = 24\nunder = 32\n" + formLine("form.mark.shape", id: "mark", width: mark)
    }

    /// The widths of the lines a use of the cast member draws, in the cast member's space.
    private func drawn(_ d: Drawing) throws -> [Double] {
        try XCTUnwrap(d as? Scene).actors.filter { $0.shape != nil }.map(\.w)
    }

    func testTheSizesTable() throws {
        let rows: [(size: Double, form: Double, height: Double, line: Double, edge: Double, offset: [Double])] = [
            (240, full, 240, 6, 4, [3, 3.5]), (96, full, 240, 4, 2.5, [2, 2.5]), (48, small, 48, 1.5, 1, [0.75, 1]), (24, mark, 24, 1, 0.75, [0.5, 0.75]),
        ]
        for row in rows {
            let d = try scene(castMember: sized, use: "size = \(row.size)\n")
            XCTAssertEqual(try drawn(d), [row.form], "at \(row.size)")
            let s = try XCTUnwrap(d as? Scene)
            let n = try XCTUnwrap(s.actors.firstIndex { $0.shape != nil })
            let l = s.lineScale(s.actors[n], try XCTUnwrap(s.framePose(s.actors[n], 0)).0, 0)
            // The stroke is the style's line at the form's height, times the factor handed to the shape.
            let line: Double = Style().drawing.line(at: row.height) * l.frame
            XCTAssertEqual(line, row.line, accuracy: 1e-12, "line at \(row.size)")
            XCTAssertEqual(l.edge, row.edge, accuracy: 1e-12, "edge at \(row.size)")
            XCTAssertEqual(l.offset[0], row.offset[0], accuracy: 1e-12, "offset at \(row.size)")
            XCTAssertEqual(l.offset[1], row.offset[1], accuracy: 1e-12, "offset at \(row.size)")
            XCTAssertEqual(try thickness(d), row.line, accuracy: 1, "drawn at \(row.size)")
        }
    }

    /// A cast member taller than the style's `[drawing]` height keeps its lines as fine as they are for its height: drawn
    /// small, its line's floor is a thing of 240's at the same scale, in the proportion 240 is of its own height,
    /// not the line of a thing as tall as it is drawn, which would block a tall figure's small parts up.
    func testATallCastMembersFloorKeepsItsLinesFine() throws {
        let d = Style().drawing
        let tall = line("height = 480\nlines = \"scale\"", stroke: "\"line\"")
        func factor(_ use: String) throws -> Double {
            let s = try XCTUnwrap(try scene(castMember: tall, use: use) as? Scene)
            let n = try XCTUnwrap(s.actors.firstIndex { $0.shape != nil })
            return s.lineScale(s.actors[n], try XCTUnwrap(s.framePose(s.actors[n], 0)).0, 0).frame
        }
        // At its own height, as written.
        XCTAssertEqual(try factor("size = 480\n"), 1, accuracy: 1e-12)
        // At 96, a scale of 0.2: the floor of a 240 thing at 0.2, 48 px, halved, since 240 is half of 480, which is
        // below the scale itself, so the scale holds.
        XCTAssertEqual(try factor("size = 96\n"), max(0.2, d.line(at: 48) / d.line(at: 240) * 0.5), accuracy: 1e-12)
        XCTAssertLessThan(try factor("size = 96\n"), d.line(at: 96) / d.line(at: 480), "not the floor of a thing 96 px tall")
        // Drawn: 6 px at its height, 1.2 px at 96, where a 96 px object's line is 4.
        XCTAssertEqual(try thickness(try scene(castMember: tall, use: "size = 96\n")), 1.2, accuracy: 1)
    }

    func testTheFormIsChosenByUnder() throws {
        for (size, form) in [(100, full), (79, small), (40, small), (31, mark), (10, mark)] {
            XCTAssertEqual(try drawn(try scene(castMember: sized, use: "size = \(size)\n")), [form], "at \(size)")
        }
        // With no size and no scale, the full form at its own height.
        XCTAssertEqual(try drawn(try scene(castMember: sized, use: "")), [full])
    }

    func testScaleWithHeightChoosesAForm() throws {
        let d = try scene(castMember: sized, use: "scale = 0.2\n")
        XCTAssertEqual(try drawn(d), [small])
        // A scale is of the full form: 0.2 of 240 is the small form's own 48, drawn at 1.
        XCTAssertEqual(try thickness(d), 3, accuracy: 1)
    }

    func testSizeRefusals() {
        func refusal(_ castMember: String, _ use: String) -> String {
            do { _ = try scene(castMember: castMember, use: use); return "" } catch { return "\(error)" }
        }
        XCTAssertEqual(refusal(sized, "size = 96\nscale = 0.5\n"), "`shape[0].size`: a use's size is its height, and it sets the scale, so it cannot stand beside `scale`")
        XCTAssertEqual(refusal(sized, "size = 96\nfit = [100, 100]\n"), "`shape[0].size`: a use's size is its height, and it sets the scale, so it cannot stand beside `fit`")
        XCTAssertEqual(refusal(line(""), "size = 96\n"), "`shape[0].size`: the cast member `bar` states no `height`, so a size cannot set the scale it is drawn at")
        XCTAssertEqual(refusal(sized, "size = 0\n"), "`shape[0].size` is the height in pixels the use is drawn at, a number above 0")
        XCTAssertEqual(refusal("[form.small]\nheight = 48\nunder = 80\n" + formLine("form.small.shape", id: "small"), "size = 40\n"),
                       "cast member `bar`: a cast member with forms states its own `height`, the height its full form is drawn at")
        XCTAssertEqual(refusal("height = 240\n[form.small]\nheight = 48\n" + formLine("form.small.shape", id: "small"), "size = 40\n"),
                       "cast member `bar`: `form.small.under` is the height in pixels a use is under when it takes this form, a number above 0")
        XCTAssertEqual(refusal("height = 240\n[form.small]\nheight = 48\nunder = 80\n", "size = 40\n"),
                       "cast member `bar`: `form.small` has no `[[form.small.shape]]`: a form draws at least one shape")
    }

    func testShedBelow() throws {
        let castMember = "lines = \"scale\"\nheight = 240\n" + formLine("shape", id: "body") + formLine("shape", id: "stitch", width: stitch, extra: "shed_below = 160\n")
        XCTAssertEqual(try drawn(try scene(castMember: castMember, use: "size = 240\n")), [full, stitch])
        XCTAssertEqual(try drawn(try scene(castMember: castMember, use: "size = 96\n")), [full])
        // With no height known, nothing is shed.
        XCTAssertEqual(try drawn(try scene(castMember: castMember, use: "")), [full, stitch])
        // A shed shape a kept one names is refused, naming both.
        let clipped = "lines = \"scale\"\nheight = 240\n" + formLine("shape", id: "body", extra: "clip = \"stitch\"\n") + formLine("shape", id: "stitch", extra: "shed_below = 160\n")
        do {
            _ = try scene(castMember: clipped, use: "size = 96\n")
            XCTFail("a shed shape named by a clip is refused")
        } catch {
            XCTAssertEqual("\(error)", "`cast member bar: shape[0]` names `stitch`, the shape `cast member bar: shape[1]`, which its `shed_below` leaves out of a use 96 px tall")
        }
    }

    /// The Tooled example, one flamingo cast member at 320, 160 and 96 px: it loads, its three uses are laid out, and the
    /// wing's feathers are drawn in the two larger and shed from the 96 px one.
    func testTheTooledExampleDraws() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/tooled.liven"))
        let scene = try XCTUnwrap(drawing as? Scene)
        let layout = scene.layout(at: scene.until)
        let uses = layout.items.indices.filter { if case .castMember(_, "flamingo") = layout.items[$0].kind { return true }; return false }
        XCTAssertEqual(uses.count, 3)
        let counts = uses.map { use in layout.items.filter { $0.use == use }.count }
        XCTAssertEqual(counts, [12, 12, 11])
        let names = uses.map { use -> String in
            guard case .castMember(let group, _) = layout.items[use].kind else { return "" }
            return group
        }
        XCTAssertNotNil(drawing.runKeys(of: .named(names[0] + "/feathers")))
        XCTAssertNotNil(drawing.runKeys(of: .named(names[1] + "/feathers")))
        XCTAssertNil(drawing.runKeys(of: .named(names[2] + "/feathers")))
    }
}
