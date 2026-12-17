import XCTest
@testable import LivenKit

/// A file's `fn` run on bare numbers (`Bingo.Compiled.Bare`) gives exactly what the tree gives, to the bit, and is
/// refused in the tree's words where it fails: over numbers, points and points in depth, kept tables, sums, the
/// built-ins' numeric bodies and calls between bare forms, with a `fn` that holds a word left on the registers.
final class BingoBareTests: XCTestCase {
    static let block = """
    let tbl = list(k, 6, k * 1.5 - 2)
    let pts = list(k, 6, [k, k * k, 0 - k])
    let viaFn = list(k, 4, hyp(k, 2))
    fn sq(v) = v * v
    fn hyp(a, b) = sqrt(sq(a) + sq(b))
    fn pt(a) = [a, sq(a)]
    fn p3(a) = [a, 0 - a, sq(a)]
    fn arith(a) = len(p3(a) * 2 - p3(a) / 4 + 3 * p3(1)) + x(pt(a) + pt(2)) - y(pt(a) / 2)
    fn pick(a) = if a < 2 then tbl[floor(a)] else pts[floor(a)][1]
    fn comp(a) = p3(a)[floor(a)]
    fn nz(k) = 0 * (k - 1)
    fn total(c) = sum(k, c, nz(k))
    fn ptsum(c) = sum(k, c, pts[k])
    fn nat(a) = clamp(remap(a, 0, 4, 1, 9), 2, 8) + smooth(0, 4, a) + pow(a, 1.5) + mod(a, 3) + min(a, 2, 1.5) + max(a, 2) + gauss(a, 2) + angle(pt(a)) + dot(p3(a), unit(p3(a + 1))) + dist(pt(a), pt(1)) + z(cross(p3(a), p3(2))) + x(mix(pt(a), pt(3), 0.25)) + len(project(roty(p3(a), 30))) + x(polar(a, 40)) + ease('out-cubic', a / 5) + pulse(a, 1, 2) + superellipse(a * 20, 3, 2, 2.5) + sign(a) + fract(a) + ceil(a) + round(a) + abs(0 - a) + exp(a / 9) + turn(a * 400) + frame_w / pi
    fn root(a) = sqrt(a - 3)
    fn deep(a) = root(a) + 1
    fn poly(v) = v * 2
    fn each2(a) = poly(a) + x(poly(pt(a)))
    fn word(a) = if a > 1 then 'big' else 'small'
    fn usesWord(a) = if word(a) == 'big' then sq(a) else 0 - sq(a)
    """

    func scope(flat: Bool) throws -> Bingo.Scope {
        var scope = Bingo.Scope(program: try Bingo.Program(parsing: Self.block), frame: (400, 200))
        scope.flat = flat
        return scope.keepingLets(flat: flat)
    }

    /// What `text` gives to the bit, or the words it is refused in, on the flat program and on the tree.
    func outcomes(_ text: String) throws -> (flat: String, tree: String) {
        func worked(_ scope: Bingo.Scope) -> String {
            do { return BingoCompiledTests.bits(try Bingo.evaluate(text, in: scope)) } catch { return "refused: \(error)" }
        }
        let flat = try BingoCompiling.forced { worked(try scope(flat: true)) }
        let tree = try BingoCompiling.withheld { worked(try scope(flat: false)) }
        return (flat, tree)
    }

    func testAFnOnBareNumbersGivesWhatTheTreeGives() throws {
        for text in ["= arith(1.25)", "= pick(1)", "= pick(4)", "= comp(1)", "= total(1)", "= total(3)", "= total(0)", "= ptsum(3)", "= ptsum(0)",
                     "= nat(2.5)", "= each2(1.5)", "= usesWord(2)", "= hyp(3, 4)", "= p3(2)", "= list(k, 5, arith(k))", "= sum(k, 6, pick(k))",
                     "= viaFn[3] + tbl[2]"] {
            let got = try outcomes(text)
            XCTAssertEqual(got.flat, got.tree, text)
            XCTAssertFalse(got.tree.hasPrefix("refused"), "\(text): \(got.tree)")
        }
    }

    func testAFnThatFailsOnBareNumbersIsRefusedInTheTreesWords() throws {
        for text in ["= deep(1)", "= pick(9)", "= pick(0.5 - 1)", "= comp(5)", "= hyp(1e200, 1e200)", "= total(2.5)", "= sq(2) / (sq(2) - 4)", "= nat(0 - 1)"] {
            let got = try outcomes(text)
            XCTAssertEqual(got.flat, got.tree, text)
            XCTAssertTrue(got.tree.hasPrefix("refused"), "\(text): \(got.tree)")
        }
    }

    func testTheKeptTablesAreTheSame() throws {
        let flat = try BingoCompiling.forced { try scope(flat: true) }, tree = try BingoCompiling.withheld { try scope(flat: false) }
        XCTAssertEqual(Set(tree.kept.keys.map(\.text)), ["tbl", "pts", "viaFn"])
        for (name, value) in tree.kept { XCTAssertEqual(flat.kept[name].map(BingoCompiledTests.bits), BingoCompiledTests.bits(value), name.text) }
    }

    func testWhichFnsHaveABareForm() throws {
        try BingoCompiling.forced {
            let scope = try self.scope(flat: true)
            for text in ["= arith(1.25)", "= each2(1.5)", "= usesWord(2)", "= ptsum(3)", "= nat(2.5)"] { _ = try Bingo.evaluate(text, in: scope) }
            let compiled = try XCTUnwrap(scope.keptToken).compiled(scope)
            // A form for each set of kinds a `fn` is called with, and `hyp`'s made while the tables were kept.
            for (name, kinds) in [("arith", [1]), ("p3", [1]), ("poly", [1]), ("poly", [2]), ("ptsum", [1]), ("nat", [1]), ("hyp", [1, 1]), ("sq", [1])] {
                XCTAssertTrue(compiled.hasBare(name, kinds), "\(name) \(kinds)")
            }
            // A `fn` that gives a word has none, nor one that calls it.
            XCTAssertFalse(compiled.hasBare("word", [1]))
            XCTAssertFalse(compiled.hasBare("usesWord", [1]))
        }
    }
}
