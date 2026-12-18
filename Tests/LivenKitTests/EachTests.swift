import XCTest
@testable import LivenKit

/// Bingo in a scene and a cast member: `=` values worked out when the file is read, with the beats, the frame and the
/// file's own `bingo` block as names, a cast member's formulas in the cast member's own scope, the `==` escape, located errors,
/// multi-line strings in the reader, and a file that uses none of it read exactly as before.
final class EachTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let url = URL(fileURLWithPath: "/tmp/bingo-scene.toml")
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-bingo-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// `text` drawn as a scene of its own.
    func scene(_ text: String) throws -> Scene {
        guard let s = try loadDrawing(text: text, at: url) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    /// `text` written as `<name>.liven` in the scratch folder, beside `props/` holding `props`, and drawn.
    func scene(_ text: String, props: [String: String], name: String = "s") throws -> (Scene, URL) {
        for (castMember, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(castMember).toml"))
        }
        let at = scratch.appendingPathComponent("\(name).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return (s, at)
    }

    /// The refusal `body` meets.
    func refusal(_ body: () throws -> Any, line: UInt = #line) -> String {
        do {
            _ = try body()
            XCTFail("not refused", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    /// The centers of the drawn shapes of `kind` at `t`, in draw order.
    func centers(_ s: Scene, _ kind: String, at t: Double = 10) -> [[Double]] {
        s.layout(at: t).items.filter { $0.kind == .shape(kind) }.compactMap { $0.outline.map { [$0.x, $0.y] } }
    }

    /// When the first shape of `kind` appears: a cast member's shape has no row in the scene's schedule, so it is read off
    /// the shape itself.
    func appears(_ s: Scene, _ kind: String) -> Double? {
        guard let a = s.actors.first(where: { $0.kind == kind }), case .appear(let appear) = a.enter else { return nil }
        return appear.at
    }

    let head = "size = [400, 400]\nfps = 30\nend = 4\n"

    /// FNV-1a over the text: a fingerprint a test can pin without pinning pages of numbers.
    func fingerprint(_ text: String) -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in text.utf8 { h = (h ^ UInt64(b)) &* 0x100_0000_01b3 }
        return h
    }

    /// A scene's schedule and its layout at a few moments, written out in full.
    func reading(_ scene: Scene) -> String {
        var out = "length \(scene.schedule.length)\n"
        for item in scene.schedule.items {
            out += "\(item.address) \(item.kind) \(item.arrives) \(item.leaves) \(item.acts.map { "\($0.name) \($0.start) \($0.end)" })\n"
        }
        for t in [0.0, 0.5, 1.0, 2.0, 3.5] {
            for item in scene.layout(at: t).items {
                let o = item.outline.map { "\($0.x) \($0.y) \($0.w) \($0.h) \($0.tilt)" } ?? "-"
                out += "\(t) \(String(describing: item.address)) \(item.kind) \(o) \(item.drawn)\n"
            }
        }
        // The fingerprints below were recorded when a cast member's kind was written `prop(group:cast member:)`; the kind is
        // put back in those words here, so the numbers recorded still say what they said.
        return out.replacingOccurrences(of: "castMember(group: ", with: "prop(group: ").replacingOccurrences(of: ", castMember: ", with: ", prop: ")
    }

    func testAFileThatUsesNoBingoReadsAsItDidBefore() throws {
        let hello = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
        let chirp = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/chirp.toml")) as? Scene)
        // Recorded on the engine before Bingo was read in a scene: the same schedule and layout, number for number.
        XCTAssertEqual(fingerprint(reading(hello)), 3154090872727397702)
        XCTAssertEqual(fingerprint(reading(chirp)), 1627586866493307054)
        XCTAssertFalse(BingoValues.uses(try TOML.parse(String(contentsOf: package.appendingPathComponent("Examples/chirp.toml"), encoding: .utf8))))
    }

    // MARK: - Values in a scene

    func testAValueMayBeAPointOrHoldOne() throws {
        let s = try scene(head + """

        [[shape]]
        kind = "disc"
        color = "blue"
        at = "= [100 + 20, 2 * 50]"
        size = 20

        [[shape]]
        kind = "disc"
        color = "blue"
        at = ["= 3 * 40", 0]
        size = "= 10 * 2"
        """)
        XCTAssertEqual(centers(s, "disc"), [[120, 100], [120, 0]])
    }

    func testATimeMayBeAFormulaOfTheBeats() throws {
        let s = try scene(head + """
        [beats]
        snap = 2

        [[shape]]
        kind = "disc"
        color = "blue"
        at = [200, 200]
        size = 20
        appear = { at = "= snap + 0.25" }

        [[shape]]
        kind = "disc"
        color = "blue"
        at = [100, 200]
        size = 20
        appear = { at = "snap+0.1" }
        """)
        XCTAssertEqual(try XCTUnwrap(s.schedule.item(at: "shape[0]")?.acts.first?.start), 2.25, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(s.schedule.item(at: "shape[1]")?.acts.first?.start), 2.1, accuracy: 1e-12)
    }

    func testTheScenesBlockNamesValuesAndFunctions() throws {
        let s = try scene(head + """
        bingo = \"\"\"
        let middle = frame_w / 2   # the frame's center
        fn across(k) = middle + k * 50
        \"\"\"

        [[shape]]
        kind = "disc"
        color = "blue"
        at = ["= across(1)", "= middle"]
        size = 20
        """)
        XCTAssertEqual(centers(s, "disc"), [[250, 200]])
    }

    func testATextThatBeginsWithEqualsIsWrittenTwice() throws {
        let s = try scene(head + """

        [[shape]]
        kind = "text"
        color = "blue"
        at = [200, 200]
        size = [200, 60]
        text = "== 4"
        """)
        XCTAssertEqual((s.actors.first?.shape as? Word)?.text, "= 4")
    }

    func testWhereAFormulaInASceneBreaks() throws {
        func disc(_ key: String) -> String {
            head + "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [200, 200]\nsize = 20\n\(key)\n"
        }
        // A disc takes a size of two numbers, so a point there is a size; its tilt is one number.
        let point = refusal { try scene(disc("tilt = \"= polar(10, 30)\"")) }
        XCTAssertTrue(point.contains("`shape[0].tilt`"), point)
        XCTAssertTrue(point.contains("`= polar(10, 30)`"), point)
        XCTAssertTrue(point.contains("[8.66"), point)
        let unknown = refusal { try scene(disc("tilt = \"= radius * 2\"")) }
        XCTAssertTrue(unknown.contains("`shape[0].tilt` is `= radius * 2`"), unknown)
        XCTAssertTrue(unknown.contains("(there are: frame_h, frame_w, light_amount, light_from, light_shine, light_sky, pi)"), unknown)
        let infinite = refusal { try scene(disc("tilt = \"= 1 / 0\"")) }
        XCTAssertTrue(infinite.contains("a finite value"), infinite)
        let dollar = refusal { try scene(disc("tilt = \"= $spin\"")) }
        XCTAssertTrue(dollar.contains("in a movie write the name bare"), dollar)
        let block = refusal { try scene(head + "bingo = 3\n") }
        XCTAssertTrue(block.contains("`bingo` is text"), block)
    }

    // MARK: - Values in a cast member

    let dots = """
    bingo = \"\"\"
    let gap = 30
    \"\"\"

    [params]
    burst = 0
    point = [10, 20]

    [[shape]]
    kind = "disc"
    color = "blue"
    size = 10
    at = ["$burst", 0]

    [[shape]]
    kind = "disc"
    color = "blue"
    size = 10
    at = "= $point + [1, 1]"

    [[shape]]
    kind = "disc"
    color = "blue"
    size = 10
    at = ["= gap * 2", 0]
    """

    func testACastMembersFormulasAreWorkedOutInItsOwnScope() throws {
        let (s, _) = try scene(head + """

        [[shape]]
        cast-member = "dots"
        at = [0, 0]
        with = { burst = "= 0.9 + 0.7" }
        """, props: ["dots": dots])
        let at = centers(s, "disc")
        XCTAssertEqual(at.count, 3)
        XCTAssertEqual(at[0][0], 1.6, accuracy: 1e-12, "the use's `with` reaches the cast member as a number")
        XCTAssertEqual(Array(at.dropFirst()), [[11, 21], [60, 0]])
        // The scene's `let`s do not reach into the cast member.
        let leak = refusal {
            try self.scene(self.head + "bingo = \"let reach = 5\"\n\n[beats]\nsnap = 1\n\n[[shape]]\ncast-member = \"leaky\"\nat = [0, 0]\n",
                           props: ["leaky": "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [\"= reach\", 0]\n"], name: "leak")
        }
        XCTAssertTrue(leak.contains("`reach` is not a name here (there are: frame_h, frame_w, light_amount, light_from, light_shine, light_sky, pi, snap)"), leak)
    }

    func testACastMembersFormulasWorkInASceneThatUsesNoBingo() throws {
        let castMember = """
        bingo = \"\"\"
        let half = frame_w / 2
        \"\"\"

        [[shape]]
        kind = "disc"
        color = "blue"
        size = 10
        at = "= [half, 0]"
        appear = { at = "= intro + 0.1" }
        """
        let text = head + "[beats]\nintro = 1\n\n[[shape]]\ncast-member = \"half\"\nat = [0, 0]\n"
        XCTAssertFalse(BingoValues.uses(try TOML.parse(text)))
        let (s, at) = try scene(text, props: ["half": castMember])
        XCTAssertEqual(centers(s, "disc"), [[200, 0]])
        XCTAssertEqual(try XCTUnwrap(appears(s, "disc")), 1.1, accuracy: 1e-12, "it appears at `intro + 0.1`")
        // Drawn alone in that scene, the cast member has the scene's frame and beats.
        let alone = try loadDrawing(castMember: scratch.appendingPathComponent("props/half.toml"), scene: at)
        XCTAssertEqual(try XCTUnwrap(alone.schedule.item(at: "shape[0]")?.acts.first?.start), 1.1, accuracy: 1e-12)
        XCTAssertEqual(alone.env.missingBeats, [])
    }

    func testACastMemberDrawnAloneReadsABeatItsHostDoesNotSupplyAsZero() throws {
        try Data("""
        [[shape]]
        kind = "disc"
        color = "blue"
        size = 10
        at = [0, 0]
        appear = { at = "= burst + 0.5" }
        """.utf8).write(to: scratch.appendingPathComponent("props/pop.toml"))
        let alone = try loadDrawing(castMember: scratch.appendingPathComponent("props/pop.toml"))
        XCTAssertEqual(try XCTUnwrap(alone.schedule.item(at: "shape[0]")?.acts.first?.start), 0.5, accuracy: 1e-12)
        XCTAssertEqual(alone.env.missingBeats, ["burst"])
    }

    func testACastMemberDrawnAloneInAHostThatUsesBingoHasItsTimesAndEnd() throws {
        let castMember = "[params]\nwhen = 0\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [0, 0]\nappear = { at = \"$when\" }\n"
        let host = """
        size = [400, 400]
        end = "= 6 + 1"
        bingo = \"\"\"
        let later = intro + 1
        \"\"\"

        [beats]
        intro = "= 0.5 + 0.4"

        [[shape]]
        cast-member = "late"
        at = [200, 200]
        with = { when = "= later" }
        """
        let (s, at) = try scene(host, props: ["late": castMember])
        XCTAssertEqual(try XCTUnwrap(appears(s, "disc")), 1.9, accuracy: 1e-12, "it appears at the host's `later`, `intro + 1`")
        XCTAssertEqual(s.schedule.length, 7, accuracy: 1e-12)
        let alone = try loadDrawing(castMember: scratch.appendingPathComponent("props/late.toml"), scene: at)
        XCTAssertEqual(try XCTUnwrap(alone.schedule.item(at: "shape[0]")?.acts.first?.start), 1.9, accuracy: 1e-12)
        XCTAssertEqual(alone.schedule.length, 7, accuracy: 1e-12)
    }

    // MARK: - each

    /// The ids `on` finds: a rect placed on `id` stands at its center.
    func standsOn(_ text: String, _ id: String) throws -> [Double]? {
        let s = try scene(text + "\n[[shape]]\nkind = \"rect\"\ncolor = \"red\"\nsize = [1, 1]\non = \"\(id)\"\n")
        return centers(s, "rect").last
    }

    func testEachCopiesAShapeIntoARing() throws {
        let text = head + """
        [[shape]]
        kind = "rect"
        color = "ink"
        size = [400, 400]
        at = [200, 200]

        [[shape]]
        kind = "disc"
        id = "spark"
        color = "blue"
        size = 10
        each = 16
        at = "= [200, 200] + polar(100, turn(i / n))"
        """
        let s = try scene(text)
        let sparks = s.actors.filter { $0.kind == "disc" }
        XCTAssertEqual(sparks.count, 16)
        XCTAssertEqual(sparks.map(\.copy), (0..<16).map { SceneLayout.Copy(index: $0, count: 16) })
        XCTAssertEqual(sparks.map(\.index), (1...16).map(Double.init), "consecutive in draw order, from the written shape's place")
        XCTAssertEqual(Set(sparks.map(\.address)), ["shape[1]"], "every copy has the written entry's address")
        XCTAssertNil(s.actors[0].copy)
        for (k, c) in centers(s, "disc").enumerated() {
            let a = Double(k) * 22.5 * .pi / 180
            XCTAssertEqual(c[0], 200 + 100 * cos(a), accuracy: 1e-9)
            XCTAssertEqual(c[1], 200 + 100 * sin(a), accuracy: 1e-9)
        }
        // The copies are `spark-1` to `spark-16`.
        let fifth = try XCTUnwrap(try standsOn(text, "spark-5"))
        XCTAssertEqual(fifth[0], 200, accuracy: 1e-9)
        XCTAssertEqual(fifth[1], 300, accuracy: 1e-9)
        XCTAssertTrue(refusal { try self.standsOn(text, "spark") as Any }.contains("names `spark`, which no shape's `id` is"))
        XCTAssertTrue(refusal { try self.standsOn(text, "spark-17") as Any }.contains("spark-16"))
    }

    func testAStaggerRunsAcrossTheCopies() throws {
        let s = try scene(head + """
        [[shape]]
        kind = "disc"
        color = "blue"
        size = 10
        each = 3
        at = "= [100 + 100 * i, 100]"
        move = { at = 0, stagger = 1, dur = 0.5, to = "= [100 + 100 * i, 300]" }
        """)
        XCTAssertEqual(centers(s, "disc", at: 0.75), [[100, 300], [200, 100], [300, 100]], "copy 0 has moved; 1 and 2 wait their turn")
        XCTAssertEqual(centers(s, "disc", at: 1.75), [[100, 300], [200, 300], [300, 100]])
        XCTAssertEqual(centers(s, "disc", at: 3), [[100, 300], [200, 300], [300, 300]])
    }

    func testACopiedShapeWithNoIdHasNone() throws {
        let s = try scene(head + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\neach = 2\nat = \"= [100 + 100 * i, 100]\"\nappear = { at = 1 }\n")
        XCTAssertEqual(centers(s, "disc"), [[100, 100], [200, 100]])
        XCTAssertEqual(s.namingNotes, ["shape[0], a disc with acts, has no `id`"], "noted once for the shape the file writes")
    }

    func testACastMembersUseRepeatsWithItsWithPerCopy() throws {
        let castMember = "[params]\nx = 0\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [\"$x\", 0]\n"
        let (s, _) = try scene(head + """
        [[shape]]
        cast-member = "dot"
        id = "burst"
        each = 3
        at = [200, 200]
        with = { x = "= 10 * i" }
        """, props: ["dot": castMember])
        XCTAssertEqual(s.groups.map(\.name), ["burst-1", "burst-2", "burst-3"])
        XCTAssertEqual(s.groups.map(\.copy), (0..<3).map { SceneLayout.Copy(index: $0, count: 3) })
        XCTAssertEqual(Set(s.groups.map(\.address)), ["shape[0]"])
        XCTAssertEqual(centers(s, "disc"), [[200, 200], [210, 200], [220, 200]])
        XCTAssertEqual(s.actors.map(\.parent), [0, 1, 2], "each copy's group holds the cast member's shapes")

        // With no `id`, the copies are named for the cast member and their count.
        let (unnamed, _) = try scene(head + "[[shape]]\ncast-member = \"dot\"\neach = 2\nat = [200, 200]\n", props: ["dot": castMember], name: "u")
        XCTAssertEqual(unnamed.groups.map(\.name), ["dot#1", "dot#2"])
    }

    func testACastMembersShapeRepeatsInASceneAndDrawnAlone() throws {
        let castMember = """
        [[shape]]
        kind = "rect"
        color = "ink"
        size = [10, 10]
        at = [0, 0]
        clip = "spark-2"

        [[shape]]
        kind = "disc"
        id = "spark"
        color = "blue"
        size = 10
        each = 4
        at = "= [20 * (i + 1), 0]"
        """
        let (s, _) = try scene(head + "[[shape]]\ncast-member = \"sparks\"\nid = \"one\"\nat = [100, 100]\n", props: ["sparks": castMember])
        XCTAssertEqual(centers(s, "disc"), [[120, 100], [140, 100], [160, 100], [180, 100]])
        XCTAssertEqual(s.actors.map(\.copy), [nil] + (0..<4).map { SceneLayout.Copy(index: $0, count: 4) })
        // The cast member's own ids are its copies' ids, scoped to the use as any of its ids is.
        XCTAssertEqual(s.actors[0].clip, 2)

        let alone = try loadDrawing(castMember: scratch.appendingPathComponent("props/sparks.toml"))
        let discs = alone.layout(at: 0).items.filter { $0.kind == .shape("disc") }
        XCTAssertEqual(discs.count, 4)
        XCTAssertEqual(Set(discs.map(\.address)), ["shape[1]"], "every copy has the written entry's address in the cast member file")
        XCTAssertEqual(alone.layout(at: 0).items.first { $0.kind == .shape("rect") }?.address, "shape[0]")
    }

    func testACastMemberDrawnAloneInAHostThatRepeatsItsUseIsTheFirstCopy() throws {
        let castMember = "[params]\nburst = 0\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [0, 0]\nappear = { at = \"$burst\" }\n"
        let host = head + "[[shape]]\ncast-member = \"pop\"\nid = \"burst\"\neach = 3\nat = [200, 200]\nwith = { burst = \"= 1 + i\" }\n"
        let (s, at) = try scene(host, props: ["pop": castMember])
        XCTAssertEqual(s.actors.compactMap { a -> Double? in if case .appear(let p) = a.enter { return p.at } else { return nil } }, [1, 2, 3])
        let alone = try loadDrawing(castMember: scratch.appendingPathComponent("props/pop.toml"), scene: at)
        XCTAssertEqual(alone.actors.count, 1)
        XCTAssertEqual(appears(alone, "disc"), 1, "copy 0, at `burst` 1")
    }

    func testANestedEachShadowsIAndN() throws {
        let text = head + """
        [group.ring]
        at = "= [100 + 200 * i, 200]"
        each = 2

        [[shape]]
        kind = "disc"
        id = "spark"
        in = "ring"
        color = "blue"
        size = 10
        each = "= n + 1"
        at = "= [10 * i, 0]"
        """
        let s = try scene(text)
        XCTAssertEqual(s.groups.map(\.name), ["ring-1", "ring-2"])
        XCTAssertEqual(s.groups.map(\.copy), [SceneLayout.Copy(index: 0, count: 2), SceneLayout.Copy(index: 1, count: 2)])
        XCTAssertEqual(Set(s.groups.map(\.address)), ["group.ring"])
        // The inner `each` reads the group's `n` (2), so 3 copies in each; inside, `i` is the shape's own.
        XCTAssertEqual(centers(s, "disc"), [[100, 200], [110, 200], [120, 200], [300, 200], [310, 200], [320, 200]])
        XCTAssertEqual(s.actors.map(\.parent), [0, 0, 0, 1, 1, 1])
        XCTAssertEqual(s.actors.map(\.copy), [0, 1, 2, 0, 1, 2].map { SceneLayout.Copy(index: $0, count: 3) })
        let last = try XCTUnwrap(try standsOn(text, "spark-2-3"))
        XCTAssertEqual(last, [320, 200])
        _ = try standsOn(text, "spark-1-1")
    }

    func testAClipCopiedWithAGroupNamesItsOwnCopy() throws {
        let s = try scene(head + """
        [group.cell]
        at = "= [100 + 200 * i, 200]"
        each = 2

        [group.inner]
        at = [0, 0]
        in = "cell"

        [[shape]]
        kind = "rect"
        id = "mask"
        in = "cell"
        color = "ink"
        size = [20, 20]
        at = [0, 0]

        [[shape]]
        kind = "disc"
        in = "inner"
        color = "blue"
        size = 10
        at = [0, 0]
        clip = "mask"
        """)
        XCTAssertEqual(s.groups.map(\.name), ["cell-1", "cell-2", "inner-1", "inner-2"])
        XCTAssertEqual(s.groups.map(\.parent), [nil, nil, 0, 1], "a group in a copied group is copied with it")
        // Draw order keeps each written entry's place: both masks, then both discs.
        XCTAssertEqual(s.actors.map(\.kind), ["rect", "rect", "disc", "disc"])
        XCTAssertEqual(s.actors[2].clip, 0)
        XCTAssertEqual(s.actors[3].clip, 1, "the second copy's disc is clipped by the second copy's mask")
        XCTAssertEqual(centers(s, "disc"), [[100, 200], [300, 200]])
    }

    func testATraceCopiedWithAGroupNamesItsOwnCopy() throws {
        let s = try scene(head + """
        [group.cell]
        at = "= [100 + 200 * i, 200]"
        each = 2

        [[shape]]
        kind = "path"
        id = "line"
        in = "cell"
        d = "M 0 0 L 40 0"
        stroke = "ink"
        stroke_width = 4
        at = [0, 0]
        size = [40, 4]
        draw = { at = 0, dur = 1 }

        [[shape]]
        kind = "rect"
        in = "cell"
        color = "blue"
        size = [40, 40]
        at = [0, 0]
        trace = "line"
        """)
        XCTAssertEqual(s.actors.map(\.kind), ["path", "path", "rect", "rect"])
        XCTAssertEqual(s.actors[2].trace?.shape, 0)
        XCTAssertEqual(s.actors[3].trace?.shape, 1, "the second copy's cover follows the second copy's line")
    }

    func testWhereAnEachIsRefused() throws {
        func each(_ value: String) -> String {
            refusal { try self.scene(self.head + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [0, 0]\neach = \(value)\n") }
        }
        XCTAssertEqual(each("0"), "`shape[0].each` is 0: it is a whole number from 1 up")
        XCTAssertEqual(each("2.5"), "`shape[0].each` is 2.5: it is a whole number from 1 up")
        XCTAssertEqual(each("\"= [1, 2]\""), "`shape[0].each` is [1, 2]: it is a whole number from 1 up")
        XCTAssertEqual(each("1e19"), "`shape[0].each` is 1e+19: it is more copies than any Mac can hold")
    }

    /// There is no cap on copies: an `each` of 5,000 loads, a copy each.
    func testAnEachOfFiveThousandLoads() throws {
        let s = try scene(head + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [\"= i\", 0]\neach = 5000\n")
        XCTAssertEqual(s.actors.count, 5_000)
        XCTAssertEqual(s.actors.last?.x, 4_999)
    }

    // MARK: - Copies in the layout and the schedule

    func testTheLayoutListsEveryCopyAtTheWrittenAddress() throws {
        let s = try scene(head + """
        [[shape]]
        kind = "rect"
        color = "ink"
        size = [400, 400]
        at = [200, 200]

        [[shape]]
        kind = "disc"
        id = "spark"
        color = "blue"
        size = 10
        each = 16
        at = "= [200, 200] + polar(100, turn(i / n))"
        """)
        let layout = s.layout(at: 1)
        let all = layout.indices(of: "shape[1]")
        XCTAssertEqual(all.count, 16)
        XCTAssertEqual(all.map { layout.items[$0].copy }, (0..<16).map { SceneLayout.Copy(index: $0, count: 16) })
        XCTAssertTrue(all.allSatisfy { layout.items[$0].copied })
        XCTAssertEqual(layout.index(of: "shape[1]"), all.first, "the first item at an address is copy 0's")
        XCTAssertEqual(layout.indices(of: "shape[0]").count, 1)
        let back = try XCTUnwrap(layout.index(of: "shape[0]"))
        XCTAssertNil(layout.items[back].copy)
        XCTAssertFalse(layout.items[back].copied)
        XCTAssertEqual(s.schedule.items.filter { $0.address == "shape[1]" }.map(\.copy), (0..<16).map { SceneLayout.Copy(index: $0, count: 16) })
        XCTAssertTrue(s.summary.contains { $0.contains("(copy 16 of 16)") })
    }

    func testAGroupCopysChildrenAreCopiedAndLaterCopiesSaySo() throws {
        let s = try scene(head + """
        [group.ring]
        at = "= [100 + 200 * i, 200]"
        each = 2

        [[shape]]
        kind = "disc"
        in = "ring"
        color = "blue"
        size = 10
        at = [0, 0]
        """)
        let layout = s.layout(at: 1)
        let discs = layout.indices(of: "shape[0]")
        XCTAssertEqual(discs.count, 2)
        XCTAssertEqual(discs.map { layout.items[$0].copy }, [nil, nil], "the disc has no `each` of its own")
        XCTAssertTrue(discs.allSatisfy { layout.items[$0].copied }, "it came from its group's `each`")
        XCTAssertEqual(layout.indices(of: "group.ring").map { layout.items[$0].copy }, [SceneLayout.Copy(index: 0, count: 2), SceneLayout.Copy(index: 1, count: 2)])
        XCTAssertEqual(s.schedule.items.filter { $0.address == "shape[0]" }.map(\.inLaterCopy), [false, true])
        XCTAssertEqual(s.schedule.items.filter { $0.address == "group.ring" }.map(\.inLaterCopy), [false, false])
    }

    func testTheListingSaysEveryPartOfBingo() {
        let listing = Bingo.listing
        func has(_ text: String, line: UInt = #line) { XCTAssertTrue(listing.contains { $0.contains(text) }, "no line says \(text)", line: line) }
        has("a string that starts with `=`")
        for part in ["numbers", "points", "operators", "comparisons", "if <cond> then <a> else <b>", "calls"] { has(part) }
        for name in ["i, n", "let names", "beats", "frame_w, frame_h", "pi", "t ", "pose"] { has(name) }
        for f in ["polar(r, angle)", "turn(f)", "spread(a, b)", "grid(cols, gap)", "rand(seed, …)", "sin(x)", "cos(x)", "abs(x)", "min(a, b, …)", "max(a, b, …)", "mix(a, b, f)", "clamp(x, lo, hi)", "round(x)", "floor(x)", "sqrt(x)", "exp(x)", "len(p)"] { has(f) }
        for f in ["x(p)", "y(p)", "angle(p)", "unit(p)", "dot(a, b)", "dist(a, b)", "smooth(lo, hi, x)", "mod(a, b)", "pow(a, b)", "sign(x)", "noise(x, seed)", "ease('name', f)"] { has(f) }
        has("sum(k, count, formula)")
        has("a curve's name in quotes")
        has("may take a function's name")
        has("sum(k, 4, at('boid', k))")
        has("each = n")
        has("each = \"team\" names a list")
        has("`$item`")
        for f in ["count(list)", "item(list, k)", "total(list)", "most(list)", "least(list)", "column(rows, 'field')"] { has(f) }
        has("lists        the movie's data")
        has("<id>-1 to <id>-n")
        has("let r = 300")
        has("fn odd(k)")
        has("==")
        has("each = 16")
        has("at = \"= polar(300, turn(i / n))\"")
        has("frame = { at, size, tilt, opacity }")
        has("at('")
        XCTAssertEqual(listing.last, "  frame = { at = \"= pose + (if t > 1 then [0, 130 * (t - 1) * (t - 1)] else [0, 0])\" }", "the worked falling spark ends it")
    }

    func testABrokenExpressionIsRefusedInFull() {
        let text = head + "[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\neach = 3\nat = \"= [1, 2] + foo\"\n"
        let message = refusal { try loadDrawing(text: text, at: self.url, lenient: true) }
        XCTAssertEqual(message, "`shape[0].at` is `= [1, 2] + foo`: `foo` is not a name here (there are: frame_h, frame_w, i, light_amount, light_from, light_shine, light_sky, n, pi) at offset 11 (copy 1 of 3, i = 0)")
    }

    // MARK: - Multi-line strings

    func testTheReaderReadsMultiLineStrings() throws {
        let values = try TOML.parse(#"""
        a = """
        one
          two"""
        b = '''
        C:\no\escape
        '''
        c = """joined \
            here, "quoted" ""quotes"" \t"""
        d = """ends in a quote""""
        e = 1
        """#)
        XCTAssertEqual(values["a"] as? String, "one\n  two")
        XCTAssertEqual(values["b"] as? String, "C:\\no\\escape\n")
        XCTAssertEqual(values["c"] as? String, "joined here, \"quoted\" \"\"quotes\"\" \t")
        XCTAssertEqual(values["d"] as? String, "ends in a quote\"")
        XCTAssertEqual(values["e"] as? Int, 1)
        let open = refusal { try TOML.parse("x = 1\nb = \"\"\"\nnever closed\n") }
        XCTAssertTrue(open.contains("line 2"), open)
        XCTAssertTrue(open.contains("not closed"), open)
        // The line count runs on past a multi-line string.
        let after = refusal { try TOML.parse("a = '''\none\ntwo'''\nb = nope\n") }
        XCTAssertTrue(after.contains("line 4"), after)
    }

    func testASceneWithABlockRoundTripsByteForByte() throws {
        let text = head + """
        bingo = \"\"\"
        # a ring
        let r = 300
        fn odd(k) = k - 2 * floor(k / 2)
        \"\"\"

        [[shape]]
        kind = "disc"   # a dot
        color = "blue"
        at = [200, 200]
        size = "= r / 10"
        """
        var file = try SceneFile(text: text)
        XCTAssertEqual(file.text, text)
        XCTAssertEqual(file.values["bingo"] as? String, "# a ring\nlet r = 300\nfn odd(k) = k - 2 * floor(k / 2)\n")
        try file.set("red", at: "shape[0].color")
        XCTAssertEqual(file.text, text.replacingOccurrences(of: "color = \"blue\"", with: "color = \"red\""))
        XCTAssertEqual(centers(try scene(text), "disc"), [[200, 200]])
        XCTAssertEqual(try scene(text).layout(at: 0).items.first?.outline?.w, 30)
    }

    func testAStateAndAGoAreWorkedOutWithTheScenesNames() throws {
        let s = try scene("""
        size = [400, 300]
        end = 6
        bingo = "let far = 200"

        [beats]
        snap = 1

        [state.focus]
        card = { at = "= [far + 50, far / 2]" }

        [[go]]
        to = "focus"
        at = "= snap + 0.5"
        dur = 0.5

        [[shape]]
        kind = "rect"
        id = "card"
        at = [100, 100]
        size = [40, 20]
        """)
        XCTAssertEqual(s.schedule.goes.map(\.time), [1.5])
        let card = s.layout(at: 5).items.first { $0.kind == .shape("rect") }?.outline
        XCTAssertEqual(card?.x ?? 0, 250, accuracy: 1e-9)
        XCTAssertEqual(card?.y ?? 0, 100, accuracy: 1e-9)
    }

    func testAGroupsPivotIsRefusedByNameInAFileThatUsesBingo() {
        let message = refusal { try self.scene("size = [400, 300]\n\n[group.rig]\nat = \"= [10, 10]\"\npivot = \"top\"\n\n[[shape]]\nkind = \"disc\"\nin = \"rig\"\nat = [0, 0]\nsize = 10\n") }
        XCTAssertTrue(message.contains("a group turns about its origin; `pivot` is for a shape"), message)
    }
}
