import Foundation
import XCTest
@testable import Underling

/// The one word diff: the words two lists share, paired as the longest-common-subsequence table pairs them, at any
/// length.
final class WordPairsTests: XCTestCase {
    func pairs(_ a: String, _ b: String) -> [[Int]] {
        Narration.pairs(a.split(separator: " ").map(String.init), b.split(separator: " ").map(String.init)).map { [$0.old, $0.new] }
    }

    func testSmallCases() {
        XCTAssertEqual(pairs("", ""), [])
        XCTAssertEqual(pairs("a b c", ""), [])
        XCTAssertEqual(pairs("", "a b c"), [])
        XCTAssertEqual(pairs("a b c", "a b c"), [[0, 0], [1, 1], [2, 2]])
        // Compared under `comparable`: case and punctuation do not count.
        XCTAssertEqual(pairs("Hello, world.", "hello World"), [[0, 0], [1, 1]])
        // A word changed in the middle, one put in and one taken out.
        XCTAssertEqual(pairs("the quick fox jumps", "the slow fox jumps"), [[0, 0], [2, 2], [3, 3]])
        XCTAssertEqual(pairs("the fox jumps", "the red fox jumps"), [[0, 0], [1, 2], [2, 3]])
        XCTAssertEqual(pairs("the red fox jumps", "the fox jumps"), [[0, 0], [2, 1], [3, 2]])
        // Two changes at once are two.
        XCTAssertEqual(pairs("a b c d e", "a x c y e"), [[0, 0], [2, 2], [4, 4]])
        // Ties: the earliest word of the second list, then the earliest of the first.
        XCTAssertEqual(pairs("a a", "a"), [[0, 0]])
        XCTAssertEqual(pairs("b a", "a b"), [[1, 0]])
        XCTAssertEqual(pairs("x a y", "a x"), [[1, 0]])
    }

    /// The pairing the comparison made before it had no cutoff: the shared start and end, then the full table over
    /// the middle and the walk down it. Written here as the reference, and kept nowhere in the source.
    func table(_ a: [String], _ b: [String]) -> [[Int]] {
        let x = a.map(Narration.comparable), y = b.map(Narration.comparable)
        var prefix = 0
        while prefix < min(x.count, y.count), x[prefix] == y[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < min(x.count, y.count) - prefix, x[x.count - 1 - suffix] == y[y.count - 1 - suffix] { suffix += 1 }
        let n = x.count - prefix - suffix, m = y.count - prefix - suffix
        var pairs: [[Int]] = (0..<prefix).map { [$0, $0] }
        if n > 0, m > 0 {
            var length = [[Int32]](repeating: [Int32](repeating: 0, count: m + 1), count: n + 1)
            for i in stride(from: n - 1, through: 0, by: -1) {
                for j in stride(from: m - 1, through: 0, by: -1) {
                    length[i][j] = x[prefix + i] == y[prefix + j] ? length[i + 1][j + 1] + 1 : max(length[i + 1][j], length[i][j + 1])
                }
            }
            var i = 0, j = 0
            while i < n, j < m {
                if x[prefix + i] == y[prefix + j] {
                    pairs.append([prefix + i, prefix + j])
                    i += 1
                    j += 1
                } else if length[i + 1][j] >= length[i][j + 1] {
                    i += 1
                } else {
                    j += 1
                }
            }
        }
        pairs += (0..<suffix).map { [x.count - suffix + $0, y.count - suffix + $0] }
        return pairs
    }

    /// A seeded generator, so a failure is the same failure on every run.
    struct Seeded: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }

    func testTheSamePairsAsTheTable() {
        var random = Seeded(state: 20261130)
        let vocabulary = ["a", "b", "c", "d", "e", "the", "The,", "fox"]
        for round in 0..<3000 {
            // Small vocabularies make ties everywhere; some rounds are long enough to halve many times.
            let long = round % 50 == 0
            let n = Int.random(in: 0...(long ? 600 : 24), using: &random)
            let m = Int.random(in: 0...(long ? 600 : 24), using: &random)
            let words = Int.random(in: 1...vocabulary.count, using: &random)
            let a = (0..<n).map { _ in vocabulary[Int.random(in: 0..<words, using: &random)] }
            var b = (0..<m).map { _ in vocabulary[Int.random(in: 0..<words, using: &random)] }
            // Often an edit of the first list rather than a stranger to it.
            if round % 3 == 0, !a.isEmpty {
                b = a
                for _ in 0..<Int.random(in: 0...6, using: &random) {
                    let at = Int.random(in: 0...b.count, using: &random)
                    if Bool.random(using: &random), at < b.count { b.remove(at: at) }
                    else { b.insert(vocabulary[Int.random(in: 0..<words, using: &random)], at: at) }
                }
            }
            let got = Narration.pairs(a, b).map { [$0.old, $0.new] }
            XCTAssertEqual(got, table(a, b), "round \(round): \(a) against \(b)")
            if got != table(a, b) { return }
        }
    }

    /// Past the old limit of 4,000,000 pairs, a rewrite that keeps some sentences still pairs every kept one.
    func testALongRewriteIsPairedWordForWord() {
        var random = Seeded(state: 5000)
        func sentence(_ tag: String) -> [String] {
            (0..<10).map { _ in "w\(Int.random(in: 0..<400, using: &random))" } + [tag]
        }
        // 500 sentences of 11 words, each ending on a word of its own; those kept say words no other sentence says.
        let keeps = { (s: Int) in s == 0 || s == 499 || s % 7 == 0 }
        let old = (0..<500).map { s in keeps(s) ? (0..<10).map { "s\(s)w\($0)" } + ["old\(s)."] : sentence("old\(s).") }
        var new: [[String]] = [old[0]]
        var kept: [(old: Int, new: Int)] = [(0, 0)]
        for s in 1..<499 {
            if keeps(s) {
                kept.append((s, new.count))
                new.append(old[s])
            } else {
                new.append(sentence("new\(s)."))
            }
        }
        kept.append((499, new.count))
        new.append(old[499])
        let a = old.flatMap { $0 }, b = new.flatMap { $0 }
        XCTAssertGreaterThan((a.count - 22) * (b.count - 22), 4_000_000)
        let start = Date()
        let pairs = Narration.pairs(a, b)
        let took = Date().timeIntervalSince(start)
        XCTAssertLessThan(took, 30, "the diff took \(took) s")
        let paired = Dictionary(pairs.map { ($0.old, $0.new) }, uniquingKeysWith: { first, _ in first })
        for k in kept {
            for w in 0..<11 {
                XCTAssertEqual(paired[k.old * 11 + w], k.new * 11 + w, "sentence \(k.old), word \(w)")
            }
        }
    }
}
