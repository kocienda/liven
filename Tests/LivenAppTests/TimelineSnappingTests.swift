import LivenKit
import XCTest
@testable import LivenAppCore

/// Where a drag on the timeline snaps: the times already in the scene, within reach; otherwise hundredths.
final class TimelineSnappingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func chirp() throws -> (rows: [TimelineRow], beats: [SceneSchedule.Beat], until: Double) {
        let url = package.appendingPathComponent("Examples/chirp.toml")
        let scene = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        return (TimelineRows.make(scene.schedule, file: try SceneFile(contentsOf: url)), scene.schedule.beats, scene.until)
    }

    func testTheTargetsAreTheScenesOwnTimesButTheDraggedBars() throws {
        let (rows, beats, until) = try chirp()
        let cable = try XCTUnwrap(rows.first { $0.caption == "group.cable" })
        let fly = TimelinePart.of(cable.bars[0], on: cable)
        let all = TimelineSnapping.targets(rows: rows, beats: beats, playhead: 3.33, end: until, except: nil)
        let others = TimelineSnapping.targets(rows: rows, beats: beats, playhead: 3.33, end: until, except: fly)
        // 0, the playhead, the end and the beats.
        for t in [0, 3.33, until, 1.2, 1.5, 2.1] { XCTAssertTrue(others.contains { abs($0 - t) < 1e-9 }, "\(t)") }
        // The cable's fly takes off at 0.7: no other bar does, so it is a target only while another bar is dragged.
        XCTAssertTrue(all.contains { abs($0 - 0.7) < 1e-9 })
        XCTAssertFalse(others.contains { abs($0 - 0.7) < 1e-9 })
        XCTAssertEqual(others, others.sorted())
        XCTAssertTrue(others.allSatisfy(\.isFinite), "a blink's last spell that never ends gives no end")
    }

    func testEachKindOfTargetTurnsOffOnItsOwnAndTheBoundsAlwaysSnap() throws {
        let (rows, beats, until) = try chirp()
        let has = { (targets: [Double], t: Double) in targets.contains { abs($0 - t) < 1e-9 } }
        let all = TimelineSnapping.targets(rows: rows, beats: beats, playhead: 3.33, end: until, except: nil, kinds: .all)
        XCTAssertEqual(all, TimelineSnapping.targets(rows: rows, beats: beats, playhead: 3.33, end: until, except: nil))

        let noBeats = TimelineSnapping.targets(rows: rows, beats: beats, playhead: 3.33, end: until, except: nil, kinds: .init(beats: false))
        let noActs = TimelineSnapping.targets(rows: rows, beats: beats, playhead: 3.33, end: until, except: nil, kinds: .init(acts: false))
        let noPlayhead = TimelineSnapping.targets(rows: rows, beats: beats, playhead: 3.33, end: until, except: nil, kinds: .init(playhead: false))
        // 3.33 is the playhead alone and 0.7 the cable's fly alone. A beat that is also some bar's end stays with the
        // beats off, so what goes is the times only a beat gives.
        XCTAssertFalse(has(noPlayhead, 3.33))
        XCTAssertTrue(has(noBeats, 3.33) && has(noActs, 3.33))
        XCTAssertFalse(has(noActs, 0.7))
        XCTAssertTrue(has(noBeats, 0.7) && has(noPlayhead, 0.7))
        let onlyBeats = Set(beats.map(\.time)).subtracting(noBeats)
        XCTAssertFalse(onlyBeats.isEmpty, "some beat is no bar's end")
        XCTAssertTrue(onlyBeats.allSatisfy { has(all, $0) && has(noActs, $0) })

        // With nothing on, only the scene's bounds are left.
        let none = TimelineSnapping.targets(rows: rows, beats: beats, playhead: 3.33, end: until, except: nil,
                                            kinds: .init(beats: false, acts: false, playhead: false))
        XCTAssertEqual(none, [0, until])
    }

    func testSnappingIsOnForEveryKindUntilSettingsTurnsOneOff() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "snapping-\(UUID().uuidString)"))
        let settings = Settings(defaults)
        XCTAssertEqual(settings.snapping, .all)
        settings.snapping = .init(beats: true, acts: false, playhead: true)
        XCTAssertEqual(Settings(defaults).snapping, .init(acts: false))
        settings.snapping = .init(beats: false, acts: true, playhead: false)
        XCTAssertEqual(Settings(defaults).snapping, .init(beats: false, playhead: false))
    }

    func testATimeSnapsWithinReachAndIsOtherwiseHundredths() {
        let targets = [0, 1.2, 1.5, 2.1]
        let reach = 6.0 / 128 // six points at 128 points a second
        XCTAssertEqual(TimelineSnapping.time(1.23, to: targets, within: reach).time, 1.2)
        XCTAssertEqual(TimelineSnapping.time(1.23, to: targets, within: reach).guide, 1.2)
        XCTAssertEqual(TimelineSnapping.time(1.3337, to: targets, within: reach).time, 1.33)
        XCTAssertNil(TimelineSnapping.time(1.3337, to: targets, within: reach).guide)
        // The nearer of two in reach.
        XCTAssertEqual(TimelineSnapping.time(1.48, to: [1.45, 1.5], within: reach).time, 1.5)
    }

    func testABodySnapsByWhicheverEndIsNearer() {
        let targets = [0, 1.2, 2.1]
        let reach = 0.05
        // A bar 0.7–1.2 moved by 0.88 puts its start at 1.58 and its end at 2.08: the end meets 2.1.
        let s = TimelineSnapping.move(start: 0.7, end: 1.2, by: 0.88, to: targets, within: reach)
        XCTAssertEqual(s.delta, 0.9, accuracy: 1e-9)
        XCTAssertEqual(s.guide, 2.1)
        // Moved by 0.48 its start, at 1.18, meets 1.2.
        let t = TimelineSnapping.move(start: 0.7, end: 1.2, by: 0.48, to: targets, within: reach)
        XCTAssertEqual(t.delta, 0.5, accuracy: 1e-9)
        XCTAssertEqual(t.guide, 1.2)
        // Nowhere near: the delta to hundredths.
        let u = TimelineSnapping.move(start: 0.7, end: 1.2, by: 0.3337, to: targets, within: reach)
        XCTAssertEqual(u.delta, 0.33, accuracy: 1e-9)
        XCTAssertNil(u.guide)
        // An end that never comes snaps only by its start.
        let v = TimelineSnapping.move(start: 0.7, end: .infinity, by: 0.49, to: targets, within: reach)
        XCTAssertEqual(v.guide, 1.2)
    }
}
