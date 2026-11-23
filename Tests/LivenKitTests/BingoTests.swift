import XCTest
@testable import LivenKit

/// Bingo, the evaluator for `=` values: its arithmetic and points, its choices, its functions, `rand`'s hash, the
/// `bingo` block, where it says an expression breaks, and that every `=` a built-in move writes gives the very
/// number the arithmetic before it gave.
final class BingoTests: XCTestCase {
    func value(_ text: String, _ scope: Bingo.Scope = Bingo.Scope()) throws -> Bingo.Value {
        try Bingo.evaluate(text, in: scope)
    }

    func number(_ text: String, _ scope: Bingo.Scope = Bingo.Scope(), line: UInt = #line) throws -> Double {
        guard case .number(let d) = try value(text, scope) else {
            XCTFail("`\(text)` is not a number", line: line)
            return .nan
        }
        return d
    }

    func failure(_ text: String, _ scope: Bingo.Scope = Bingo.Scope(), line: UInt = #line) -> Bingo.Failure? {
        do {
            _ = try value(text, scope)
            XCTFail("`\(text)` was not refused", line: line)
        } catch let f as Bingo.Failure {
            return f
        } catch {
            XCTFail("`\(text)` threw \(error), not a Bingo.Failure", line: line)
        }
        return nil
    }

    func ring(_ i: Int, _ n: Int) -> Bingo.Scope { Bingo.Scope(each: (i, n)) }

    // MARK: - Arithmetic

    func testArithmeticAndPrecedence() throws {
        XCTAssertEqual(try number("= -1 * (1080 + 200)"), -1280)
        XCTAssertEqual(try number("= --40 / 2 - 1"), 19)
        XCTAssertEqual(try number("= 1e-05 * 2"), 2e-05)
        XCTAssertEqual(try number("= .5 + 1"), 1.5)
        XCTAssertEqual(try number("= 3 - -2"), 5)
        XCTAssertEqual(try number("= 2 + 3 * 4"), 14)
        XCTAssertEqual(try number("  =10 - 4 - 3"), 3)
        XCTAssertEqual(try number("= 12 / 4 / 3"), 1)
        let f = try XCTUnwrap(failure("= 2 ^ 3"))
        XCTAssertEqual(f.offset, 4)
        XCTAssertTrue(f.expected.contains("`^`"), f.description)
    }

    func testPoints() throws {
        XCTAssertEqual(try value("= [1, 2] + [3, 4]"), .point(4, 6))
        XCTAssertEqual(try value("= [1, 2] - [3, 5]"), .point(-2, -3))
        XCTAssertEqual(try value("= [1, 2] * 2"), .point(2, 4))
        XCTAssertEqual(try value("= 2 * [1, 2]"), .point(2, 4))
        XCTAssertEqual(try value("= [3, 6] / 3"), .point(1, 2))
        XCTAssertEqual(try value("= -[1, 2]"), .point(-1, -2))
        XCTAssertEqual(try value("= [1 + 1, 2 * 3]").tomlValue as? [Double], [2, 6])
        let f = try XCTUnwrap(failure("= [1, 2] * [3, 4]"))
        XCTAssertTrue(f.expected.contains("a point cannot be multiplied by a point"), f.description)
        XCTAssertNotNil(failure("= [1, 2] + 3"))
        XCTAssertNotNil(failure("= 3 / [1, 2]"))
    }

    func testChoicesAndComparisons() throws {
        XCTAssertEqual(try number("= if 1 < 2 then 3 else 4"), 3)
        XCTAssertEqual(try number("= if 1 >= 2 then 3 else 4"), 4)
        XCTAssertEqual(try number("= if 1 then 2 else 1 / 0"), 2, "the branch not taken is not worked out")
        XCTAssertEqual(try number("= 2 == 2"), 1)
        XCTAssertEqual(try number("= 2 != 2"), 0)
        XCTAssertEqual(try number("= 3 <= 3"), 1)
        XCTAssertNotNil(failure("= 1 < 2 < 3"), "at most one comparison")
        XCTAssertNotNil(failure("= if 1 then 2"), "an `if` has its `else`")
    }

    func testANonFiniteResultIsRefused() throws {
        let f = try XCTUnwrap(failure("= 1 / 0"))
        XCTAssertEqual(f.offset, 4)
        XCTAssertNotNil(failure("= sqrt(-1)"))
    }

    // MARK: - Functions

    func testTheFunctions() throws {
        guard case .point(let x, let y) = try value("= polar(10, 90)") else { return XCTFail("polar is a point") }
        XCTAssertEqual(x, 0, accuracy: 1e-12)
        XCTAssertEqual(y, 10, "y grows downward, so 90 points down")
        XCTAssertEqual(try value("= polar(2, 0)"), .point(2, 0))
        XCTAssertEqual(try number("= turn(i / n)", ring(4, 16)), 90)
        XCTAssertEqual(try (0..<5).map { try number("= spread(0, 100)", ring($0, 5)) }, [0, 25, 50, 75, 100])
        XCTAssertEqual(try number("= spread(0, 100)", ring(0, 1)), 0)
        XCTAssertEqual(try value("= spread([0, 0], [10, 20])", ring(1, 3)), .point(5, 10))
        XCTAssertEqual(try value("= grid(4, 10)", ring(5, 8)), .point(10, 10))
        XCTAssertEqual(try value("= grid(3, [20, 30])", ring(7, 9)), .point(20, 60))
        XCTAssertEqual(try number("= round(2.5)"), 3)
        XCTAssertEqual(try number("= round(-2.5)"), -3)
        XCTAssertEqual(try number("= floor(-1.5)"), -2)
        XCTAssertEqual(try number("= abs(-4)"), 4)
        XCTAssertEqual(try number("= sqrt(16)"), 4)
        XCTAssertEqual(try number("= min(3, 1, 2)"), 1)
        XCTAssertEqual(try number("= max(3, 1, 2)"), 3)
        XCTAssertEqual(try number("= mix(10, 20, 0.25)"), 12.5)
        XCTAssertEqual(try value("= mix([0, 0], [10, 20], 0.5)"), .point(5, 10))
        XCTAssertEqual(try number("= clamp(12, 0, 10)"), 10)
        XCTAssertEqual(try number("= clamp(-1, 0, 10)"), 0)
        XCTAssertEqual(try number("= sin(30)"), 0.5, accuracy: 1e-15)
        XCTAssertEqual(try number("= cos(180)"), -1)
        XCTAssertEqual(try number("= pi"), Double.pi)
    }

    func testAFunctionGivenTheWrongValuesIsRefusedWithItsSignature() throws {
        let count = try XCTUnwrap(failure("= polar(3)"))
        XCTAssertTrue(count.expected.contains("`polar(r, angle)`"), count.description)
        let kind = try XCTUnwrap(failure("= abs([1, 2])"))
        XCTAssertTrue(kind.expected.contains("`abs(x)`"), kind.description)
        let unknown = try XCTUnwrap(failure("= wobble(3)"))
        XCTAssertTrue(unknown.expected.contains("`wobble` is not a function"), unknown.description)
    }

    func testSpreadAndGridAreForAValueUnderEach() throws {
        let f = try XCTUnwrap(failure("= spread(0, 10)"))
        XCTAssertTrue(f.expected.contains("`spread(a, b)` reads `i` and `n`: it is for a value under `each`"), f.description)
        XCTAssertNotNil(failure("= grid(2, 10)"))
    }

    func testRandIsAHashOfItsSeeds() throws {
        let a = try number("= rand(3)")
        XCTAssertEqual(try number("= rand(3)"), a, "the same seed gives the same number")
        XCTAssertNotEqual(try number("= rand(4)"), a)
        XCTAssertNotEqual(try number("= rand(3, 2)"), a, "a second seed is a second stream")
        XCTAssertEqual(try number("= rand(-0)"), try number("= rand(0)"), "-0 is 0")
        for k in 0..<500 {
            let r = try number("= rand(\(k), 7)")
            XCTAssertTrue(r >= 0 && r < 1, "rand(\(k), 7) = \(r)")
        }
        XCTAssertNotNil(failure("= rand()"))
        // These pin the hash of [P11] (SplitMix64 over the arguments' bits): a change to it cannot pass silently.
        XCTAssertEqual(try number("= rand(0)"), 0.43152799704850997)
        XCTAssertEqual(try number("= rand(1)"), 0.96890303574233261)
        XCTAssertEqual(try number("= rand(1, 2)"), 0.62570463865049342)
    }

    // MARK: - The block

    func testTheBlock() throws {
        let program = try Bingo.Program(parsing: """
            # a ring and a helper
            let r = 300   # the radius
            let ring = polar(r, turn(i / n))
            let wide = r *
                2 + 1
            fn odd(k) = k - 2 * floor(k / 2)
            fn far(p, k) = p * k + [0, r]
            """)
        func scope(_ i: Int) -> Bingo.Scope { Bingo.Scope(program: program, each: (i, 4)) }
        XCTAssertEqual(try number("= r", scope(0)), 300)
        XCTAssertEqual(try value("= ring", scope(0)), .point(300, 0))
        guard case .point(let x, let y) = try value("= ring", scope(1)) else { return XCTFail("a point") }
        XCTAssertEqual(x, 0, accuracy: 1e-12)
        XCTAssertEqual(y, 300, "the `let` is worked out for each copy")
        XCTAssertEqual(try number("= wide", scope(0)), 601, "a line that is not a definition continues the one above")
        XCTAssertEqual(try number("= odd(7)", scope(0)), 1)
        XCTAssertEqual(try number("= odd(i)", scope(2)), 0)
        XCTAssertEqual(try value("= far([1, 2], 2)", scope(0)), .point(2, 304))
        XCTAssertEqual(Bingo.Scope(program: program).names, ["pi", "r", "ring", "wide"])
    }

    func blockRefusal(_ text: String, reserved: Set<String> = [], line: UInt = #line) -> String {
        do {
            _ = try Bingo.Program(parsing: text, reserved: reserved)
            XCTFail("the block was not refused:\n\(text)", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    func testTheBlockRefusesWhatItCannotMean() throws {
        XCTAssertTrue(blockRefusal("let a = 1\nlet a = 2").contains("`a` is defined above"))
        XCTAssertTrue(blockRefusal("let i = 1").contains("`i` is one Bingo or the scene already has"))
        XCTAssertTrue(blockRefusal("fn polar(a) = a").contains("`polar`"))
        XCTAssertTrue(blockRefusal("let snap = 1", reserved: ["snap"]).contains("`snap`"))
        let cycle = blockRefusal("let a = b + 1\nlet b = a * 2")
        XCTAssertTrue(cycle.contains("reads itself"), cycle)
        let selfCall = blockRefusal("fn f(x) = f(x - 1)")
        XCTAssertTrue(selfCall.contains("`fn f` calls itself"), selfCall)
        XCTAssertTrue(blockRefusal("fn f(a, a) = a").contains("given twice"))
        XCTAssertTrue(blockRefusal("r = 3").contains("a definition starts with `let` or `fn`"))
        XCTAssertEqual(blockRefusal("# the ring\n\n\nlet r = 3 +"), "`bingo`, line 4: `let r = 3 +`: a number, a name or `(` at offset 11")
    }

    func testAFnParameterShadowsALet() throws {
        let program = try Bingo.Program(parsing: "let k = 10\nfn twice(k) = k * 2")
        XCTAssertEqual(try number("= twice(3)", Bingo.Scope(program: program)), 6)
        XCTAssertEqual(try number("= k + twice(1)", Bingo.Scope(program: program)), 12)
    }

    // MARK: - Errors

    func testWhereAnExpressionBreaks() throws {
        let open = try XCTUnwrap(failure("= polar(3,"))
        XCTAssertEqual(open.offset, 10)
        XCTAssertEqual(open.expected, "a number, a name or `(`")
        XCTAssertEqual(open.description, "a number, a name or `(` at offset 10")
        let unknown = try XCTUnwrap(failure("= snap + radius", Bingo.Scope(each: (0, 2), beats: ["snap": 1], frame: (1080, 1920))))
        XCTAssertEqual(unknown.offset, 9)
        XCTAssertEqual(unknown.expected, "`radius` is not a name here (there are: frame_h, frame_w, i, n, pi, snap)")
        let dollar = try XCTUnwrap(failure("= $burst + 1"))
        XCTAssertEqual(dollar.offset, 2)
        XCTAssertTrue(dollar.expected.contains("in a scene write the name bare"), dollar.description)
        XCTAssertNotNil(failure("= t * 2"), "`t` is read only in a frame")
        XCTAssertNotNil(failure("= 1 2"), "two numbers with nothing between them are not one")
        XCTAssertNotNil(failure("1 + 2"), "a value with no `=` is not an expression")
        XCTAssertThrowsError(try Bingo.parse("= (1 + 2"))
        XCTAssertNoThrow(try Bingo.parse("= polar(r, turn(i / n))"), "parsing knows nothing of names")
    }

    func testABeatAndTheFrameAreNames() throws {
        let scope = Bingo.Scope(beats: ["snap": 1.5], frame: (1080, 1920))
        XCTAssertEqual(try number("= snap + 0.25", scope), 1.75)
        XCTAssertEqual(try number("= frame_w / 2", scope), 540)
        XCTAssertEqual(try number("= frame_h", scope), 1920)
        XCTAssertNotNil(failure("= frame_w"), "the frame's size is a name only where a frame is given")
        let alone = Bingo.Scope(missing: { $0 == "burst" ? 0 : nil })
        XCTAssertEqual(try number("= burst + 1", alone), 1, "a prop drawn alone reads a beat its host did not supply")
    }

    func testTheListing() throws {
        let text = Bingo.listing.joined(separator: "\n")
        for name in Bingo.functionOrder { XCTAssertTrue(text.contains(Bingo.functions[name]!.signature), name) }
        XCTAssertEqual(Set(Bingo.functionOrder), Set(Bingo.functions.keys))
        XCTAssertTrue(text.contains("each = 16"))
        XCTAssertTrue(text.contains("=="))
        XCTAssertTrue(text.contains("let r = 300"))
        for part in ["frame", "pose", "at('"] { XCTAssertTrue(text.contains(part), part) }
        // The falling spark it ends with is a formula that reads.
        let spark = try XCTUnwrap(Bingo.listing.last?.components(separatedBy: "at = \"").last?.dropLast(3))
        XCTAssertNoThrow(try Bingo.parse(String(spark)))
    }

    // MARK: - The frame

    /// `scope` with a frame at `t`, its `pose` given, and every reader's call recorded in `reads`.
    func framed(_ scope: Bingo.Scope = Bingo.Scope(), t: Double = 1.5, pose: Bingo.Value? = nil,
                reads: Reads = Reads(), gives: Bingo.Value = .point(10, 20)) -> Bingo.Scope {
        var s = scope
        s.now = Bingo.Now(t: t, pose: pose) { r in
            reads.all.append(r)
            return gives
        }
        return s
    }

    final class Reads { var all: [Bingo.Read] = [] }

    func testTAndPoseAreReadInAFrameAndRefusedWithoutOne() throws {
        XCTAssertEqual(try number("= t * 2", framed(t: 1.5)), 3)
        XCTAssertEqual(try value("= pose + [0, t]", framed(t: 2, pose: .point(1, 1))), .point(1, 3))
        XCTAssertEqual(try number("= pose * 0.5", framed(pose: .number(0.8))), 0.4)
        let noPose = try XCTUnwrap(failure("= pose", framed()))
        XCTAssertTrue(noPose.expected.contains("`pose` is read only in a `frame` formula"), noPose.description)
        let t = try XCTUnwrap(failure("= [t, 0]"))
        XCTAssertEqual(t.offset, 3)
        XCTAssertTrue(t.expected.contains("written under `frame`"), t.description)
        XCTAssertTrue(try XCTUnwrap(failure("= pose")).expected.contains("written under `frame`"))
        XCTAssertEqual(try number("= t + 1", Bingo.Scope(beats: ["t": 2])), 3, "a beat named `t` still reads at load")
        let alone = Bingo.Scope(missing: { _ in 0 })
        let refused = try XCTUnwrap(failure("= t", alone))
        XCTAssertTrue(refused.expected.contains("written under `frame`"), "a prop drawn alone does not read `t` as a missing beat")
    }

    func testTheReadersReachTheFrame() throws {
        let reads = Reads()
        XCTAssertEqual(try value("= at('x') + at(\"window-2\") + at('x', 2)", framed(reads: reads)), .point(30, 60))
        XCTAssertEqual(reads.all.map(\.what), ["at", "at", "at"])
        XCTAssertEqual(reads.all.map(\.name), ["x", "window-2", "x"])
        XCTAssertEqual(reads.all.map(\.copy), [nil, nil, 2])
        XCTAssertEqual(reads.all.map(\.offset), [2, 12, 29])
        XCTAssertEqual(try number("= land('a') + leave('b', 1 + 1) + tilt('c')", framed(reads: reads, gives: .number(1))), 3)
        XCTAssertEqual(try value("= size('d') / 2", framed(reads: reads)), .point(5, 10))
        XCTAssertEqual(reads.all.dropFirst(3).map(\.what), ["land", "leave", "tilt", "size"])
        XCTAssertEqual(reads.all[4].copy, 2)
    }

    func testAReaderIsRefusedWhatItCannotRead() throws {
        let unquoted = try XCTUnwrap(failure("= at(x)", framed()))
        XCTAssertTrue(unquoted.expected.contains("takes a thing's name in quotes first, as `at('flash')`"), unquoted.description)
        let three = try XCTUnwrap(failure("= at('x', 1, 2)", framed()))
        XCTAssertTrue(three.expected.contains("at most a copy"), three.description)
        let negative = try XCTUnwrap(failure("= at('x', -1)", framed()))
        XCTAssertTrue(negative.expected.contains("whole number from 0"), negative.description)
        XCTAssertNotNil(failure("= at('x', 0.5)", framed()))
        let bare = try XCTUnwrap(failure("= 'x' + 1", framed()))
        XCTAssertTrue(bare.expected.contains("a quoted name is a thing's name"), bare.description)
        let open = try XCTUnwrap(failure("= at('x)", framed()))
        XCTAssertEqual(open.offset, 5)
        XCTAssertEqual(open.expected, "a closing `'`")
        XCTAssertNotNil(failure("= at('')", framed()))
        let atLoad = try XCTUnwrap(failure("= at('x')"))
        XCTAssertTrue(atLoad.expected.contains("written under `frame`"), atLoad.description)
        let thrown = Bingo.Scope()
        var s = thrown
        s.now = Bingo.Now(t: 0, pose: nil) { _ in throw Bingo.Failure(offset: 0, expected: "`spark` has 16 copies, 0 to 15, not 16") }
        let past = try XCTUnwrap(failure("= 1 + at('spark', 16)", s))
        XCTAssertEqual(past.offset, 6, "a failure from the read is placed at the call")
        XCTAssertTrue(past.expected.contains("16 copies"), past.description)
    }

    func testExpAndLen() throws {
        XCTAssertEqual(try number("= exp(0)"), 1)
        XCTAssertEqual(try number("= len([3, 4])"), 5)
        XCTAssertEqual(try number("= 7 * exp(-(0.14) / 0.14)"), 7 / M_E, accuracy: 1e-12)
        let huge = try XCTUnwrap(failure("= exp(1000)"))
        XCTAssertTrue(huge.expected.contains("a finite value"), huge.description)
        XCTAssertNotNil(failure("= len(3)"))
    }

    func testTheFrameNamesAreBingos() throws {
        XCTAssertTrue(blockRefusal("let t = 1").contains("`t` is one Bingo or the scene already has"))
        XCTAssertTrue(blockRefusal("let pose = 1").contains("`pose`"))
        XCTAssertTrue(blockRefusal("fn at(k) = k").contains("`at`"))
        XCTAssertTrue(blockRefusal("fn f(land) = land").contains("`land`"))
        XCTAssertTrue(blockRefusal("let len = 1").contains("`len`"))
    }

    func testAKeptFormulaKnowsWhatItReads() throws {
        let program = try Bingo.Program(parsing: """
        let above = at('window-3') - pose
        fn push(me, j) = me - at('window', j) + size('frame-box')
        fn unused(x) = at('never')
        """)
        let scope = Bingo.Scope(program: program)
        let kept = try Bingo.Kept(text: "= above + push(pose, 1) + push(pose, 2) + [0, land('flash')]", scope: scope, path: "shape[0].frame.at")
        let reads = kept.reads()
        XCTAssertEqual(reads.map(\.what), ["at", "at", "size", "land"], "each body is walked once")
        XCTAssertEqual(reads.map(\.name), ["window-3", "window", "frame-box", "flash"])
        XCTAssertNil(reads[0].copy)
        XCTAssertNotNil(reads[1].copy)
        XCTAssertTrue(kept.readsPose)
        XCTAssertTrue(try Bingo.Kept(text: "= above", scope: scope, path: "p").readsPose, "through a `let`")
        XCTAssertFalse(try Bingo.Kept(text: "= at('flash') + [0, t]", scope: scope, path: "p").readsPose)
        let v = try kept.evaluate(t: 1, pose: .point(0, 0), read: { $0.what == "land" ? .number(1) : .point(1, 1) }, strict: true)
        XCTAssertEqual(v, .point(1, 2))
    }

    func testAKeptFormulaDrawnRecordsNoMissingBeat() throws {
        var asked: [String] = []
        let scope = Bingo.Scope(missing: { name in asked.append(name); return 0.5 })
        let kept = try Bingo.Kept(text: "= pose + [0, t - burst]", scope: scope, path: "shape[0].frame.at")
        XCTAssertEqual(try kept.evaluate(t: 2, pose: .point(0, 0), read: { _ in .number(0) }, strict: false), .point(0, 2))
        XCTAssertEqual(asked, [], "a draw asks `missing` nothing")
        XCTAssertEqual(try kept.evaluate(t: 2, pose: .point(0, 0), read: { _ in .number(0) }, strict: true), .point(0, 1.5))
        XCTAssertEqual(asked, ["burst"], "the load's sweep records the beat")
    }

    // MARK: - Parity with a move's arithmetic before Bingo

    /// Every `=` string the built-in moves write, filled as `MotionCatalog.expand` fills a use: the params' defaults,
    /// each option of every choice, a use at 0.4 for the move's own seconds, and both a tall and a wide frame.
    func builtInExpressions() throws -> [(move: String, text: String)] {
        var out: [(String, String)] = []
        for move in MotionCatalog.builtIn {
            var settings: [[String: Any]] = [move.params]
            for (param, options) in move.choices.sorted(by: { $0.key < $1.key }) {
                settings = settings.flatMap { base in
                    options.keys.sorted().map { option -> [String: Any] in
                        var p = base
                        p[param] = option
                        for (k, v) in options[option]! { p[k] = v }
                        return p
                    }
                }
            }
            for var params in settings {
                for frame in [(1080.0, 1920.0), (1920.0, 1080.0)] {
                    params["at"] = 0.4
                    params["dur"] = move.dur
                    params["end"] = 0.4 + move.dur
                    params["ease"] = move.ease ?? move.defaultEase
                    params["frame_w"] = frame.0
                    params["frame_h"] = frame.1
                    func walk(_ any: Any) throws {
                        if let d = any as? [String: Any] { for k in d.keys.sorted() { try walk(d[k]!) } }
                        if let a = any as? [Any] { for v in a { try walk(v) } }
                        guard let s = any as? String else { return }
                        let value = s.contains("$") ? try Props.substitute(s, params) { LivenError($0) } : s
                        if let text = value as? String, text.hasPrefix("=") { out.append((move.name, text)) }
                    }
                    try walk(move.acts)
                }
            }
        }
        return out
    }

    func testEveryBuiltInMovesArithmeticGivesTheSameNumber() throws {
        let corpus = try builtInExpressions()
        XCTAssertGreaterThanOrEqual(corpus.count, 5, "the built-in moves write `=` strings")
        for (move, text) in corpus {
            let old = try LegacyMoveExpression.evaluate(text, move: move)
            XCTAssertEqual(try number(text), old, "\(move): `\(text)`")
        }
    }

    func testAHandCorpusGivesTheSameNumber() throws {
        let corpus = [
            "= -1 * (1080 + 200)", "= --40 / 2 - 1", "= 3 - -2", "= 1e-05 * 2", "= .5 + 1", "= 0.1 + 0.2",
            "= 1 / 3", "= 2 / 3 * 3", "= 1 - 1 / 3 - 1 / 3", "= -(2 + 3) * 4", "= +7", "= -.25 * 1920",
            "= 0.6 * 0.35", "= 1080 * -0.5", "= 1920 * 0.1 + 12", "= 1e3 / 7", "= 2.5e-3 * 400", "= 1E2 - 1",
            "= 100 / 3 / 3", "= (1 + 2) * (3 + 4) / 5", "= 0.4 + 0.6", "= 0.4 + 0.35 * 0.6", "= -(-(-3))",
            "=4*5-6/7", "= 9 - 8 - 7 + 6", "= 1.0000001 * 3", "= 12345.678 / 0.001", "= 0.3 - 0.1",
            "= -80", "= 1.5 * (0.8 - 0.4)",
        ]
        XCTAssertEqual(corpus.count, 30)
        for text in corpus {
            XCTAssertEqual(try number(text), try LegacyMoveExpression.evaluate(text, move: "hand"), text)
        }
    }
}

/// The arithmetic a move's `=` string was worked out by before Bingo, copied verbatim from `Moves.swift`: the oracle
/// the parity tests hold Bingo to [P01].
private enum LegacyMoveExpression {
    /// `text` (with its `=`) worked out to a number; anything it cannot read is refused with the string and the move.
    static func evaluate(_ text: String, move: String) throws -> Double {
        var chars = Array(text.drop { $0 == " " }.dropFirst())
        chars.removeAll { $0 == " " || $0 == "\t" }
        var i = 0
        func refuse() -> LivenError {
            LivenError("the move `\(move)` writes `\(text)`, which is not arithmetic: numbers, + - * /, and parentheses")
        }
        func number() throws -> Double {
            if i < chars.count, chars[i] == "-" { i += 1; return -(try number()) }
            if i < chars.count, chars[i] == "+" { i += 1; return try number() }
            if i < chars.count, chars[i] == "(" {
                i += 1
                let v = try sum()
                guard i < chars.count, chars[i] == ")" else { throw refuse() }
                i += 1
                return v
            }
            let start = i
            while i < chars.count, chars[i].isASCII, chars[i].isNumber || chars[i] == "." { i += 1 }
            // An exponent, as a param's value is written in text (`1e-05`).
            if i > start, i < chars.count, chars[i] == "e" || chars[i] == "E" {
                var j = i + 1
                if j < chars.count, chars[j] == "-" || chars[j] == "+" { j += 1 }
                if j < chars.count, chars[j].isNumber {
                    i = j
                    while i < chars.count, chars[i].isASCII, chars[i].isNumber { i += 1 }
                }
            }
            guard i > start, let v = Double(String(chars[start..<i])) else { throw refuse() }
            return v
        }
        func product() throws -> Double {
            var v = try number()
            while i < chars.count, chars[i] == "*" || chars[i] == "/" {
                let op = chars[i]
                i += 1
                let r = try number()
                v = op == "*" ? v * r : v / r
            }
            return v
        }
        func sum() throws -> Double {
            var v = try product()
            while i < chars.count, chars[i] == "+" || chars[i] == "-" {
                let op = chars[i]
                i += 1
                let r = try product()
                v = op == "+" ? v + r : v - r
            }
            return v
        }
        let v = try sum()
        guard i == chars.count, v.isFinite else { throw refuse() }
        return v
    }
}
