import XCTest
@testable import LivenKit

/// A word `if` works out only the branch it takes, and holds its branches to one kind by how the other is written.
final class WordIfTests: XCTestCase {
    func testANestedWordIfIsWorkedOutInTime() throws {
        var lines = ["let w0 = 'x'"]
        for k in 1...30 { lines.append("let w\(k) = if 1 then w\(k - 1) else w\(k - 1)") }
        let program = try Bingo.Program(parsing: lines.joined(separator: "\n"))
        let start = Date()
        let value = try Bingo.evaluate("= w30", in: Bingo.Scope(program: program))
        XCTAssertEqual(value, .word("x"))
        XCTAssertLessThan(Date().timeIntervalSince(start), 5, "each level reads the one below in both branches; only the one taken is worked out")
    }

    func testTheUntakenBranchIsNeverWorkedOut() throws {
        let team = try DataList(array: [["name": "a", "score": 1], ["name": "b", "score": 2]], path: "team")
        let scope = Bingo.Scope(lists: ["team": team])
        XCTAssertEqual(try Bingo.evaluate("= if 1 then 'a' else item(team, 99)", in: scope), .word("a"))
    }

    func testBranchesOfTwoKindsAreRefused() throws {
        for formula in ["= if 1 then 'a' else 3", "= if 1 then 'a' else [1, 2]", "= if 1 then 'a' else 2 * 3", "= if 0 then 3 else 'a'"] {
            XCTAssertThrowsError(try Bingo.evaluate(formula, in: Bingo.Scope()), formula) { error in
                XCTAssertTrue("\(error)".contains("branches of one kind"), "\(formula): \(error)")
            }
        }
        XCTAssertEqual(try Bingo.evaluate("= if 1 then 'a' else join('b', 'c')", in: Bingo.Scope()), .word("a"))
    }
}
