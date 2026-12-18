import XCTest
@testable import LivenKit

/// A `sum` or a `list` met on the tree walk is handed to the flat program, in its bare form where it has one, and
/// gives exactly what the walk gives: the same value, the same refusal in the same words, and the walk's own answer
/// wherever the body cannot be flat.
final class BingoTreeLoopsTests: XCTestCase {
    private let program = """
        let w = 2.5
        let pt = [3, 4]
        fn scaled(c) = sum(k, 100, k * c + w)
        fn twice(c, d) = list(k, 80, [k * c, d])
        fn nested(c) = sum(a, 70, sum(b, a + 64, a * b * c))
        """

    /// What `text` gives in `scope`, a value or a refusal's words, handed off and on the walk alone.
    private func both(_ text: String, _ scope: Bingo.Scope) -> (handed: String, walked: String) {
        func given(_ body: () throws -> Bingo.Value) -> String {
            do { return "\(try body())" } catch { return "refused: \(error)" }
        }
        let handed = given { try Bingo.evaluate(text, in: scope) }
        let walked = given { try BingoCompiling.withheld { try Bingo.evaluate(text, in: scope) } }
        return (handed, walked)
    }

    func testALoopOnTheWalkGivesWhatTheWalkGives() throws {
        let scope = Bingo.Scope(program: try Bingo.Program(parsing: program))
        for text in [
            "= sum(k, 1000, sin(k) * k)",
            "= sum(k, 200, [k, 2 * k])",
            "= sum(k, 200, [k, -k, k / 3])",
            "= sum(k, 64, k * w)",
            "= sum(k, 300, pt * k)",
            "= list(k, 300, k * k)",
            "= list(k, 300, k * k)[299]",
            "= list(k, 100, [k, w])",
            "= sum(a, 100, sum(b, a + 64, a * b))",
            "= sum(k, 500, if k > 250 then 1 else -1)",
            "= scaled(3)",
            "= twice(2, 7)",
            "= nested(0.5)",
            "= sum(k, 0, k)",
            "= sum(k, 63, k)",
            "= list(k, 2, k)",
        ] {
            let (handed, walked) = both(text, scope)
            XCTAssertEqual(handed, walked, "`\(text)` handed off and walked")
            XCTAssertFalse(handed.hasPrefix("refused"), "`\(text)`: \(handed)")
        }
    }

    func testALoopTheFlatProgramCannotFinishIsRefusedInTheWalksWords() throws {
        let scope = Bingo.Scope(program: try Bingo.Program(parsing: program))
        for text in [
            "= sum(k, 100, if k > 50 then \"a\" else \"b\")",
            "= sum(k, 100, if k > 50 then [k, k] else k)",
            "= sum(k, 100, 1 / (k - 70))",
            "= sum(k, 100, t)",
            "= list(k, 100, unknown_name)",
        ] {
            let (handed, walked) = both(text, scope)
            XCTAssertEqual(handed, walked, "`\(text)` handed off and walked")
            XCTAssertTrue(handed.hasPrefix("refused"), "`\(text)` gave \(handed)")
        }
    }

    /// The hand-off is taken: a million turns cost a fraction of what the walk spends on them.
    func testALongLoopIsWorkedOutFlat() throws {
        let scope = Bingo.Scope()
        let text = "= sum(k, 1000000, sin(k) * 2 + k)"
        let handed = try cpuSeconds { try Bingo.evaluate(text, in: scope) }
        let walked = try cpuSeconds { try BingoCompiling.withheld { try Bingo.evaluate(text, in: scope) } }
        XCTAssertEqual("\(handed.value)", "\(walked.value)")
        XCTAssertLessThan(handed.seconds, walked.seconds / 3, "handed off \(handed.seconds) s, walked \(walked.seconds) s")
    }
}
