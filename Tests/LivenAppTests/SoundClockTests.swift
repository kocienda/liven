import Foundation
@testable import LivenAppCore
import LivenKit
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

    /// The example breakdown's map and clock: a title that adds two and a half seconds before the take's first word
    /// and an end card that adds three after its last.
    private func example() throws -> (map: TakeMap, timeline: Timeline, breakdown: Breakdown) {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let breakdown = try XCTUnwrap(drawing.breakdown)
        return (TakeMap(breakdown), Timeline(fps: drawing.env.fps, frames: drawing.frames), breakdown)
    }

    func testInABreakdownTheFrameWhileTheTakePlaysIsLaterByTheTimeAShotAdded() throws {
        let (map, timeline, _) = try example()
        let first = timeline.frame(at: 2.5)
        // The take has nothing to play in the title or the end card, and starts at its own 0 where the title ends.
        XCTAssertNil(SoundClock.takeTime(of: 0, in: timeline, takeLength: 60, map: map))
        XCTAssertNil(SoundClock.takeTime(of: first - 1, in: timeline, takeLength: 60, map: map))
        XCTAssertEqual(try XCTUnwrap(SoundClock.takeTime(of: first, in: timeline, takeLength: 60, map: map)), 0, accuracy: 1e-9)
        XCTAssertNil(SoundClock.takeTime(of: timeline.last, in: timeline, takeLength: 60, map: map))
        XCTAssertNil(SoundClock.takeTime(of: first + 30, in: timeline, takeLength: 0.5, map: map), "past the take's end")
        // Play from the frame the title ends on: a second of the take is a second of the video, two and a half in.
        let sound = SoundClock(clock: PlayClock(timeline: timeline, start: first, loop: false), takeStart: 0, map: map)
        XCTAssertEqual(sound.frame(takeTime: 1, wall: 0.2).frame, timeline.frame(at: 3.5))
        XCTAssertEqual(sound.frame(takeTime: 10, wall: 0.2).frame, timeline.frame(at: 12.5))
        // With no take playing the wall clock is the video's, added time and all.
        XCTAssertEqual(sound.frame(takeTime: nil, wall: 1).frame, timeline.frame(at: 3.5))
    }

    func testTheTakeStopsWhereAShotAddsTimeAndStartsAgainWhereItEnds() throws {
        let (map, timeline, breakdown) = try example()
        let close = breakdown.shots[5]
        let wordsEnd = try XCTUnwrap(map.nextGap(afterTake: 0))
        let first = timeline.frame(at: 2.5)
        let sound = SoundClock(clock: PlayClock(timeline: timeline, start: first, loop: false), takeStart: 0, map: map)
        // While the take is short of the end card it carries on; at the card's time of the take it turns into it,
        // on the card's first frame.
        XCTAssertEqual(sound.turn(playhead: first + 30, takeTime: 1, sounding: true), .carryOn)
        XCTAssertEqual(sound.turn(playhead: first + 300, takeTime: wordsEnd - 0.01, sounding: true), .carryOn)
        let card = ShotFrames.first(of: close, in: timeline)
        XCTAssertEqual(sound.turn(playhead: card, takeTime: wordsEnd, sounding: true), .intoGap(frame: card))
        XCTAssertEqual(sound.turn(playhead: card, takeTime: wordsEnd + 0.05, sounding: true), .intoGap(frame: card))
        XCTAssertNil(map.take(video: timeline.time(of: card)), "the frame it turns to is inside the added time")
        // A take started where the title ends is not turned back into the title it has left.
        XCTAssertEqual(sound.turn(playhead: first, takeTime: 0, sounding: true), .carryOn)
        // A clock started in the title, no take playing: it carries on to the title's end and turns out of it there.
        let title = SoundClock(clock: PlayClock(timeline: timeline, start: 0, loop: false), takeStart: nil, map: map)
        XCTAssertEqual(title.turn(playhead: 10, takeTime: nil, sounding: false), .carryOn)
        XCTAssertEqual(title.turn(playhead: first - 1, takeTime: nil, sounding: false), .carryOn)
        XCTAssertEqual(title.turn(playhead: first, takeTime: nil, sounding: false), .outOfGap)
        // Once set again at that frame, with the take muted or missing, it does not turn a second time.
        let after = SoundClock(clock: PlayClock(timeline: timeline, start: first, loop: false), takeStart: nil, map: map)
        XCTAssertEqual(after.turn(playhead: first + 1, takeTime: nil, sounding: false), .carryOn)
        // A clock in the end card stays in it to the end.
        let ending = SoundClock(clock: PlayClock(timeline: timeline, start: card, loop: false), takeStart: nil, map: map)
        XCTAssertEqual(ending.turn(playhead: timeline.last, takeTime: nil, sounding: false), .carryOn)
    }

    func testASceneWhoseShotsAddNoTimeNeverTurns() {
        let plain = SoundClock(clock: PlayClock(timeline: timeline, start: 0, loop: false), takeStart: 0)
        XCTAssertTrue(plain.map.isIdentity)
        for (f, t) in [(0, 0.0), (30, 1.0), (89, 2.9)] {
            XCTAssertEqual(plain.turn(playhead: f, takeTime: t, sounding: true), .carryOn)
            XCTAssertEqual(plain.turn(playhead: f, takeTime: nil, sounding: false), .carryOn)
        }
        XCTAssertEqual(SoundClock(clock: PlayClock(timeline: timeline, start: 0, loop: false), takeStart: nil).turn(playhead: 40, takeTime: nil, sounding: false), .carryOn)
    }

    func testTheTakePlaysUntilMuted() {
        let defaults = UserDefaults(suiteName: "sound-clock-\(UUID().uuidString)")!
        let settings = Settings(defaults)
        XCTAssertFalse(settings.narrationMuted)
        settings.narrationMuted = true
        XCTAssertTrue(Settings(defaults).narrationMuted)
    }
}
