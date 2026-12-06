import XCTest
@testable import LivenKit

/// A style's face set, `face-set.toml`: the two carried sets as they ship, a state's picture at an amount and on
/// each side, a face table read against a set, and what the reader refuses.
final class FaceSetTests: XCTestCase {
    /// A carried style's set, or Tooled's, from the preset it was retired to.
    private func carried(_ name: String) throws -> FaceSet {
        if name == "tooled" { return try FaceSet(contentsOf: try XCTUnwrap(try TooledPreset.folder.faceSet, "the Tooled preset carries a face set")) }
        try requireCarried(name)
        let folder = try XCTUnwrap(StyleFolder.carried.first { $0.name == name })
        return try FaceSet(contentsOf: try XCTUnwrap(folder.faceSet, "\(name) carries a face set"))
    }

    private func path(_ d: String) throws -> PathData { try PathData(parsing: d) }

    /// A small set, whole, which each refusal changes one line of.
    private let small = """
    reach = 2

    [eye]
    kind = "disc"
    color = "black"
    at = [-12, 0]
    size = 9

    [eyes.wide]
    scale = 1.5

    [lid]
    color = "$skin"
    neutral = "open"

    [lid.open]
    d = "M 100 115.5 H 110 V 115 H 100 Z"

    [lid.shut]
    d = "M 100 125 H 110 V 115 H 100 Z"
    eye = 0

    [brow]
    color = "black"
    neutral = "level"

    [brow.level]
    d = "M 100 110 L 114 110 L 114 107 L 100 107 Z"

    [brow.raised]
    d = "M 100 100 L 114 100 L 114 97 L 100 97 Z"
    d-right = "M 140 102 L 126 102 L 126 99 L 140 99 Z"

    [mouth]
    color = "black"
    neutral = "flat"

    [mouth.flat]
    d = "M 110 135 H 130"

    [mouth.smile]
    d = "M 110 135 Q 120 145 130 135"

    [expression.rest]
    mouth = { to = "smile", amount = 0.5 }

    [expression.wink]
    lids = "open"
    lid-right = "shut"
    gaze = [3, 4]
    """

    private func refusal(_ text: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        do {
            _ = try FaceSet(text: text, name: "small")
            XCTFail("the set was read", file: file, line: line)
            return ""
        } catch { return "\(error)" }
    }

    /// The set with `old` written as `new`; fails where `old` is not in it, so a refusal is never tested on an
    /// unchanged set.
    private func changed(_ old: String, _ new: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        XCTAssertTrue(small.contains(old), "`\(old)` is in the small set", file: file, line: line)
        return small.replacingOccurrences(of: old, with: new)
    }

    // MARK: The carried sets

    /// Neomod's carried set and Tooled's, from its preset, read and rest alike.
    func testBothSetsReadAndRest() throws {
        for name in ["neomod", "tooled"] {
            let set = try carried(name)
            XCTAssertEqual(set.name, name)
            XCTAssertEqual(set.notes, [], "every state of \(name) is written with its neutral's segments")
            XCTAssertEqual(set.neutral(of: .eyes), "open")
            XCTAssertEqual(set.neutral(of: .lid), "open")
            XCTAssertEqual(set.neutral(of: .brow), "level")
            XCTAssertEqual(set.neutral(of: .mouth), "flat")
            XCTAssertEqual(set.order, ["brows", "lids", "eyes", "mouth"])
            let rest = try XCTUnwrap(set.expression("rest"), "\(name) has a resting face")
            XCTAssertEqual(rest.parts[.browRight]?.state, "cocked")
            XCTAssertNil(rest.parts[.browLeft], "the left brow rests level")
            XCTAssertEqual(rest.parts[.mouth]?.state, "smirk")
            for (part, setting) in rest.parts {
                XCTAssertTrue(set.states(of: part.family).contains(setting.state), "\(name)'s rest names a state of \(part.rawValue)")
            }
        }
        XCTAssertEqual(try carried("neomod").expression("rest")?.parts[.lidLeft]?.state, "half")
        XCTAssertEqual(try carried("neomod").expression("rest")?.parts[.lidRight]?.state, "half")
        XCTAssertNil(try carried("tooled").expression("rest")?.parts[.lidLeft], "Tooled's lids rest open")
    }

    /// Neomod's resting face is the adult's as drawn today, 76 px lower: the eyes sit at the box's center.
    func testNeomodRestIsTheAdultsFace() throws {
        let set = try carried("neomod")
        XCTAssertEqual(set.picture(part: .lid, state: "half"), try path("M 102.5 44 H 113.5 V 39 H 102.5 Z").moved(dy: 76))
        XCTAssertEqual(set.picture(part: .lid, side: .right, state: "half"), try path("M 137.5 44 H 126.5 V 39 H 137.5 Z").moved(dy: 76))
        XCTAssertEqual(set.picture(part: .brow, state: "level"), try path("M 101 37 L 115 36 L 115 33 L 101 34 Z").moved(dy: 76))
        XCTAssertEqual(set.picture(part: .mouth, state: "smirk"), try path("M 110 59 H 126 Q 130 59 132 55 L 134 56 Q 132 62 126 62 H 110 Z").moved(dy: 76))
        XCTAssertEqual(set.eyeAt, CGPoint(x: -12, y: 0))
        XCTAssertEqual(set.eyeSize, [9])
    }

    /// The raised brow is today's right brow: its four points, begun at the corner `level` begins at so the two
    /// blend without folding.
    func testNeomodCockedMirroredIsTheRightBrow() throws {
        let cocked = try XCTUnwrap(try carried("neomod").picture(part: .brow, side: .right, state: "cocked"))
        XCTAssertEqual(cocked, try path("M 139 106 L 125 109 L 125 106 L 139 103 Z"))
        let today = try path("M 125 33 L 139 30 L 139 27 L 125 30 Z").moved(dy: 76).subpaths[0]
        let points = Set(([cocked.subpaths[0].start] + cocked.subpaths[0].segments.map(\.end)).map { "\($0.x),\($0.y)" })
        XCTAssertEqual(points, Set(([today.start] + today.segments.map(\.end)).map { "\($0.x),\($0.y)" }))
    }

    /// Tooled's sides are not mirrors, so its set draws both, each as the adult's are today in the set's box.
    func testTooledRestIsTheAdultsFace() throws {
        let set = try carried("tooled")
        // The adult's box is 300 × 480 and its eyes' midpoint is at box [151, 101]: the set's box is 31 left and 19 down.
        func inSet(_ d: String) throws -> PathData { try path(d).moved(dx: -31, dy: 19) }
        XCTAssertEqual(set.picture(part: .lid, state: "open"), try inSet("M 120 96 H 141"))
        XCTAssertEqual(set.picture(part: .lid, side: .right, state: "open"), try inSet("M 161 96 H 182"))
        XCTAssertEqual(set.picture(part: .brow, state: "level"), try inSet("M 118 86 L 140 84"))
        XCTAssertEqual(set.picture(part: .brow, side: .right, state: "cocked"), try inSet("M 160 80 L 184 76"))
        XCTAssertEqual(set.picture(part: .mouth, state: "smirk"), try inSet("M 134 135 H 156 Q 165 135 169 126"))
        XCTAssertEqual(set.eyeAt, CGPoint(x: -20, y: 0))
        XCTAssertEqual(set.keys(of: .mouth)["stroke_width"] as? String, "detail")
        XCTAssertEqual(set.keys(of: .lid)["fill"] as? Bool, false)
    }

    func testFindingASet() throws {
        try requireCarried("neomod")
        XCTAssertEqual(try FaceSet.find(named: "tooled", style: nil, styles: TooledPreset.styles).name, "tooled", "a library's style folder's")
        XCTAssertThrowsError(try FaceSet.find(named: "tooled", style: nil, styles: nil), "Tooled's set is not carried")
        XCTAssertEqual(try FaceSet.find(named: nil, style: nil, styles: nil).name, "neomod", "the fallback chain's first")
        let tooled = try TooledPreset.style()
        XCTAssertEqual(try FaceSet.find(named: nil, style: tooled, styles: nil).name, "tooled", "the movie's style folder's")
        XCTAssertEqual(try FaceSet.find(named: "neomod", style: tooled, styles: nil).name, "neomod", "the member's own wins")
        XCTAssertThrowsError(try FaceSet.find(named: "nowhere", style: tooled, styles: nil)) {
            XCTAssertEqual("\($0)", "no face set `nowhere`: no style folder of that name holds a `face-set.toml`")
        }
        // A style folder of the styles folder may carry a set of its own.
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("liven-face-sets-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let ink = dir.appendingPathComponent("ink", isDirectory: true)
        try FileManager.default.createDirectory(at: ink, withIntermediateDirectories: true)
        try "[ground]\ncolor = \"#f0f0f0\"\n".write(to: ink.appendingPathComponent("style.toml"), atomically: true, encoding: .utf8)
        XCTAssertNil(try XCTUnwrap(StyleFolder(url: ink)).faceSet)
        try small.write(to: ink.appendingPathComponent("face-set.toml"), atomically: true, encoding: .utf8)
        XCTAssertEqual(try FaceSet.find(named: "ink", style: nil, styles: dir).name, "ink")
    }

    // MARK: Pictures

    func testABlendIsTheWrittenOutlineAtItsEnds() throws {
        let set = try FaceSet(text: small, name: "small")
        let flat = try path("M 110 135 H 130"), smile = try path("M 110 135 Q 120 145 130 135")
        XCTAssertEqual(set.picture(part: .mouth, state: "smile", amount: 0), flat, "the neutral as written")
        XCTAssertEqual(set.picture(part: .mouth, state: "smile", amount: 1), smile, "the state as written")
        XCTAssertEqual(set.picture(part: .mouth, state: "flat", amount: 0.3), flat, "the neutral at any amount")
        // Half way: the quad's control, 10 px down, has come 5.
        let half = try XCTUnwrap(set.picture(part: .mouth, state: "smile", amount: 0.5))
        XCTAssertEqual(half, PathData.blend(flat.cubics(), smile.cubics(), 0.5))
        guard case .cubic(let c1, let c2, let end) = half.subpaths[0].segments[0] else { return XCTFail("a blend is cubics") }
        XCTAssertEqual(end, CGPoint(x: 130, y: 135))
        XCTAssertEqual(c1.y, 135 + 10.0 / 3, accuracy: 1e-9)
        XCTAssertEqual(c2.y, 135 + 10.0 / 3, accuracy: 1e-9)
        XCTAssertNil(set.picture(part: .mouth, state: "grin"))
        XCTAssertNil(set.picture(part: .eyes, state: "wide"), "the eyes have no outline")
    }

    func testTheRightSideIsTheMirrorUnlessDrawn() throws {
        let set = try FaceSet(text: small, name: "small")
        XCTAssertEqual(set.picture(part: .lid, side: .right, state: "shut"), try path("M 140 125 H 130 V 115 H 140 Z"), "mirrored about x = 120")
        XCTAssertEqual(set.picture(part: .brow, side: .right, state: "raised"), try path("M 140 102 L 126 102 L 126 99 L 140 99 Z"), "as drawn")
        XCTAssertEqual(set.picture(part: .brow, side: .right, state: "level"), try path("M 140 110 L 126 110 L 126 107 L 140 107 Z"))
        // Half way up on the right: from the mirrored neutral to the drawn right.
        let half = try XCTUnwrap(set.picture(part: .brow, side: .right, state: "raised", amount: 0.5))
        XCTAssertEqual(half.subpaths[0].start, CGPoint(x: 140, y: 106))
    }

    func testTheEyes() throws {
        let set = try FaceSet(text: small, name: "small")
        XCTAssertEqual(set.states(of: .eyes), ["open", "wide"])
        XCTAssertEqual(set.eyeScale(state: "open"), CGSize(width: 1, height: 1))
        XCTAssertEqual(set.eyeScale(state: "wide"), CGSize(width: 1.5, height: 1.5))
        XCTAssertEqual(set.eyeScale(state: "wide", amount: 0.5), CGSize(width: 1.25, height: 1.25))
        XCTAssertNil(set.eyeScale(state: "narrow"))
        XCTAssertEqual(set.eyeOpacity(lid: "shut"), 0)
        XCTAssertEqual(set.eyeOpacity(lid: "shut", amount: 0.25), 0.75)
        XCTAssertEqual(set.eyeOpacity(lid: "open"), 1)
        XCTAssertEqual(set.reach, 2)
    }

    // MARK: Face tables

    func testAFaceTable() throws {
        let set = try FaceSet(text: small, name: "small")
        XCTAssertEqual(set.expressions, ["rest", "wink"])
        let rest = try XCTUnwrap(set.expression("rest"))
        XCTAssertEqual(rest.parts[.mouth]?.state, "smile")
        XCTAssertEqual(rest.parts[.mouth]?.amount, 0.5)
        XCTAssertNil(rest.gaze)
        // A side's own key wins over `lids`, whatever the order, and a gaze longer than 1 is held to 1.
        let wink = try XCTUnwrap(set.expression("wink"))
        XCTAssertEqual(wink.parts[.lidLeft]?.state, "open")
        XCTAssertEqual(wink.parts[.lidRight]?.state, "shut")
        XCTAssertEqual(try XCTUnwrap(wink.gaze).x, 0.6, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(wink.gaze).y, 0.8, accuracy: 1e-12)

        func refused(_ values: [String: Any]) -> String {
            do { _ = try set.change(Table(values, path: "shape[3].face")); return "" } catch { return "\(error)" }
        }
        XCTAssertEqual(refused(["mouth": "smle"]), "`shape[3].face.mouth` names `smle`, which is no state of the mouth in the face set `small` (there are: flat, smile)")
        XCTAssertEqual(refused(["eyes": "big"]), "`shape[3].face.eyes` names `big`, which is no state of the eyes in the face set `small` (there are: open, wide)")
        XCTAssertEqual(refused(["brows": ["to": "up"]]), "`shape[3].face.brows.to` names `up`, which is no state of the brows in the face set `small` (there are: level, raised)")
        XCTAssertEqual(refused(["mouth": ["to": "smile", "amount": 1.5]]), "`shape[3].face.mouth.amount` is how far toward the state the part goes, from 0 to 1")
        XCTAssertEqual(refused(["gaze": [1]]), "`shape[3].face.gaze` is the way the eyes look, two numbers `[x, y]`: `[0, 0]` straight ahead, a length of 1 as far as they go")
        XCTAssertEqual(refused(["nose": "up"]), "`shape[3].face.nose` is not a part of a face (there are: eyes, gaze, lids, lid-left, lid-right, brows, brow-left, brow-right, mouth)")
    }

    // MARK: Refusals

    func testWhatTheReaderRefuses() {
        XCTAssertEqual(refusal(changed("neutral = \"open\"\n", "")), "`lid.neutral` is missing: it names the state the lids take at amount 0")
        XCTAssertEqual(refusal(changed("neutral = \"level\"", "neutral = \"flat\"")), "`brow.neutral` names `flat`, which is no state of the brows (there are: level, raised)")
        XCTAssertEqual(refusal(changed("[expression.rest]", "[expression.calm]")), "`expression.rest` is missing: it is the face the set's people wear at rest")
        XCTAssertEqual(refusal(changed("[mouth.smile]", "[mouth.Smile]")), "`mouth.Smile` is no name for a state: lowercase letters, digits and hyphens, starting with a letter")
        XCTAssertEqual(refusal(changed("[expression.wink]", "[expression.2nd]")), "`expression.2nd` is no name for an expression: lowercase letters, digits and hyphens, starting with a letter")
        XCTAssertEqual(refusal(changed("lid-right = \"shut\"", "lid-right = \"closed\"")), "`expression.wink.lid-right` names `closed`, which is no state of the lids in the face set `small` (there are: open, shut)")
        XCTAssertEqual(refusal(changed("reach = 2", "reach = -1")), "`reach` is the px the eyes travel at a gaze of length 1, a number of 0 or more")
        XCTAssertEqual(refusal(changed("reach = 2", "reach = 2\nreech = 3")), "`reech` is not a key here (known: about, brow, expression, eye, eyes, lid, mouth, order, reach)")
        XCTAssertEqual(refusal(changed("eye = 0", "eyes = 0")), "`lid.shut.eyes` is not a key here (known: d, d-right, eye)")
        XCTAssertEqual(refusal(changed("d = \"M 110 135 Q 120 145 130 135\"", "d = \"M 110 135 Q 120 145 130 135\"\nd-right = \"M 1 1 H 2\"")), "`mouth.smile.d-right` is not a key here (known: d)")
        XCTAssertEqual(refusal(changed("reach = 2", "reach = 2\norder = [\"brows\", \"eyes\"]")), "`order` is the order a go moves the parts in: brows, lids, eyes, mouth, each once")
        XCTAssertEqual(refusal(changed("[eyes.wide]", "[eyes.open]")), "`eyes.open` is the eyes' neutral, at scale 1, and takes no table")
    }

    /// A state pairs with its neutral, subpath for subpath and open or closed alike; another count of segments is
    /// noted and the set still reads.
    func testAStatePairsWithItsNeutral() throws {
        XCTAssertEqual(refusal(changed("d = \"M 110 135 Q 120 145 130 135\"", "d = \"M 110 135 H 118 M 122 135 H 130\"")),
                       "`mouth.smile.d` has 2 subpaths where the neutral `flat` has 1: a state is written as its neutral is")
        XCTAssertEqual(refusal(changed("d = \"M 110 135 Q 120 145 130 135\"", "d = \"M 110 135 Q 120 145 130 135 Z\"")),
                       "`mouth.smile.d` is closed at subpath 1 where the neutral `flat` is open")
        XCTAssertEqual(refusal(changed("d-right = \"M 140 102 L 126 102 L 126 99 L 140 99 Z\"", "d-right = \"M 140 102 L 126 102 L 126 99 L 140 99\"")),
                       "`brow.raised.d-right` is open at subpath 1 where the neutral `level` is closed")
        XCTAssertEqual(refusal(changed("d = \"M 110 135 Q 120 145 130 135\"", "d = \"M 110 135 Q 120\"")), "`mouth.smile.d`: a number after `Q` at offset 15")
        let noted = try FaceSet(text: changed("d = \"M 110 135 Q 120 145 130 135\"", "d = \"M 110 135 Q 115 145 120 135 Q 125 145 130 135\""), name: "small")
        XCTAssertEqual(noted.notes, ["`mouth.smile.d` has another count of segments than the neutral `flat`, so the two blend by splitting"])
    }
}

private extension PathData {
    /// The outline moved by `dx` and `dy`.
    func moved(dx: Double = 0, dy: Double = 0) -> PathData {
        func m(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + dx, y: p.y + dy) }
        return PathData(subpaths: subpaths.map { s in
            Subpath(start: m(s.start), segments: s.segments.map { seg in
                switch seg {
                case .line(let p): return .line(m(p))
                case .quad(let c, let p): return .quad(m(c), m(p))
                case .cubic(let c1, let c2, let p): return .cubic(m(c1), m(c2), m(p))
                }
            }, closed: s.closed)
        })
    }
}
