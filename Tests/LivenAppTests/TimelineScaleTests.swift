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

    func testTheHeightsAndADraggedBoundary() {
        XCTAssertEqual(TimelineHeights.folded, 68)
        XCTAssertEqual(TimelineHeights.starting, 68 + 6 * 22)
        // A drag keeps at least the strip and the ruler, and leaves the canvas its least.
        XCTAssertEqual(TimelineHeights.clamp(30, available: 400, leastCanvas: 80), 68)
        XCTAssertEqual(TimelineHeights.clamp(500, available: 400, leastCanvas: 80), 320)
        XCTAssertEqual(TimelineHeights.clamp(200, available: 400, leastCanvas: 80), 200)
    }

    func testTheSettingsKeepTheHeightAndTheFold() {
        let suite = "liven-timeline-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = Settings(defaults)
        XCTAssertEqual(settings.timelineHeight, TimelineHeights.starting)
        XCTAssertFalse(settings.timelineFolded)
        settings.timelineHeight = 250
        settings.timelineFolded = true
        XCTAssertEqual(Settings(defaults).timelineHeight, 250)
        XCTAssertTrue(Settings(defaults).timelineFolded)
        settings.timelineHeight = 10
        XCTAssertEqual(Settings(defaults).timelineHeight, TimelineHeights.folded)
    }
}
