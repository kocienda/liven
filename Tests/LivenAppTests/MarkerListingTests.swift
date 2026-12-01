import LivenAppCore
import LivenKit
import XCTest

/// The Markers section's rows: each marker the Score draws, in time order, with its time in the ruler's units and
/// the words it quotes where it is cued.
final class MarkerListingTests: XCTestCase {
    private let scene = """
    size = [1080, 1920]
    fps = 30

    [beats]
    out = 3.5
    count = 1.4
    files = { cue = "from two files", on = "files" }
    """

    func testOneRowAMarkerInTimeOrderWithTheWordsItQuotes() throws {
        let file = try SceneFile(text: scene)
        // As the Score is handed them, in no order; `files` landed on its word at 2.25 s.
        let beats = [SceneSchedule.Beat(name: "out", time: 3.5), SceneSchedule.Beat(name: "files", time: 2.25),
                     SceneSchedule.Beat(name: "count", time: 1.4)]
        XCTAssertEqual(MarkerListing.rows(beats: beats, file: file), [
            .init(name: "count", time: 1.4, quote: nil),
            .init(name: "files", time: 2.25, quote: "from two files"),
            .init(name: "out", time: 3.5, quote: nil),
        ])
    }

    func testTwoMarkersAtOneTimeKeepTheOrderGiven() {
        let beats = [SceneSchedule.Beat(name: "b", time: 1), SceneSchedule.Beat(name: "a", time: 1)]
        XCTAssertEqual(MarkerListing.rows(beats: beats, file: nil).map(\.name), ["b", "a"])
    }

    func testTheTimeIsWrittenInTheRulersUnits() {
        XCTAssertEqual(MarkerListing.time(1.4, units: .seconds, fps: 30), "1.40 s")
        XCTAssertEqual(MarkerListing.time(1.4, units: .frames, fps: 30), "frame 42")
        XCTAssertEqual(MarkerListing.time(61.5, units: .timecode, fps: 30), "00:01:01:15")
    }

    func testTheClosedHeaderSaysHowMany() {
        XCTAssertEqual(MarkerListing.detail(count: 0), "None")
        XCTAssertEqual(MarkerListing.detail(count: 1), "1 marker")
        XCTAssertEqual(MarkerListing.detail(count: 12), "12 markers")
    }
}
