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
}
