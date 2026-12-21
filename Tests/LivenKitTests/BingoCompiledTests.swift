import XCTest
@testable import LivenKit

/// A `frame` formula worked out as a flat program (`Bingo.Compiled`) gives exactly what the tree gives, value for
/// value and refusal for refusal: every example and every member of the built-in cast swept both ways, a table of
/// formulas of every kind worked out both ways over a grid of inputs, and the cases where the flat program yields.
final class BingoCompiledTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-compiled-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    // MARK: - Helpers

    /// A value as text exact to the bit.
    static func bits(_ v: Bingo.Value) -> String {
        switch v {
        case .number(let d): return "n\(d.bitPattern)"
        case .point(let x, let y): return "p\(x.bitPattern),\(y.bitPattern)"
        case .point3(let x, let y, let z): return "q\(x.bitPattern),\(y.bitPattern),\(z.bitPattern)"
        case .word(let s): return "w'\(s)'"
        case .list(let parts): return "[" + parts.map(bits).joined(separator: ";") + "]"
        case .turn, .transform: return "m\(Scene.Bits(v).a),\(Scene.Bits(v).b),\(Scene.Bits(v).c),\(Scene.Bits(v).word ?? "")"
        }
    }

    /// Every swept pose, its formulas' values among it, exact to the bit.
    static func sweep(_ s: Scene) -> [Scene.Target: [String]] {
        s.sweptPoseView().mapValues { poses in
            poses.map { p in
                guard let p else { return "-" }
                let framed = p.framed.keys.sorted().map { "\($0)=\(bits(p.framed[$0]!))" }.joined(separator: " ")
                return "\([p.x, p.y, p.w, p.h, p.tilt, p.alpha].map(\.bitPattern)) \(framed)"
            }
        }
    }

    /// The sweep of a load made four ways, flat and on the tree, with frames kept and withheld: each the same as the
    /// tree's with nothing kept. The number of things compared.
    @discardableResult
    func assertFourWays(_ name: String, _ load: @escaping () throws -> Scene, file: StaticString = #filePath, line: UInt = #line) throws -> Int {
        let reference = Self.sweep(try FrameKeeping.withheld { try BingoCompiling.withheld(load) })
        let ways: [(String, () throws -> Scene)] = [
            ("flat, kept", { try BingoCompiling.forced(load) }),
            ("flat, withheld", { try FrameKeeping.withheld { try BingoCompiling.forced(load) } }),
            ("tree, kept", { try BingoCompiling.withheld(load) }),
        ]
        for (way, make) in ways {
            let s = try make()
            let got = Self.sweep(s)
            XCTAssertEqual(Set(got.keys), Set(reference.keys), "\(name), \(way)", file: file, line: line)
            for (x, poses) in reference where got[x] != poses {
                XCTFail("\(name), \(way): \(x) differs", file: file, line: line)
                break
            }
        }
        return reference.count
    }

    /// `movie` written into the scratch folder with each member of `props` beside it, loaded.
    func load(_ movie: String, props: [String: String] = [:]) throws -> Scene {
        for (name, text) in props { try Data(text.utf8).write(to: scratch.appendingPathComponent("props/\(name).toml")) }
        let url = scratch.appendingPathComponent("movie.liven")
        try Data(movie.utf8).write(to: url)
        return try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
    }

    /// The refusal a load of `movie` gives, as text, flat and on the tree.
    func refusals(_ movie: String, props: [String: String] = [:]) -> (flat: String, tree: String) {
        func refusal(_ make: () throws -> Drawing) -> String {
            do { _ = try make(); return "no refusal" } catch { return "\(error)" }
        }
        let url = scratch.appendingPathComponent("movie.liven")
        do {
            for (name, text) in props { try Data(text.utf8).write(to: scratch.appendingPathComponent("props/\(name).toml")) }
            try Data(movie.utf8).write(to: url)
        } catch {
            return ("\(error)", "")
        }
        return (refusal { try BingoCompiling.forced { try loadDrawing(scene: url) } },
                refusal { try BingoCompiling.withheld { try loadDrawing(scene: url) } })
    }

    /// A formula kept in a scope of `block`'s program with its kept `let`s, as a use's is, and its routine.
    func kept(_ text: String, _ block: String, each: (i: Int, n: Int)? = (2, 5), live: Set<String> = []) throws -> (kept: Bingo.Kept, link: Bingo.Compiled.Link?) {
        var scope = Bingo.Scope(program: try Bingo.Program(parsing: block), beats: ["beat": 1.25], frame: (1920, 1080))
        scope.each = each
        scope = scope.keepingLets()
        scope.liveParams = live
        let kept = try Bingo.Kept(text: text, scope: scope, path: "test")
        return (kept, Bingo.Compiled.link(for: kept))
    }

    // MARK: - Movies

    func testEveryExampleIsTheSameFlatOrOnTheTree() throws {
        var compared = 0
        for name in ChangeSpanTests.sweep {
            let url = package.appendingPathComponent("Examples").appendingPathComponent(name)
            compared += try assertFourWays(name) { try XCTUnwrap(try loadDrawing(scene: url) as? Scene, name) }
        }
        XCTAssertGreaterThan(compared, 0)
    }

    func testTheBuiltInCastIsTheSame() throws {
        try requireCarried("neomod")
        for (folder, look) in [(try XCTUnwrap(StyleFolder.carried.first { $0.name == "neomod" }), "neomod"), (try TooledPreset.folder, TooledPreset.name)] {
            for name in folder.members {
                let url = try XCTUnwrap(folder.member(name))
                try assertFourWays("\(folder.name)/\(name)") { try loadDrawing(castMember: url, style: look) }
            }
        }
    }

    func testTheFigureIsTheSame() throws {
        // The figure's first ten frames, as its whole sixty take minutes to sweep four ways in a debug build.
        let fixture = package.appendingPathComponent("Tests/LivenKitTests/Fixtures/compiled")
        let text = try String(contentsOf: fixture.appendingPathComponent("figure.liven"), encoding: .utf8)
        try FileManager.default.removeItem(at: scratch.appendingPathComponent("props"))
        try FileManager.default.copyItem(at: fixture.appendingPathComponent("props"), to: scratch.appendingPathComponent("props"))
        let url = scratch.appendingPathComponent("figure.liven")
        try Data(text.replacingOccurrences(of: "end = 1.95", with: "end = 0.3").utf8).write(to: url)
        let compared = try assertFourWays("figure") { try XCTUnwrap(try loadDrawing(scene: url) as? Scene) }
        XCTAssertGreaterThan(compared, 0)
        // The figure moves, so its formulas have routines without forcing, and most run with no tree instruction.
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let tally = s.flatTally()
        XCTAssertGreaterThan(tally.flat, tally.partial + tally.tree)
    }

    // MARK: - Formulas

    /// A block every formula of the table may read: a kept `let`, one of the moment, one of the pose, `fn`s that
    /// give one value, several and a word.
    static let block = """
    let kept = 3 * beat
    let moving = t * 2 + kept
    let posed = pose * 2
    let parts = four(t)
    fn four(a) = [a, a + 1, [a, 2], [a, 1, 0]]
    fn twice(a) = a * 2
    fn sided(a, b) = if a > b then a - b else b - a
    fn tone(f) = mix('#ff0000', '#0000ff', clamp(f, 0, 1))
    fn tot(a) = sum(k, 4, a * k)
    fn ring(a) = list(k, 5, a + k)
    fn nest(a) = sum(j, 3, sum(k, j + 1, a * k + j))
    fn top(a) = most(list(k, 4, a * k))
    """

    func testEveryKindOfExpression() throws {
        let formulas: [(text: String, flat: Bool)] = [
            ("= 4.5", true), ("= kept", true), ("= moving", true), ("= posed", true), ("= parts[2]", true), ("= parts[3]", true),
            ("= twice(t)", true), ("= sided(t, 1)", true), ("= t", true), ("= pose", true), ("= pi", true), ("= i + n", true),
            ("= frame_w / frame_h", true), ("= beat", true), ("= light_amount", true), ("= 'accent'", true),
            ("= [t, 2]", true), ("= [t, 2, 3]", true), ("= [t, 'a']", true), ("= [1, 2, 3, 4][1]", true), ("= -t", true), ("= -[t, 1]", true),
            ("= t + 1", true), ("= t - 1", true), ("= t * 3", true), ("= t / 7", true), ("= [t, 1] * 2", true), ("= 2 * [t, 1]", true),
            ("= [t, 1] / 2", true), ("= [t, 1, 2] + [1, 1, 1]", true), ("= [t, 1] - [1, t]", true),
            ("= t < 1", true), ("= t <= 1", true), ("= t > 1", true), ("= t >= 1", true), ("= t == 0", true), ("= t != 0", true),
            ("= 'a' == 'a'", true), ("= if t > 1 then 1 else 2", true), ("= if t > 1 then 'a' else 'b'", true),
            ("= if t > 100 then 1 / 0 else 2", true), ("= sum(k, 3, k * t)", true), ("= 2 * sum(k, 3, k * t) + 1", true), ("= ago(1, t)", false),
            ("= sin(t * 40)", true), ("= cos(t * 40)", true), ("= abs(-t)", true), ("= round(t * 1.5)", true), ("= floor(t)", true),
            ("= ceil(t)", true), ("= fract(t * 1.3)", true), ("= sqrt(t * t)", true), ("= exp(t)", true), ("= sign(t - 1)", true),
            ("= min(t, 1, 0.5)", true), ("= max(t, 1, 0.5)", true), ("= clamp(t, 0.2, 0.9)", true), ("= remap(t, 0, 2, 10, 20)", true),
            ("= pulse(t, 0.3, 1)", true), ("= polar(t, 30)", true), ("= turn(t)", true), ("= mix(1, 3, t)", true),
            ("= mix([0, 0], [4, 2], t)", true), ("= mix([0, 0, 1], [4, 2, 0], t)", true), ("= len([t, 2])", true), ("= len([t, 2, 1])", true),
            ("= x([t, 2])", true), ("= y([t, 2, 9])", true), ("= z([t, 2, 9])", true), ("= rotx([t, 2, 1], 33)", true),
            ("= roty([t, 2, 1], 33)", true), ("= rotz([t, 2, 1], 33)", true), ("= project([t, 2, 1])", true), ("= project([t, 2, 1], 0.1)", true),
            ("= smooth(0, 2, t)", true), ("= pow(t, 1.5)", true), ("= mod(t * 7, 3)", true), ("= mod(-t * 7, 3)", true),
            ("= dist([t, 1], [3, 4])", true), ("= dist([t, 1, 2], [3, 4, 5])", true), ("= dot([t, 1], [3, 4])", true),
            ("= dot([t, 1, 2], [3, 4, 5])", true), ("= angle([t, -1])", true), ("= unit([t, 1])", true), ("= unit([t, 1, 2])", true),
            ("= rand(t, 2)", true), ("= noise(t * 3)", true), ("= spread(0, 10)", true), ("= stagger(2)", true), ("= grid(3, 10)", true),
            ("= ease('out-cubic', t / 2)", true), ("= format(t * 1000, 'count')", true), ("= join('a', t)", true), ("= tone(t / 2)", true),
            ("= mix('#ff0000', '#00ff00', t / 3)", true), ("= shade('#336699', 1)", true),
            ("= gauss(t - 1, 0.5)", true), ("= superellipse(t * 40, 2, 3, 2.5)", true), ("= cross([t, 1, 2], [3, 4, 5])", true),
            ("= list(k, 4, k * t)", true), ("= list(k, 2, k * t)", true), ("= list(k, 3, k * t)", true), ("= list(k, 3, [k, t])", true),
            ("= list(k, 0, t)", true), ("= sum(k, 4, [k, t])", true), ("= sum(k, 0, t)", true), ("= sum(k, t * 2, k)", true),
            ("= sum(j, 3, sum(k, j + 1, k * t + j))", true), ("= list(j, 2, list(k, j + 2, k * t))", true),
            ("= tot(t)", true), ("= ring(t)[3]", true), ("= nest(t)", true), ("= sum(k, 3, tot(k + t))", true),
        ]
        for (text, flat) in formulas {
            let (kept, link) = try kept(text, Self.block)
            if !flat { XCTAssertNil(link, text); continue }
            let routine = try XCTUnwrap(link, text)
            var ranFlat = 0
            for t in [0.0, 0.37, 1.5, 2.25] {
                for pose in [Bingo.Value.point(3, -4), .number(0.5)] {
                    let tree = Result { try kept.evaluate(t: t, pose: pose, place: nil, read: Bingo.Compiled.noRead, strict: true) }
                    guard let got = routine.run(kept, t: t, pose: pose, place: nil, strict: true, use: -1, param: nil) else { continue }
                    ranFlat += 1
                    switch tree {
                    case .success(let v): XCTAssertEqual(Self.bits(got), Self.bits(v), "\(text) at \(t), pose \(pose)")
                    case .failure(let e): XCTFail("\(text) at \(t), pose \(pose): flat gave \(got), the tree refused: \(e)")
                    }
                }
            }
            XCTAssertGreaterThan(ranFlat, 0, "\(text) never ran flat")
        }
        // A list function of a list worked out in the formula, which may read the time or a `fn`'s parameter: the
        // flat program is never given it as a constant fixed when the file is read, so wherever it runs flat it gives
        // the tree's value at every moment, and otherwise it yields.
        for text in ["= most(list(k, 4, k * t))", "= least(list(k, 3, k - t))", "= total(ring(t))", "= count(list(k, 3, t))",
                     "= top(t)", "= sum(j, 3, most(list(k, 2, j * k * t)))"] {
            let (kept, link) = try kept(text, Self.block)
            guard let routine = link else { continue }
            for t in [0.0, 0.37, 1.5, 2.25] {
                let tree = try kept.evaluate(t: t, pose: .number(0.5), place: nil, read: Bingo.Compiled.noRead, strict: true)
                if let got = routine.run(kept, t: t, pose: .number(0.5), place: nil, strict: true, use: -1, param: nil) {
                    XCTAssertEqual(Self.bits(got), Self.bits(tree), "\(text) at \(t)")
                }
            }
        }
        // `-$p` against a literal: a moving param's value read through the frame, negated, is the literal's negation.
        let (minus, link) = try kept("= -$p * 2", "", live: ["p"])
        let got = try XCTUnwrap(link?.run(minus, t: 0, pose: .number(0), place: nil, strict: true, use: 0, param: { _ in .number(3.7) }))
        let literal = try Bingo.evaluate("= -3.7 * 2", in: Bingo.Scope())
        XCTAssertEqual(Self.bits(got), Self.bits(literal))
    }

    static let refusing = """
    size = [400, 200]
    fps = 10
    end = 2
    bingo = '''
    fn part(p, k) = p[k]
    '''

    [[shape]]
    kind = "rect"
    id = "box"
    size = [10, 10]
    at = [300, 20]
    fly = { land = 1.5, from = [-280, 0] }
    """

    func testARefusalIsTheTreesWord() throws {
        for formula in ["= pose / (t - t)", "= part(pose, 9)", "= pose + t", "= pose + nowhere", "= if t > 0.5 then pose / 0 else pose"] {
            let movie = Self.refusing + "\nframe = { at = \"\(formula)\" }\n"
            let (flat, tree) = refusals(movie)
            XCTAssertNotEqual(tree, "no refusal", formula)
            XCTAssertEqual(flat, tree, formula)
        }
    }

    /// A behavior on a plain shape of the movie, in a `during` window, reading its thing's own `material` and
    /// `jaunt`: each formula has a routine that reads those numbers as its own and yields nowhere, and every swept pose
    /// is the tree's to the bit, four ways.
    func testABehaviorInAWindowReadingItsOwnNumbersRunsFlat() throws {
        let movie = """
            size = [400, 400]
            fps = 24
            end = 3

            [[shape]]
            kind = "rect"
            id = "pillow"
            at = [200, 200]
            size = [80, 40]
            material = "rubber"
            jaunt = 0.6
            behave = [{ use = "breathe", from = 0.5, until = 2 }, { use = "tick", from = 0.25, until = 2.5 }]
            """
        try assertFourWays("pillow") { try self.load(movie) }
        let s = try BingoCompiling.forced { try self.load(movie) }
        guard case .shape(let n)? = s.named["pillow"] else { return XCTFail("no pillow") }
        for key in ["scale", "tilt"] {
            let link = try XCTUnwrap(s.actors[n].frame[key]?.first?.flat, key)
            XCTAssertTrue(link.compiled.readsOwn, key)
            XCTAssertFalse(link.routine.code.contains { if case .yield = $0 { return true } else { return false } }, key)
            XCTAssertFalse(link.routine.holdsTree, key)
        }
    }

    /// Formulas that call readers with their arguments written, another thing's place, a speed and the `stretch`
    /// behavior's strike and speed readers: each has a routine that declares its reads, reads them before its run,
    /// yields nowhere and holds no tree instruction, and every swept pose is the tree's to the bit, four ways.
    func testAReaderWithItsArgumentsWrittenRunsFlat() throws {
        let movie = """
            size = [400, 400]
            fps = 24
            end = 3

            [[shape]]
            kind = "disc"
            id = "lead"
            at = [60, 200]
            size = 30
            move = { at = 0.25, dur = 2, to = [340, 120], ease = "in-cubic" }

            [[shape]]
            kind = "disc"
            id = "follow"
            at = [60, 260]
            size = 30
            material = "rubber"
            jaunt = 1
            move = { at = 0.5, dur = 1.5, to = [300, 300], ease = "in-out-cubic" }
            behave = "stretch"
            frame = { at = "= at('lead') + [0, 60]", opacity = "= clamp(1 - len(vel()) / 4000, 0, 1)", tilt = "= if t > 99 then 0 else x(vel('lead')) / 100" }
            """
        try assertFourWays("follow") { try self.load(movie) }
        let s = try BingoCompiling.forced { try self.load(movie) }
        guard case .shape(let n)? = s.named["follow"] else { return XCTFail("no follow") }
        var declared = 0
        for (key, chain) in s.actors[n].frame {
            for kept in chain where kept.callsReaders {
                let link = try XCTUnwrap(kept.flat, "\(key): \(kept.text)")
                XCTAssertFalse(link.reads.isEmpty, "\(key): \(kept.text)")
                XCTAssertFalse(link.routine.code.contains { if case .yield = $0 { return true } else { return false } }, key)
                declared += link.reads.count
            }
        }
        XCTAssertGreaterThan(declared, 3)
    }

    /// A reader whose argument is worked out has no read to declare before the run, and its formula is the tree's whole.
    func testAReaderWithAWorkedArgumentIsOnTheTree() throws {
        let (_, link) = try kept("= at('x', 1 + 1)", "")
        XCTAssertNil(link)
        let (_, written) = try kept("= at('x', 2)", "")
        XCTAssertEqual(try XCTUnwrap(written).reads.map(\.read.copy), [2])
    }

    /// The depth mannequin walking its route (`Fixtures/skeleton/`): every reach and look formula, which reads the
    /// route at distances its own `fn`s work out, has a flat routine that declares its route and yields nowhere, and
    /// every joint of the figure stands where the tree puts it, to the bit, across its walk.
    func testAReachAndALookRunFlatAndStandWhereTheTreePutsThem() throws {
        let url = package.appendingPathComponent("Tests/LivenKitTests/Fixtures/skeleton/scene.liven")
        let flat = try BingoCompiling.forced { try XCTUnwrap(try loadDrawing(scene: url) as? Scene) }
        let tree = try BingoCompiling.withheld { try XCTUnwrap(try loadDrawing(scene: url) as? Scene) }
        var linked = 0
        for rig in flat.useRigs.values {
            let formulas = rig.reaches.map(\.target).compactMap { aim -> Bingo.Kept? in
                if case .formula(let k) = aim { return k } else { return nil }
            } + rig.looks.compactMap { l -> Bingo.Kept? in
                if case .formula(let k) = l.toward { return k } else { return nil }
            }
            for kept in formulas {
                let link = try XCTUnwrap(kept.flat, kept.text)
                XCTAssertFalse(link.reads.isEmpty, kept.text)
                XCTAssertFalse(link.compiled.reachesTree(link.routine), kept.text)
                linked += 1
            }
        }
        XCTAssertGreaterThanOrEqual(linked, 4)
        XCTAssertTrue(tree.useRigs.values.allSatisfy { rig in rig.reaches.allSatisfy { if case .formula(let k) = $0.target { return k.flat == nil } else { return true } } })
        for u in flat.useRigs.keys.sorted() {
            for k in stride(from: 0, through: 360, by: 7) {
                let t = Double(k) / 30
                let a = PoseMemo.fresh { flat.skeleton(of: u, at: t) }
                let b = PoseMemo.fresh { tree.skeleton(of: u, at: t) }
                XCTAssertEqual(a?.worlds, b?.worlds, "use \(u) at \(t)")
            }
        }
    }

    func testAFlatFormulaAllocatesNoValue() throws {
        for text in ["= sided(moving, 1) * 2 + sin(t * 30) - kept", "= tot(t) + nest(t) + sum(k, 3, gauss(k, 2))"] {
            let (_, link) = try kept(text, Self.block)
            let routine = try XCTUnwrap(link, text).routine
            XCTAssertFalse(routine.holdsTree, text)
            for op in routine.code {
                switch op {
                case .tree, .list, .boxed: XCTFail("\(text): \(op) works a value out on the tree or makes one")
                default: break
                }
            }
        }
    }

    func testARowEnteredTwiceYields() throws {
        let (kept, link) = try kept("= moving + 1", Self.block)
        let l = try XCTUnwrap(link)
        let row = Bingo.Compiled.Row(l.compiled)
        let frame = Bingo.Compiled.Frame(t: 0.5, pose: .number(0), place: nil, strict: true, use: -1, param: nil, memo: nil)
        row.running = true
        XCTAssertNil(row.run(l.routine, kept, frame))
        row.running = false
        let tree = try kept.evaluate(t: 0.5, pose: .number(0), read: Bingo.Compiled.noRead, strict: true)
        XCTAssertEqual(Self.bits(try XCTUnwrap(row.run(l.routine, kept, frame))), Self.bits(tree))
    }

    func testAFnThatReadsAWordIsOnTheTree() throws {
        let movie = """
        size = [400, 200]
        fps = 10
        end = 2
        bingo = '''
        fn tone(f) = mix('teal', '#204060', f)
        '''

        [[shape]]
        kind = "rect"
        id = "box"
        size = [10, 10]
        at = [300, 20]
        fly = { land = 1.5, from = [-280, 0] }
        frame = { color = "= tone(clamp(t / 2, 0, 1))", tilt = "= t * 30" }
        """
        try assertFourWays("tone") { try self.load(movie) }
        let s = try load(movie)
        let swept = try XCTUnwrap(Self.sweep(s).values.first)
        XCTAssertTrue(swept.contains { $0.contains("color=w'#") }, "the color is a word in hex")
    }

    // MARK: - Where the file is read

    /// A block a formula worked out where the file is read may reach: lists read by name and by column, `item` in
    /// `fn`s, `sum` and `list` over them, the three natives, a `fn` whose calls are kept, and one whose parameter
    /// shadows a list.
    static let loadBlock = """
    let base = 2 * beat
    let sz = column(team, 'score')
    fn pick(k) = item(sizes, k) * base
    fn spot(k) = item(spots, k)
    fn scores(k) = item(sz, k)
    fn tot(a) = sum(k, count(sizes), item(sizes, k) * a)
    fn ring(a) = list(k, 6, superellipse(k * 60, a, 2, 2.5))
    fn bell(a) = gauss(a, 2) + cross([a, 1, 0], [0, 1, a])[2]
    fn sq(a) = a * a
    fn big(a) = sq(a) + sq(a + 1) + sq(a + 2) + sq(a + 3) + sq(a + 4) + sq(a + 5) + sq(a + 6) + sq(a + 7) + sq(a + 8) + sq(a + 9) + sq(a + 10)
    fn bad(sizes) = item(sizes, 0)
    fn arch(f) = sum(j, 8, dist(spot(mod(j, 2)), spot(mod(j + 1, 2))) * f)
    """

    /// The scope a member's formulas are worked out in where the file is read, with lists and its kept `let`s, as
    /// `CastMembers.expand` makes one, and marked to run flat or not.
    func loadScope(flat: Bool, each: (i: Int, n: Int)?, missing: Bool) throws -> Bingo.Scope {
        let lists = [
            "sizes": DataList(items: [.number(2), .number(3.5), .number(-1)]),
            "spots": DataList(items: [.point(1, 2), .point(3, 4)]),
            "names": DataList(items: [.word("x"), .word("y")]),
            "team": DataList(fields: ["name", "score"], rows: [["name": .word("a"), "score": .number(3)], ["name": .word("b"), "score": .number(5)]]),
        ]
        var scope = Bingo.Scope(program: try Bingo.Program(parsing: Self.loadBlock), beats: ["beat": 1.25], frame: (1920, 1080),
                                missing: missing ? { _ in 0 } : nil, lists: lists)
        scope = scope.keepingLets()
        scope.each = each
        scope.flat = flat
        return scope
    }

    func testAFormulaWhereTheFileIsReadIsTheTreesValue() throws {
        let formulas: [(text: String, flat: Bool)] = [
            ("= pick(1)", true), ("= pick(i) + n", true), ("= spot(1)", true), ("= scores(1)", true), ("= tot(1.5)", true),
            ("= ring(3)", true), ("= ring(3)[2]", true), ("= bell(1.2)", true), ("= big(2) + big(2) + big(3)", true),
            ("= count(sizes) + total(sizes) + most(sizes) + least(sizes)", true), ("= count(team)", true), ("= arch(0.5)", true),
            ("= list(k, count(sizes), pick(k))", true), ("= sum(k, 3, [k, base])", true), ("= base", true),
            // Refused, flat and on the tree alike: the flat program yields and the tree gives its words.
            ("= item(sizes, 5)", false), ("= item(names, 0)", false), ("= item(team, 0)", false), ("= pick(7)", false),
            ("= column(team, 'score')", false), ("= sizes", false), ("= t", false), ("= pose", false), ("= nowhere", false),
            ("= gauss(1, 0)", false), ("= superellipse(1, 0, 1, 1)", false), ("= cross([1, 2], [3, 4])", false),
            ("= sum(k, 2000, k)", true), ("= sum(k, 2.5, k)", false), ("= list(k, -1, k)", false), ("= sum(k, 2, if k > 0 then 'a' else 'b')", false),
            ("= bad(1)", false), ("= pick(1) + place", false),
        ]
        for (text, flat) in formulas {
            var ranFlat = false
            for each in [nil, (i: 1, n: 4)] as [(i: Int, n: Int)?] {
                for missing in [false, true] {
                    let tree = Result { try Bingo.evaluate(text, in: try loadScope(flat: false, each: each, missing: missing)) }
                    let scope = try loadScope(flat: true, each: each, missing: missing)
                    let got = Result { try Bingo.evaluate(text, in: scope) }
                    let way = "\(text), each \(each.map { "\($0.i)/\($0.n)" } ?? "none"), missing \(missing)"
                    switch (tree, got) {
                    case (.success(let a), .success(let b)): XCTAssertEqual(Self.bits(b), Self.bits(a), way)
                    case (.failure(let a), .failure(let b)): XCTAssertEqual("\(b)", "\(a)", way)
                    default: XCTFail("\(way): flat \(got), tree \(tree)")
                    }
                    let token = try XCTUnwrap(scope.keptToken)
                    let e = try Bingo.expression(text, ownSum: false)
                    if token.compiled(scope).load(e, Bingo.Context.Held(scope)) != nil { ranFlat = true }
                }
            }
            XCTAssertEqual(ranFlat, flat, "\(text) \(flat ? "never ran" : "ran") flat")
        }
    }

    /// A member whose shapes' values, worked out where the file is read, reach lists, `sum`, `list`, the three
    /// natives and a kept `fn`.
    static let ringed = """
    params = { r = 20, spots = [[0, 0], [10, 4], [20, -6]] }
    bingo = '''
    fn rad(k) = superellipse(k * 30, $r, $r * 0.7, 2.5)
    let rads = list(k, 12, rad(k))
    fn far(k) = item(spots, mod(k, count(spots)))
    fn arch(f) = sum(j, 8, dist(far(j), far(j + 1)) * f)
    fn bump(x) = gauss(x, 3) * $r
    fn sq(a) = a * a
    fn big(a) = sq(a) + sq(a + 1) + sq(a + 2) + sq(a + 3) + sq(a + 4) + sq(a + 5) + sq(a + 6) + sq(a + 7) + sq(a + 8) + sq(a + 9) + sq(a + 10)
    '''

    [[shape]]
    kind = "disc"
    id = "a"
    size = "= [rad(2), rad(5)]"
    at = "= far(1) + [arch(0.5), bump(1)]"

    [[shape]]
    kind = "rect"
    id = "b"
    size = [10, 10]
    at = "= [rads[3], count(spots) * 7 + big(1) / 100]"
    tilt = "= cross([1, 0, 0], [0, 1, 0])[2] * 30 + sum(k, 4, k)"
    """

    static let ringedMovie = """
    size = [400, 300]
    fps = 10
    end = 1

    [[shape]]
    cast-member = "ringed"
    id = "one"
    at = [100, 100]

    [[shape]]
    cast-member = "ringed"
    id = "two"
    at = [200, 150]
    with = { r = 30, spots = [[5, 5], [-10, 2]] }

    [[shape]]
    cast-member = "ringed"
    id = "three"
    at = [300, 200]
    """

    func testAMembersLoadIsTheSameFlatOrOnTheTree() throws {
        let flat = try load(Self.ringedMovie, props: ["ringed": Self.ringed])
        let tree = try BingoCompiling.withheld { try load(Self.ringedMovie, props: ["ringed": Self.ringed]) }
        try assertSame(flat, tree, "ringed", every: 1)
    }

    func testEveryExampleLoadsTheSameFlatOrOnTheTree() throws {
        for name in ChangeSpanTests.sweep {
            let url = package.appendingPathComponent("Examples").appendingPathComponent(name)
            let flat = try XCTUnwrap(try loadDrawing(scene: url) as? Scene, name)
            let tree = try XCTUnwrap(try BingoCompiling.withheld { try loadDrawing(scene: url) } as? Scene, name)
            try assertSame(flat, tree, name, every: 24)
        }
    }

    func testAMembersRefusalIsTheTreesWord() throws {
        for (key, formula) in [("at", "= far(1) + item(spots, 9)"), ("size", "= [rad(2), gauss(1, 0)]"),
                               ("tilt", "= sum(k, 2, far(k))[0] + spots"), ("tilt", "= cross([1, 2], [3, 4])[0]")] {
            let written = Self.ringed + "\n[[shape]]\nkind = \"disc\"\nid = \"c\"\n\(key == "size" ? "" : "size = [4, 4]\n")\(key) = \"\(formula)\"\n"
            let (flat, tree) = refusals(Self.ringedMovie, props: ["ringed": written])
            XCTAssertNotEqual(tree, "no refusal", formula)
            XCTAssertEqual(flat, tree, formula)
        }
    }

    // MARK: - A member's uses

    /// A member whose block reads three params, `u` among them moved by some uses, with `let`s, a `fn` and a quoted
    /// hole, and three shapes moved by `frame` formulas over them.
    static let stick = """
    params = { a = 1, b = 1, u = 0, label = "x" }
    bingo = '''
    let reach = $a * 2 + $b
    let step = $u * reach
    let lean = if $a > 3 then step / 2 else step
    let tag = '$label'
    fn arm(k) = [k * $a, k * $b]
    '''

    [[shape]]
    kind = "disc"
    id = "head"
    size = [10, 10]
    at = [0, 0]
    frame = { at = "= pose + [step, lean]" }

    [[shape]]
    kind = "disc"
    id = "hand"
    size = [6, 6]
    at = [20, 0]
    frame = { at = "= pose + arm(lean / 10)" }

    [[shape]]
    kind = "rect"
    id = "foot"
    size = [8, 4]
    at = [0, 30]
    frame = { tilt = "= reach + $u + (if tag == 'x' then 0 else 1)" }
    """

    /// The text of use `k` of the stick, its params its own, and a go of its `u` where it `moves`.
    static func stickUse(_ k: Int, moves: Bool) -> String {
        var text = """

        [[shape]]
        cast-member = "stick"
        id = "s\(k)"
        at = [\(40 * k), 100]
        with = { a = \(k), b = \(9 - k), u = \(Double(k) / 2), label = "\(k % 2 == 0 ? "x" : "y")" }

        """
        if moves {
            text += """

            [[go]]
            use = "s\(k)"
            at = 0.2
            dur = 0.6
            params = { u = \(k + 3) }

            """
        }
        return text
    }

    static let stickHead = """
    size = [400, 200]
    fps = 10
    end = 1

    """

    /// Each use's three shapes' swept poses, by the use's id, exact.
    func stickPoses(_ s: Scene, _ k: Int) throws -> [String] {
        let view = Self.sweep(s)
        return try ["head", "hand", "foot"].map { id in
            let target = try XCTUnwrap(s.named["s\(k)/\(id)"], "s\(k)/\(id)")
            return (view[target] ?? []).joined(separator: "|")
        }
    }

    func testUsesTogetherEqualEachUseAlone() throws {
        let moving: Set<Int> = [1, 4, 7]
        let together = Self.stickHead + (1...8).map { Self.stickUse($0, moves: moving.contains($0)) }.joined()
        for way in ["kept", "withheld"] {
            let make = { try self.load(together, props: ["stick": Self.stick]) }
            let s = way == "kept" ? try make() : try FrameKeeping.withheld { try BingoCompiling.withheld(make) }
            for k in 1...8 {
                let alone = try load(Self.stickHead + Self.stickUse(k, moves: moving.contains(k)), props: ["stick": Self.stick])
                XCTAssertEqual(try stickPoses(s, k), try stickPoses(alone, k), "s\(k), \(way)")
            }
        }
        // The uses differ: their params give each its own poses.
        let s = try load(together, props: ["stick": Self.stick])
        XCTAssertNotEqual(try stickPoses(s, 2), try stickPoses(s, 3))
        XCTAssertNotEqual(try stickPoses(s, 4), try stickPoses(s, 5))
    }

    func testAUseRefusedIsRefusedAsOneThreadWould() throws {
        // Uses 3 and 5 make the kept `let` divide by zero, 3 to -inf and 5 to inf; 3 is the first a single thread meets.
        let member = Self.stick.replacingOccurrences(of: "let reach = $a * 2 + $b", with: "let reach = ($a - 4) / ($a * $b - 6) + $b")
        let bs: [Int: String] = [3: "2", 5: "1.2"]
        var movie = Self.stickHead
        for k in 1...6 {
            let use = Self.stickUse(k, moves: k == 2)
            movie += bs[k].map { use.replacingOccurrences(of: "b = \(9 - k)", with: "b = \($0)") } ?? use
        }
        for (name, text) in ["stick": member] { try Data(text.utf8).write(to: scratch.appendingPathComponent("props/\(name).toml")) }
        let url = scratch.appendingPathComponent("movie.liven")
        try Data(movie.utf8).write(to: url)
        func refusal(_ workers: Int) -> String {
            do {
                _ = try Cores.splitting(workers: workers, ignoringFloors: true) { try loadDrawing(scene: url) }
                return "no refusal"
            } catch {
                return "\(error)"
            }
        }
        let one = refusal(1)
        XCTAssertTrue(one.contains("gives -inf"), one)
        XCTAssertEqual(refusal(8), one)
    }
}
