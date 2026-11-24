import Foundation
import LivenKit
import Underling
import XCTest

/// The engine and Underling each compare a narration's words by the same rule, written twice because the engine imports
/// nothing of Underling. This target imports both, so it holds the two equal: over every word of the fixtures' words
/// files and the scripts and narration the examples carry, and over a list of hard cases.
final class ComparisonRuleTests: XCTestCase {
    private static let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Words that test the edges of the rule: hyphens and dashes of every kind, apostrophes, slashes, quotes and
    /// emphasis, digits, accents, other scripts, and words with nothing to compare.
    static let hardCases = [
        "on-device", "on-device,", "well‐known", "non‑breaking", "1‒2", "transcript–every", "transcript—every",
        "A―B", "-ish", "ends-", "--", "—", "-", "a-b-c", "x-—-y", "don't", "it’s", "and/or", "1/2", "“Charts,”",
        "*right*", "_so_", "**bold**", "`code`", "(aside)", "[note]", "café", "Straße", "ÉCOLE", "naïve-ly",
        "日本語", "δ-function", "R2-D2", "3.14", "100%", "$5", "#1", "e.g.", "U.S.A.", "…", "", " ", "a b", "\u{2212}5",
        "〜wave〜", "word\u{00AD}break",
    ]

    /// Every word of the fixtures' words files, and every whitespace-split token of the examples' scripts.
    static func corpus() throws -> [String] {
        var words = hardCases
        let fixtures = package.appendingPathComponent("Tests/UnderlingTests/Fixtures")
        for name in ["example.words.json", "short-atoms.words.json"] {
            let narration = try JSONDecoder().decode(Narration.self, from: Data(contentsOf: fixtures.appendingPathComponent(name)))
            words += narration.words.map(\.text)
        }
        let examples = package.appendingPathComponent("Examples")
        let narration = try JSONDecoder().decode(Narration.self, from: Data(contentsOf: examples.appendingPathComponent("narration.words.json")))
        words += narration.words.map(\.text)
        let script = try String(contentsOf: examples.appendingPathComponent("narration.txt"), encoding: .utf8)
        words += script.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        return words
    }

    func testTheEngineAndUnderlingCompareEveryWordAlike() throws {
        let words = try Self.corpus()
        XCTAssertGreaterThan(words.count, Self.hardCases.count + 20, "the fixtures were read")
        for word in words {
            XCTAssertEqual(NarrationWords.comparable(word), Narration.comparable(word), "comparable(\(word.debugDescription))")
            XCTAssertEqual(NarrationWords.comparableParts(word), Narration.comparableParts(word), "comparableParts(\(word.debugDescription))")
        }
    }
}
