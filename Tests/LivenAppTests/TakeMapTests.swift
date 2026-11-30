import LivenAppCore
import LivenKit
import XCTest

/// The take's time and the video's: one for a scene with no breakdown, and apart by every `length` shot's time in one.
final class TakeMapTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func testAScenesWithNoBreakdownHasOneTime() throws {
        let map = TakeMap(nil)
        XCTAssertTrue(map.isIdentity)
        for t in [0, 0.4, 12.5, 400] {
            XCTAssertEqual(map.video(take: t), t)
            XCTAssertEqual(map.take(video: t), t)
        }
        XCTAssertNil(map.nextGap(afterTake: 0))
        XCTAssertTrue(TakeMap(try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml")).breakdown).isIdentity)
    }

    func testTheExamplesTitleAndEndCardAreItsGaps() throws {
        let breakdown = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven")).breakdown)
        let map = TakeMap(breakdown)
        XCTAssertFalse(map.isIdentity)
        XCTAssertEqual(map.gaps, breakdown.gaps)
        let close = breakdown.shots[5]
        let wordsEnd = close.start - 2.5
        // Every word is later by the title's two and a half seconds, and the two times undo one another.
        for take in [0, 0.4, 11.4, 30, wordsEnd - 0.01] {
            XCTAssertEqual(map.video(take: take), take + 2.5, accuracy: 1e-9)
            XCTAssertEqual(map.video(take: take), breakdown.videoTime(take: take), accuracy: 1e-9)
            XCTAssertEqual(try XCTUnwrap(map.take(video: take + 2.5)), take, accuracy: 1e-9)
        }
        // Inside the title and inside the end card the take has no time; a gap's end is the take's again.
        XCTAssertNil(map.take(video: 0))
        XCTAssertNil(map.take(video: 2.49))
        XCTAssertEqual(try XCTUnwrap(map.take(video: 2.5)), 0, accuracy: 1e-9)
        XCTAssertNil(map.take(video: close.start))
        XCTAssertNil(map.take(video: close.start + 2.9))
        // The end card runs to the video's end, so the take has no time at that end or past it, where the scene's
        // last frame may fall.
        XCTAssertNil(map.take(video: close.end))
        XCTAssertNil(map.take(video: close.end + 0.05))
        // A word that ends where the end card begins ends before it; one that starts there would start after it.
        XCTAssertEqual(map.video(takeEnd: wordsEnd), close.start, accuracy: 1e-9)
        XCTAssertEqual(map.video(take: wordsEnd), close.end, accuracy: 1e-9)
        XCTAssertEqual(map.video(takeEnd: 10), map.video(take: 10))
        // The next gap past a time of the take: the end card's, at the words' end, and none past it.
        XCTAssertEqual(try XCTUnwrap(map.nextGap(afterTake: 0)), wordsEnd, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(map.nextGap(afterTake: 20)), wordsEnd, accuracy: 1e-9)
        XCTAssertNil(map.nextGap(afterTake: wordsEnd))
    }
}
