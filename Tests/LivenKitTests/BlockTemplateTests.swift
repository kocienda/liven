import XCTest
@testable import LivenKit

/// A cast member's block that reads its use's params is parsed once for the member, as a template whose `$name`s
/// are holes filled in the parsed tree for each use; it gives exactly what filling the text and reading it gives, or
/// nothing, and the text is read as it always was.
final class BlockTemplateTests: XCTestCase {
    let block = """
    let out = $reach * 2 - $reach
    let way = '$way'
    let both = '$a/$b'
    let cash = '$$5 $way'
    fn turned(k) = if '$way' == 'up' then [0, -k * $reach] else [k, $reach]
    let still = 3 + 4
    let spot = turned(out)
    """

    let params: Set<String> = ["reach", "way", "a", "b"]

    func values(_ given: [String: Any]) -> [String: Filler.Value] {
        given.mapValues { Filler.Value.given($0) }
    }

    func template(_ block: String, params: Set<String>? = nil) -> Bingo.Template? {
        Bingo.Template(block: block, params: params ?? self.params, reserved: [], file: "cast member `t`", shared: Bingo.Program(), leaving: [])
    }

    /// The program filling the text and reading it gives: the per-use path the template stands in for.
    func filledText(_ block: String, _ values: [String: Filler.Value]) throws -> Bingo.Program {
        let lines = try Bingo.uncommented(block).components(separatedBy: "\n").map { line -> String in
            guard line.contains("$") else { return line }
            return CastMembers.written(try Filler.fill(line, values, formula: true, missing: { LivenError("missing \($0)") }, bare: { k, _ in LivenError("bare \(k)") }))
        }
        return try Bingo.Program(parsing: lines.joined(separator: "\n"))
    }

    func testATemplateGivesWhatTheFilledTextGives() throws {
        let template = try XCTUnwrap(template(block))
        for given: [String: Any] in [["reach": 10, "way": "up", "a": "x", "b": "y"],
                                     ["reach": -3, "way": "side", "a": "1", "b": "two"],
                                     ["reach": 2.5, "way": "up", "a": "#e8a33d", "b": ""],
                                     ["reach": 1e-05, "way": "down", "a": "a b", "b": "$"]] {
            let v = values(given)
            let fromTemplate = try XCTUnwrap(template.program(for: v), "\(given)")
            let fromText = try filledText(block, v)
            for name in ["out", "way", "both", "cash", "still", "spot"] {
                XCTAssertEqual(try Bingo.evaluate("= \(name)", in: Bingo.Scope(program: fromTemplate)),
                               try Bingo.evaluate("= \(name)", in: Bingo.Scope(program: fromText)), "\(name) for \(given)")
            }
            for k in [0, 1, -2.5] {
                XCTAssertEqual(try Bingo.evaluate("= turned(\(k))", in: Bingo.Scope(program: fromTemplate)),
                               try Bingo.evaluate("= turned(\(k))", in: Bingo.Scope(program: fromText)), "turned(\(k)) for \(given)")
            }
        }
    }

    func testHoleFreeBodiesAreShared() throws {
        let template = try XCTUnwrap(template(block))
        let one = try XCTUnwrap(template.program(for: values(["reach": 10, "way": "up", "a": "x", "b": "y"])))
        let two = try XCTUnwrap(template.program(for: values(["reach": 20, "way": "side", "a": "x", "b": "y"])))
        XCTAssertTrue(one.lets["still"]!.body === two.lets["still"]!.body, "a `let` with no hole is the template's own")
        XCTAssertTrue(one.lets["spot"]!.body === template.program.lets["spot"]!.body)
        XCTAssertFalse(one.lets["out"]!.body === two.lets["out"]!.body, "a `let` with a hole is each use's own")
        XCTAssertFalse(one.functions["turned"]!.body === two.functions["turned"]!.body)
    }

    func testATemplateIsRefusedWhereTheTextReadsOtherwise() throws {
        XCTAssertNil(template("let x = $rech", params: ["reach"]), "a bare run that is no param exactly")
        XCTAssertNil(template("let x = \"$way\""), "a `\"…\"` literal holding a hole")
        XCTAssertNil(template("let $reach = 1"), "a hole that names a `let`")
        XCTAssertNil(template("fn f($reach) = 1"), "a hole that names a parameter")
        XCTAssertNil(template("let x = $reach(2)"), "a hole that is called")
        XCTAssertNil(template("let x = sum($reach, 2, 1)"), "a hole that is a `sum`'s index")
        XCTAssertNil(template("let x = 2$reach"), "a hole that touches a number before it")
        XCTAssertNil(template("let spot = $reach +"), "a broken body")
        XCTAssertNil(template("let x = '$nothing'"), "a quoted run no param starts")
        let template = try XCTUnwrap(template(block))
        XCTAssertNil(template.program(for: values(["reach": "far", "way": "up", "a": "x", "b": "y"])), "a word at a bare hole")
        XCTAssertNil(template.program(for: values(["reach": 1, "way": "it's", "a": "x", "b": "y"])), "a word holding `'` at a quoted hole")
        XCTAssertNil(template.program(for: values(["reach": [1, 2], "way": "up", "a": "x", "b": "y"])), "a point at a bare hole")
    }

    func testManyUsesOfOneMemberDrawAsBefore() throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-template-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        let member = """
        bingo = \"\"\"
        let out = $reach * 2
        fn turned(k) = if '$way' == 'up' then [0, -k] else [k, 0]
        let spot = turned(out)
        \"\"\"

        [params]
        reach = 10
        way = "side"

        [[shape]]
        kind = "disc"
        color = "blue"
        size = 10
        at = "= spot"
        """
        try Data(member.utf8).write(to: scratch.appendingPathComponent("props/hand.toml"))
        let uses: [(String, [Double])] = [("", [20, 0]), ("with = { reach = 30, way = \"up\" }", [0, -60]), ("with = { reach = -4 }", [-8, 0]),
                                          ("with = { reach = 7, way = \"up\" }", [0, -14]), ("with = { reach = 30, way = \"up\" }", [0, -60])]
        let movie = "size = [400, 400]\nfps = 30\nend = 4\n" + uses.map { "\n[[shape]]\ncast-member = \"hand\"\nat = [0, 0]\n\($0.0)\n" }.joined()
        let at = scratch.appendingPathComponent("s.liven")
        try Data(movie.utf8).write(to: at)
        let s = try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
        let centers = s.layout(at: 1).items.filter { $0.kind == .shape("disc") }.compactMap { $0.outline.map { [$0.x, $0.y] } }
        XCTAssertEqual(centers, uses.map(\.1))
    }
}
