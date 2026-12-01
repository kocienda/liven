import XCTest
@testable import LivenAppCore

/// The markers' tags placed in lanes under the ruler's time, and shrunk past the last lane.
final class MarkerLanesTests: XCTestCase {
    private func tag(_ x: Double, _ width: Double = 40) -> MarkerLanes.Tag { MarkerLanes.Tag(x: x, width: width) }

    func testTagsThatCoverNothingStandInOneLane() {
        let p = MarkerLanes.place([tag(0), tag(50), tag(100)])
        XCTAssertEqual(p.places, [.lane(0), .lane(0), .lane(0)])
        XCTAssertEqual(p.lanes, 1)
        // No markers is still one lane, the band's height today.
        XCTAssertEqual(MarkerLanes.place([]).lanes, 1)
    }

    func testATagThatWouldCoverOneDropsALane() {
        // The second starts inside the first; the third clears the first by the gap and goes back up.
        let p = MarkerLanes.place([tag(0), tag(20), tag(42)])
        XCTAssertEqual(p.places, [.lane(0), .lane(1), .lane(0)])
        XCTAssertEqual(p.lanes, 2)
        // Short of the gap is still covering.
        XCTAssertEqual(MarkerLanes.place([tag(0), tag(41)]).places, [.lane(0), .lane(1)])
    }

    func testTheBandGrowsToThreeLanesAndNoMore() {
        let p = MarkerLanes.place([tag(0), tag(10), tag(20), tag(30), tag(40)])
        XCTAssertEqual(p.places, [.lane(0), .lane(1), .lane(2), .shrunk, .shrunk])
        XCTAssertEqual(p.lanes, 3)
    }

    func testAShrunkTagLeavesItsLanesFreeForTheNext() {
        // The fourth fits nowhere and shrinks; the fifth, past the first's end, takes the top lane again.
        let p = MarkerLanes.place([tag(0), tag(10), tag(20), tag(30), tag(45)])
        XCTAssertEqual(p.places, [.lane(0), .lane(1), .lane(2), .shrunk, .lane(0)])
    }

    func testTagsArePlacedInTimeOrderAndAnsweredInTheOrderGiven() {
        // Given out of time order, as the ruler lists beats, then stills, then gos: the earlier takes the top lane.
        let p = MarkerLanes.place([tag(20), tag(0)])
        XCTAssertEqual(p.places, [.lane(1), .lane(0)])
        // Two at one time: the first given stands on top.
        XCTAssertEqual(MarkerLanes.place([tag(10, 30), tag(10, 60)]).places, [.lane(0), .lane(1)])
    }

    func testTheSameTagsArePlacedTheSame() {
        let tags: [MarkerLanes.Tag] = (0..<40).map { (i: Int) -> MarkerLanes.Tag in
            let x = Double((i * 37) % 400)
            let width = Double(20 + (i * 13) % 50)
            return tag(x, width)
        }
        let first = MarkerLanes.place(tags)
        for _ in 0..<5 { XCTAssertEqual(MarkerLanes.place(tags), first) }
    }
}
