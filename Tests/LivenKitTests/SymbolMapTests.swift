import XCTest
@testable import LivenKit

/// The table by symbol number the evaluator finds names in answers as a `Dictionary` keyed by `Symbol` does, through
/// growth, overwrites and removals that leave runs of slots to be placed again.
final class SymbolMapTests: XCTestCase {
    func testItAnswersAsADictionaryDoes() {
        var map = Bingo.SymbolMap<Int>()
        var dict: [Bingo.Symbol: Int] = [:]
        let symbols = (0 ..< 600).map { Bingo.Symbol("symbol-map-test-\($0)") }
        var seed: UInt64 = 0x2545_F491_4F6C_DD1D
        func next() -> Int {
            seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17
            return Int(seed % UInt64(symbols.count))
        }
        for step in 0 ..< 20_000 {
            let s = symbols[next()]
            if step % 3 == 0 {
                map[s] = nil
                dict[s] = nil
            } else {
                map[s] = step
                dict[s] = step
            }
            if step % 97 == 0 {
                for t in symbols { XCTAssertEqual(map[t], dict[t], t.text) }
            }
            XCTAssertEqual(map.count, dict.count)
        }
        for t in symbols { XCTAssertEqual(map[t], dict[t], t.text) }
        XCTAssertEqual(Bingo.SymbolMap(dict).count, dict.count)
        XCTAssertNil(Bingo.SymbolMap<Int>()[symbols[0]])
    }

    /// Two maps that share their slots part at the first write to either, as a dictionary's copies do.
    func testACopyIsItsOwn() {
        let a = Bingo.Symbol("symbol-map-copy-a"), b = Bingo.Symbol("symbol-map-copy-b")
        var first = Bingo.SymbolMap<Int>()
        first[a] = 1
        var second = first
        second[a] = 2
        second[b] = 3
        XCTAssertEqual(first[a], 1)
        XCTAssertNil(first[b])
        XCTAssertEqual(first.count, 1)
        XCTAssertEqual(second[a], 2)
        XCTAssertEqual(second[b], 3)
        var third = second
        third[a] = nil
        XCTAssertEqual(second[a], 2)
        XCTAssertNil(third[a])
        XCTAssertEqual(third[b], 3)
    }
}
