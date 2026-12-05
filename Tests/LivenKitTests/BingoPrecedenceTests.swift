import XCTest
@testable import LivenKit

/// The order a Bingo name is read in, held as it was before a formula's locals were bound by slot and its names
/// resolved when it is parsed: a parameter or a `sum`'s index first, then a step formula's own names, then a file's
/// `let`, a beat, a thing's `place`, the frame's size and `pi`, and an unknown name refused with every name in scope.
final class BingoPrecedenceTests: XCTestCase {
    func number(_ text: String, _ scope: Bingo.Scope, line: UInt = #line) throws -> Double {
        guard case .number(let d) = try Bingo.evaluate(text, in: scope) else {
            XCTFail("`\(text)` is not a number", line: line)
            return .nan
        }
        return d
    }

    func refusal(_ text: String, _ scope: Bingo.Scope, line: UInt = #line) -> String {
        do {
            _ = try Bingo.evaluate(text, in: scope)
            XCTFail("`\(text)` was not refused", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    func program(_ block: String) throws -> Bingo.Scope {
        Bingo.Scope(program: try Bingo.Program(parsing: block))
    }

    func testAParameterShadowsALetOfItsName() throws {
        let s = try program("let x = 1\nfn f(x) = x * 10\nfn g(y) = x + y")
        XCTAssertEqual(try number("= f(3)", s), 30)
        // Outside the `fn` whose parameter it is, the name is the `let` again.
        XCTAssertEqual(try number("= x + f(2)", s), 21)
        XCTAssertEqual(try number("= g(5)", s), 6)
        // A `fn` called from another reads its own parameters, never its caller's.
        let nested = try program("fn inner(a) = a * 2\nfn outer(a, b) = inner(b) + a")
        XCTAssertEqual(try number("= outer(1, 10)", nested), 21)
    }

    func testASumIndexShadowsAParameter() throws {
        let s = try program("fn f(k) = sum(k, 3, k) + k\nfn g(k, j) = sum(j, k, j * k)")
        // The index stands for `k` inside the total, and the parameter again after it.
        XCTAssertEqual(try number("= f(100)", s), 103)
        XCTAssertEqual(try number("= g(4, 99)", s), 24)
        // Totals nest, the inner index its own and the outer still read inside it.
        XCTAssertEqual(try number("= sum(a, 3, sum(b, 2, a * 10 + b))", Bingo.Scope()), 63)
        XCTAssertEqual(try number("= sum(a, 2, sum(a, 3, a))", Bingo.Scope()), 6)
        // An index read inside `ago` keeps its value there.
        let kept = try Bingo.Kept(text: "= sum(k, 3, ago(k, t))", scope: Bingo.Scope(), path: "p")
        let v = try kept.evaluate(t: 10, pose: nil, read: { _ in .number(0) }, strict: true, moment: { _ in (pose: nil, read: { _ in .number(0) }, names: [:], place: nil) })
        XCTAssertEqual(v, .number(27))
    }

    func testAFilesLetPlaceIsItsOwn() throws {
        let own = try Bingo.Kept(text: "= place", scope: try program("let place = [1, 2]"), path: "p")
        XCTAssertEqual(try own.evaluate(t: 0, pose: nil, place: .point(5, 5), read: { _ in .number(0) }, strict: true), .point(1, 2))
        let thing = try Bingo.Kept(text: "= place", scope: Bingo.Scope(), path: "p")
        XCTAssertEqual(try thing.evaluate(t: 0, pose: nil, place: .point(5, 5), read: { _ in .number(0) }, strict: true), .point(5, 5))
        // A beat comes before the thing's place.
        let beat = try Bingo.Kept(text: "= place", scope: Bingo.Scope(beats: ["place": 3]), path: "p")
        XCTAssertEqual(try beat.evaluate(t: 0, pose: nil, place: .point(5, 5), read: { _ in .number(0) }, strict: true), .number(3))
    }

    func testAStepNameStandsInForALet() throws {
        let s = try program("let velocity = 1\nlet twice = velocity * 2\nfn f(velocity) = velocity")
        let kept = try Bingo.Kept(text: "= velocity + twice * 100 + f(1000)", scope: s, path: "p")
        let v = try kept.evaluate(t: 0, pose: nil, read: { _ in .number(0) }, strict: true, names: ["velocity": .number(7)])
        // The step's own name stands in for the `let`, in the formula and in a `let` it reads; a parameter still
        // comes before it.
        XCTAssertEqual(v, .number(7 + 14 * 100 + 1000))
    }

    func testABeatShadowsAReservedName() throws {
        let s = Bingo.Scope(beats: ["frame_w": 3, "pi": 4], frame: (w: 100, h: 50))
        XCTAssertEqual(try number("= frame_w", s), 3)
        XCTAssertEqual(try number("= frame_h", s), 50)
        XCTAssertEqual(try number("= pi", s), 4)
        XCTAssertEqual(try number("= pi", Bingo.Scope()), Double.pi)
    }

    func testAnUnknownNameListsTheNamesInScope() throws {
        let s = try program("let x = 1\nfn f(a, b) = a + nope\nlet y = nope")
        XCTAssertTrue(refusal("= nope", s).hasPrefix("`nope` is not a name here (there are: light_amount, light_from, light_shine, light_sky, pi, x, y)"), refusal("= nope", s))
        // Inside a `fn`, its parameters are listed; inside a `let`, none are.
        XCTAssertTrue(refusal("= f(1, 2)", s).contains("`nope` is not a name here (there are: a, b, light_amount, light_from, light_shine, light_sky, pi, x, y)"), refusal("= f(1, 2)", s))
        XCTAssertTrue(refusal("= sum(k, 2, y)", s).contains("`nope` is not a name here (there are: light_amount, light_from, light_shine, light_sky, pi, x, y)"), refusal("= sum(k, 2, y)", s))
        // A `sum`'s index is listed inside its total.
        XCTAssertTrue(refusal("= sum(k, 2, nope)", s).hasPrefix("`nope` is not a name here (there are: k, light_amount, light_from, light_shine, light_sky, pi, x, y)"), refusal("= sum(k, 2, nope)", s))
    }
}
