import XCTest
@testable import LivenKit

/// Bingo's list value, `[a, b, c]`, taken apart by place with `v[k]`: what a `fn` gives that gives several values,
/// and a `let` holding one worked out once a frame for each use.
final class BingoListTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-lists-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func value(_ text: String, _ scope: Bingo.Scope = Bingo.Scope()) throws -> Bingo.Value {
        try Bingo.evaluate(text, in: scope)
    }

    func failure(_ text: String, _ scope: Bingo.Scope = Bingo.Scope(), line: UInt = #line) -> String {
        do {
            let v = try value(text, scope)
            XCTFail("`\(text)` was not refused: \(v)", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    func legs() throws -> Bingo.Scope {
        try Bingo.Scope(program: Bingo.Program(parsing: "fn leg(a) = [a, a * 2, a * 3]\nfn named(a) = [a, 'knee', [a, a]]"))
    }

    func testAListIsTakenApartByPlace() throws {
        let s = try legs()
        XCTAssertEqual(try value("= leg(2)[1]", s), .number(4))
        XCTAssertEqual(try value("= [[1, 2], [3, 4]][1][0]"), .number(3))
        XCTAssertEqual(try value("= [1, 2][1]"), .number(2))
        XCTAssertEqual(try value("= [1, 2, 3][2]"), .number(3))
        XCTAssertEqual(try value("= named(5)[2]", s), .point(5, 5))
        XCTAssertEqual(try value("= named(5)[1]", s), .word("knee"))
        // Tighter than anything else: the negation is of the part.
        XCTAssertEqual(try value("= -[4, 5][0] + 1"), .number(-3))
    }

    func testWhatIsAListAndWhatIsAPoint() throws {
        XCTAssertEqual(try value("= [[1, 2], [3, 4]]"), .list([.point(1, 2), .point(3, 4)]))
        XCTAssertEqual(try value("= [7]"), .list([.number(7)]))
        XCTAssertEqual(try value("= [1, 2, 3, 4]"), .list([.number(1), .number(2), .number(3), .number(4)]))
        XCTAssertEqual(try value("= [1, 2]"), .point(1, 2))
        XCTAssertEqual(try value("= [[1, 2], 'a']").kind, "a list")
        XCTAssertEqual(try value("= [[1, 2], 'a']").description, "[[1, 2], 'a']")
        XCTAssertEqual(try value("= join('legs ', [1, [2, 3]])"), .word("legs [1, [2, 3]]"))
    }

    func testABadPlaceAndArithmeticOnAListAreRefused() throws {
        XCTAssertTrue(failure("= [1, 2][2]").contains("a whole number from 0 to 1 to take a part of a point ([1, 2]), not 2"))
        XCTAssertTrue(failure("= [1, 2][0.5]").contains("a whole number from 0 to 1 to take a part of a point"))
        XCTAssertTrue(failure("= 3[0]").contains("a list, a point or a point in three dimensions to take a part of, not a number"))
        let s = try legs()
        // `leg(2)` is three numbers, a point in three dimensions, so it is refused as one beside a number.
        XCTAssertTrue(failure("= leg(2) + 1", s).contains("values that go together"))
        XCTAssertTrue(failure("= named(2) + 1", s).contains("a list is taken apart by place, as `v[0]`"))
        XCTAssertTrue(failure("= -named(2)", s).contains("a list is taken apart by place"))
        XCTAssertTrue(failure("= named(2) < 1", s).contains("a list is taken apart by place"))
    }

    func testAnIfChoosesAList() throws {
        XCTAssertEqual(try value("= if 2 > 1 then [1, 2, 'a'] else [0, 0, 'b']"), .list([.number(1), .number(2), .word("a")]))
        XCTAssertEqual(try value("= if 0 then [1, 2, 'a'] else [0, 0, 'b']"), .list([.number(0), .number(0), .word("b")]))
    }

    func testAListLandsAsTheTableWouldHoldIt() throws {
        let v = try value("= [[1, 2], [3, 4]]")
        let held = try XCTUnwrap(v.tomlValue as? [Any])
        XCTAssertEqual(held.compactMap { $0 as? [Double] }, [[1, 2], [3, 4]])
    }

    func testAListsStillKeyIsItsParts() {
        typealias Bits = Scene.StillKey.Bits
        XCTAssertEqual(Bits(.list([.point(1, 2), .word("a")])), Bits(.list([.point(1, 2), .word("a")])))
        XCTAssertNotEqual(Bits(.list([.point(1, 2), .word("a")])), Bits(.list([.point(1, 2), .word("b")])))
        XCTAssertNotEqual(Bits(.list([.number(1)])), Bits(.list([.list([.number(1)])])))
    }

    /// A cast member that poses three shapes from one `let` holding a list.
    static let legMember = """
    bingo = \"\"\"
    fn leg(a) = [[a * 10, 0], [a * 20, 5], [a * 30, 10]]
    let L = leg(t * $reach)
    \"\"\"

    [params]
    reach = 1

    """ + (0..<3).map { k in
        """

        [[shape]]
        kind = "disc"
        color = "blue"
        size = 10
        at = [0, 0]
        frame = { at = "= L[\(k)]" }

        """
    }.joined()

    func testALetHoldingAListIsWorkedOutOnceAFrameForEachUse() throws {
        try Data(Self.legMember.utf8).write(to: scratch.appendingPathComponent("props/leg.toml"))
        let url = scratch.appendingPathComponent("legs.liven")
        try Data("size = [400, 400]\nfps = 30\nend = 1\n\n[[shape]]\ncast-member = \"leg\"\nat = [100, 100]\n\n[[shape]]\ncast-member = \"leg\"\nat = [200, 200]\nwith = { reach = 2 }\n".utf8).write(to: url)
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let posed = s.actors.filter { !$0.frame.isEmpty }
        XCTAssertEqual(posed.count, 6)
        XCTAssertEqual(posed.first?.frame["at"]?.last?.scope.frameLets?.names, ["L"])
        let entries = try FrameLetMemo.during(true) { () throws -> Int in
            for k in 0..<30 {
                for a in posed { _ = try s.posed(a, Double(k) / 30, strict: false) }
            }
            return try XCTUnwrap(FrameLetMemo.current).values.count
        }
        XCTAssertEqual(entries, 30 * 2, "one `L` a frame for each use")
        // The parts land where the list put them: at t = 0.5 the second use's third shape is at [30, 10] from its place.
        let at = try XCTUnwrap(try s.posed(posed[5], 0.5, strict: false)?.0)
        XCTAssertEqual(at.x, 30, accuracy: 1e-9)
        XCTAssertEqual(at.y, 10, accuracy: 1e-9)
    }
}
