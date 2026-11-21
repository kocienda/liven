import LivenAppCore
import XCTest

/// Onion skin: which frames are ghosts at the playhead, the settings that say how many and how far apart, and the
/// order the frame queue draws them in.
final class OnionSkinTests: XCTestCase {
    let timeline = Timeline(fps: 30, frames: 100)

    func testTheGhostsAreTheNearestFramesEachSideInsideTheScene() {
        let mid = OnionSkin.ghosts(at: 50, in: timeline, count: 2, step: 1)
        XCTAssertEqual(mid.before, [49, 48])
        XCTAssertEqual(mid.after, [51, 52])
        // At each end, the frames past it are left out.
        XCTAssertEqual(OnionSkin.ghosts(at: 0, in: timeline, count: 2, step: 1).before, [])
        XCTAssertEqual(OnionSkin.ghosts(at: 0, in: timeline, count: 2, step: 1).after, [1, 2])
        XCTAssertEqual(OnionSkin.ghosts(at: 1, in: timeline, count: 3, step: 1).before, [0])
        XCTAssertEqual(OnionSkin.ghosts(at: 99, in: timeline, count: 2, step: 1).after, [])
        XCTAssertEqual(OnionSkin.ghosts(at: 98, in: timeline, count: 2, step: 1).after, [99])
    }

    func testEachCountAndStep() {
        for count in 1...5 {
            let g = OnionSkin.ghosts(at: 50, in: timeline, count: count, step: 3)
            XCTAssertEqual(g.before, (1...count).map { 50 - 3 * $0 })
            XCTAssertEqual(g.after, (1...count).map { 50 + 3 * $0 })
        }
        // A count outside 1 to 5 is held to it, and a step is at least 1.
        XCTAssertEqual(OnionSkin.ghosts(at: 50, in: timeline, count: 9, step: 1).before.count, 5)
        XCTAssertEqual(OnionSkin.ghosts(at: 50, in: timeline, count: 0, step: 1).before, [49])
        XCTAssertEqual(OnionSkin.ghosts(at: 50, in: timeline, count: 1, step: 0).after, [51])
        // A step that reaches past the end from near it.
        XCTAssertEqual(OnionSkin.ghosts(at: 95, in: timeline, count: 3, step: 2).after, [97, 99])
    }

    func testTheFrameOnScreenComesFirstThenTheGhostsNearestFirst() {
        XCTAssertEqual(OnionSkin.frames(at: 50, in: timeline, count: 2, step: 1), [50, 49, 51, 48, 52])
        XCTAssertEqual(OnionSkin.frames(at: 0, in: timeline, count: 2, step: 5), [0, 5, 10])
        // The nearest ghost shows the most.
        XCTAssertGreaterThan(OnionSkin.alpha(1, of: 3), OnionSkin.alpha(2, of: 3))
        XCTAssertGreaterThan(OnionSkin.alpha(3, of: 3), 0)
    }

    func testTheSettingsDefaultToTwoGhostsAFrameApart() {
        let defaults = UserDefaults(suiteName: "onion-skin-\(UUID().uuidString)")!
        let settings = Settings(defaults)
        XCTAssertEqual(settings.onionCount, 2)
        XCTAssertEqual(settings.onionStep, 1)
        settings.onionCount = 4
        settings.onionStep = 3
        XCTAssertEqual(Settings(defaults).onionCount, 4)
        XCTAssertEqual(Settings(defaults).onionStep, 3)
        settings.onionCount = 12
        settings.onionStep = -2
        XCTAssertEqual(settings.onionCount, 5)
        XCTAssertEqual(settings.onionStep, 1)
    }

    func testTheQueueDrawsTheWantedFrameFirstThenGhostsAndNoneWhilePlaying() {
        var s = FrameScheduler()
        // Scrubbing: the frame asked for goes first, whatever ghosts are waiting.
        XCTAssertEqual(s.want(50), 50)
        XCTAssertFalse(s.ghost)
        XCTAssertNil(s.start(ghosts: [50, 49, 51], playing: false, fill: 60))
        XCTAssertTrue(s.finished(50))
        // Then the ghosts, before the cache's frames ahead.
        XCTAssertEqual(s.start(ghosts: [50, 49, 51], playing: false, fill: 60), 50)
        XCTAssertTrue(s.ghost)
        XCTAssertFalse(s.finished(50), "a ghost is not shown as the frame")
        XCTAssertEqual(s.start(ghosts: [49, 51], playing: false, fill: 60), 49)
        // A frame asked for while a ghost draws goes next, before the rest of the ghosts.
        XCTAssertNil(s.want(70))
        _ = s.finished(49)
        XCTAssertEqual(s.start(ghosts: [51], playing: false, fill: 60), 70)
        XCTAssertFalse(s.ghost)
        _ = s.finished(70)
        // While playing, no ghost: the fill.
        XCTAssertEqual(s.start(ghosts: [51], playing: true, fill: 60), 60)
        XCTAssertFalse(s.ghost)
        _ = s.finished(60)
        // With no ghosts, the fill as before.
        XCTAssertEqual(s.start(ghosts: [], playing: false, fill: 61), 61)
    }
}
