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

    func testThePointFunctions() throws {
        XCTAssertEqual(try number("= x([3, -4])"), 3)
        XCTAssertEqual(try number("= y([3, -4])"), -4)
        XCTAssertEqual(try number("= dot([1, 2], [3, 4])"), 11)
        XCTAssertEqual(try number("= dist([1, 1], [4, 5])"), 5)
        XCTAssertEqual(try number("= dist([1, 1], [4, 5])"), try number("= len([1, 1] - [4, 5])"))
        XCTAssertEqual(try value("= unit([0, -5])"), .point(0, -1))
        XCTAssertEqual(try value("= unit([3, 4])"), .point(0.6, 0.8))
        XCTAssertEqual(try value("= unit([0, 0])"), .point(0, 0), "a point with no direction stays [0, 0]")
        XCTAssertEqual(try number("= angle([0, 0])"), 0)
        // 0 to the right and 90 down, exact at the quarter turns.
        XCTAssertEqual(try number("= angle([5, 0])"), 0)
        XCTAssertEqual(try number("= angle([0, 5])"), 90, "y grows downward, so down is 90")
        XCTAssertEqual(try number("= angle([-5, 0])"), 180)
        XCTAssertEqual(try number("= angle([0, -5])"), -90)
        XCTAssertEqual(try number("= angle([1, 1])"), 45, accuracy: 1e-12)
        // `polar(len(p), angle(p))` is `p`, at the quarter turns exactly and between them closely.
        for p in ["[5, 0]", "[0, 5]", "[-5, 0]", "[0, -5]"] {
            XCTAssertEqual(try value("= polar(len(\(p)), angle(\(p)))"), try value("= \(p)"), p)
        }
        for p in ["[3, 4]", "[-2, 7]", "[-6, -1]", "[0.5, -9]"] {
            guard case .point(let x, let y) = try value("= polar(len(\(p)), angle(\(p))) - \(p)") else { return XCTFail(p) }
            XCTAssertEqual(x, 0, accuracy: 1e-12, p)
            XCTAssertEqual(y, 0, accuracy: 1e-12, p)
        }
    }

    func testTheNumberFunctions() throws {
        XCTAssertEqual(try number("= smooth(0, 10, -1)"), 0)
        XCTAssertEqual(try number("= smooth(0, 10, 11)"), 1)
        XCTAssertEqual(try number("= smooth(0, 10, 5)"), 0.5)
        XCTAssertEqual(try number("= smooth(0, 10, 2.5)"), 0.15625, "the smoothstep cubic, 3f² − 2f³")
        XCTAssertEqual(try number("= smooth(4, 4, 3)"), 0, "with no width it is a step at `lo`")
        XCTAssertEqual(try number("= smooth(4, 4, 4)"), 1)
        XCTAssertEqual(try number("= mod(7, 3)"), 1)
        XCTAssertEqual(try number("= mod(-1, 3)"), 2, "the remainder has the sign of `b`")
        XCTAssertEqual(try number("= mod(1, -3)"), -2)
        XCTAssertEqual(try number("= mod(-6, 3)"), 0)
        XCTAssertEqual(try number("= mod(370, 360)"), 10)
        XCTAssertEqual(try number("= mod(2.5, 1)"), 0.5)
        XCTAssertEqual(try number("= pow(2, 10)"), 1024)
        XCTAssertEqual(try number("= pow(9, 0.5)"), 3)
        XCTAssertEqual(try number("= sign(-3)"), -1)
        XCTAssertEqual(try number("= sign(0)"), 0)
        XCTAssertEqual(try number("= sign(-0)"), 0)
        XCTAssertEqual(try number("= sign(0.001)"), 1)
    }

    func testTheNewFunctionsRefuseWhatTheyCannotTake() throws {
        let refusals = [
            ("= x(3)", "`x(p)` takes one point, not a number"),
            ("= y([1, 2], [3, 4])", "`y(p)` takes one point, not a point, a point"),
            ("= angle(1)", "`angle(p)` takes one point, not a number"),
            ("= unit()", "`unit(p)` takes one point, not nothing"),
            ("= dot([1, 2], 3)", "`dot(a, b)` takes two points, not a point, a number"),
            ("= dist([1, 2])", "`dist(a, b)` takes two points, not a point"),
            ("= smooth(0, 1)", "`smooth(lo, hi, x)` takes three numbers, not a number, a number"),
            ("= mod(5, 0)", "`mod(a, b)` takes a `b` that is not 0"),
            ("= mod([1, 2], 3)", "`mod(a, b)` takes two numbers, not a point, a number"),
            ("= pow(2)", "`pow(a, b)` takes two numbers, not a number"),
            ("= sign([1, 1])", "`sign(x)` takes one number, not a point"),
        ]
        for (text, expected) in refusals {
            let f = try XCTUnwrap(failure(text), text)
            XCTAssertTrue(f.expected.contains(expected), "\(text): \(f.description)")
        }
        let huge = try XCTUnwrap(failure("= pow(10, 400)"))
        XCTAssertTrue(huge.expected.contains("a finite value"), huge.description)
        let nan = try XCTUnwrap(failure("= pow(-8, 0.5)"))
        XCTAssertTrue(nan.expected.contains("a finite value"), nan.description)
    }

    func testNoiseIsSmoothAndTheSameEveryTime() throws {
        let a = try number("= noise(2.37)")
        XCTAssertEqual(try number("= noise(2.37)"), a, "the same argument gives the same number")
        XCTAssertEqual(try number("= noise(2.37, 0)"), a, "a seed left out is the seed 0")
        XCTAssertEqual(try number("= noise(2.37, 5)"), try number("= noise(2.37, 5)"))
        // At a whole number, noise is that number's lattice value, `rand(seed, k)` taken to -1…1.
        XCTAssertEqual(try number("= noise(4, 7)"), try number("= rand(7, 4) * 2 - 1"))
        var previous = Bingo.noise(-20)
        var differs = 0
        for k in 1...40_000 {
            let x = -20 + Double(k) * 0.001
            let v = Bingo.noise(x)
            XCTAssertTrue(v >= -1 && v <= 1, "noise(\(x)) is \(v)")
            // A step of 0.001 moves the value by at most 1.5 × 2 × 0.001: the cubic's steepest slope across a
            // lattice gap of at most 2. Across a whole number too, since both sides meet at its lattice value.
            XCTAssertLessThanOrEqual(Swift.abs(v - previous), 0.0031, "noise jumps at \(x)")
            if v != Bingo.noise(x, seed: 1) { differs += 1 }
            previous = v
        }
        XCTAssertGreaterThan(differs, 39_000, "two seeds give two different runs")
        let wrong = try XCTUnwrap(failure("= noise(1, 2, 3)"))
        XCTAssertTrue(wrong.expected.contains("`noise(x, seed)` takes one or two numbers, not a number, a number, a number"), wrong.description)
        XCTAssertNotNil(failure("= noise([1, 2])"))
    }

    func testEaseGivesANamedCurvesValue() throws {
        for f in [-0.5, 0, 0.25, 0.5, 0.9, 1, 1.5] {
            XCTAssertEqual(try number("= ease('linear', \(f))"), Swift.min(Swift.max(f, 0), 1), "linear is f held to 0…1")
        }
        for name in Curve.names {
            for f in [0, 0.3, 0.7, 1] {
                XCTAssertEqual(try number("= ease('\(name)', \(f))"), Curve.named(name)!.value(f), "\(name) at \(f)")
            }
        }
        XCTAssertEqual(try number("= ease(\"out-cubic\", 0.5)"), Curve.named("out-cubic")!.value(0.5), "either quote")
        XCTAssertEqual(try number("= ease('in-quad', 2 / 4)"), 0.25, "its second value is worked out")
        // A file read as well as under `frame`: no frame is needed to ease.
        let kept = try Bingo.Kept(text: "= [ease('back', t), 0]", scope: Bingo.Scope(), path: "p")
        XCTAssertTrue(kept.reads().isEmpty, "a curve's name is not a thing's name, so it is not a read")
        XCTAssertEqual(try kept.evaluate(t: 0.5, pose: .point(0, 0), read: { _ in .number(0) }, strict: true), .point(Curve.back.value(0.5), 0))

        let unknown = try XCTUnwrap(failure("= ease('wobbly', 0.5)"))
        XCTAssertTrue(unknown.expected.contains("`ease('name', f)`: no curve `wobbly` (there are: \(Curve.names.joined(separator: ", ")))"), unknown.description)
        let bare = try XCTUnwrap(failure("= ease(0.5, 0.5)"))
        XCTAssertTrue(bare.expected.contains("`ease('name', f)` takes a curve's name in quotes and a number"), bare.description)
        XCTAssertNotNil(failure("= ease('back')"))
        XCTAssertNotNil(failure("= ease('back', [1, 2])"))
        XCTAssertEqual(try value("= 'back'"), .word("back"), "a curve's name out of `ease` is a word")

        let own = try Bingo.Program(parsing: "fn ease(a, b) = a + b")
        XCTAssertEqual(try number("= ease(2, 3)", Bingo.Scope(program: own)), 5, "a file's own `fn ease` wins")
    }

    func testARenameLeavesACurvesNameAlone() throws {
        let renamed = Bingo.renamingQuoted(in: "= at('back') + [ease('back', t), size('back/arm')]") { $0 == "back" ? "front" : nil }
        XCTAssertEqual(renamed, "= at('front') + [ease('back', t), size('front/arm')]")
        XCTAssertNil(Bingo.renamingQuoted(in: "= [ease('back', t), 0]") { $0 == "back" ? "front" : nil })
    }

    func testARenameLeavesAWordAlone() throws {
        let renamed = Bingo.renamingQuoted(in: "= if at('back') == [0, 0] then 'back' else join('back', 1)") { $0 == "back" ? "front" : nil }
        XCTAssertEqual(renamed, "= if at('front') == [0, 0] then 'back' else join('back', 1)", "only a reader's name is a thing's")
    }

    // MARK: - Words

    func testAQuotedLiteralInAValuesPlaceIsAWord() throws {
        XCTAssertEqual(try value("= 'accent'"), .word("accent"))
        XCTAssertEqual(try value("= '#ff8800'"), .word("#ff8800"))
        XCTAssertEqual(try value("= 'Hello there'"), .word("Hello there"))
        XCTAssertEqual(Bingo.Value.word("ink").tomlValue as? String, "ink")
        XCTAssertEqual(Bingo.Value.word("ink").kind, "a word")
        XCTAssertEqual(Bingo.Value.word("ink").description, "'ink'")
        XCTAssertEqual(try value("= if mod(i, 2) == 0 then 'accent' else 'ink'", ring(0, 4)), .word("accent"))
        XCTAssertEqual(try value("= if mod(i, 2) == 0 then 'accent' else 'ink'", ring(1, 4)), .word("ink"))
        XCTAssertEqual(try number("= 'a' == 'a'"), 1)
        XCTAssertEqual(try number("= 'a' == 'b'"), 0)
        XCTAssertEqual(try number("= 'a' != 'b'"), 1)
        XCTAssertEqual(try value("= if 'x' == 'x' then 'yes' else 'no'"), .word("yes"))
    }

    func testJoinGivesOneWord() throws {
        XCTAssertEqual(try value("= join('Score: ', 1204)"), .word("Score: 1204"))
        XCTAssertEqual(try value("= join('at ', [1.5, 2], '!')"), .word("at [1.5, 2]!"))
        XCTAssertEqual(try value("= join(i + 1, ' of ', n)", ring(2, 5)), .word("3 of 5"))
        XCTAssertEqual(try value("= join('one')"), .word("one"))
        let none = try XCTUnwrap(failure("= join()"))
        XCTAssertEqual(none.expected, "`join(a, b, …)` takes one value or more, not nothing")
        let fnScope = try Bingo.Scope(program: Bingo.Program(parsing: "fn join(a, b) = a * b"))
        XCTAssertEqual(try number("= join(2, 3)", fnScope), 6, "a file's own `fn join` wins")
    }

    /// `format` writes a number as a word with fixed separators, whatever the Mac's region, and a negative number
    /// with a leading `-`; its name is read in quotes, and an unknown one is refused with the five listed.
    func testFormatWritesANumberAsAWord() throws {
        let cases: [(String, String)] = [
            ("format(1204, 'count')", "1,204"), ("format(1204.5, 'count')", "1,205"), ("format(999, 'count')", "999"),
            ("format(-1234567.4, 'count')", "-1,234,567"), ("format(1000000000, 'count')", "1,000,000,000"),
            ("format(0, 'count')", "0"), ("format(-0.4, 'count')", "0"),
            ("format(0.42, 'percent')", "42%"), ("format(1.5, 'percent')", "150%"), ("format(-0.25, 'percent')", "-25%"),
            ("format(0.004, 'percent')", "0%"),
            ("format(1204.6, 'whole')", "1205"), ("format(-2.5, 'whole')", "-3"), ("format(1234567, 'whole')", "1234567"),
            ("format(3.14159, 'fixed1')", "3.1"), ("format(2, 'fixed1')", "2.0"), ("format(1204.56, 'fixed1')", "1204.6"),
            ("format(-0.04, 'fixed1')", "0.0"), ("format(-7.25, 'fixed1')", "-7.3"),
            ("format(0.5, 'fixed2')", "0.50"), ("format(-1.25, 'fixed2')", "-1.25"), ("format(0.001, 'fixed2')", "0.00"),
            ("format(12345.678, 'fixed2')", "12345.68"), ("format(0.07, 'fixed2')", "0.07"),
        ]
        for (formula, written) in cases {
            XCTAssertEqual(try value("= " + formula), .word(written), formula)
        }
        XCTAssertEqual(try value("= join('Score: ', format(i * 1000, 'count'))", ring(2, 5)), .word("Score: 2,000"))
        let names = "`count`, `percent`, `whole`, `fixed1`, `fixed2`"
        XCTAssertEqual(failure("= format(1, 'money')")?.expected, "`format(x, 'name')`: no format `money` (there are: \(names))")
        XCTAssertEqual(failure("= format(1, k)")?.expected, "`format(x, 'name')` takes a number and a format's name in quotes, as `format(score, 'count')` (the names: \(names))")
        XCTAssertEqual(failure("= format('a', 'count')")?.expected, "`format(x, 'name')` takes a number to write, not a word ('a')")
        XCTAssertEqual(failure("= format([1, 2], 'whole')")?.expected, "`format(x, 'name')` takes a number to write, not a point ([1, 2])")
        XCTAssertEqual(failure("= if 1 then format(1, 'whole') else 2")?.expected, "branches of one kind for `if`: one gives a word, the other a number")
        XCTAssertEqual(failure("= if 0 then format(1, 'whole') else 2")?.expected, "branches of one kind for `if`: one gives a number, the other a word")
        let fnScope = try Bingo.Scope(program: Bingo.Program(parsing: "fn format(a, b) = a + b"))
        XCTAssertEqual(try number("= format(2, 3)", fnScope), 5, "a file's own `fn format` wins")
    }

    /// `mix` of two color words is `Ink.mix` written in hex, as a move's color change mixes; two hex colors mix with
    /// no scene, and a role needs one.
    func testMixBlendsTwoColorWords() throws {
        func blended(_ a: String, _ b: String, _ f: Double) -> String { Bingo.hexWord(Ink.mix(rgb(a), rgb(b), f)) }
        XCTAssertEqual(try value("= mix('#000000', '#ffffff', 0)"), .word("#000000"))
        XCTAssertEqual(try value("= mix('#000000', '#ffffff', 1)"), .word("#ffffff"))
        XCTAssertEqual(try value("= mix('#000000', '#ffffff', 0.5)"), .word("#808080"))
        XCTAssertEqual(try value("= mix('#e05a3a', '#2a6fdb', 0.3)"), .word(blended("#e05a3a", "#2a6fdb", 0.3)))
        XCTAssertEqual(try value("= mix('#ff000000', '#ff0000ff', 0.5)"), .word("#ff000080"), "not opaque, so its alpha is written")
        XCTAssertEqual(try value("= mix(2, 4, 0.5)"), .number(3), "two numbers mix as they did")
        XCTAssertEqual(try value("= mix([0, 0], [2, 4], 0.5)"), .point(1, 2), "two points mix as they did")
        XCTAssertEqual(failure("= mix('ink', '#ffffff', 0.5)")?.expected, "`mix(a, b, f)` reads the color `ink` in a movie's style, and there is none here: give a movie, or write the color in hex, as `#e05a3a`")
        XCTAssertEqual(failure("= mix('#12', '#ffffff', 0.5)")?.expected, "`mix(a, b, f)` takes two colors and a number, and `#12` is no hex color: write it `#rrggbb` or `#rrggbbaa`")
        XCTAssertEqual(failure("= mix('#000000', 2, 0.5)")?.expected, "`mix(a, b, f)` takes two values that go together and a number: a word cannot be mixed with a number")
        XCTAssertEqual(failure("= mix([1, 2], '#000000', 0.5)")?.expected, "`mix(a, b, f)` takes two values that go together and a number: a word cannot be mixed with a point")
        XCTAssertEqual(failure("= if 0 then mix('#000000', '#ffffff', 1) else 2")?.expected, "branches of one kind for `if`: one gives a number, the other a word")

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-bingo-mix-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("s.liven")
        try Data("""
        size = [64, 48]

        [[shape]]
        each = 3
        kind = "rect"
        color = "= mix('ink', 'blue', i / (n - 1))"
        at = [10, 10]
        size = [4, 4]

        """.utf8).write(to: url)
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let style = s.env.style
        let ink = try style.hex("ink"), blue = try style.hex("blue")
        let fills: [CGColor?] = s.actors.map {
            guard let paint = ($0.shape as? Outlined)?.paint, case .color(let c)? = paint.fill else { return nil }
            return c
        }
        XCTAssertEqual(fills, [0, 0.5, 1].map { rgb(blended(ink, blue, $0)) }, "the copies run from ink to blue")
        XCTAssertEqual(fills.first, try style.color("ink"))
        XCTAssertEqual(fills.last, try style.color("blue"))
        XCTAssertEqual(try ValueText.eval("mix('ink', 'blue', 0.25)", scene: s), "'\(blended(ink, blue, 0.25))'")
        XCTAssertThrowsError(try ValueText.eval("mix('ink', 'gold-ish', 0.25)", scene: s)) { error in
            XCTAssertTrue("\(error)".contains("`gold-ish` is neither a color of style `\(style.name)` nor a hex color"), "\(error)")
        }
    }

    /// The helpers, each at its edges: `remap` is not held and refuses an empty range, `fract` and `ceil` on
    /// negatives and whole numbers, `pulse` is 1 at its start and 0 at its end, and `stagger` is refused outside an
    /// `each`, as `spread` is.
    func testTheHelpersAtTheirEdges() throws {
        XCTAssertEqual(try number("= remap(5, 0, 10, 100, 200)"), 150)
        XCTAssertEqual(try number("= remap(0, 0, 10, 100, 200)"), 100)
        XCTAssertEqual(try number("= remap(10, 0, 10, 100, 200)"), 200)
        XCTAssertEqual(try number("= remap(15, 0, 10, 100, 200)"), 250, "not held to the range")
        XCTAssertEqual(try number("= remap(2, 4, 0, 0, 1)"), 0.5, "a range may run downward")
        XCTAssertEqual(failure("= remap(1, 3, 3, 0, 1)")?.expected, "`remap(x, a, b, c, d)` takes a range `a…b` with two ends, not one: `a` and `b` are both 3")
        XCTAssertEqual(failure("= remap(1, 2, 3)")?.expected, "`remap(x, a, b, c, d)` takes five numbers, not a number, a number, a number")

        XCTAssertEqual(try number("= fract(2.25)"), 0.25)
        XCTAssertEqual(try number("= fract(-0.25)"), 0.75, "x − floor(x), so a negative gives what is left up to 1")
        XCTAssertEqual(try number("= fract(3)"), 0)
        XCTAssertEqual(try number("= ceil(2.1)"), 3)
        XCTAssertEqual(try number("= ceil(-2.9)"), -2)
        XCTAssertEqual(try number("= ceil(4)"), 4)

        XCTAssertEqual(try number("= pulse(1, 1, 2)"), 1, "1 at its start")
        XCTAssertEqual(try number("= pulse(2.999, 1, 2)"), 1)
        XCTAssertEqual(try number("= pulse(3, 1, 2)"), 0, "0 at its end")
        XCTAssertEqual(try number("= pulse(0.999, 1, 2)"), 0)
        XCTAssertEqual(try number("= pulse(1, 1, 0)"), 0, "a length of 0 is never on")
        XCTAssertEqual(failure("= pulse(1, 1, -1)")?.expected, "`pulse(x, start, length)` takes a length from 0 up, not -1")

        XCTAssertEqual(try value("= stagger(0.25)", ring(0, 4)), .number(0))
        XCTAssertEqual(try value("= stagger(0.25)", ring(3, 4)), .number(0.75))
        XCTAssertEqual(try value("= stagger([10, 5])", ring(2, 4)), .point(20, 10))
        XCTAssertEqual(failure("= stagger(0.25)")?.expected, "`stagger(gap)` reads `i` and `n`: it is for a value under `each`")
        XCTAssertEqual(failure("= spread(0, 1)")?.expected, "`spread(a, b)` reads `i` and `n`: it is for a value under `each`", "in the words `spread` uses")
        XCTAssertEqual(failure("= stagger('a')", ring(1, 2))?.expected, "`stagger(gap)` takes one number or one point, not a word")

        let own = try Bingo.Scope(program: Bingo.Program(parsing: "fn ceil(x) = x * 10"))
        XCTAssertEqual(try number("= ceil(2.5)", own), 25, "a file's own `fn ceil` wins")
        for name in ["remap", "fract", "ceil", "pulse", "stagger"] {
            XCTAssertNotNil(Bingo.functions[name], name)
            XCTAssertTrue(Bingo.functionOrder.contains(name), name)
        }
    }

    func testAWordIsRefusedWhatItCannotDo() throws {
        XCTAssertEqual(failure("= 'a' + 'b'")?.expected, "values that go together: a word cannot be added to a word")
        XCTAssertEqual(failure("= 2 * 'b'")?.expected, "values that go together: a number cannot be multiplied by a word")
        XCTAssertEqual(failure("= [1, 2] - 'b'")?.expected, "values of one kind: a word cannot be taken from a point")
        XCTAssertEqual(failure("= -'b'")?.expected, "a number or a point to negate, not a word ('b')")
        XCTAssertEqual(failure("= 'a' < 'b'")?.expected, "numbers for `<`: words are compared by == and != alone")
        XCTAssertEqual(failure("= 'a' == 1")?.expected, "values of one kind for `==`: a word cannot be compared with a number")
        XCTAssertEqual(failure("= 'a' != [1, 2]")?.expected, "values of one kind for `!=`: a word cannot be compared with a point")
        XCTAssertEqual(failure("= 1 == 'a'")?.expected, "values of one kind for `==`: a number cannot be compared with a word")
        XCTAssertEqual(failure("= [1, 2] < 3")?.expected, "a number for `<`, not a point ([1, 2])", "a point is refused as it was")
        XCTAssertEqual(failure("= if 1 then 'a' else 2")?.expected, "branches of one kind for `if`: one gives a word, the other a number")
        XCTAssertEqual(failure("= if 0 then 'a' else [1, 2]")?.expected, "branches of one kind for `if`: one gives a point, the other a word")
        XCTAssertEqual(failure("= if 0 then join(1) else 2")?.expected, "branches of one kind for `if`: one gives a number, the other a word")
        let named = try Bingo.Scope(program: Bingo.Program(parsing: "let k = 4"))
        XCTAssertEqual(try value("= if 1 then 'a' else k", named), .word("a"), "a name may give either kind, so the branch not taken is not worked out to learn which")
        XCTAssertEqual(failure("= if 0 then 'a' else k", named)?.expected, "branches of one kind for `if`: one gives a number, the other a word", "taken, the number beside a word is refused")
        XCTAssertEqual(failure("= if 1 then 'a' else 1 / 0")?.expected, "branches of one kind for `if`: one gives a word, the other a number", "arithmetic is a number by how it is written, never worked out")
        XCTAssertEqual(failure("= sum(k, 2, 'a')")?.expected, "numbers alone or points alone for `sum` to add: with `k` at 0 it gives a word")
        XCTAssertEqual(failure("= if 'a' then 1 else 2")?.expected, "a number for `if`, not a word ('a')")
        XCTAssertEqual(failure("= round('a')")?.expected, "`round(x)` takes one number, not a word")
        // Two parts that are not both numbers are a list, not a refused point.
        XCTAssertEqual(try value("= ['a', 1]"), .list([.word("a"), .number(1)]))
        XCTAssertEqual(try value("= [[1, 2], [3, 4]]"), .list([.point(1, 2), .point(3, 4)]))
    }

    func testAMomentTakesNoWord() throws {
        let kept = try Bingo.Kept(text: "= ago(1, 'a')", scope: Bingo.Scope(), path: "test")
        XCTAssertThrowsError(try kept.evaluate(t: 2, pose: nil, read: { _ in .number(0) }, strict: true, moment: { _ in (pose: nil, read: { _ in .number(0) }, names: [:], place: nil) })) { error in
            XCTAssertTrue("\(error)".contains("a number or a point from `ago`'s formula, not a word: `ago` takes no word"), "\(error)")
        }
    }

    /// What loading `body`, a scene of its own, refuses with.
    func sceneRefusal(_ body: String, line: UInt = #line) -> String {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-bingo-words-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent("s.liven")
            try Data(("size = [64, 48]\n\n" + body).utf8).write(to: url)
            _ = try loadDrawing(scene: url)
            XCTFail("not refused", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    /// The keys that name a thing are written as they stand: a formula on one is refused, and an `each` whose
    /// formula gives a word is told to name its list as it stands.
    func testAKeyThatNamesAThingTakesNoFormula() {
        let rect = "[[shape]]\nkind = \"rect\"\nat = [1, 1]\nsize = [4, 4]\n"
        for (key, written) in [("id", "id = \"= 'box'\""), ("clip", "clip = \"= 'box'\""), ("trace", "trace = \"= 'box'\""), ("in", "in = \"= 'g'\""), ("on", "on = \"= 'g.part'\"")] {
            XCTAssertEqual(sceneRefusal(rect + written + "\n"), "`shape[0].\(key)` is `\(written.split(separator: "\"")[1])`: `\(key)` names a thing and is written as it stands, never worked out by a formula")
        }
        XCTAssertEqual(sceneRefusal("[[shape]]\ncast-member = \"= 'tag'\"\nat = [1, 1]\n"), "`shape[0].cast-member` is `= 'tag'`: `cast-member` names a thing and is written as it stands, never worked out by a formula")
        XCTAssertEqual(sceneRefusal("[[shape]]\nkind = \"path\"\nop = \"union\"\nof = [\"a\", \"= 'b'\"]\nat = [1, 1]\nsize = [4, 4]\n"), "`shape[0].of[1]` is `= 'b'`: `of` names a thing and is written as it stands, never worked out by a formula")
        XCTAssertEqual(sceneRefusal(rect + "move = { at = 0, dur = 1, along = \"= 'track'\" }\n"), "`shape[0].move.along` is `= 'track'`: `along` names a thing and is written as it stands, never worked out by a formula")
        XCTAssertEqual(sceneRefusal(rect + "behave = [\"bob\", { use = \"= 'bob'\" }]\n"), "`shape[0].behave[1].use` is `= 'bob'`: `behave` names a thing and is written as it stands, never worked out by a formula")
        XCTAssertEqual(sceneRefusal("[group.g]\nin = \"= 'h'\"\n"), "`group.g.in` is `= 'h'`: `in` names a thing and is written as it stands, never worked out by a formula")
        XCTAssertEqual(sceneRefusal(rect + "each = \"= 'team'\"\n"), "`shape[0].each` is `= 'team'`, which gives a word ('team'): `each` names a list as it stands, as `each = \"team\"`, or takes a whole number from 1 up")
    }

    func testSumTotalsAFormulaOverACount() throws {
        XCTAssertEqual(try number("= sum(k, 4, k)"), 6)
        XCTAssertEqual(try number("= sum(k, 5, k * k)"), 30)
        XCTAssertEqual(try value("= sum(k, 3, [k, 1])"), .point(3, 3), "points add")
        XCTAssertEqual(try number("= sum(k, 0, [k, 1])"), 0, "a count of 0 gives the number 0")
        XCTAssertEqual(try number("= sum(k, 1000, 1)"), 1000)
        XCTAssertEqual(try number("= sum(a, 4, sum(b, a, 1))"), 6, "a nested total sees the outer index")
        XCTAssertEqual(try number("= sum(k, 2, sum(k, 3, k))"), 6, "an inner index of the same name hides the outer")
        XCTAssertEqual(try number("= sum(k, n, i)", ring(2, 3)), 6, "the count may be worked out from what is in scope")

        let block = try Bingo.Program(parsing: "let k = 100\nfn tri(m) = sum(k, m + 1, k)\nlet ten = tri(4)")
        let scope = Bingo.Scope(program: block)
        XCTAssertEqual(try number("= tri(4)", scope), 10, "a total inside a `fn`, its count from a parameter")
        XCTAssertEqual(try number("= ten", scope), 10)
        XCTAssertEqual(try number("= sum(k, 3, k) + k", scope), 103, "the index is bound only inside the total")
        XCTAssertTrue(blockRefusal("let s = sum(j, 3, s)").contains("reads itself"), "a total's formula is still walked for loops")

        let refusals = [
            ("= sum(k, 1001, 1)", "a whole number from 0 to 1,000 for `sum`'s count, not 1001"),
            ("= sum(k, 2.5, 1)", "a whole number from 0 to 1,000 for `sum`'s count, not 2.5"),
            ("= sum(k, -1, 1)", "a whole number from 0 to 1,000 for `sum`'s count, not -1"),
            ("= sum(k, [1, 2], 1)", "a number for `sum`'s count, not a point"),
            ("= sum(k, 2, if k == 0 then 1 else [1, 1])", "numbers alone or points alone for `sum` to add: with `k` at 1 it gives a point, not a number"),
            ("= sum(1, 2, 3)", "`sum(k, count, formula)` takes an index's name, a count and a formula"),
            ("= sum(k, 2)", "`sum(k, count, formula)` takes an index's name, a count and a formula"),
            ("= sum(i, 3, i)", "an index of its own for `sum`: `i` is one Bingo has"),
            ("= sum(t, 3, t)", "an index of its own for `sum`: `t` is one Bingo has"),
            ("= sum(k, 2, k) + k", "`k` is not a name here"),
        ]
        for (text, expected) in refusals {
            let f = try XCTUnwrap(failure(text), text)
            XCTAssertTrue(f.expected.contains(expected), "\(text): \(f.description)")
        }

        // A file's own `fn sum` keeps its `sum`, above or below the definitions that call it.
        let own = try Bingo.Program(parsing: "let x = 2\nlet both = sum(x, 3, 4)\nfn sum(a, b, c) = a * b * c")
        XCTAssertEqual(try number("= both", Bingo.Scope(program: own)), 24)
        XCTAssertEqual(try number("= sum(x, 3, 4)", Bingo.Scope(program: own)), 24)
    }

    func testAReadInATotalKnowsItsCount() throws {
        let scope = Bingo.Scope()
        let bare = try Bingo.Kept(text: "= sum(k, 4, at('boid', k))", scope: scope, path: "p").reads()
        XCTAssertEqual(bare.count, 1)
        XCTAssertEqual(bare[0].over?.bare, true)
        XCTAssertEqual(bare[0].over?.indices, ["k"])
        let shifted = try Bingo.Kept(text: "= sum(j, 4, sum(k, 2, at('boid', j + 1)))", scope: scope, path: "p").reads()
        XCTAssertEqual(shifted[0].over?.bare, false, "a copy worked out from an index is not the index")
        XCTAssertEqual(shifted[0].over?.indices, ["j", "k"])
        let fixed = try Bingo.Kept(text: "= sum(k, 4, at('boid', 2))", scope: scope, path: "p").reads()
        XCTAssertNil(fixed[0].over, "a copy that reads no index is an ordinary copy")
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
        XCTAssertEqual(Bingo.Scope(program: program).names, ["light_amount", "light_from", "light_shine", "light_sky", "pi", "r", "ring", "wide"])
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
        XCTAssertTrue(blockRefusal("let i = 1").contains("`i` is one Bingo or the movie already has"))
        XCTAssertTrue(blockRefusal("fn at(a) = a").contains("`at` is one Bingo or the movie already has"))
        XCTAssertTrue(blockRefusal("let t = 1").contains("`t` is one Bingo or the movie already has"))
        XCTAssertTrue(blockRefusal("fn if(a) = a").contains("`if`"))
        XCTAssertTrue(blockRefusal("fn f(pose) = pose").contains("`pose` is one Bingo has"))
        XCTAssertTrue(blockRefusal("let snap = 1", reserved: ["snap"]).contains("`snap`"))
        let cycle = blockRefusal("let a = b + 1\nlet b = a * 2")
        XCTAssertTrue(cycle.contains("reads itself"), cycle)
        let selfCall = blockRefusal("fn f(x) = f(x - 1)")
        XCTAssertTrue(selfCall.contains("`fn f` calls itself"), selfCall)
        XCTAssertTrue(blockRefusal("fn f(a, a) = a").contains("given twice"))
        XCTAssertTrue(blockRefusal("r = 3").contains("a definition starts with `let` or `fn`"))
        XCTAssertEqual(blockRefusal("# the ring\n\n\nlet r = 3 +"), "`bingo`, line 4: `let r = 3 +`: a number, a name or `(` at offset 11")
    }

    func testACallThatSlippedTheCheckIsStillRefused() throws {
        // Built by hand, so the block's check that nothing reads itself never runs: the evaluator still ends each.
        var program = Bingo.Program()
        program.lets["a"] = Bingo.Program.Let(name: "a", body: try Bingo.expression("= b + 1"), line: 1)
        program.lets["b"] = Bingo.Program.Let(name: "b", body: try Bingo.expression("= a"), line: 2)
        let f = try Bingo.Program(parsing: "fn f(x) = x").functions["f"]!
        program.functions["f"] = Bingo.Program.Function(name: "f", params: f.params, body: try Bingo.expression("= f(x)"), line: 3)
        let scope = Bingo.Scope(program: program)
        XCTAssertTrue(failure("= a", scope)?.expected.contains("`let a` reads itself: Bingo has no recursion") == true, "\(failure("= a", scope)!)")
        XCTAssertTrue(failure("= f(1)", scope)?.expected.contains("`fn f` calls itself: Bingo has no recursion") == true, "\(failure("= f(1)", scope)!)")
    }

    func testAFnParameterShadowsALet() throws {
        let program = try Bingo.Program(parsing: "let k = 10\nfn twice(k) = k * 2")
        XCTAssertEqual(try number("= twice(3)", Bingo.Scope(program: program)), 6)
        XCTAssertEqual(try number("= k + twice(1)", Bingo.Scope(program: program)), 12)
    }

    /// A file's own `let` or `fn` wins over a built-in function of the same name, so a function Liven adds later
    /// never stops a file that already chose its name. The built-in still answers where the file has no `fn` of it.
    func testAFilesOwnNameWinsOverABuiltInFunction() throws {
        let program = try Bingo.Program(parsing: "fn dist(a, b) = a + b\nlet angle = 30\nlet sqrt = 7\nlet max = max(1, 2)\nfn abs(x, len) = x * len")
        let here = Bingo.Scope(program: program)
        XCTAssertEqual(try number("= dist(3, 4)", here), 7, "the file's `fn dist` is the one a formula gets")
        XCTAssertEqual(try number("= angle", here), 30, "a `let` may take a function's name")
        XCTAssertEqual(try number("= sqrt", here), 7)
        XCTAssertEqual(try number("= sqrt(9)", here), 3, "a call reaches the built-in where the file has no `fn` of the name")
        XCTAssertEqual(try number("= max", here), 2, "a `let` named for a function may call that function")
        XCTAssertEqual(try number("= abs(-2, 3)", here), -6, "a `fn` and its parameter may take functions' names")
        let polar = try Bingo.Program(parsing: "fn polar(a, b) = a * b")
        XCTAssertEqual(try number("= polar(3, 4)", Bingo.Scope(program: polar)), 12)
        XCTAssertEqual(try value("= polar(2, 0)"), .point(2, 0), "without the file's `fn`, the built-in")
    }

    // MARK: - Errors

    func testWhereAnExpressionBreaks() throws {
        let open = try XCTUnwrap(failure("= polar(3,"))
        XCTAssertEqual(open.offset, 10)
        XCTAssertEqual(open.expected, "a number, a name or `(`")
        XCTAssertEqual(open.description, "a number, a name or `(` at offset 10")
        let unknown = try XCTUnwrap(failure("= snap + radius", Bingo.Scope(each: (0, 2), beats: ["snap": 1], frame: (1080, 1920))))
        XCTAssertEqual(unknown.offset, 9)
        XCTAssertEqual(unknown.expected, "`radius` is not a name here (there are: frame_h, frame_w, i, light_amount, light_from, light_shine, light_sky, n, pi, snap)")
        let dollar = try XCTUnwrap(failure("= $burst + 1"))
        XCTAssertEqual(dollar.offset, 2)
        XCTAssertTrue(dollar.expected.contains("in a movie write the name bare"), dollar.description)
        XCTAssertNotNil(failure("= t * 2"), "`t` is read only in a frame")
        XCTAssertNotNil(failure("= 1 2"), "two numbers with nothing between them are not one")
        XCTAssertNotNil(failure("1 + 2"), "a value with no `=` is not an expression")
        XCTAssertThrowsError(try Bingo.parse("= (1 + 2"))
        XCTAssertNoThrow(try Bingo.parse("= polar(r, turn(i / n))"), "parsing knows nothing of names")
        XCTAssertNoThrow(try Bingo.parse("= sum(i, 2, 3)"), "a file's own `fn sum` may take `i` first, so a typed field does not refuse it")
        XCTAssertThrowsError(try Bingo.parse("= sum(k, 2"))
    }

    func testABeatAndTheFrameAreNames() throws {
        let scope = Bingo.Scope(beats: ["snap": 1.5], frame: (1080, 1920))
        XCTAssertEqual(try number("= snap + 0.25", scope), 1.75)
        XCTAssertEqual(try number("= frame_w / 2", scope), 540)
        XCTAssertEqual(try number("= frame_h", scope), 1920)
        XCTAssertNotNil(failure("= frame_w"), "the frame's size is a name only where a frame is given")
        let alone = Bingo.Scope(missing: { $0 == "burst" ? 0 : nil })
        XCTAssertEqual(try number("= burst + 1", alone), 1, "a cast member drawn alone reads a beat its host did not supply")
    }

    func testTheListing() throws {
        let text = Bingo.listing.joined(separator: "\n")
        for name in Bingo.functionOrder { XCTAssertTrue(text.contains(Bingo.functions[name]!.signature), name) }
        XCTAssertEqual(Set(Bingo.functionOrder), Set(Bingo.functions.keys))
        XCTAssertTrue(text.contains("each = 16"))
        XCTAssertTrue(text.contains("=="))
        XCTAssertTrue(text.contains("let r = 300"))
        for part in ["frame", "pose", "at('"] { XCTAssertTrue(text.contains(part), part) }
        for part in ["physics", "step", "dt", "vel(", "hit(", "overlaps(", "along(", "heading(", "length("] { XCTAssertTrue(text.contains(part), part) }
        for part in ["words        'text' in quotes", "format(1204, 'count')", "mix('ink', 'blue'", "a key that takes one", "if '$team' == 'red'", "`id`, `in`, `on`, `clip`"] { XCTAssertTrue(text.contains(part), part) }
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
        XCTAssertTrue(refused.expected.contains("written under `frame`"), "a cast member drawn alone does not read `t` as a missing beat")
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
        XCTAssertEqual(bare.expected, "values that go together: a word cannot be added to a number", "a quoted literal out of a reader's place is a word, which takes no arithmetic")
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
        XCTAssertTrue(blockRefusal("let t = 1").contains("`t` is one Bingo or the movie already has"))
        XCTAssertTrue(blockRefusal("let pose = 1").contains("`pose`"))
        XCTAssertTrue(blockRefusal("fn at(k) = k").contains("`at`"))
        XCTAssertTrue(blockRefusal("fn f(land) = land").contains("`land`"))
        // A built-in function's name is the file's own to take: a file's `let len` is no longer refused.
        XCTAssertEqual(try number("= len", Bingo.Scope(program: Bingo.Program(parsing: "let len = 1"))), 1)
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

    // MARK: - Another moment

    /// A frame whose `pose` is `[u, 0]` and whose every read gives `u`, at any moment `u`.
    let stubMoment: (Double) throws -> (pose: Bingo.Value?, read: (Bingo.Read) throws -> Bingo.Value, names: [String: Bingo.Value], place: Bingo.Value?) = { u in
        (pose: .point(u, 0), read: { _ in .number(u) }, names: [:], place: nil)
    }

    func atMoment(_ text: String, t: Double, program: Bingo.Program = Bingo.Program()) throws -> Bingo.Value {
        let kept = try Bingo.Kept(text: text, scope: Bingo.Scope(program: program), path: "shape[0].frame.at")
        return try kept.evaluate(t: t, pose: .point(t, 0), read: { _ in .number(t) }, strict: true, moment: stubMoment)
    }

    func testAgoAndAtTimeWorkAFormulaOutAtAnotherMoment() throws {
        XCTAssertEqual(try atMoment("= ago(0.5, t)", t: 2), .number(1.5))
        XCTAssertEqual(try atMoment("= at_time(2, t * 10)", t: 7), .number(20))
        XCTAssertEqual(try atMoment("= ago(1, ago(1, t))", t: 5), .number(3), "a moment inside a moment shifts again")
        XCTAssertEqual(try atMoment("= ago(-0.5, t)", t: 1), .number(1.5), "a negative number reads ahead")
        XCTAssertEqual(try atMoment("= ago(1, pose)", t: 3), .point(2, 0), "`pose` is the moment's")
        XCTAssertEqual(try atMoment("= ago(2, at('a'))", t: 5), .number(3), "a reader reads the moment")
        XCTAssertEqual(try atMoment("= t + ago(t, t)", t: 4), .number(4), "the time is worked out in the frame as it is")
        let program = try Bingo.Program(parsing: """
        let now = t
        fn back(x) = ago(1, x + t)
        """)
        XCTAssertEqual(try atMoment("= ago(1, now)", t: 3, program: program), .number(2), "a `let` read inside sees the moment's `t`")
        XCTAssertEqual(try atMoment("= back(10)", t: 3, program: program), .number(12), "a `fn`'s parameter keeps its value inside")
        XCTAssertEqual(try atMoment("= sum(k, 3, ago(k, t))", t: 5), .number(12), "a `sum`'s index keeps its value inside")
    }

    func testAMomentIsRefusedWhereItCannotBeRead() throws {
        func parseRefusal(_ text: String, line: UInt = #line) -> String {
            do { try Bingo.parse(text); XCTFail("`\(text)` was not refused", line: line) } catch { return "\(error)" }
            return ""
        }
        XCTAssertTrue(parseRefusal("= ago(1)").contains("`ago(seconds, formula)` takes a number of seconds and a formula, as `ago(0.1, at('ball'))`"))
        XCTAssertTrue(parseRefusal("= at_time(1, 2, 3)").contains("`at_time(time, formula)` takes a time and a formula, as `at_time(drop, at('ball'))`"))
        XCTAssertTrue(failure("= sum(ago, 2, 1)")?.expected.contains("an index of its own for `sum`: `ago`") ?? false)
        XCTAssertThrowsError(try atMoment("= ago([1, 2], t)", t: 3)) { error in
            XCTAssertTrue("\(error)".contains("a number for `ago`'s seconds"), "\(error)")
        }
        XCTAssertThrowsError(try atMoment("= at_time([1, 2], t)", t: 3)) { error in
            XCTAssertTrue("\(error)".contains("a number for `at_time`'s time"), "\(error)")
        }
        XCTAssertTrue(failure("= ago(1, 2)")?.expected.contains("`ago(…)` is read in each frame") ?? false, "no frame where the file is read")
        let kept = try Bingo.Kept(text: "= at_time(1, t)", scope: Bingo.Scope(), path: "p")
        XCTAssertThrowsError(try kept.evaluate(t: 2, pose: nil, read: { _ in .number(0) }, strict: true)) { error in
            XCTAssertTrue("\(error)".contains("`at_time(…)` is read in each frame"), "a frame that cannot be made again refuses a moment: \(error)")
        }
        XCTAssertTrue(blockRefusal("let ago = 1").contains("`ago`"))
        XCTAssertTrue(blockRefusal("fn at_time(x) = x").contains("`at_time`"))
        XCTAssertTrue(blockRefusal("fn f(ago) = ago").contains("`ago`"))
    }

    func testAReadInsideAMomentIsMarked() throws {
        let program = try Bingo.Program(parsing: """
        let back = ago(1, at('c'))
        let here = at('d')
        """)
        let scope = Bingo.Scope(program: program)
        let reads = try Bingo.Kept(text: "= at('a') + ago(at('w', 0) * 0, at('b'))", scope: scope, path: "p").reads()
        XCTAssertEqual(reads.map(\.name), ["a", "w", "b"])
        XCTAssertEqual(reads.map(\.moment), [false, false, true], "a read in the moment's time is not in the moment")
        let both = try Bingo.Kept(text: "= here + ago(1, here)", scope: scope, path: "p").reads()
        XCTAssertEqual(both.map(\.name), ["d", "d"])
        XCTAssertEqual(both.map(\.moment), [false, true], "a `let` read now and in a moment is walked each way")
        XCTAssertEqual(try Bingo.Kept(text: "= back", scope: scope, path: "p").reads().map(\.moment), [true])
        XCTAssertTrue(try Bingo.Kept(text: "= at('a') + back", scope: scope, path: "p").readsMoment, "through a `let`")
        XCTAssertTrue(try Bingo.Kept(text: "= at_time(1, t)", scope: scope, path: "p").readsMoment)
        XCTAssertFalse(try Bingo.Kept(text: "= here + [0, t]", scope: scope, path: "p").readsMoment)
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
                    if move.role == .travel {
                        params["to"] = [300.0, 200.0]
                        params["start"] = [0.0, 0.0]
                        params["distance"] = 360.0
                    }
                    func walk(_ any: Any) throws {
                        if let d = any as? [String: Any] { for k in d.keys.sorted() { try walk(d[k]!) } }
                        if let a = any as? [Any] { for v in a { try walk(v) } }
                        guard let s = any as? String else { return }
                        let value = s.contains("$") ? try CastMembers.substitute(s, params) { LivenError($0) } : s
                        // Arithmetic that calls a function, as a move reads its thing's jaunt and material, is
                        // past what the arithmetic of before could say, so it has no number to be held to.
                        if let text = value as? String, text.hasPrefix("="), text.range(of: "[a-z_]+\\(", options: .regularExpression) == nil { out.append((move.name, text)) }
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
