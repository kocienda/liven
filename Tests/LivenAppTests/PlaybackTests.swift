import LivenAppCore
import XCTest

/// Playback as numbers: the frame for a time, the clock's end with and without loop, stepping, the cache's bound and
/// the skip rule.
final class PlaybackTests: XCTestCase {
    /// `Examples/chirp.toml`'s clock: 30 fps, 208 frames.
    let chirp = Timeline(fps: 30, frames: 208)

    func testTheFrameForATimeIsTheLastWhoseTimeHasCome() {
        XCTAssertEqual(chirp.frame(at: 0), 0)
        XCTAssertEqual(chirp.frame(at: 1.0 / 30 - 0.001), 0)
        XCTAssertEqual(chirp.frame(at: 1.0 / 30), 1)
        XCTAssertEqual(chirp.frame(at: 0.1), 3)
        XCTAssertEqual(chirp.frame(at: 6.9), 207)
        XCTAssertEqual(chirp.frame(at: 60), 207)
        XCTAssertEqual(chirp.frame(at: -1), 0)
        for f in [0, 1, 29, 100, 207] { XCTAssertEqual(chirp.frame(at: chirp.time(of: f)), f) }
        XCTAssertEqual(Timeline(fps: 24, frames: 10).frame(at: 0.25), 6)
    }

    func testTheClockRunsFromWherePlayWasPressed() {
        let clock = PlayClock(timeline: chirp, start: 100, loop: false)
        XCTAssertEqual(clock.frame(elapsed: 0).frame, 100)
        XCTAssertEqual(clock.frame(elapsed: 1).frame, 130)
        XCTAssertEqual(clock.frame(elapsed: 0.5).frame, 115)
    }

    func testWithoutLoopTheClockStopsOnTheLastFrame() {
        let clock = PlayClock(timeline: chirp, start: 200, loop: false)
        XCTAssertEqual(clock.frame(elapsed: 7.0 / 30).frame, 207)
        XCTAssertFalse(clock.frame(elapsed: 7.0 / 30).ended)
        let past = clock.frame(elapsed: 8.0 / 30)
        XCTAssertEqual(past.frame, 207)
        XCTAssertTrue(past.ended)
    }

    func testWithLoopTheFrameAfterTheLastIsTheFirst() {
        let clock = PlayClock(timeline: chirp, start: 200, loop: true)
        XCTAssertEqual(clock.frame(elapsed: 8.0 / 30).frame, 0)
        XCTAssertFalse(clock.frame(elapsed: 8.0 / 30).ended)
        XCTAssertEqual(clock.frame(elapsed: 18.0 / 30).frame, 10)
        XCTAssertEqual(clock.frame(elapsed: (8.0 + 208) / 30).frame, 0)
    }

    func testARangeStopsOnItsLastFrameAndWithLoopWrapsToItsFirst() {
        // A shot's frames, 60 through 89: a second from its first frame is its last but one, and it ends on its last.
        let once = PlayClock(timeline: chirp, start: 60, loop: false, range: 60...89)
        XCTAssertEqual(once.frame(elapsed: 28.0 / 30).frame, 88)
        XCTAssertFalse(once.frame(elapsed: 29.0 / 30).ended)
        let end = once.frame(elapsed: 30.0 / 30)
        XCTAssertEqual(end.frame, 89)
        XCTAssertTrue(end.ended)
        XCTAssertEqual(once.frame(elapsed: 5).frame, 89)
        // With loop the frame after its last is its first, round and round.
        let round = PlayClock(timeline: chirp, start: 80, loop: true, range: 60...89)
        XCTAssertEqual(round.frame(elapsed: 9.0 / 30).frame, 89)
        XCTAssertEqual(round.frame(elapsed: 10.0 / 30).frame, 60)
        XCTAssertFalse(round.frame(elapsed: 10.0 / 30).ended)
        XCTAssertEqual(round.frame(elapsed: 15.0 / 30).frame, 65)
        XCTAssertEqual(round.frame(elapsed: (10.0 + 30) / 30).frame, 60)
    }

    func testAStartOutsideARangeIsClampedIntoItAndNoRangeIsTheWholeScene() {
        XCTAssertEqual(PlayClock(timeline: chirp, start: 10, loop: false, range: 60...89).start, 60)
        XCTAssertEqual(PlayClock(timeline: chirp, start: 200, loop: false, range: 60...89).start, 89)
        XCTAssertEqual(PlayClock(timeline: chirp, start: 70, loop: false, range: 60...89).start, 70)
        // A range past the scene's end is held inside it.
        XCTAssertEqual(PlayClock(timeline: chirp, start: 0, loop: false, range: 200...400).span, 200...207)
        // No range: the answers are the whole scene's, as before.
        let whole = PlayClock(timeline: chirp, start: 200, loop: true)
        XCTAssertNil(whole.range)
        XCTAssertEqual(whole.span, 0...207)
        XCTAssertEqual(whole, PlayClock(timeline: chirp, start: 200, loop: true, range: nil))
        XCTAssertEqual(whole.frame(elapsed: 8.0 / 30).frame, 0)
        XCTAssertEqual(PlayClock(timeline: chirp, start: 200, loop: false).frame(elapsed: 1).frame, 207)
    }

    func testSteppingStopsAtBothEnds() {
        XCTAssertEqual(chirp.step(0, by: -1), 0)
        XCTAssertEqual(chirp.step(0, by: 1), 1)
        XCTAssertEqual(chirp.step(207, by: 1), 207)
        XCTAssertEqual(chirp.step(207, by: -1), 206)
        XCTAssertEqual(Timeline(fps: 30, frames: 1).step(0, by: 1), 0)
    }

    func testADrawFinishingLateIsShownAndTheNextDrawIsForNow() {
        var s = FrameScheduler()
        XCTAssertEqual(s.want(3), 3)
        // The clock moves on while frame 3 is drawn: nothing more starts, one draw in flight.
        XCTAssertNil(s.want(4))
        XCTAssertNil(s.want(5))
        XCTAssertNil(s.want(6))
        XCTAssertEqual(s.inFlight, 3)
        // 3 lands late: shown, and the next draw is the frame for now, not 4.
        XCTAssertTrue(s.finished(3))
        XCTAssertEqual(s.start(fill: nil), 6)
        XCTAssertTrue(s.finished(6))
        XCTAssertNil(s.wanted)
        XCTAssertNil(s.start(fill: nil))
    }

    func testAnExactFrameAskedForIsTheLastOneDrawn() {
        // Scrubbing: the frame asked for last is drawn, whatever was in flight.
        var s = FrameScheduler()
        XCTAssertEqual(s.want(10), 10)
        XCTAssertNil(s.want(40))
        XCTAssertNil(s.want(25))
        XCTAssertTrue(s.finished(10))
        XCTAssertEqual(s.start(fill: 90), 25)
        XCTAssertTrue(s.finished(25))
        XCTAssertNil(s.wanted)
    }

    func testADrawIsNotShownOverAFrameTheScreenAlreadyHad() {
        var s = FrameScheduler()
        XCTAssertEqual(s.want(3), 3)
        s.satisfied()  // the clock reached a cached frame
        XCTAssertFalse(s.finished(3))
        XCTAssertEqual(s.start(fill: 12), 12)  // a fill draw, asked by nobody
        XCTAssertFalse(s.finished(12))
    }

    func testTheCacheKeepsTheFramesNearestAheadOfThePlayhead() {
        var c = FrameCache<String>(limit: 30, frames: 10)
        for f in [4, 5, 6] { XCTAssertTrue(c.insert("\(f)", bytes: 10, frame: f, playhead: 4)) }
        XCTAssertEqual(c.bytes, 30)
        // Full: a frame farther ahead than all of them is not kept; a nearer one puts out the farthest.
        XCTAssertFalse(c.insert("7", bytes: 10, frame: 7, playhead: 4))
        XCTAssertTrue(c.insert("3", bytes: 10, frame: 3, playhead: 2))
        XCTAssertEqual(c.held, [3, 4, 5])
        // Behind the playhead is farthest ahead, since a playing scene reaches it last.
        XCTAssertTrue(c.insert("6", bytes: 10, frame: 6, playhead: 4))
        XCTAssertEqual(c.held, [4, 5, 6])
        XCTAssertEqual(c[5], "5")
        XCTAssertNil(c[3])
        XCTAssertLessThanOrEqual(c.bytes, c.limit)
    }

    func testFillingDrawsAheadOfThePlayheadUntilTheCacheCanDoNoBetter() {
        var c = FrameCache<Int>(limit: 30, frames: 10)
        XCTAssertEqual(c.nextToFill(playhead: 8, size: 10), 8)
        c.insert(8, bytes: 10, frame: 8, playhead: 8)
        XCTAssertEqual(c.nextToFill(playhead: 8, size: 10), 9)
        c.insert(9, bytes: 10, frame: 9, playhead: 8)
        XCTAssertEqual(c.nextToFill(playhead: 8, size: 10), 0)
        c.insert(0, bytes: 10, frame: 0, playhead: 8)
        XCTAssertNil(c.nextToFill(playhead: 8, size: 10))
        // The playhead moves on: frame 1 is now nearer than 8, which is the farthest ahead.
        XCTAssertEqual(c.nextToFill(playhead: 9, size: 10), 1)
        XCTAssertNil(FrameCache<Int>(limit: 5, frames: 10).nextToFill(playhead: 0, size: 10))
    }

    func testSeveralFramesAreFilledAtOnceAheadOfThePlayhead() {
        var c = FrameCache<Int>(limit: 40, frames: 10)
        XCTAssertEqual(c.toFill(playhead: 8, size: 10, busy: [], count: 3), [8, 9, 0], "the nearest ahead, wrapping at the end")
        XCTAssertEqual(c.toFill(playhead: 8, size: 10, busy: [9], count: 3), [8, 0, 1], "a frame being drawn is not drawn twice")
        XCTAssertEqual(c.toFill(playhead: 8, size: 10, busy: [8, 9, 0], count: 3), [1], "and it takes its room")
        XCTAssertEqual(c.toFill(playhead: 8, size: 10, busy: [8, 9, 0, 1], count: 3), [])
        XCTAssertEqual(c.toFill(playhead: 8, size: 10, busy: [], count: 0), [])
        c.insert(8, bytes: 10, frame: 8, playhead: 8)
        c.insert(9, bytes: 10, frame: 9, playhead: 8)
        XCTAssertEqual(c.toFill(playhead: 8, size: 10, busy: [], count: 8), [0, 1], "no more than there is room for")
        XCTAssertEqual(c.toFill(playhead: 8, size: 10, busy: [], count: 1), c.nextToFill(playhead: 8, size: 10).map { [$0] })
        c.insert(0, bytes: 10, frame: 0, playhead: 8)
        c.insert(1, bytes: 10, frame: 1, playhead: 8)
        XCTAssertEqual(c.toFill(playhead: 8, size: 10, busy: [], count: 8), [])
        // The playhead moves on: frame 8 is now the farthest ahead, and the frames nearer than it are worth more.
        XCTAssertEqual(c.toFill(playhead: 9, size: 10, busy: [], count: 2), [2, 3])
        XCTAssertEqual(FrameCache<Int>(limit: 5, frames: 10).toFill(playhead: 0, size: 10, busy: [], count: 4), [])
    }

    func testFramesOfOneSpanShareOnePicture() {
        var c = FrameCache<String>(limit: 100, frames: 6, keys: [0, 0, 0, 3, 4, 4])
        XCTAssertEqual(c.key(1), 0)
        XCTAssertEqual(c.key(5), 4)
        c.insert("first", bytes: 10, frame: 1, playhead: 0)
        XCTAssertEqual(c[0], "first")
        XCTAssertEqual(c[1], "first")
        XCTAssertEqual(c[2], "first")
        XCTAssertNil(c[3])
        XCTAssertEqual(c.held, [0])
        // From the playhead, the keys not yet held, each once: never a frame inside a span.
        XCTAssertEqual(c.toFill(playhead: 0, size: 10, busy: [], count: 10), [3, 4])
        XCTAssertEqual(c.nextToFill(playhead: 0, size: 10), 3)
        // A frame being drawn holds its key out of the fill.
        let empty = FrameCache<String>(limit: 100, frames: 6, keys: [0, 0, 0, 3, 4, 4])
        XCTAssertEqual(empty.toFill(playhead: 0, size: 10, busy: [2], count: 10), [3, 4])
        XCTAssertEqual(empty.toFill(playhead: 0, size: 10, busy: [5], count: 10), [0, 3])
    }

    func testKeysOfTheWrongCountAreIgnored() {
        let c = FrameCache<String>(limit: 100, frames: 6, keys: [0, 0])
        XCTAssertEqual(c.key(1), 1)
        XCTAssertEqual(c.toFill(playhead: 0, size: 10, busy: [], count: 3), [0, 1, 2])
    }

    func testTheSpanThePlayheadStandsInIsNeverTheFirstToGo() {
        // Frames 0 to 7 are one span; the playhead stands at frame 6, past its first frame.
        var c = FrameCache<String>(limit: 20, frames: 10, keys: [0, 0, 0, 0, 0, 0, 0, 0, 8, 9])
        c.insert("span", bytes: 10, frame: 0, playhead: 6)
        c.insert("eight", bytes: 10, frame: 8, playhead: 6)
        // Full: the next picture lets go of the one farthest ahead, frame 9's being farther than 8's, and never the
        // span the playhead is in, though its first frame is behind it.
        XCTAssertFalse(c.insert("nine", bytes: 10, frame: 9, playhead: 6))
        XCTAssertEqual(c.held, [0, 8])
        c.removeAll()
        c.insert("nine", bytes: 10, frame: 9, playhead: 6)
        c.insert("span", bytes: 10, frame: 3, playhead: 6)
        XCTAssertTrue(c.insert("eight", bytes: 10, frame: 8, playhead: 6))
        XCTAssertEqual(c.held, [0, 8])
        XCTAssertEqual(c[6], "span")
    }
}
