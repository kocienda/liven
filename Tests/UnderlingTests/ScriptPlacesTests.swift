import Foundation
@testable import Underling
import XCTest

/// A script's places come from the one scan its words do: each spoken word's range spells it, and what is left out is
/// exactly the headings, rules, table rows, fenced lines and comments.
final class ScriptPlacesTests: XCTestCase {
    private let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()

    /// The scripts the reader is held to: the examples, the long fixture, and the scripts of `ScriptTests`.
    private func fixtures() throws -> [String] {
        let examples = here.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Examples")
        return try [
            String(contentsOf: examples.appendingPathComponent("narration.txt"), encoding: .utf8),
            String(contentsOf: examples.appendingPathComponent("breakdown.txt"), encoding: .utf8),
            String(contentsOf: here.appendingPathComponent("Fixtures/long-script.md"), encoding: .utf8),
        ] + Self.scripts
    }

    static let scripts = [
        """
        # Charts in the transcript
        ## A second heading

        Tug draws charts.

        | Time | Line |
        |:-----|-----:|
        | 0.48 | Tug draws charts on-device |

        Time | Line
        ---- | ----
        0.9 | right here

        ---
        * * *
        ```swift
        let chart = Chart()
        ```
        ~~~
        fenced too
        ~~~
        <!-- a note
        across lines -->
        It comes back <!-- an aside --> as a picture.
        """,
        "Tug draws *right* in the **transcript**, _so_ fast__. snake_case “*so*”",
        "It is * fine",
        "It draws — then\nit  stops. #1 hit | maybe",
        """
        # Heading <!-- in a heading -->
        The crow lands. <!-- cast: crow --> It looks <!-- second -->round.
        <!-- cast: red-bicycle = a child's bike,

        with a basket -->
        ```
        <!-- in a fence, not a comment -->
        ```
        ~~~
        <!-- nor here -->
        ~~~
        <!-- ``` a fence mark inside a comment
        opens no fence -->
        Done. <!-- left open
        to the end
        """,
        "One <!-- a -->two\n<!-- b\n\nc -->\nthree",
        "No comment here.\n```\n<!-- x -->\n```",
        "Emoji 👋🏽 wave, and é accents\u{2028}after a line separator",
    ]

    func testSpokenEqualsPlacesOverEveryFixture() throws {
        for script in try fixtures() {
            let legacy = Self.legacySpoken(script)
            let places = Narration.scriptPlaces(script: script)
            XCTAssertEqual(places.words.map(\.text), legacy.words, script)
            XCTAssertEqual(places.linesLeftOut, legacy.linesLeftOut, script)
            XCTAssertEqual(Narration.spoken(script: script), legacy, script)
        }
    }

    func testWordRangesSpellTheWord() throws {
        for script in try fixtures() {
            let string = script as NSString
            for word in Narration.scriptPlaces(script: script).words {
                let comments = Narration.scriptPlaces(script: script).comments
                var read = string.substring(with: word.range)
                // A comment inside the word is taken out first, as the scan takes it out.
                for comment in comments.reversed() where NSIntersectionRange(comment, word.range).length == comment.length {
                    read = (read as NSString).replacingCharacters(
                        in: NSRange(location: comment.location - word.range.location, length: comment.length), with: "")
                }
                let spelled = Narration.withoutEmphasis(String(read.filter { !$0.isWhitespace }))
                XCTAssertEqual(spelled, word.text, script)
            }
        }
    }

    func testLeftOutCoversHeadingsCommentsFencesTables() {
        let script = """
        # Title
        Said <!-- aside --> aloud.
        <!-- two
        lines -->
        ```
        code
        ```
        | a | b |
        |---|---|
        End.
        """
        let string = script as NSString
        let places = Narration.scriptPlaces(script: script)
        XCTAssertEqual(places.leftOut.map { string.substring(with: $0) }, [
            "# Title",
            "<!-- aside -->",
            "<!-- two\nlines -->",
            "```", "code", "```",
            "| a | b |", "|---|---|",
        ])
        XCTAssertEqual(places.comments.map { string.substring(with: $0) }, ["<!-- aside -->", "<!-- two\nlines -->"])
        XCTAssertEqual(places.words.map(\.text), ["Said", "aloud.", "End."])
        XCTAssertEqual(places.words.map { string.substring(with: $0.range) }, ["Said", "aloud.", "End."])
        XCTAssertEqual(places.linesLeftOut, 1 + 2 + 3 + 2)
        // A comment inside a word joins its two halves, and the word's range holds the comment.
        let joined = Narration.scriptPlaces(script: "a<!--x-->b c")
        XCTAssertEqual(joined.words.map(\.text), ["ab", "c"])
        XCTAssertEqual(joined.words[0].range, NSRange(location: 0, length: 10))
        XCTAssertEqual(joined.comments, [NSRange(location: 1, length: 8)])
        // A dash alone joins the word before, its range reaching over the space between.
        let dash = Narration.scriptPlaces(script: "draws — then")
        XCTAssertEqual(dash.words.map(\.text), ["draws—", "then"])
        XCTAssertEqual(dash.words[0].range, NSRange(location: 0, length: 7))
        // A comment left open runs to the end.
        let open = Narration.scriptPlaces(script: "Done. <!-- left\nopen")
        XCTAssertEqual(open.comments, [NSRange(location: 6, length: 14)])
    }

    func testCRLF() {
        let script = "# Head\r\nOne *two*\r\n<!-- cast: crow -->\r\nthree"
        let string = script as NSString
        let places = Narration.scriptPlaces(script: script)
        XCTAssertEqual(places.lineStarts, [0, 8, 19, 40])
        XCTAssertEqual(places.words.map(\.text), ["One", "two", "three"])
        XCTAssertEqual(places.words.map { string.substring(with: $0.range) }, ["One", "*two*", "three"])
        XCTAssertEqual(places.leftOut.map { string.substring(with: $0) }, ["# Head", "<!-- cast: crow -->"])
        XCTAssertEqual(Narration.comments(script: script), [.init(text: " cast: crow ", line: 3)])
        XCTAssertEqual(Narration.lineStarts(of: "a\r\nb\nc\rd"), [0, 3, 5, 7])
    }

    // MARK: The reader as it was before it gave places

    /// `spoken(script:)` as it read before, on lines split by `components(separatedBy: .newlines)`, kept here so the
    /// places are compared with the words the reader always gave.
    static func legacySpoken(_ script: String) -> Narration.SpokenScript {
        let lines = script.components(separatedBy: .newlines)
        var kept: [String] = []
        var leftOut = 0
        let table = Narration.tableRows(lines)
        for (i, scanned) in legacyScan(lines).enumerated() {
            guard let (text, hadComment) = scanned else {
                continue
            }
            let rest = text.trimmingCharacters(in: .whitespaces)
            if rest.isEmpty {
                if hadComment { leftOut += 1 }
                continue
            }
            if Narration.isHeading(rest) || Narration.isRule(rest) || table.contains(i) {
                leftOut += 1
                continue
            }
            kept.append(text)
        }
        leftOut += legacyFencedLines(lines)
        var words: [String] = []
        for token in kept.joined(separator: "\n").split(whereSeparator: { $0.isWhitespace }).map({ Narration.withoutEmphasis(String($0)) }) {
            guard !token.isEmpty else { continue }
            if Narration.comparable(token).isEmpty {
                if let last = words.indices.last { words[last] += token }
            } else {
                words.append(token)
            }
        }
        return Narration.SpokenScript(words: words, linesLeftOut: leftOut)
    }

    /// The old scan: nil for a fenced line, else the line without its comments and whether it had any.
    private static func legacyScan(_ lines: [String]) -> [(String, Bool)?] {
        var scanned: [(String, Bool)?] = []
        var open = false
        var inFence: String?
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let fence = inFence {
                if trimmed.hasPrefix(fence) { inFence = nil }
                scanned.append(nil)
                continue
            }
            if !open, let fence = ["```", "~~~"].first(where: { trimmed.hasPrefix($0) }) {
                inFence = fence
                scanned.append(nil)
                continue
            }
            var out = ""
            var rest = Substring(line)
            var had = false
            var continuing = open
            while !rest.isEmpty || continuing {
                if open {
                    if !rest.isEmpty { had = true }
                    continuing = false
                    guard let close = rest.range(of: "-->") else { rest = ""; break }
                    open = false
                    rest = rest[close.upperBound...]
                } else {
                    guard let start = rest.range(of: "<!--") else { out += rest; break }
                    out += rest[..<start.lowerBound]
                    rest = rest[start.upperBound...]
                    open = true
                    had = true
                }
            }
            scanned.append((out, had))
        }
        return scanned
    }

    /// The old count of fenced lines that were not blank, fence lines included.
    private static func legacyFencedLines(_ lines: [String]) -> Int {
        var count = 0
        var open = false
        var inFence: String?
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let fence = inFence {
                if trimmed.hasPrefix(fence) { inFence = nil }
                if !trimmed.isEmpty { count += 1 }
                continue
            }
            if !open, let fence = ["```", "~~~"].first(where: { trimmed.hasPrefix($0) }) {
                inFence = fence
                count += 1
                continue
            }
            // Track a comment across lines so a fence mark inside one opens nothing.
            var rest = Substring(line)
            while !rest.isEmpty {
                if open {
                    guard let close = rest.range(of: "-->") else { break }
                    open = false
                    rest = rest[close.upperBound...]
                } else {
                    guard let start = rest.range(of: "<!--") else { break }
                    open = true
                    rest = rest[start.upperBound...]
                }
            }
        }
        return count
    }
}
