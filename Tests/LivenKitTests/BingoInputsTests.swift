import XCTest
@testable import LivenKit

/// What a formula or a `let` reads in all is one value, `Bingo.Inputs`: each field said of a formula that reads it and
/// of one that does not, a `let`'s reaching through every definition it reads, the table a program keeps of its
/// `let`s equal to one made afresh, and a `let` the kept walk names reading nothing that moves.
final class BingoInputsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-inputs-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// `movie` written into the scratch folder with each member of `props` beside it, loaded.
    func load(_ movie: String, props: [String: String] = [:]) throws -> Scene {
        for (name, text) in props { try Data(text.utf8).write(to: scratch.appendingPathComponent("props/\(name).toml")) }
        let url = scratch.appendingPathComponent("movie.liven")
        try Data(movie.utf8).write(to: url)
        return try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
    }

    /// The same, loaded with frames kept and with the keeping withheld.
    func keptAndWorked(_ movie: String, props: [String: String] = [:]) throws -> (kept: Scene, worked: Scene) {
        let kept = try load(movie, props: props)
        let worked = try FrameKeeping.withheld { try load(movie, props: props) }
        XCTAssertTrue(kept.keepsFrames)
        XCTAssertFalse(worked.keepsFrames)
        return (kept, worked)
    }

    /// Every swept pose of `a` equals `b`'s bit for bit.
    func assertSameSweep(_ a: Scene, _ b: Scene, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let (one, other) = (a.sweptPoseView(), b.sweptPoseView())
        XCTAssertFalse(one.isEmpty, name, file: file, line: line)
        XCTAssertEqual(Set(one.keys), Set(other.keys), name, file: file, line: line)
        for (x, p) in one {
            XCTAssertEqual(CompiledListTests.bits(p), CompiledListTests.bits(other[x] ?? []), "\(name): \(x)", file: file, line: line)
        }
    }

    /// A thing's pose at `t` worked out by its formulas, not read from the sweep, as text exact to the bit.
    func posed(_ s: Scene, _ a: Scene.Actor, _ t: Double, strict: Bool = false) throws -> String {
        CompiledListTests.bits([try s.posed(a, t, strict: strict).map { SweptPose($0.0) }]).joined()
    }

    /// The first formula of `key` on the shape with `id`, with the thing and the key's index.
    func formula(_ s: Scene, _ id: String, _ key: String = "at") throws -> (kept: Bingo.Kept, thing: Scene.Target, key: Int) {
        let a = try thing(s, id)
        return (try XCTUnwrap(a.frame[key]?.first, id), try XCTUnwrap(a.target), try XCTUnwrap(Scene.frameKeys.firstIndex(of: key)))
    }

    /// The shape the scene names `id`, or `<use>/id` in a use.
    func thing(_ s: Scene, _ id: String) throws -> Scene.Actor {
        let x = try XCTUnwrap(s.named[id] ?? s.named.first { $0.key.hasSuffix("/" + id) }?.value, id)
        return s.actor(x)
    }

    /// Each thing of `kept` and of `worked`, which load one movie, posed by its formulas at `t` and the same.
    func assertSamePosed(_ kept: Scene, _ worked: Scene, at t: Double, file: StaticString = #filePath, line: UInt = #line) throws {
        for (n, (a, b)) in zip(kept.actors, worked.actors).enumerated() {
            XCTAssertEqual(try posed(kept, a, t), try posed(worked, b, t), "shape \(n) at \(t)", file: file, line: line)
        }
    }

    func inputs(_ text: String, _ block: String = "", live: Set<String> = []) throws -> Bingo.Inputs {
        let program = try Bingo.Program(parsing: block, reserved: [], source: nil, template: !live.isEmpty)
        var scope = Bingo.Scope(program: program)
        scope.liveParams = live
        return try Bingo.Kept(text: text, scope: scope, path: "test").inputs
    }

    /// A member whose shapes each read one thing: nothing, the param `a`, the param `b`, or the time.
    static let pair = """
    bingo = \"\"\"
    let wide = $a * 10
    \"\"\"

    [params]
    a = 0
    b = 0

    [[shape]]
    id = "none"
    kind = "disc"
    size = 10
    at = [0, 0]
    frame = { at = "= pose + [0, 1]" }

    [[shape]]
    id = "first"
    kind = "disc"
    size = 10
    at = [0, 0]
    frame = { at = "= [wide, 0]" }

    [[shape]]
    id = "second"
    kind = "disc"
    size = 10
    at = [0, 0]
    frame = { at = "= [0, $b * 10]" }

    [[shape]]
    id = "clock"
    kind = "disc"
    size = 10
    at = [0, 0]
    frame = { at = "= [t, 0]" }
    """

    /// One use of `pair`, its `a` eased from 0 to 0.1 s and its `b` from 1 to 1.5 s.
    static let pairMovie = """
    size = [400, 400]
    fps = 30
    end = 3

    [[shape]]
    cast-member = "pair"
    id = "p"
    at = [200, 200]

    [[go]]
    use = "p"
    at = 0
    dur = 0.1
    params = { a = 4 }

    [[go]]
    use = "p"
    at = 1
    dur = 0.5
    params = { b = 6 }
    """

    func testAStampIsWholeSpanOrMoment() throws {
        let s = try load(Self.pairMovie, props: ["pair": Self.pair])
        func stamp(_ id: String, _ t: Double) throws -> ValueStamp {
            let f = try formula(s, id)
            return s.stamp(of: f.kept, thing: f.thing, key: f.key, link: 0, at: t)
        }
        for t in [0, 0.05, 0.5, 2.0] { XCTAssertEqual(try stamp("none", t), .whole, "no input, at \(t)") }
        XCTAssertEqual(try stamp("first", 0.05), .moment(0.05.bitPattern), "inside the go")
        let after = try stamp("first", 0.5)
        guard case .span = after else { return XCTFail("after the go: \(after)") }
        for t in [0.2, 1.2, 2.9] { XCTAssertEqual(try stamp("first", t), after, "one span at \(t)") }
        for t in [0.0, 0.5, 2.0] { XCTAssertEqual(try stamp("clock", t), .moment(t.bitPattern), "the clock, at \(t)") }
        XCTAssertEqual(try stamp("second", 1.2), .moment(1.2.bitPattern))
        XCTAssertNotEqual(try stamp("second", 0.5), try stamp("second", 2.0), "before and after its go are two spans")
    }

    func testAValueIsWorkedOutOnceForASpan() throws {
        let s = try load(Self.pairMovie, props: ["pair": Self.pair])
        let readers = try ["first", "second"].map { try thing(s, $0) }
        // Times no frame of the sweep stands at, so each is worked out by its formulas.
        _ = try FormulaCount.counting { for a in readers { _ = try s.posed(a, 2.013, strict: false) } }
        XCTAssertEqual(try FormulaCount.counting { for a in readers { _ = try s.posed(a, 2.517, strict: false) } }, 0,
                       "both have stopped: each value is the span's, worked out once")
        XCTAssertEqual(try FormulaCount.counting { for a in readers { _ = try s.posed(a, 1.213, strict: false) } }, 1,
                       "while `b` moves, only the formula that reads it is worked out")
        // And what was kept is what is worked out.
        let worked = try FrameKeeping.withheld { try load(Self.pairMovie, props: ["pair": Self.pair]) }
        for t in [2.013, 2.517, 1.213, 0.047] {
            try assertSamePosed(s, worked, at: t)
        }
    }

    func testFramesInAnyOrderGiveTheSame() throws {
        let url = package.appendingPathComponent("Tests/LivenKitTests/Fixtures/compiled/figure.liven")
        let swept = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let view = swept.sweptPoseView()
        let want = view.mapValues { CompiledListTests.bits($0) }
        // Every tenth frame, the last among them: each frame of the figure worked out whole is costly in a debug
        // build, and these cross its moving and its quiet stretches alike.
        let frames = Array(stride(from: swept.frames - 1, through: 0, by: -10)).reversed().map { $0 }
        // Last to first, on a load of its own, each frame worked out anew by a draw.
        let backward = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        var got: [Scene.Target: [String]] = view.mapValues { $0.map { _ in "" } }
        for f in frames.reversed() {
            let t = Double(f) / backward.env.fps
            for x in view.keys { got[x]![f] = try posed(backward, backward.actor(x), t) }
        }
        func picked(_ poses: [String]?) -> [String] { frames.map { poses?[$0] ?? "" } }
        for x in view.keys { XCTAssertEqual(picked(got[x]), picked(want[x]), "last to first: \(x)") }
        // On eight threads at once, each its own frames last to first, on another load: threads with the stack a
        // main thread has (`Cores`), since a figure's formulas recurse deeper than a dispatch worker's stack allows.
        let together = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let things = Array(view.keys)
        let lanes = Cores.each(8, workers: 8) { lane in
            Result { try frames.reversed().filter { $0 % 8 == lane }.map { f in
                (f, try things.map { try self.posed(together, together.actor($0), Double(f) / together.env.fps) })
            } }
        }
        var all: [Scene.Target: [String]] = view.mapValues { $0.map { _ in "" } }
        for lane in lanes {
            for (f, poses) in try lane.get() {
                for (x, p) in zip(things, poses) { all[x]![f] = p }
            }
        }
        for x in view.keys { XCTAssertEqual(picked(all[x]), picked(want[x]), "eight threads: \(x)") }
    }

    func testALetInAMomentIsThatMomentsOwn() throws {
        let member = """
        bingo = \"\"\"
        let v = $p * 10
        \"\"\"

        [params]
        p = 0

        [[shape]]
        id = "now"
        kind = "disc"
        size = 10
        at = [0, 0]
        frame = { at = "= [v, 0]" }

        [[shape]]
        id = "back"
        kind = "disc"
        size = 10
        at = [0, 0]
        frame = { at = "= [v, ago(0.5, v)]" }
        """
        let movie = "size = [400, 400]\nfps = 30\nend = 2\n\n[[shape]]\ncast-member = \"m\"\nid = \"u\"\nat = [200, 200]\n\n[[go]]\nuse = \"u\"\nat = 0\ndur = 1\nparams = { p = 3 }\n"
        let (kept, worked) = try keptAndWorked(movie, props: ["m": member])
        assertSameSweep(kept, worked, "a `let` read now and in a moment")
        // After the go, its moment inside it: `v` now is the span's, `v` then is the moment's own.
        for t in [1.213, 1.317, 0.613] {
            try assertSamePosed(kept, worked, at: t)
        }
    }

    func testAThingUnderAMovingGroupReadsAnother() throws {
        let movie = """
        size = [400, 400]
        fps = 30
        end = 3

        [[shape]]
        id = "x"
        kind = "disc"
        size = 10
        at = [100, 100]

        [group.g]
        at = [0, 0]
        move = { at = 1, dur = 1, to = [80, 40] }

        [[shape]]
        id = "r"
        in = "g"
        kind = "disc"
        size = 10
        at = [0, 0]
        frame = { at = "= at('x') + [0, 10]" }
        """
        let (kept, worked) = try keptAndWorked(movie)
        let f = try formula(kept, "r")
        XCTAssertEqual(kept.stamp(of: f.kept, thing: f.thing, key: f.key, link: 0, at: 1.5), .moment(1.5.bitPattern), "while the group above the reader moves")
        guard case .span = kept.stamp(of: f.kept, thing: f.thing, key: f.key, link: 0, at: 2.5) else { return XCTFail("after the group stops") }
        assertSameSweep(kept, worked, "a reader under a moving group")
        for t in [0.513, 1.517, 2.613] {
            try assertSamePosed(kept, worked, at: t)
        }
    }

    func testAFormulasInputs() throws {
        func made(_ change: (inout Bingo.Inputs) -> Void) -> Bingo.Inputs {
            var out = Bingo.Inputs()
            change(&out)
            return out
        }
        let cases: [(text: String, block: String, live: Set<String>, inputs: Bingo.Inputs)] = [
            ("= 3 + pi", "", [], made { _ in }),
            ("= t * 2", "", [], made { $0.timed = true; $0.clock = true }),
            ("= vel('a')", "", [], made { $0.timed = true; $0.speeds = true; $0.readers = true }),
            ("= stretch('a')", "", [], made { $0.timed = true; $0.speeds = true; $0.readers = true }),
            ("= world_vel('a')", "", [], made { $0.timed = true; $0.clock = true; $0.clockedCall = true; $0.readers = true }),
            ("= $lift + 1", "", ["lift"], made { $0.params = ["lift"] }),
            ("= tilt('a')", "", [], made { $0.timed = true; $0.things = true; $0.readers = true }),
            ("= along('a', 0.5)", "fn along(x, f) = f * 2", [], made { $0.timed = true; $0.readers = true }),
            ("= pose + 1", "", [], made { $0.pose = true }),
            ("= place + [1, 0]", "", [], made { $0.place = true }),
            ("= place + 1", "let place = 3", [], made { _ in }),
            ("= item(route, 1) + count(rows)", "", [], made { $0.lists = ["route", "rows"] }),
            ("= total(scores)", "let scores = column(rows, 'score')", [], made { $0.lists = ["rows"] }),
            ("= count(3)", "fn count(x) = x + 1", [], made { _ in }),
            ("= i * 10 + n", "", [], made { $0.copy = true }),
            ("= spread(0, 10)", "", [], made { $0.copy = true }),
            ("= spread(0, 10)", "fn spread(a, b) = a + b", [], made { _ in }),
            ("= ago(0.5, t)", "", [], made { $0.timed = true; $0.clock = true; $0.clockedCall = true; $0.moment = true }),
            ("= at_time(2, pose)", "", [], made { $0.timed = true; $0.clock = true; $0.clockedCall = true; $0.moment = true; $0.pose = true; $0.later = true }),
            ("= hit('a', 'b')", "", [], made { $0.timed = true; $0.clock = true; $0.clockedCall = true; $0.readers = true; $0.later = true }),
        ]
        for c in cases {
            XCTAssertEqual(try inputs(c.text, c.block, live: c.live), c.inputs, "\(c.text) with `\(c.block)`")
        }
        XCTAssertTrue(try inputs("= pose + item(route, 0)").still, "a `pose` and a list leave it still")
        XCTAssertFalse(try inputs("= $lift", live: ["lift"]).still)
        XCTAssertFalse(try inputs("= t").still)
    }

    func testALetsInputsReachThroughDefinitions() throws {
        let program = try Bingo.Program(parsing: """
        fn swing(k) = sin(t * k)
        let now = t
        let later = now + 1
        let swung = swing(90) + pose
        let ends = item(route, 0) + item(route, count(route) - 1)
        let span = ends * 2
        let back = at_time(3, span)
        let plain = pi / 4
        """)
        XCTAssertNotNil(program.letInputs)
        XCTAssertEqual(program.inputs(ofLet: "now")?.clock, true)
        XCTAssertEqual(program.inputs(ofLet: "later")?.clock, true, "through a `let`")
        let swung = try XCTUnwrap(program.inputs(ofLet: "swung"))
        XCTAssertTrue(swung.clock && swung.pose, "through a `fn`")
        let span = try XCTUnwrap(program.inputs(ofLet: "span"))
        XCTAssertEqual(span.lists, ["route"])
        XCTAssertTrue(span.still)
        let back = try XCTUnwrap(program.inputs(ofLet: "back"))
        XCTAssertTrue(back.moment && back.later && back.lists == ["route"])
        XCTAssertEqual(program.inputs(ofLet: "plain"), Bingo.Inputs())
        XCTAssertNil(program.inputs(ofLet: "swing"), "a `fn` is no `let`")
        XCTAssertNil(program.inputs(ofLet: "nothing"))
        // A `let`'s inputs are a formula's that reads it alone.
        for name in program.lets.keys {
            let kept = try Bingo.Kept(text: "= \(name)", scope: Bingo.Scope(program: program), path: "test")
            XCTAssertEqual(program.inputs(ofLet: name), kept.inputs, name)
        }
    }

    func testTheTableIsDroppedWhereADefinitionIsSet() throws {
        var program = try Bingo.Program(parsing: "let a = 1\nlet b = a + 1")
        XCTAssertNotNil(program.letInputs)
        let other = try Bingo.Program(parsing: "let a = t")
        program.setLet("a", other.lets["a"]!)
        XCTAssertNil(program.letInputs)
        XCTAssertNil(program.reaches)
        XCTAssertEqual(program.inputs(ofLet: "b")?.clock, true, "worked out as the program stands")
        program.keepReaches()
        XCTAssertEqual(program.letInputs?["b"]?.clock, true)
    }

    /// The programs a scene's formulas are kept in, one of each: the movie's own and each use's.
    func programs(_ scene: Scene) -> [Bingo.Scope] {
        var seen = Set<String>()
        var out: [Bingo.Scope] = []
        for scope in [scene.scope] + KeptReadsTests.kept(scene).map(\.1.scope) {
            let p = scope.program
            let key = p.lets.keys.sorted().map { "\($0)@\(p.lets[$0]!.line)=\(p.lets[$0]!.body.offset)" }.joined(separator: ",")
                + "|" + scope.liveParams.sorted().joined(separator: ",") + "|" + (p.letInputs.map { "\($0.values.map(\.params).reduce(into: Set<String>()) { $0.formUnion($1) }.sorted())" } ?? "")
            if seen.insert(key).inserted { out.append(scope) }
        }
        return out
    }

    /// Each program's kept table is the one made afresh from it, a template's filled program's among them; and each
    /// `let` the kept walk names reads no clock, moving param, thing, `pose`, `place`, copy or moment. The count of
    /// `let`s the walk named.
    @discardableResult
    func assertKeepableLetsStand(_ scene: Scene, _ label: String) -> Int {
        var named = 0
        for scope in programs(scene) {
            let program = scope.program
            if let given = program.letInputs {
                var fresh = program
                fresh.keepReaches()
                XCTAssertEqual(given, fresh.letInputs, "\(label): a program's table of inputs")
            }
            let whole = program.keepable(beats: Set(scope.beats.keys), frame: scope.frame != nil)
            for name in whole {
                guard let inputs = program.inputs(ofLet: name) else { XCTFail("\(label): `\(name)` is no `let`"); continue }
                XCTAssertFalse(inputs.clock || inputs.things || inputs.pose || inputs.place || inputs.copy || inputs.moment, "\(label): `let \(name)` reads \(inputs)")
                XCTAssertTrue(inputs.params.isEmpty, "\(label): `let \(name)` reads \(inputs.params)")
                named += 1
            }
            // A `let` kept for a moment reads the clock or a moving param, and still none of the rest.
            for name in program.frameKeepable(beats: Set(scope.beats.keys), frame: scope.frame != nil) {
                guard let inputs = program.inputs(ofLet: name) else { XCTFail("\(label): `\(name)` is no `let`"); continue }
                XCTAssertTrue(inputs.clock || !inputs.params.isEmpty, "\(label): `let \(name)` is kept for a moment and reads \(inputs)")
                XCTAssertFalse(inputs.things || inputs.pose || inputs.place || inputs.copy || inputs.moment, "\(label): `let \(name)` reads \(inputs)")
            }
        }
        return named
    }

    func testKeepableLetsHaveNoMovingInput() throws {
        var named = 0
        for name in ChangeSpanTests.sweep {
            let scene = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples").appendingPathComponent(name)) as? Scene, name)
            named += assertKeepableLetsStand(scene, name)
        }
        for name in ["figure.liven", "list-route.liven", "point-route.liven"] {
            let scene = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Tests/LivenKitTests/Fixtures/compiled").appendingPathComponent(name)) as? Scene, name)
            named += assertKeepableLetsStand(scene, name)
        }
        XCTAssertGreaterThan(named, 0)
        try requireCarried("neomod")
        for (folder, look) in [(try XCTUnwrap(StyleFolder.carried.first { $0.name == "neomod" }), "neomod"), (try TooledPreset.folder, TooledPreset.name)] {
            for name in folder.members {
                let scene = try loadDrawing(castMember: try XCTUnwrap(folder.member(name)), style: look)
                assertKeepableLetsStand(scene, "\(folder.name)/\(name)")
            }
        }
    }
}
