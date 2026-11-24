import Foundation
@testable import LivenAppCore
import XCTest

final class SoundClockTests: XCTestCase {
    private let timeline = Timeline(fps: 30, frames: 90)

    func testTheTakesTimeAtAFrameIsThatFramesTimeAndNothingPastItsEnd() {
        XCTAssertEqual(SoundClock.takeTime(of: 0, in: timeline, takeLength: 2), 0)
        XCTAssertEqual(SoundClock.takeTime(of: 45, in: timeline, takeLength: 2), 1.5)
        XCTAssertNil(SoundClock.takeTime(of: 60, in: timeline, takeLength: 2), "the take has ended by then")
        XCTAssertNil(SoundClock.takeTime(of: 75, in: timeline, takeLength: 2))
    }

    func testWhileTheTakePlaysItsTimeDrivesTheFrameWhateverTheWallClockSays() {
        let sound = SoundClock(clock: PlayClock(timeline: timeline, start: 30, loop: false), takeStart: 1)
        // The take has played half a second; the wall says more, as when a frame was late: the take wins.
        XCTAssertEqual(sound.frame(takeTime: 1.5, wall: 0.9).frame, 45)
        // And says less, as when the sound started late: the picture waits for it.
        XCTAssertEqual(sound.frame(takeTime: 1.1, wall: 0.5).frame, 33)
        // A frame drawn too late is skipped: the next look is wherever the take has got to.
        XCTAssertEqual(sound.frame(takeTime: 2.0, wall: 1.0).frame, 60)
    }

    func testPastTheTakesEndOrWithNoTakeTheWallClockGoesOn() {
        let ended = SoundClock(clock: PlayClock(timeline: timeline, start: 30, loop: false), takeStart: 1)
        XCTAssertEqual(ended.frame(takeTime: nil, wall: 1.5).frame, 75)
        let none = SoundClock(clock: PlayClock(timeline: timeline, start: 0, loop: false), takeStart: nil)
        XCTAssertEqual(none.frame(takeTime: 0.7, wall: 1).frame, 30, "a take that was not started drives nothing")
        let last = none.frame(takeTime: nil, wall: 10)
        XCTAssertEqual(last.frame, 89)
        XCTAssertTrue(last.ended)
    }

    func testTheTakePlaysUntilMuted() {
        let defaults = UserDefaults(suiteName: "sound-clock-\(UUID().uuidString)")!
        let settings = Settings(defaults)
        XCTAssertFalse(settings.narrationMuted)
        settings.narrationMuted = true
        XCTAssertTrue(Settings(defaults).narrationMuted)
    }
}
