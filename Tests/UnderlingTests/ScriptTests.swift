import Underling
import XCTest

/// A script is read as spoken prose: what is plainly not spoken is left out and counted, and emphasis marks are
/// dropped from a word's ends.
final class ScriptTests: XCTestCase {
    func testEachKindNotSpokenIsLeftOutAndCounted() {
        let script = """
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
        """
        let spoken = Narration.spoken(script: script)
        XCTAssertEqual(spoken.words, ["Tug", "draws", "charts.", "It", "comes", "back", "as", "a", "picture."])
        // Two headings, three and three table rows, two rules, two fences of three lines each, a comment of two lines.
        XCTAssertEqual(spoken.linesLeftOut, 2 + 3 + 3 + 2 + 3 + 3 + 2)
    }

    func testEmphasisMarksAreDroppedFromAWordsEnds() {
        XCTAssertEqual(Narration.words(ofScript: "Tug draws *right* in the **transcript**, _so_ fast__. snake_case “*so*”"),
                       ["Tug", "draws", "right", "in", "the", "transcript,", "so", "fast.", "snake_case", "“so”"])
        XCTAssertEqual(Narration.words(ofScript: "It is * fine"), ["It", "is", "fine"])
    }

    func testProseKeepsWhatItWasAndALoneDashJoinsTheWordBefore() {
        let spoken = Narration.spoken(script: "It draws — then\nit  stops. #1 hit | maybe")
        XCTAssertEqual(spoken.words, ["It", "draws—", "then", "it", "stops.", "#1", "hit|", "maybe"])
        XCTAssertEqual(spoken.linesLeftOut, 0)
    }

    func testCommentsAreReadWithTheLineEachStartsOn() {
        let script = """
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
        """
        XCTAssertEqual(Narration.comments(script: script), [
            .init(text: " in a heading ", line: 1),
            .init(text: " cast: crow ", line: 2),
            .init(text: " second ", line: 2),
            .init(text: " cast: red-bicycle = a child's bike,\n\nwith a basket ", line: 3),
            .init(text: " ``` a fence mark inside a comment\nopens no fence ", line: 12),
            .init(text: " left open\nto the end", line: 14),
        ])
    }

    func testTheCommentsAndTheSpokenWordsAgree() {
        // The words around each comment are spoken and nothing inside one is; a blank line inside a comment is a blank
        // line, not one left out.
        let script = "One <!-- a -->two\n<!-- b\n\nc -->\nthree"
        XCTAssertEqual(Narration.spoken(script: script).words, ["One", "two", "three"])
        XCTAssertEqual(Narration.spoken(script: script).linesLeftOut, 2)
        XCTAssertEqual(Narration.comments(script: script).map(\.text), [" a ", " b\n\nc "])
        XCTAssertTrue(Narration.comments(script: "No comment here.\n```\n<!-- x -->\n```").isEmpty)
    }

    /// A heading's level, title and section: its line through the line before the next heading of its level or a
    /// higher one, or the end; a heading inside fenced code or a comment is none.
    func testHeadingsAndTheirSections() {
        let script = """
        # Lede ##
        Every video starts.
        ## The numbers
        Three of them.
        ### Detail
        ```
        # not a heading
        ```
        <!-- # nor this -->
        # Close
        Wrap it up.
        """
        let headings = Narration.headings(script: script)
        XCTAssertEqual(headings, [
            Narration.ScriptHeading(level: 1, title: "Lede", line: 1, section: 1...9),
            Narration.ScriptHeading(level: 2, title: "The numbers", line: 3, section: 3...9),
            Narration.ScriptHeading(level: 3, title: "Detail", line: 5, section: 5...9),
            Narration.ScriptHeading(level: 1, title: "Close", line: 10, section: 10...11),
        ])
        XCTAssertEqual(Narration.headings(script: "#\n## C# rocks").map(\.title), ["", "C# rocks"])
    }
}
