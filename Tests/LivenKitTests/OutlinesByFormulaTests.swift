import XCTest
@testable import LivenKit

/// Outlines a `frame` formula changes in each frame: a two-ended shape's ends, drawn as the same shape written at
/// those ends would be, with what is refused beside them.
final class OutlinesByFormulaTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/outlines-by-formula.toml")
    let head = "size = [400, 300]\nfps = 30\nend = 1\n"

    func scene(_ body: String) throws -> Scene {
        guard let s = try loadDrawing(text: head + body, at: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    /// The frame at `t` of a movie of `body`, as bytes.
    func bytes(_ body: String, at t: Double, line: UInt = #line) throws -> Data {
        let d = try loadDrawing(text: head + body, at: url)
        return try XCTUnwrap(try d.image(at: t, panels: []).dataProvider?.data as Data?, line: line)
    }

    func refusal(_ body: String, line: UInt = #line) -> String {
        do {
            _ = try scene(body)
            XCTFail("not refused:\n\(body)", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    /// A shape of `kind` with its ends and `keys`, drawn plain so only its outline is compared.
    func twoEnded(_ kind: String, from: String, to: String, _ keys: String = "") -> String {
        let paint = kind == "limb" ? "width = [24, 10]\ncolor = \"blue\"\nstroke = \"red\"\nstroke_width = 2" : "stroke = \"red\"\nstroke_width = 6"
        return "\n[[shape]]\nkind = \"\(kind)\"\nid = \"bone\"\nshadow = false\nwobble = false\nfrom = \(from)\nto = \(to)\n\(paint)\n\(keys)\n"
    }

    /// Where the formula below puts the ends at `t`.
    func ends(_ t: Double) -> (from: String, to: String) {
        ("[\(100 + t * 60), 200]", "[300, \(200 + t * 40)]")
    }

    let moving = "frame = { from = \"= [100 + t * 60, 200]\", to = \"= [300, 200 + t * 40]\" }"

    func testALimbsEndsByFormulaDrawAsTheLimbWrittenAtThem() throws {
        for kind in ["limb", "line"] {
            let byFormula = twoEnded(kind, from: "[10, 10]", to: "[40, 60]", moving)
            for frame in [0, 15, 30] {
                let t = Double(frame) / 30
                let e = ends(t)
                XCTAssertEqual(try bytes(byFormula, at: t), try bytes(twoEnded(kind, from: e.from, to: e.to), at: t), "\(kind) at frame \(frame)")
            }
            XCTAssertNotEqual(try bytes(byFormula, at: 1), try bytes(twoEnded(kind, from: "[10, 10]", to: "[40, 60]"), at: 1), "the formula moves the \(kind)")
        }
    }

    func testAnEndNoFormulaSetsStaysWhereTheActsHaveIt() throws {
        // `pose` is the end as written, so only the `to` end moves, 50 px down.
        let byFormula = twoEnded("limb", from: "[100, 100]", to: "[300, 120]", "frame = { to = \"= pose + [0, 50]\" }")
        XCTAssertEqual(try bytes(byFormula, at: 0.5), try bytes(twoEnded("limb", from: "[100, 100]", to: "[300, 170]"), at: 0.5))
        let s = try scene(byFormula)
        guard case .point(let x, let y)? = s.run(of: .named("bone"), key: "from")?.value(at: 0.5) else { return XCTFail("no `from`") }
        XCTAssertEqual(x, 100, accuracy: 1e-9)
        XCTAssertEqual(y, 100, accuracy: 1e-9)
        XCTAssertEqual(s.run(of: .named("bone"), key: "to")?.value(at: 0.5), .point(300, 170))
    }

    func testTheHitBoxFollowsTheEnds() throws {
        let s = try scene(twoEnded("limb", from: "[10, 10]", to: "[40, 60]", moving))
        let outline = try XCTUnwrap(s.layout(at: 1).items.first { $0.kind == .shape("limb") }?.outline)
        XCTAssertEqual(outline.x, 230, accuracy: 1e-9)
        XCTAssertEqual(outline.y, 220, accuracy: 1e-9)
        XCTAssertEqual(outline.w, hypot(140, 40), accuracy: 1e-9)
        XCTAssertEqual(outline.tilt, atan2(40, 140) * 180 / .pi, accuracy: 1e-9)
    }

    func testAPlaceGivenBesideTheEndsIsRefused() {
        for key in ["at = \"= [1, 2]\"", "size = \"= [1, 2]\"", "tilt = \"= 10\""] {
            let name = String(key.prefix { $0 != " " })
            let error = refusal(twoEnded("limb", from: "[10, 10]", to: "[40, 60]", "frame = { from = \"= [0, 0]\", \(key) }"))
            XCTAssertTrue(error.contains("frame.\(name)") && error.contains("a limb whose `frame` sets its ends takes no `frame.\(name)`"), error)
        }
        let pivoted = refusal(twoEnded("line", from: "[10, 10]", to: "[40, 60]", "pivot = \"top\"\nframe = { to = \"= [0, 0]\" }"))
        XCTAssertTrue(pivoted.contains("a line whose `frame` sets its ends takes no `pivot`"), pivoted)
        // A place by formula alone, with no ends, is as it was.
        XCTAssertNoThrow(try scene(twoEnded("line", from: "[10, 10]", to: "[40, 60]", "frame = { at = \"= pose + [t, 0]\" }")))
    }

    func testAKindWithNoEndsTakesNone() {
        let error = refusal("\n[[shape]]\nkind = \"rect\"\nat = [100, 100]\nsize = 40\nframe = { from = \"= [0, 0]\" }\n")
        XCTAssertTrue(error.contains("has no `from` a formula sets"), error)
        let line = refusal(twoEnded("line", from: "[10, 10]", to: "[40, 60]", "frame = { width = \"= [1, 2]\" }"))
        XCTAssertTrue(line.contains("has no `width` a formula sets"), line)
    }

    // MARK: - A limb's widths and swell

    /// A limb from (80, 150) to (320, 150) with `keys`, named `bone`.
    func bone(_ keys: String, width: String = "[24, 10]", swell: String = "0") -> String {
        "\n[[shape]]\nkind = \"limb\"\nid = \"bone\"\nshadow = false\nwobble = false\nfrom = [80, 150]\nto = [320, 150]\nwidth = \(width)\nswell = \(swell)\ncolor = \"blue\"\nstroke = \"red\"\nstroke_width = 2\n\(keys)\n"
    }

    let widening = "frame = { width = \"= [20 + t * 40, 12]\", swell = \"= 4 * t\" }"

    func testALimbsWidthAndSwellByFormulaDrawAsTheLimbWrittenWithThem() throws {
        for frame in [0, 15, 30] {
            let t = Double(frame) / 30
            XCTAssertEqual(try bytes(bone(widening), at: t), try bytes(bone("", width: "[\(20 + t * 40), 12]", swell: "\(4 * t)"), at: t), "frame \(frame)")
        }
        XCTAssertNotEqual(try bytes(bone(widening), at: 1), try bytes(bone(""), at: 1), "the formula changes the limb")
        // A swell of one number is both sides'; `pose` is the written widths and swell as points.
        let s = try scene(bone(widening))
        XCTAssertEqual(s.run(of: .named("bone"), key: "swell")?.value(at: 1), .point(4, 4))
        XCTAssertEqual(try ValueText.eval("= pose", scene: s, at: 1, thing: "bone", key: "width"), "[24, 10]")
    }

    func testAWidthInAScaledGroupDrawsAsTheLimbWrittenInIt() throws {
        let group = "\n[group.arm]\nat = [200, 150]\nscale = 2\n"
        let member = { (keys: String, width: String) in
            "\n[[shape]]\nkind = \"limb\"\nin = \"arm\"\nshadow = false\nwobble = false\nfrom = [-60, 0]\nto = [60, 0]\nwidth = \(width)\ncolor = \"blue\"\n\(keys)\n"
        }
        XCTAssertEqual(try bytes(group + member("frame = { width = \"= [10 + t * 20, 6]\" }", "[8, 6]"), at: 1),
                       try bytes(group + member("", "[30, 6]"), at: 1))
    }

    func testAClipByAChangingLimbFollowsIt() throws {
        let disc = "\n[[shape]]\nkind = \"disc\"\nshadow = false\nat = [200, 150]\nsize = 200\ncolor = \"green\"\nclip = \"bone\"\n"
        XCTAssertEqual(try bytes(bone("hide = true\n" + widening) + disc, at: 1),
                       try bytes(bone("hide = true", width: "[60, 12]", swell: "4") + disc, at: 1))
    }

    func testAnOpOverAChangingLimbFollowsIt() throws {
        let ball = "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\nhide = true\nat = [320, 150]\nsize = 40\n"
        let union = "\n[[shape]]\nkind = \"path\"\nshadow = false\nop = \"union\"\nof = [\"bone\", \"ball\"]\ncolor = \"green\"\n"
        let byFormula = bone("hide = true\n" + widening) + ball + union
        let written = bone("hide = true", width: "[60, 12]", swell: "4") + ball + union
        XCTAssertEqual(try bytes(byFormula, at: 1), try bytes(written, at: 1))
        let a = try scene(byFormula), b = try scene(written)
        let box = { (s: Scene) in s.layout(at: 1).items.last { $0.kind == .shape("path") }?.outline }
        XCTAssertEqual(box(a), box(b))
    }

    // MARK: - A path written through points

    /// `data` written out as SVG path data, every number at full precision, so the path it writes is the same outline.
    func svg(_ data: PathData) -> String {
        func p(_ q: CGPoint) -> String { "\(Double(q.x)) \(Double(q.y))" }
        var out = ""
        for sub in data.subpaths {
            out += "M \(p(sub.start))"
            for s in sub.segments {
                switch s {
                case .line(let q): out += " L \(p(q))"
                case .quad(let c, let q): out += " Q \(p(c)) \(p(q))"
                case .cubic(let c1, let c2, let q): out += " C \(p(c1)) \(p(c2)) \(p(q))"
                }
            }
            if sub.closed { out += " Z" }
        }
        return out
    }

    /// A path in a 100 by 120 box with `keys`, painted so its fill and its line are both compared.
    func path(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"path\"\nshadow = false\nwobble = false\nat = [200, 150]\nsize = [200, 240]\nbox = [100, 120]\ncolor = \"blue\"\nstroke = \"red\"\nstroke_width = 3\n\(keys)\n"
    }

    typealias Through = PathShape.Through

    /// List L02's chest, brim and palm, and an open path through three smooth points.
    let throughs: [(name: String, keys: String, through: Through)] = {
        func pts(_ p: [[Double]]) -> [CGPoint] { p.map { CGPoint(x: $0[0], y: $0[1]) } }
        let chest = [[16, 0], [84, 0], [98, 46], [80, 120], [20, 120], [2, 46]].map { $0.map(Double.init) }
        let brim = [[0, 20], [60, 0], [120, 20], [60, 40]].map { $0.map(Double.init) }
        let palm = [[10, 0], [70, 0], [80, 50], [50, 90], [0, 60]].map { $0.map(Double.init) }
        let open = [[10, 100], [50, 10], [90, 100]].map { $0.map(Double.init) }
        return [
            ("chest", "through = [[16, 0], [84, 0], [98, 46], [80, 120], [20, 120], [2, 46]]\njoins = [14, 14, \"smooth\", \"corner\", \"corner\", \"smooth\"]",
             Through(points: pts(chest), joins: [.round(14), .round(14), .smooth, .corner, .corner, .smooth], closed: true)),
            ("brim", "through = [[0, 20], [60, 0], [120, 20], [60, 40]]\njoins = \"smooth\"",
             Through(points: pts(brim), joins: Array(repeating: .smooth, count: 4), closed: true)),
            ("palm", "through = [[10, 0], [70, 0], [80, 50], [50, 90], [0, 60]]\njoins = 8",
             Through(points: pts(palm), joins: Array(repeating: .round(8), count: 5), closed: true)),
            ("open", "through = [[10, 100], [50, 10], [90, 100]]\njoins = \"smooth\"\nclosed = false",
             Through(points: pts(open), joins: Array(repeating: .smooth, count: 3), closed: false)),
        ]
    }()

    func testAPathThroughPointsDrawsAsItsOutlineWrittenAsData() throws {
        for (name, keys, through) in throughs {
            let data = through.data(through.points)
            XCTAssertEqual(try bytes(path(keys), at: 0), try bytes(path("d = \"\(svg(data))\""), at: 0), name)
            // The segments are fixed by the joins: an edge each, and a round more for each round not at an open end.
            let rounds = through.joins.indices.filter { if case .round = through.join($0) { return true } else { return false } }.count
            XCTAssertEqual(data.subpaths.count, 1, name)
            XCTAssertEqual(data.subpaths[0].segments.count, (through.closed ? through.points.count : through.points.count - 1) + rounds, name)
            XCTAssertEqual(data.subpaths[0].closed, through.closed, name)
        }
        // The chest: six edges and two rounds; the palm: five and five; the open path: two edges and no round.
        XCTAssertEqual(throughs.map { $0.through.data($0.through.points).subpaths[0].segments.count }, [8, 4, 10, 2])
    }

    func testARoundIsHeldToHalfAnEdgeAndARoundOfNothingIsKept() {
        // A square's corner rounded far past its sides: the round's ends stand at the middle of each side.
        let r = Through.round(CGPoint(x: 0, y: 100), CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), radius: 1000)
        XCTAssertEqual(r.into, CGPoint(x: 0, y: 50))
        XCTAssertEqual(r.out, CGPoint(x: 50, y: 0))
        // A round of radius 10 at a right angle: its ends 10 along each side, its handles 4/3·tan(22.5°)·10 long.
        let ten = Through.round(CGPoint(x: 0, y: 100), CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), radius: 10)
        XCTAssertEqual(Double(ten.into.y), 10, accuracy: 1e-9)
        XCTAssertEqual(Double(ten.out.x), 10, accuracy: 1e-9)
        XCTAssertEqual(Double(ten.c1.y), 10 - 4.0 / 3.0 * tan(.pi / 8) * 10, accuracy: 1e-9)
        let square = [CGPoint(x: 0, y: 0), CGPoint(x: 100, y: 0), CGPoint(x: 100, y: 100), CGPoint(x: 0, y: 100)]
        let none = Through(points: square, joins: Array(repeating: .round(0), count: 4), closed: true)
        XCTAssertEqual(none.data(square).subpaths[0].segments.count, 8, "a round of 0 is a segment of no length, never dropped")
        // Points moved into a straight line keep every segment too.
        let flat = square.map { CGPoint(x: $0.x, y: 0) }
        XCTAssertEqual(Through(points: square, joins: Array(repeating: .round(5), count: 4), closed: true).data(flat).subpaths[0].segments.count, 8)
    }

    func testWhatAPathThroughPointsRefuses() {
        let refusals = [
            ("through = [[0, 0], [10, 0]]\nd = \"M 0 0 L 1 1\"", "beside `d`: a path is written with `d`, built with `op` and `of`, or written through points in `through`"),
            ("through = [[0, 0], [10, 0]]\nop = \"union\"\nof = [\"a\", \"b\"]", "beside `op`"),
            ("d = \"M 0 0 L 1 1\"\njoins = \"smooth\"", "joins` needs `through`"),
            ("d = \"M 0 0 L 1 1\"\nclosed = false", "needs `through`"),
            ("through = [[0, 0]]", "a list of 2 to 256 points `[x, y]` in the path's box, not 1 point"),
            ("through = [" + Array(repeating: "[0, 0]", count: 257).joined(separator: ", ") + "]", "not 257 points"),
            ("through = [[0, 0], [10, 0], [5]]", "a list of 2 to 256 points"),
            ("through = [[0, 0], [10, 0], [5, 5]]\njoins = [\"corner\", \"smooth\"]", "one join for each of the 3 points, not 2"),
            ("through = [[0, 0], [10, 0], [5, 5]]\njoins = \"sharp\"", "\"corner\", \"smooth\" or a radius from 0 up"),
            ("through = [[0, 0], [10, 0], [5, 5]]\njoins = -2", "\"corner\", \"smooth\" or a radius from 0 up"),
        ]
        for (keys, expected) in refusals {
            let error = refusal(path(keys))
            XCTAssertTrue(error.contains(expected), "\(keys): \(error)")
        }
    }

    func testTheLowestPointOfAMemberReadsAPathsPoints() {
        // Points in a 10-unit box drawn 100 px tall about [0, 0]: the lowest, y = 10, stands 50 px down.
        let shape: [String: Any] = ["kind": "path", "at": [0, 0], "size": [100, 100], "box": [10, 10], "through": [[0, 0], [10, 10], [5, 2]]]
        XCTAssertEqual(CastMembers.lowest(shape), 50)
    }

    // MARK: - A path's points by formula

    /// The chest's points with its third moved by `t`, as the formula below gives them.
    func chestPoints(_ t: Double) -> String {
        "[[16, 0], [84, 0], [\(98 - 30 * t), \(46 + 20 * t)], [80, 120], [20, 120], [2, 46]]"
    }

    let chestJoins = "joins = [14, 14, \"smooth\", \"corner\", \"corner\", \"smooth\"]"
    let reshaping = "frame = { through = \"= [[16, 0], [84, 0], [98 - 30 * t, 46 + 20 * t], [80, 120], [20, 120], [2, 46]]\" }"

    /// The chest moved by its formula, with `keys`.
    func chest(_ keys: String = "") -> String {
        path("id = \"chest\"\nthrough = \(chestPoints(0))\n\(chestJoins)\n\(reshaping)\n\(keys)")
    }

    /// The chest written through its points at `t`, with `keys`: what the formula draws then.
    func writtenChest(_ t: Double, _ keys: String = "") -> String {
        path("id = \"chest\"\nthrough = \(chestPoints(t))\n\(chestJoins)\n\(keys)")
    }

    func testAPathsPointsByFormulaDrawAsThePathWrittenThroughThem() throws {
        for frame in [0, 15, 30] {
            let t = Double(frame) / 30
            XCTAssertEqual(try bytes(chest(), at: t), try bytes(writtenChest(t), at: t), "frame \(frame)")
        }
        XCTAssertNotEqual(try bytes(chest(), at: 1), try bytes(writtenChest(0), at: 1), "the formula moves a point")
        // `pose` is the written points, a list; the run keeps each frame's list, which no lane draws.
        let s = try scene(chest())
        XCTAssertEqual(try ValueText.eval("= pose[2]", scene: s, at: 1, thing: "chest", key: "through"), "[98, 46]")
        guard case .list(let parts)? = s.run(of: .named("chest"), key: "through")?.value(at: 1) else { return XCTFail("no `through`") }
        XCTAssertEqual(parts[2], .point(68, 66))
        // The outline's segments are the joins', in every frame.
        for t in [0.0, 0.5, 1.0] {
            let n = try XCTUnwrap(s.actors.firstIndex { $0.kind == "path" })
            let (p, _) = try XCTUnwrap(s.framePose(s.actors[n], t))
            XCTAssertEqual(p.outline?.subpaths[0].segments.count, 8)
        }
    }

    func testAClipAnOpAndALightEdgeFollowTheChangingPoints() throws {
        let disc = "\n[[shape]]\nkind = \"disc\"\nshadow = false\nat = [200, 150]\nsize = 260\ncolor = \"green\"\nclip = \"chest\"\n"
        let ball = "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\nhide = true\nat = [270, 150]\nsize = 60\n"
        let union = "\n[[shape]]\nkind = \"path\"\nshadow = false\nop = \"union\"\nof = [\"chest\", \"ball\"]\ncolor = \"green\"\n"
        for t in [0.5, 1.0] {
            XCTAssertEqual(try bytes(chest("hide = true") + disc, at: t), try bytes(writtenChest(t, "hide = true") + disc, at: t), "clip at \(t)")
            let byFormula = chest("hide = true") + ball + union, written = writtenChest(t, "hide = true") + ball + union
            XCTAssertEqual(try bytes(byFormula, at: t), try bytes(written, at: t), "op at \(t)")
            let box = { (s: Scene) in s.layout(at: t).items.last { $0.kind == .shape("path") }?.outline }
            XCTAssertEqual(box(try scene(byFormula)), box(try scene(written)), "op's box at \(t)")
            XCTAssertEqual(try bytes(chest("edge = true"), at: t), try bytes(writtenChest(t, "edge = true"), at: t), "edge at \(t)")
        }
        XCTAssertNotEqual(try bytes(chest("edge = true"), at: 1), try bytes(chest(), at: 1), "the light edge is drawn")
    }

    func testAlongAndLengthReadTheChangingPoints() throws {
        let dot = "\n[[shape]]\nkind = \"disc\"\nid = \"dot\"\nshadow = false\nat = [0, 0]\nsize = 6\ncolor = \"red\"\nframe = { at = \"= along('chest', 0.25)\", tilt = \"= length('chest')\" }\n"
        let s = try scene(chest() + dot)
        for t in [0.5, 1.0] {
            let twin = try scene(writtenChest(t) + dot)
            for key in ["at", "tilt"] {
                let a = try XCTUnwrap(s.run(of: .named("dot"), key: key)?.value(at: t)), b = try XCTUnwrap(twin.run(of: .named("dot"), key: key)?.value(at: t))
                switch (a, b) {
                case (.point(let x, let y), .point(let u, let v)):
                    XCTAssertEqual(x, u, accuracy: 1e-9, "\(key) at \(t)")
                    XCTAssertEqual(y, v, accuracy: 1e-9, "\(key) at \(t)")
                case (.number(let x), .number(let u)): XCTAssertEqual(x, u, accuracy: 1e-9, "\(key) at \(t)")
                default: XCTFail("\(a), \(b)")
                }
            }
        }
        XCTAssertNotEqual(s.run(of: .named("dot"), key: "tilt")?.value(at: 0), s.run(of: .named("dot"), key: "tilt")?.value(at: 1), "the length changes")
    }

    /// How far `q` lies from the outline `path`: the nearest of many points along it, then closer between its neighbors.
    func distance(_ q: CGPoint, to path: CGPath) -> Double {
        let measure = PathMeasure(path)
        let count = 4000
        func gap(_ d: Double) -> Double {
            let p = measure.locate(d).point
            return hypot(Double(p.x - q.x), Double(p.y - q.y))
        }
        let step = measure.length / Double(count)
        let best = (0...count).min { gap(Double($0) * step) < gap(Double($1) * step) }!
        var lo = max(0, Double(best - 1) * step), hi = min(measure.length, Double(best + 1) * step)
        for _ in 0..<80 {
            let a = lo + (hi - lo) / 3, b = hi - (hi - lo) / 3
            if gap(a) < gap(b) { hi = b } else { lo = a }
        }
        return gap((lo + hi) / 2)
    }

    /// [B06] asked that a move along a shape whose outline a formula changes be refused; the move re-measures its
    /// track from the track's pose in each frame, so it follows the outline as drawn, and that is what is held here.
    func testAMoveAlongAChangingPathFollowsTheOutlineDrawnThen() throws {
        let rider = "\n[[shape]]\nkind = \"rect\"\nid = \"rider\"\nshadow = false\nat = [132, 30]\nsize = [8, 8]\ncolor = \"red\"\nmove = { at = 0, dur = 1, along = \"chest\", ease = \"linear\" }\n"
        let s = try scene(chest() + rider)
        let n = try XCTUnwrap(s.actors.firstIndex { $0.kind == "path" })
        for t in [0.3, 0.7] {
            let layout = s.layout(at: t)
            let place = try XCTUnwrap(layout.items[try XCTUnwrap(layout.index(of: try SceneFile.Address(parsing: "shape[1]")))].outline)
            let outline = try XCTUnwrap(s.frameOutline(n, t)).path
            XCTAssertLessThan(distance(CGPoint(x: place.x, y: place.y), to: outline), 0.01, "at \(t)")
        }
    }

    func testTheHandBendsAPathWhosePointsMoveWithinItsAmplitude() throws {
        let moving = "\n[style]\nname = \"\(TooledPreset.name)\"\n\n[[shape]]\nkind = \"path\"\nid = \"chest\"\nshadow = false\nat = [200, 150]\nsize = [200, 240]\nbox = [100, 120]\ncolor = \"blue\"\nthrough = \(chestPoints(0))\n\(chestJoins)\nframe = { at = \"= [100 + 200 * t, 150]\", through = \"= [[16, 0], [84, 0], [98 - 30 * t, 46 + 20 * t], [80, 120], [20, 120], [2, 46]]\" }\n"
        let s = try scene(moving)
        let n = try XCTUnwrap(s.actors.firstIndex { $0.kind == "path" })
        for t in [0.4, 0.8] {
            let hand = try XCTUnwrap(s.wobble(n, at: t, memo: nil))
            XCTAssertGreaterThan(hand.amplitude, 0, "at \(t)")
            let bent = try XCTUnwrap(s.frameOutline(n, t, wobbled: true)).path.boundingBoxOfPath
            let true_ = try XCTUnwrap(s.frameOutline(n, t)).path.boundingBoxOfPath
            XCTAssertNotEqual(bent, true_, "bent at \(t)")
            XCTAssertTrue(true_.insetBy(dx: -hand.amplitude - 1e-6, dy: -hand.amplitude - 1e-6).contains(bent), "at \(t): \(bent) within \(hand.amplitude) of \(true_)")
        }
    }

    func testWhatAPathsPointsByFormulaRefuse() {
        let five = refusal(path("through = \(chestPoints(0))\n\(chestJoins)\nframe = { through = \"= [[16, 0], [84, 0], [98, 46], [80, 120], [20, 120]]\" }"))
        XCTAssertTrue(five.contains("`frame.through` gives 5 points; the path is written through 6"), five)
        let notPoints = refusal(path("through = \(chestPoints(0))\nframe = { through = \"= [1, 2, 3, 4]\" }"))
        XCTAssertTrue(notPoints.contains("a list of points"), notPoints)
        let written = refusal(path("d = \"M 0 0 L 100 0 L 50 100 Z\"\nframe = { through = \"= [[0, 0], [1, 1]]\" }"))
        XCTAssertTrue(written.contains("a `frame.through` sets the points of a path written `through`, and this path has no `through`"), written)
        let morph = refusal(path("through = \(chestPoints(0))\n\(reshaping)\nmove = { at = 0, dur = 1, d = \"M 0 0 L 100 0 L 50 100 Z\" }"))
        XCTAssertTrue(morph.contains("takes no move with `d`"), morph)
        let other = refusal("\n[[shape]]\nkind = \"rect\"\nat = [100, 100]\nsize = 40\nframe = { through = \"= [[0, 0], [1, 1]]\" }\n")
        XCTAssertTrue(other.contains("has no `through` a formula sets"), other)
    }

    func testOneWorkerAndManyDrawTheSameOutlinesByFormula() throws {
        // A limb by its ends and its widths, and the chest by its points.
        let body = bone("frame = { from = \"= [80 + t * 40, 150]\", width = \"= [20 + t * 40, 12]\" }") + chest()
        func images(_ workers: Int) throws -> [Data] {
            let d = try Cores.splitting(workers: workers, ignoringFloors: workers > 1) { try loadDrawing(text: head + body, at: url) }
            return try [0, 10, 20].map { try XCTUnwrap(try d.image(at: Double($0) / 30, panels: []).dataProvider?.data as Data?) }
        }
        XCTAssertEqual(try images(1), try images(8))
    }
}
