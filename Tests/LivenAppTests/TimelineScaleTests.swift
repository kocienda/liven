import XCTest
@testable import LivenAppCore

/// The timeline's scale, its ruler's ticks, its heights and the settings that keep them.
final class TimelineScaleTests: XCTestCase {
    func testAtRestTheScaleFitsTheSceneAndHalfASecond() {
        let s = TimelineScale.fitted(width: 900, length: 4, fps: 30)
        XCTAssertEqual(s.pointsPerSecond, 200, accuracy: 1e-9)
        XCTAssertEqual(s.contentWidth, 900, accuracy: 1e-9)
        XCTAssertEqual(s.x(of: 4), 800, accuracy: 1e-9)
        XCTAssertEqual(s.time(at: 900), 4.5, accuracy: 1e-9)
        XCTAssertEqual(s.length, 4)
    }

    func testZoomWidensToAFrameEveryEightPoints() {
        // At 30 fps the widest is 240 points a second; zooming halfway goes halfway in proportion.
        XCTAssertEqual(TimelineScale.fitted(width: 900, length: 4, fps: 30, zoom: 1).pointsPerSecond, 240, accuracy: 1e-9)
        XCTAssertEqual(TimelineScale.fitted(width: 900, length: 4, fps: 30, zoom: 0.5).pointsPerSecond, 200 * (1.2).squareRoot(), accuracy: 1e-9)
        XCTAssertEqual(TimelineScale.fitted(width: 900, length: 4, fps: 30, zoom: 3).pointsPerSecond, 240, accuracy: 1e-9)
        // A scene already wider than a frame every 8 points has nowhere to zoom to.
        XCTAssertEqual(TimelineScale.fitted(width: 900, length: 0.5, fps: 30, zoom: 1).pointsPerSecond, 900, accuracy: 1e-9)
        // A long scene zooms a long way, and its lanes scroll.
        let long = TimelineScale.fitted(width: 900, length: 60, fps: 30, zoom: 1)
        XCTAssertEqual(long.contentWidth, 60.5 * 240, accuracy: 1e-6)
    }

    func testAnEmptySceneStillHasAScale() {
        let s = TimelineScale.fitted(width: 0, length: 0, fps: 0)
        XCTAssertGreaterThan(s.pointsPerSecond, 0)
        XCTAssertEqual(s.contentWidth, 0.5 * s.pointsPerSecond, accuracy: 1e-9)
    }

    func testTheRulersTicksAreSpacedForTheScale() {
        XCTAssertEqual(TimelineScale(pointsPerSecond: 200, length: 4).ticks().minor, 0.05)
        XCTAssertEqual(TimelineScale(pointsPerSecond: 200, length: 4).ticks().major, 0.5)
        XCTAssertEqual(TimelineScale(pointsPerSecond: 20, length: 40).ticks().minor, 0.5)
        XCTAssertEqual(TimelineScale(pointsPerSecond: 20, length: 40).ticks().major, 5)
        // A major is a whole number of minors.
        XCTAssertEqual(TimelineScale(pointsPerSecond: 32, length: 10).ticks().minor, 0.25)
        XCTAssertEqual(TimelineScale(pointsPerSecond: 32, length: 10).ticks().major, 2)
        XCTAssertEqual(TimelineScale(pointsPerSecond: 240, length: 4).ticks().minor, 0.05)
    }

    func testTickLabelsUseAsFewPlacesAsTheStepNeeds() {
        XCTAssertEqual(TimelineScale.label(3, step: 1), "3 s")
        XCTAssertEqual(TimelineScale.label(10, step: 5), "10 s")
        XCTAssertEqual(TimelineScale.label(1.5, step: 0.5), "1.5")
        XCTAssertEqual(TimelineScale.label(0.25, step: 0.25), "0.25")
        XCTAssertEqual(TimelineScale.label(2, step: 0.5), "2.0")
    }

    func testFramesTickOnWholeFramesAndAreNumberedFromNought() {
        // Zoomed to a frame every 8 points at 30 fps: a tick each frame, a label every ten.
        let close = TimelineScale(pointsPerSecond: 240, length: 4)
        let (minor, major) = close.ticks(in: .frames, fps: 30)
        XCTAssertEqual(minor * 30, 1, accuracy: 1e-9)
        XCTAssertEqual(major * 30, 10, accuracy: 1e-9)
        // At rest, a 4 s scene in 900 points: ticks two frames apart, labels every ten; far out at 24 fps, every
        // ten and every hundred.
        let rest = TimelineScale(pointsPerSecond: 200, length: 4)
        XCTAssertEqual(rest.ticks(in: .frames, fps: 30).minor * 30, 2, accuracy: 1e-9)
        XCTAssertEqual(rest.ticks(in: .frames, fps: 30).major * 30, 10, accuracy: 1e-9)
        XCTAssertEqual(TimelineScale(pointsPerSecond: 20, length: 40).ticks(in: .frames, fps: 24).minor * 24, 10, accuracy: 1e-9)
        XCTAssertEqual(TimelineScale(pointsPerSecond: 20, length: 40).ticks(in: .frames, fps: 24).major * 24, 100, accuracy: 1e-9)
        // Every step is a whole number of frames, at any rate.
        for fps in [24.0, 25, 30, 60, 29.97] {
            for step in RulerUnits.frames.steps(fps: fps) { XCTAssertEqual((step * fps).rounded(), step * fps, accuracy: 1e-9) }
        }
        XCTAssertEqual(RulerUnits.frames.label(0, step: 10.0 / 30, fps: 30), "0")
        XCTAssertEqual(RulerUnits.frames.label(10.0 / 30, step: 10.0 / 30, fps: 30), "10")
        XCTAssertEqual(RulerUnits.frames.label(2, step: 1, fps: 24), "48")
    }

    func testTimecodeCountsTheScenesRate() {
        XCTAssertEqual(RulerUnits.timecode(frame: 0, fps: 30), "00:00:00:00")
        XCTAssertEqual(RulerUnits.timecode(frame: 37, fps: 30), "00:00:01:07")
        XCTAssertEqual(RulerUnits.timecode(frame: 37, fps: 24), "00:00:01:13")
        XCTAssertEqual(RulerUnits.timecode(frame: 25 * 3661 + 24, fps: 25), "01:01:01:24")
        XCTAssertEqual(RulerUnits.timecode(frame: -3, fps: 30), "00:00:00:00")
        XCTAssertEqual(RulerUnits.timecode.label(1.5, step: 0.5, fps: 30), "00:00:01:15")
        XCTAssertEqual(RulerUnits.timecode.label(2, step: 1, fps: 60), "00:00:02:00")
        // Under a second, a step divides the second evenly, so every second has a tick; past it, whole seconds.
        for fps in [24.0, 25, 30, 60] {
            let rate = Double(Int(fps))
            for step in RulerUnits.timecode.steps(fps: fps) {
                let frames = step * fps
                if frames < rate { XCTAssertEqual(rate.truncatingRemainder(dividingBy: frames.rounded()), 0, "\(fps) fps: \(frames)") }
                else { XCTAssertEqual(frames.truncatingRemainder(dividingBy: rate), 0, accuracy: 1e-9, "\(fps) fps: \(frames)") }
            }
        }
        // Close at 30 fps: a tick a frame and a label every fifteen, a timecode needing more room than a second's.
        let close = TimelineScale(pointsPerSecond: 240, length: 4)
        XCTAssertEqual(close.ticks(in: .timecode, fps: 30).minor * 30, 1, accuracy: 1e-9)
        XCTAssertEqual(close.ticks(in: .timecode, fps: 30).major * 30, 15, accuracy: 1e-9)
        XCTAssertEqual(close.ticks(in: .timecode, fps: 25).major * 25, 25, accuracy: 1e-9)
        // At rest a label every second, and far out every five.
        XCTAssertEqual(TimelineScale(pointsPerSecond: 100, length: 8).ticks(in: .timecode, fps: 30).major, 1, accuracy: 1e-9)
        XCTAssertEqual(TimelineScale(pointsPerSecond: 20, length: 40).ticks(in: .timecode, fps: 30).major, 5, accuracy: 1e-9)
    }

    func testSecondsUnitsAreTheRulerAsItWas() {
        for pps in [20.0, 32, 100, 200, 240] {
            let s = TimelineScale(pointsPerSecond: pps, length: 4)
            XCTAssertEqual(s.ticks(in: .seconds, fps: 30).minor, s.ticks().minor)
            XCTAssertEqual(s.ticks(in: .seconds, fps: 30).major, s.ticks().major)
        }
        XCTAssertEqual(RulerUnits.seconds.label(3, step: 1, fps: 30), "3 s")
        XCTAssertEqual(RulerUnits.seconds.label(1.5, step: 0.5, fps: 30), "1.5")
    }

    func testTheReadoutFollowsTheUnits() {
        let t = Timeline(fps: 30, frames: 208)
        // The time at the transport's left; the end's opposite it, at the right, where the slash's number was.
        XCTAssertEqual(RulerUnits.seconds.readout(frame: 37, timeline: t), "1.23 s   frame 37")
        XCTAssertEqual(RulerUnits.frames.readout(frame: 37, timeline: t), "frame 37")
        XCTAssertEqual(RulerUnits.timecode.readout(frame: 37, timeline: t), "00:00:01:07   frame 37")
        XCTAssertEqual(RulerUnits.timecode.readout(frame: 207, timeline: t), "00:00:06:27   frame 207")
        XCTAssertEqual(RulerUnits.timecode.readout(frame: 37, timeline: Timeline(fps: 24, frames: 100)), "00:00:01:13   frame 37")
        XCTAssertEqual(RulerUnits.seconds.end(timeline: t), "6.90 s   frame 207")
        XCTAssertEqual(RulerUnits.frames.end(timeline: t), "frame 207")
        XCTAssertEqual(RulerUnits.timecode.end(timeline: Timeline(fps: 24, frames: 100)), "00:00:04:03   frame 99")
    }

    func testTheSettingsKeepTheRulerUnits() {
        let suite = "liven-units-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(Settings(defaults).rulerUnits, .seconds)
        Settings(defaults).rulerUnits = .timecode
        XCTAssertEqual(Settings(defaults).rulerUnits, .timecode)
        Settings(defaults).rulerUnits = .frames
        XCTAssertEqual(Settings(defaults).rulerUnits, .frames)
        defaults.set("furlongs", forKey: "RulerUnits")
        XCTAssertEqual(Settings(defaults).rulerUnits, .seconds)
        XCTAssertEqual(RulerUnits.allCases.map(\.title), ["Seconds", "Frames", "Timecode"])
    }

    func testTheTimeHeadsTheRulerAndTheMarkersSitUnderIt() {
        // The time band is the ruler's top; the markers' band is straight under it, nearer the rows, and the two
        // together are the whole ruler.
        XCTAssertEqual(TimelineHeights.timeBandTop, 0)
        XCTAssertEqual(TimelineHeights.beatBandTop, TimelineHeights.timeBandTop + TimelineHeights.timeBand)
        XCTAssertGreaterThan(TimelineHeights.beatBandTop, TimelineHeights.timeBandTop)
        XCTAssertEqual(TimelineHeights.beatBandTop + TimelineHeights.beatBand, TimelineHeights.ruler)
        XCTAssertEqual(TimelineHeights.timeBand, 24)
        XCTAssertEqual(TimelineHeights.beatBand, 18)
    }

    func testTheHeightsAndADraggedBoundary() {
        // Folded: the strip, the track a little taller than the ruler, and its foot.
        XCTAssertEqual(TimelineHeights.foldedTrack, TimelineHeights.ruler + 3)
        XCTAssertEqual(TimelineHeights.folded, 36 + 45 + 12)
        XCTAssertEqual(TimelineHeights.starting, 78 + 6 * 26)
        // A drag keeps at least the folded height, and leaves the canvas its least.
        XCTAssertEqual(TimelineHeights.clamp(30, available: 400, leastCanvas: 80), 93)
        XCTAssertEqual(TimelineHeights.clamp(500, available: 400, leastCanvas: 80), 320)
        XCTAssertEqual(TimelineHeights.clamp(200, available: 400, leastCanvas: 80), 200)
    }

    func testTheMarkersLanesAddToTheHeights() {
        // One lane is the heights as they stand; each lane more adds a lane's 18 points to the ruler and all it holds.
        XCTAssertEqual(TimelineHeights.beatBand(lanes: 1), TimelineHeights.beatBand)
        XCTAssertEqual(TimelineHeights.ruler(lanes: 1), TimelineHeights.ruler)
        XCTAssertEqual(TimelineHeights.foldedTrack(lanes: 1), TimelineHeights.foldedTrack)
        XCTAssertEqual(TimelineHeights.folded(lanes: 1), TimelineHeights.folded)
        XCTAssertEqual(TimelineHeights.starting(lanes: 1), TimelineHeights.starting)
        XCTAssertEqual(TimelineHeights.beatBand(lanes: 2), 36)
        XCTAssertEqual(TimelineHeights.ruler(lanes: 2), 24 + 36)
        XCTAssertEqual(TimelineHeights.foldedTrack(lanes: 2), 63)
        XCTAssertEqual(TimelineHeights.folded(lanes: 2), 36 + 63 + 12)
        XCTAssertEqual(TimelineHeights.starting(lanes: 2), 36 + 60 + 6 * 26)
        XCTAssertEqual(TimelineHeights.beatBand(lanes: 3), 54)
        XCTAssertEqual(TimelineHeights.ruler(lanes: 3), 24 + 54)
        XCTAssertEqual(TimelineHeights.foldedTrack(lanes: 3), 81)
        XCTAssertEqual(TimelineHeights.folded(lanes: 3), 36 + 81 + 12)
        XCTAssertEqual(TimelineHeights.starting(lanes: 3), 36 + 78 + 6 * 26)
        // The band never has fewer than one lane, nor more than three.
        XCTAssertEqual(TimelineHeights.beatBand(lanes: 0), 18)
        XCTAssertEqual(TimelineHeights.beatBand(lanes: 7), 54)
        // A drag keeps at least the folded height of the track's lanes.
        XCTAssertEqual(TimelineHeights.clamp(30, available: 400, leastCanvas: 80, lanes: 3), 129)
    }

    func testTheSettingsKeepTheHeightAndTheFold() {
        let suite = "liven-timeline-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = Settings(defaults)
        XCTAssertEqual(settings.timelineHeight, TimelineHeights.starting)
        XCTAssertFalse(settings.timelineExpanded)
        settings.timelineHeight = 250
        settings.timelineExpanded = true
        XCTAssertEqual(Settings(defaults).timelineHeight, 250)
        XCTAssertTrue(Settings(defaults).timelineExpanded)
        settings.timelineHeight = 10
        XCTAssertEqual(Settings(defaults).timelineHeight, TimelineHeights.folded)
    }
}
