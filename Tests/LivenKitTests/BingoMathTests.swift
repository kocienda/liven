import XCTest
@testable import LivenKit

/// The math Bingo has built in beside a file's own: `cross`, `gauss` and `superellipse`; the `list` form; the rule
/// that a file never declares a built-in again, as `BingoLint` notes it; and the count `BingoProfile` keeps of a
/// load's calls.
final class BingoMathTests: XCTestCase {
    func value(_ text: String, _ scope: Bingo.Scope = Bingo.Scope()) throws -> Bingo.Value {
        try Bingo.evaluate(text, in: scope)
    }

    func refusal(_ text: String, _ scope: Bingo.Scope = Bingo.Scope(), line: UInt = #line) -> String? {
        do {
            _ = try value(text, scope)
            XCTFail("`\(text)` was not refused", line: line)
        } catch let f as Bingo.Failure {
            return f.expected
        } catch {
            XCTFail("`\(text)` threw \(error), not a Bingo.Failure", line: line)
        }
        return nil
    }

    func testCrossIsRightHandedAndTakesPointsInDepthAlone() throws {
        XCTAssertEqual(try value("= cross([1, 0, 0], [0, 1, 0])"), .point3(0, 0, 1))
        XCTAssertEqual(try value("= cross([0, 1, 0], [0, 0, 1])"), .point3(1, 0, 0))
        XCTAssertEqual(try value("= cross([2, 3, 4], [5, 6, 7])"), .point3(-3, 6, -3))
        XCTAssertEqual(try value("= dot(cross([2, 3, 4], [5, 6, 7]), [2, 3, 4])"), .number(0))
        XCTAssertEqual(refusal("= cross([1, 0], [0, 1])"), "`cross(a, b)` takes two points in depth, not a point, a point")
    }

    func testGaussIsTheBellAFileWouldWrite() throws {
        XCTAssertEqual(try value("= gauss(0, 3)"), .number(1))
        // Bit for bit what the formula written out gives.
        XCTAssertEqual(try value("= gauss(1.7, 0.6)"), try value("= exp(0 - 1.7 * 1.7 / (2 * 0.6 * 0.6))"))
        XCTAssertEqual(try value("= gauss(-1.7, 0.6)"), try value("= gauss(1.7, 0.6)"))
        XCTAssertEqual(refusal("= gauss(1, 0)"), "`gauss(d, s)` takes a spread that is not 0")
    }

    func testSuperellipseIsTheRadiusAFileWouldWrite() throws {
        guard case .number(let side) = try value("= superellipse(90, 5, 3, 2.6)"), case .number(let deep) = try value("= superellipse(0, 5, 3, 2.6)") else {
            return XCTFail("a superellipse's radius is a number")
        }
        XCTAssertEqual(side, 5, accuracy: 1e-12)
        XCTAssertEqual(deep, 3, accuracy: 1e-12)
        XCTAssertEqual(try value("= superellipse(37, 5, 3, 2.6)"),
                       try value("= pow(pow(abs(sin(37)) / 5, 2.6) + pow(abs(cos(37)) / 3, 2.6), 0 - 1 / 2.6)"))
        // An ellipse at 2: its radius at 45 degrees.
        guard case .number(let r) = try value("= superellipse(45, 4, 4, 2)") else { return XCTFail("a number") }
        XCTAssertEqual(r, 4, accuracy: 1e-12)
        XCTAssertNotNil(refusal("= superellipse(10, 0, 3, 2)"))
    }

    func number(_ text: String, line: UInt = #line) throws -> Double {
        guard case .number(let n) = try value(text) else { XCTFail("`\(text)` is not a number", line: line); return .nan }
        return n
    }

    func testTheInverseTrigIsInDegreesAndExactAtTheQuarters() throws {
        XCTAssertEqual(try value("= acos(-1)"), .number(180))
        XCTAssertEqual(try value("= acos(0)"), .number(90))
        XCTAssertEqual(try value("= asin(1)"), .number(90))
        XCTAssertEqual(try value("= atan(0)"), .number(0))
        XCTAssertEqual(try number("= asin(sin(37))"), 37, accuracy: 1e-9)
        XCTAssertEqual(try number("= acos(cos(123))"), 123, accuracy: 1e-9)
        XCTAssertEqual(try number("= atan(1)"), 45, accuracy: 1e-12)
        XCTAssertEqual(try value("= atan2(1, 0)"), .number(90), "90 points down, as `angle` and `polar` have it")
        XCTAssertEqual(try value("= atan2(0, -1)"), .number(180))
        XCTAssertEqual(try number("= atan2(-1, -1)"), -135, accuracy: 1e-12)
        XCTAssertEqual(try number("= atan2(3, 4)"), try number("= angle([4, 3])"), accuracy: 1e-12)
        XCTAssertEqual(refusal("= acos(1.5)"), "`acos(x)` takes a number from -1 to 1, not 1.5")
        XCTAssertNotNil(refusal("= asin(-2)"))
    }

    func testTheRestOfTheMath() throws {
        XCTAssertEqual(try value("= hypot(3, 4)"), .number(5))
        XCTAssertEqual(try value("= hypot(1, 2, 2)"), .number(3))
        XCTAssertEqual(try number("= log(exp(2.5))"), 2.5, accuracy: 1e-12)
        XCTAssertEqual(try value("= log2(8)"), .number(3))
        XCTAssertEqual(try value("= log10(1000)"), .number(3))
        XCTAssertEqual(try value("= exp2(5)"), .number(32))
        XCTAssertEqual(try value("= cbrt(-27)"), .number(-3))
        XCTAssertEqual(try value("= trunc(-2.7)"), .number(-2))
        XCTAssertEqual(try number("= deg(rad(57))"), 57, accuracy: 1e-12)
        XCTAssertEqual(try number("= tanh(atanh(0.4))"), 0.4, accuracy: 1e-12)
        XCTAssertEqual(try number("= cosh(acosh(3))"), 3, accuracy: 1e-12)
        XCTAssertEqual(try number("= sinh(asinh(-2))"), -2, accuracy: 1e-12)
        XCTAssertEqual(try value("= step(2, 1.9)"), .number(0))
        XCTAssertEqual(try value("= step(2, 2)"), .number(1))
        XCTAssertEqual(try value("= wrap(370, 0, 360)"), .number(10))
        XCTAssertEqual(try value("= wrap(-10, 0, 360)"), .number(350))
        XCTAssertNotNil(refusal("= log(0)"))
        XCTAssertNotNil(refusal("= acosh(0.5)"))
        XCTAssertNotNil(refusal("= atanh(1)"))
        XCTAssertNotNil(refusal("= wrap(1, 2, 2)"))
    }

    func testListKeepsItsValuesInOrderAsAListWrittenOutWould() throws {
        XCTAssertEqual(try value("= list(k, 5, k * k)"), .list([.number(0), .number(1), .number(4), .number(9), .number(16)]))
        XCTAssertEqual(try value("= list(k, 5, k * k)"), try value("= [0 * 0, 1 * 1, 2 * 2, 3 * 3, 4 * 4]"))
        XCTAssertEqual(try value("= list(k, 2, k + 1)"), .point(1, 2), "two numbers are a point, as `[1, 2]` is")
        XCTAssertEqual(try value("= list(k, 3, k + 1)"), .point3(1, 2, 3))
        XCTAssertEqual(try value("= list(k, 0, k)"), .list([]))
        XCTAssertEqual(try value("= list(k, 4, k)[2]"), .number(2))
        XCTAssertEqual(try value("= list(k, 3, [k, 2 * k])"), .list([.point(0, 0), .point(1, 2), .point(2, 4)]))
        XCTAssertEqual(try value("= sum(j, 3, list(k, 4, j * k)[3])"), .number(9), "a list inside a total reads both indices")

        let scope = try Bingo.Scope(program: Bingo.Program(parsing: "fn ring(r, a) = r * a\nfn rings(r) = list(k, 4, ring(r, 15 * k))"))
        XCTAssertEqual(try value("= rings(2)", scope), .list([.number(0), .number(30), .number(60), .number(90)]), "the index beside a `fn`'s parameter")
    }

    /// A list worked out by `list` is read by the list functions as a data list is, so a formula can take the
    /// greatest of a search without a list's name.
    func testTheListFunctionsReadAListWorkedOut() throws {
        XCTAssertEqual(try value("= most(list(k, 7, (k - 3) * (k - 3)))"), .number(9))
        XCTAssertEqual(try value("= least(list(k, 7, (k - 3) * (k - 3)))"), .number(0))
        XCTAssertEqual(try value("= total(list(k, 5, k))"), .number(10))
        XCTAssertEqual(try value("= count(list(k, 6, k))"), .number(6))
        // Two or three numbers worked out are a point, as written out; the list functions read its numbers.
        XCTAssertEqual(try value("= most(list(k, 3, 2 * k))"), .number(4))
        XCTAssertEqual(try value("= total(list(k, 2, k + 1))"), .number(3))
        XCTAssertEqual(try value("= count(list(k, 3, k))"), .number(3))
        let scope = try Bingo.Scope(program: Bingo.Program(parsing: "let found = list(k, 4, 10 - k)\nlet top = most(found)"))
        XCTAssertEqual(try value("= top", scope), .number(10), "a list held by a `let` is read by its name")
        XCTAssertEqual(refusal("= most(list(k, 2, [k, k]))"), "`most(list)` takes a list of numbers: the list worked out holds a point")
        XCTAssertEqual(refusal("= most(list(k, 0, k))"), "`most(list)`: the list worked out is empty, so it has no greatest")
    }

    func testListRefusesWhatItCannotBe() throws {
        XCTAssertEqual(try number("= list(k, 4000, k)[3999]"), 3999, "a list is held to no budget")
        XCTAssertEqual(refusal("= list(k, -1, k)"), "a whole number of 0 or more for `list`'s count, not -1")
        XCTAssertEqual(refusal("= list(k, 2.5, k)"), "a whole number of 0 or more for `list`'s count, not 2.5")
        XCTAssertEqual(refusal("= list(t, 3, t)"), "an index of its own for `list`: `t` is one Bingo has")
        XCTAssertEqual(refusal("= list(3, 4)"), "`list(k, count, formula)` takes an index's name, a count and a formula, as `list(k, 24, ring(k * 15))`")
        XCTAssertThrowsError(try Bingo.Program(parsing: "fn list(a) = a")) { error in
            XCTAssertTrue("\(error)".contains("`list` is Bingo's form `list(k, count, formula)`"), "\(error)")
        }
    }

    func testTheListingSaysTheNewFunctionsTheFormAndTheRule() {
        let listing = Bingo.listing.joined(separator: "\n")
        for text in ["cross(a, b)", "gauss(d, s)", "superellipse(a, w, d, e)", "list(k, count, formula)", "Never declare again what is built in"] {
            XCTAssertTrue(listing.contains(text), text)
        }
    }

    func testTheLintNotesAFnOfABuiltInsNameAndOneThatGivesWhatABuiltInGives() {
        let block = """
        fn dot2(a, b) = x(a) * x(b) + y(a) * y(b)
        fn dist2(a, b) = sqrt(pow(x(a) - x(b), 2) + pow(y(a) - y(b), 2))
        fn crs(a, b) = [y(a) * z(b) - z(a) * y(b), z(a) * x(b) - x(a) * z(b), x(a) * y(b) - y(a) * x(b)]
        fn nrm(a) = a * (1 / max(0.000001, sqrt(dot(a, a))))
        fn gs(d, s) = exp(0 - d * d / (2 * s * s))
        fn sup(a, w, d, e) = pow(pow(abs(sin(a)) / w, e) + pow(abs(cos(a)) / d, e), 0 - 1 / e)
        fn ceil(x) = x * 10
        fn bigger(a, b) = max(a, b)
        """
        let notes = BingoLint.notes(block)
        XCTAssertEqual(notes.count, 8, notes.joined(separator: "\n"))
        for (fn, builtIn) in [("dot2(a, b)", "dot"), ("dist2(a, b)", "dist"), ("crs(a, b)", "cross"), ("nrm(a)", "unit"), ("gs(d, s)", "gauss"), ("sup(a, w, d, e)", "superellipse"), ("bigger(a, b)", "max")] {
            XCTAssertTrue(notes.contains { $0.hasPrefix("`fn \(fn)` gives what the built-in `") && $0.hasSuffix("call `\(builtIn)` and take the `fn` out") }, "\(fn): \(notes)")
        }
        XCTAssertTrue(notes.contains("`fn ceil(x)` takes the name of the built-in `ceil(x)`: give it a name of its own, or call the built-in"), "\(notes)")
    }

    func testTheLintLeavesAFilesOwnMathAlone() {
        // Each is near a built-in and is none: rounding to hundredths, a mirror, a scaled sine, and one that reads a
        // cast member's param, which is never worked out.
        let block = """
        let r = 300
        fn r2(v) = round(v * 100) / 100
        fn mx(p, s) = [s * x(p), y(p), z(p)]
        fn wave(a) = 0.5 * sin(a)
        fn half(a, b) = mix(a, b, 0.5)
        fn reach(a) = ($arm) * cos(a)
        fn ring(k) = polar(r, k * 15)
        """
        XCTAssertEqual(BingoLint.notes(block), [])
        XCTAssertEqual(BingoLint.notes([("the movie", "fn sq(a) = sqrt(a)")]), ["the movie: `fn sq(a)` gives what the built-in `sqrt(x)` gives: call `sqrt` and take the `fn` out"])
    }

    func testCheckPrintsTheLintAsANoteAndTheMovieStillDraws() throws {
        let movie = """
        size = [200, 200]
        end = 1
        bingo = \"\"\"
        fn dot2(a, b) = x(a) * x(b) + y(a) * y(b)
        \"\"\"

        [[shape]]
        kind = "disc"
        at = "= [100, 100 + dot2([1, 0], [0, 1])]"
        size = [40, 40]
        """
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("bingo-lint-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("movie.liven")
        try movie.write(to: url, atomically: true, encoding: .utf8)
        let drawing = try loadDrawing(scene: url)
        let summary = drawing.summary
        XCTAssertTrue(summary.contains { $0.hasPrefix("note: functions that declare again what Bingo has built in") }, summary.joined(separator: "\n"))
        XCTAssertTrue(summary.contains("  the movie: `fn dot2(a, b)` gives what the built-in `dot(a, b)` gives: call `dot` and take the `fn` out"), summary.joined(separator: "\n"))
    }

    func testTheProfileCountsEachCallAndWhatWasKept() throws {
        let scope = try Bingo.Scope(program: Bingo.Program(parsing: "fn sq(a) = a * a\nfn both(a) = sq(a) + sqrt(sq(a))"))
        let (answer, rows) = try BingoProfile.during { try Bingo.evaluate("= both(3) + both(4)", in: scope) }
        XCTAssertEqual(answer, .number(9 + 3 + 16 + 4))
        func row(_ name: String) -> BingoProfile.Row? { rows.first { $0.name == name } }
        XCTAssertEqual(row("both")?.calls, 2)
        XCTAssertEqual(row("both")?.fn, true)
        XCTAssertEqual(row("sq")?.calls, 4)
        XCTAssertEqual(row("sqrt")?.calls, 2)
        XCTAssertEqual(row("sqrt")?.fn, false)
        XCTAssertGreaterThanOrEqual(row("both")?.whole ?? -1, row("both")?.own ?? 0)
        XCTAssertFalse(BingoProfile.lines(rows).isEmpty)
        // With none on, nothing is counted.
        _ = try Bingo.evaluate("= both(5)", in: scope)
        let (_, after) = try BingoProfile.during { try Bingo.evaluate("= sq(2)", in: scope) }
        XCTAssertEqual(after.first { $0.name == "sq" }?.calls, 1)
        XCTAssertNil(after.first { $0.name == "both" })
    }
}
