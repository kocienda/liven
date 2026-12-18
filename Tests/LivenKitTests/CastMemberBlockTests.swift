import XCTest
@testable import LivenKit

/// A cast member's `bingo` block reads the use's params: each `$name` is filled for the use as it is in the member's
/// shapes, so the block's `let`s and `fn`s are that use's own. A `fn` takes more than eight parameters, and a `#`
/// inside a quoted word is no comment.
final class CastMemberBlockTests: XCTestCase {
    var scratch: URL!
    let head = "size = [400, 400]\nfps = 30\nend = 4\n"

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-block-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// `text` written as `<name>.liven` in the scratch folder, beside `props/` holding `props`, and drawn.
    func scene(_ text: String, props: [String: String], name: String = "s") throws -> Scene {
        for (castMember, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(castMember).toml"))
        }
        let at = scratch.appendingPathComponent("\(name).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ body: () throws -> Any, line: UInt = #line) -> String {
        do {
            _ = try body()
            XCTFail("not refused", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    /// The centers of the drawn discs, in draw order.
    func centers(_ s: Scene) -> [[Double]] {
        s.layout(at: 1).items.filter { $0.kind == .shape("disc") }.compactMap { $0.outline.map { [$0.x, $0.y] } }
    }

    /// A hand in small: a reach and a word, read by the block and by no shape.
    let hand = """
    bingo = \"\"\"
    # `$reach` is how far the dot stands out; a `$name` in a comment is left alone, a param or not: $nothing
    let out = $reach * 2
    fn turned(k) = if '$way' == 'up' then [0, -k] else [k, 0]   # the word in quotes, as a formula reads it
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

    func testABlockReadsTheUsesParams() throws {
        let s = try scene(head + """
        [[shape]]
        cast-member = "hand"
        at = [0, 0]

        [[shape]]
        cast-member = "hand"
        at = [0, 0]
        with = { reach = 30, way = "up" }

        [[shape]]
        cast-member = "hand"
        at = [0, 0]
        with = { reach = 30, way = "up" }
        """, props: ["hand": hand])
        XCTAssertEqual(centers(s), [[20, 0], [0, -60], [0, -60]], "each use's `let`s and `fn`s are its own")
    }

    /// A use's work on an entry is shared with another use that gives the same values to the params the entry names
    /// (`CastMembers.MadeKey`). The shape here names none: it hangs on `reach` only through the block, so the block's
    /// params count for every entry, and two uses that differ in `reach` alone do not share.
    func testUsesThatDifferOnlyInAParamTheBlockReadsDoNotShare() throws {
        let s = try scene(head + """
        [[shape]]
        cast-member = "hand"
        at = [0, 0]
        with = { reach = 5 }

        [[shape]]
        cast-member = "hand"
        at = [0, 0]
        with = { reach = 40 }

        [[shape]]
        cast-member = "hand"
        at = [0, 0]
        with = { reach = 5 }
        """, props: ["hand": hand])
        XCTAssertEqual(centers(s), [[10, 0], [80, 0], [10, 0]])
    }

    func testABlockReadsAParamTheMovieWorkedOut() throws {
        // A number a formula in the `with` gave is a number in the block; a word it gave is read in quotes.
        let s = try scene(head + """
        bingo = "let far = 20 + 5"

        [[shape]]
        cast-member = "hand"
        at = [0, 0]
        with = { reach = "= far", way = "= if far > 20 then 'up' else 'side'" }
        """, props: ["hand": hand])
        XCTAssertEqual(centers(s), [[0, -50]])
    }

    func testABlockThatReadsNoParamIsReadAsBefore() throws {
        let plain = "bingo = \"let spot = [7, 8]   # costs $5\"\n\n[params]\nreach = 1\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = \"= spot\"\n"
        XCTAssertEqual(centers(try scene(head + "[[shape]]\ncast-member = \"plain\"\nat = [0, 0]\n", props: ["plain": plain])), [[7, 8]])
    }

    func testABlockRefusesWhatAFormulaRefuses() throws {
        let use = head + "[[shape]]\ncast-member = \"m\"\nat = [0, 0]\n"
        func member(_ block: String, params: String = "reach = 10\nway = \"side\"") -> String {
            "bingo = \"\"\"\n\(block)\n\"\"\"\n\n[params]\n\(params)\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = \"= [spot, 0]\"\n"
        }
        // A name that is no param, with the block's line.
        let missing = refusal { try self.scene(use, props: ["m": member("# the spot\nlet spot = $reach + $rech")]) }
        XCTAssertTrue(missing.contains("`cast member m: bingo, line 2` asks for `$rech`, which is not a param of the cast member `m` (it has: reach, way)"), missing)
        // A word a formula gave, written bare: the one rule of a word in a formula.
        let bare = refusal {
            try self.scene(self.head + "[[shape]]\ncast-member = \"m\"\nat = [0, 0]\nwith = { way = \"= 'up'\" }\n",
                           props: ["m": member("let spot = if $way == 'up' then 1 else 2")])
        }
        XCTAssertTrue(bare.contains("`cast member m: bingo, line 1` is `let spot = if $way == 'up' then 1 else 2`: `$way` is the word `up`"), bare)
        XCTAssertTrue(bare.contains("write it `'$way'`"), bare)
        // What the filled block does not read is refused as the block's own slip is, naming the member and the line.
        let broken = refusal { try self.scene(use, props: ["m": member("let spot = $reach +")]) }
        XCTAssertTrue(broken.contains("cast member `m`: `bingo`, line 1: `let spot = 10 +`"), broken)
        // A list param is read by its name, which the use's own block may not take either.
        let list = refusal {
            try self.scene(use, props: ["m": member("let rows = $reach\nlet spot = rows", params: "reach = 10\nrows = [\"a\", \"b\"]")])
        }
        XCTAssertTrue(list.contains("its param `rows` is a list, read by its name, and `rows` is a `let` the cast member reads"), list)
    }

    func testAMemberDrawnAloneReadsItsParamsInItsBlock() throws {
        try Data(hand.utf8).write(to: scratch.appendingPathComponent("props/hand.toml"))
        let url = scratch.appendingPathComponent("props/hand.toml")
        let rest = try loadDrawing(castMember: url)
        let given = try loadDrawing(castMember: url, with: ["reach": 40])
        let a = try XCTUnwrap(rest.actors.first { $0.kind == "disc" }), b = try XCTUnwrap(given.actors.first { $0.kind == "disc" })
        XCTAssertEqual(b.x - a.x, 60, accuracy: 1e-9, "the dot stands 2 × 30 further out")
    }

    func testAFunctionTakesMoreThanEightParameters() throws {
        let names = (1...12).map { "p\($0)" }
        let program = try Bingo.Program(parsing: "fn total(\(names.joined(separator: ", "))) = \(names.joined(separator: " + "))")
        XCTAssertEqual(program.functions["total"]?.params.count, 12)
        let s = try scene(head + "bingo = \"fn total(\(names.joined(separator: ", "))) = \(names.joined(separator: " + "))\"\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [\"= total(1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12)\", 0]\n", props: [:])
        XCTAssertEqual(centers(s), [[78, 0]])
        // There is no cap: a `fn` of 40 parameters is read and called.
        let wide = (1...40).map { "q\($0)" }
        let forty = try Bingo.Program(parsing: "fn wide(\(wide.joined(separator: ", "))) = \(wide.joined(separator: " + "))")
        XCTAssertEqual(forty.functions["wide"]?.params.count, 40)
        let args = (1...40).map(String.init).joined(separator: ", ")
        let s40 = try scene(head + "bingo = \"fn wide(\(wide.joined(separator: ", "))) = \(wide.joined(separator: " + "))\"\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = [\"= wide(\(args))\", 0]\n", props: [:])
        XCTAssertEqual(centers(s40), [[820, 0]])
    }

    func testAHashInAQuotedWordIsNoComment() throws {
        XCTAssertNil(Bingo.commentStart("let warm = '#e8a33d'"))
        XCTAssertEqual(Bingo.uncommented("let warm = '#e8a33d'  # the gold\n# all comment\nlet k = \"#fff\" # white"),
                       "let warm = '#e8a33d'  \n\nlet k = \"#fff\" ")
        let program = try Bingo.Program(parsing: "let warm = '#e8a33d'  # the gold\nfn tone(k) = mix('#000000', '#ffffff', k) # a gray")
        XCTAssertEqual(Set(program.names), ["warm", "tone"])
        // A color written in a block paints as the same color written on the shape.
        let s = try scene(head + """
        bingo = \"\"\"
        let warm = '#e8a33d'   # the gold
        \"\"\"

        [[shape]]
        kind = "disc"
        color = "= warm"
        size = 10
        at = [0, 0]

        [[shape]]
        kind = "disc"
        color = "#e8a33d"
        size = 10
        at = [0, 0]
        """, props: [:])
        let tints = s.actors.compactMap { ($0.shape as? Tintable)?.written.color }
        XCTAssertEqual(tints.count, 2)
        guard case .color(let a) = tints[0], case .color(let b) = tints[1] else { return XCTFail("a flat color each") }
        XCTAssertEqual(a.components, b.components)
        XCTAssertEqual(a.components?.count, 4)
        // A rename of a quoted name in a block leaves a comment after a quoted `#` alone, and reads the line.
        XCTAssertEqual(Bingo.renamingQuoted(in: "let p = at('dot') + count('#x')  # at('dot')", block: true) { $0 == "dot" ? "spot" : nil },
                       "let p = at('spot') + count('#x')  # at('dot')")
    }
}
