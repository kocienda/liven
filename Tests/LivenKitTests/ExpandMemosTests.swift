import XCTest
@testable import LivenKit

/// The expansion's memos, striped so the workers do not wait on one lock, keep what one lock kept: the first value kept
/// under a key wins however many keep at once, and a key is equal to another exactly when its fields are.
final class ExpandMemosTests: XCTestCase {
    func testFirstKeptWins() {
        let memos = CastMembers.ExpandMemos()
        let key = CastMembers.MadeKey(entry: "member@1|shape||0", beats: "b", params: ["size=i3"])
        let given = (0 ..< 8).map { ["at": "\($0)"] as [String: Any] }
        var answers = [[String: Any]?](repeating: nil, count: 8)
        let lock = NSLock()
        let start = DispatchGroup(), done = DispatchGroup()
        start.enter()
        for n in 0 ..< 8 {
            done.enter()
            Thread.detachNewThread {
                start.wait()
                memos.keep(pose: given[n], for: key)
                let back = memos.pose(key)
                lock.lock(); answers[n] = back; lock.unlock()
                done.leave()
            }
        }
        start.leave()
        done.wait()
        let first = answers.compactMap { $0?["at"] as? String }
        XCTAssertEqual(first.count, 8)
        XCTAssertEqual(Set(first).count, 1, "every caller reads back the one value kept first")
        XCTAssertEqual(memos.pose(key)?["at"] as? String, first[0])

        // The string-keyed memos keep the first too.
        memos.keep(namedParams: ["size"], for: "member@1|shape||0")
        memos.keep(namedParams: ["tilt"], for: "member@1|shape||0")
        XCTAssertEqual(memos.namedParams("member@1|shape||0"), ["size"])
        XCTAssertNil(memos.namedParams("member@1|shape||1"))
    }

    func testKeyHashIsItsFields() {
        typealias Key = CastMembers.MadeKey
        let a = Key(entry: "e", beats: "b", params: ["p=i1", "q=s1:x"])
        let b = Key(entry: "e", beats: "b", params: ["p=i1", "q=s1:x"])
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.hashValue, b.hashValue)
        XCTAssertNotEqual(a, Key(entry: "f", beats: "b", params: ["p=i1", "q=s1:x"]))
        XCTAssertNotEqual(a, Key(entry: "e", beats: "c", params: ["p=i1", "q=s1:x"]))
        XCTAssertNotEqual(a, Key(entry: "e", beats: "b", params: ["p=i2", "q=s1:x"]))
        XCTAssertNotEqual(a, Key(entry: "e", beats: "b", params: ["p=i1"]))

        let s = CastMembers.HashedKey("text\nblock"), t = CastMembers.HashedKey("text\nblock")
        XCTAssertEqual(s, t)
        XCTAssertEqual(s.hashValue, t.hashValue)
        XCTAssertNotEqual(s, CastMembers.HashedKey("text\nblock "))
    }

    /// Symbols interned on many threads at once are one symbol a text, and two texts never share one.
    func testSymbolsInternedAtOnceAreOneEach() {
        let texts = (0 ..< 400).map { "memo_symbol_\($0)" }
        var seen = [[Bingo.Symbol]](repeating: [], count: 8)
        let lock = NSLock()
        DispatchQueue.concurrentPerform(iterations: 8) { n in
            let made = texts.shuffled().sorted().map { Bingo.Symbol($0) }
            lock.lock(); seen[n] = made; lock.unlock()
        }
        for n in 1 ..< 8 { XCTAssertEqual(seen[n], seen[0]) }
        XCTAssertEqual(Set(seen[0]).count, texts.count)
        XCTAssertEqual(seen[0].map(\.text), texts.sorted())
    }
}
