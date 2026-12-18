import XCTest
@testable import LivenKit

/// A list held packed reads as the same values a list of values holds: packed by kind, equal across forms, held as
/// values from the first item of another kind, and worked out the same on the tree and compiled.
final class BingoPackedListTests: XCTestCase {
    typealias V = Bingo.Value

    func testAListOfOneKindIsPacked() {
        guard case .numbers(let d) = Bingo.List([.number(1), .number(2)]).storage else { return XCTFail("numbers not packed") }
        XCTAssertEqual(d, [1, 2])
        guard case .points(let p) = Bingo.List([.point(1, 2), .point(3, 4)]).storage else { return XCTFail("points not packed") }
        XCTAssertEqual(p, [1, 2, 3, 4])
        guard case .points3(let q) = Bingo.List([.point3(1, 2, 3)]).storage else { return XCTFail("points in depth not packed") }
        XCTAssertEqual(q, [1, 2, 3])
        guard case .values = Bingo.List([.number(1), .word("a")]).storage else { return XCTFail("a mixed list was packed") }
    }

    func testAPackedListReadsItsValues() {
        let items: [V] = [.point(1, 2), .point(3, 4), .point(5, 6)]
        let list = Bingo.List(items)
        XCTAssertEqual(list.count, 3)
        XCTAssertEqual(Array(list), items)
        XCTAssertEqual(list[1], .point(3, 4))
        XCTAssertEqual(list.values, items)
    }

    func testListsOfTheSameItemsAreEqualHoweverHeld() {
        var built = Bingo.List()
        built.append(.number(1))
        built.append(.number(2))
        let mixed = Bingo.List([.number(1), .word("a")])
        var unpacked = mixed
        unpacked = Bingo.List(Array(unpacked.prefix(1)) + [.number(2)])
        XCTAssertEqual(built, Bingo.List([.number(1), .number(2)]))
        XCTAssertEqual(built, unpacked)
        XCTAssertNotEqual(built, Bingo.List([.number(1)]))
        XCTAssertEqual(V.list([.number(1), .number(2)]), V.list(built))
        XCTAssertEqual(Bingo.List(), Bingo.List([]))
    }

    func testAnItemOfAnotherKindHoldsTheListAsValues() {
        var list = Bingo.List()
        list.reserveCapacity(4)
        list.append(.number(1))
        list.append(.point(2, 3))
        list.append(.word("w"))
        guard case .values = list.storage else { return XCTFail("a mixed list is still packed") }
        XCTAssertEqual(Array(list), [.number(1), .point(2, 3), .word("w")])
    }

    func testAPackedListIsWorkedOutAsAListOfValuesWas() throws {
        let scope = Bingo.Scope()
        for formula in [
            "= list(k, 5, k * 2)",
            "= list(k, 4, [k, -k])[3]",
            "= list(k, 3, [k, k, k])",
            "= list(k, 2, [k, 'w'])",
            "= total(list(k, 100, k))",
            "= most(list(k, 7, sin(k)))",
            "= count(list(k, 9, [k, 1]))",
        ] {
            let tree = try Bingo.evaluate(formula, in: scope)
            XCTAssertNotNil(tree, formula)
        }
        XCTAssertEqual(try Bingo.evaluate("= list(k, 4, [k, -k])[3]", in: scope), .point(3, -3))
        XCTAssertEqual(try Bingo.evaluate("= total(list(k, 100, k))", in: scope), .number(4950))
        XCTAssertEqual(try Bingo.evaluate("= list(k, 2, [k, 'w'])", in: scope), .list([.list([.number(0), .word("w")]), .list([.number(1), .word("w")])]))
    }
}
