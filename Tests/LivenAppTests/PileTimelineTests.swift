import LivenKit
import XCTest
@testable import LivenAppCore

/// A pile on the timeline, over `short-layout`'s pile file: its rows and markers from its times, what a drag of a
/// window's bar or a marker writes, and the cells the Document pane names.
final class PileTimelineTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    var layout: URL { package.appendingPathComponent("Tests/LivenKitTests/Fixtures/vids/short-layout.toml") }

    private func text() throws -> String { try String(contentsOf: layout, encoding: .utf8) }

    /// The pile drawn from `text`, as the app opens it: leniently, so its cells stand in where nothing binds them.
    private func schedule(_ text: String) throws -> PileSchedule {
        try XCTUnwrap(loadDrawing(text: text, at: layout, lenient: true).pileSchedule)
    }

    /// The edit made on the text: its name and the lines it changed, before and after; the file still a pile the
    /// engine draws.
    private func apply(_ result: Result<Edit, Placing.Refusal>, to text: String) throws -> (name: String, changed: [String], after: PileSchedule) {
        let edit = try result.get()
        let made = try Editing.preview(edit, on: try SceneFile(text: text)).text
        let before = text.components(separatedBy: "\n"), after = made.components(separatedBy: "\n")
        XCTAssertEqual(before.count, after.count, "an edit to a time changes lines and adds none")
        return (edit.name, zip(before, after).filter { $0 != $1 }.flatMap { [$0, $1] }, try schedule(made))
    }

    private func window(_ i: Int) -> TimelinePart { .act(thing: PileTimeline.address(window: i), act: "land", entry: nil) }

    func testAPileHasARowPerWindowAndItsTimesAsMarkers() throws {
        let s = try schedule(try text())
        XCTAssertEqual(s.windows.map(\.land), [0.35, 1.0, 1.6, 2.1, 2.75, 3.25])
        XCTAssertEqual(s.flight, 0.42)
        XCTAssertEqual(s.fadeEnd, 6.75, accuracy: 1e-9)

        let rows = PileTimeline.rows(s)
        XCTAssertEqual(rows.map(\.name), (1...6).map { "window \($0)" })
        XCTAssertEqual(rows.map(\.caption), (0..<6).map { "lands[\($0)]" })
        XCTAssertEqual(rows[1].bars.count, 1)
        XCTAssertEqual(rows[1].bars[0].start, 1.0 - 0.42, accuracy: 1e-9)
        XCTAssertEqual(rows[1].bars[0].end, 1.0)
        XCTAssertEqual(rows[1].bars[0].kind, .arriving)
        XCTAssertEqual(rows[1].leaves, 6.75, accuracy: 1e-9)
        XCTAssertEqual(PileTimeline.window(of: .of(rows[4].bars[0], on: rows[4])), 4)
        XCTAssertNil(PileTimeline.window(of: .beat("snap")))

        let markers = PileTimeline.markers(s)
        XCTAssertEqual(markers.map(\.name), ["snap", "until", "fade"])
        XCTAssertEqual(markers.map(\.time)[0...1], [3.96, 6.4])
        XCTAssertEqual(markers[2].time, 6.75, accuracy: 1e-9)
        // The part a marker picks stays while the pile has it, as a beat does.
        XCTAssertEqual(TimelinePart.beat("until").resolved(rows: rows, beats: markers, selection: Selection()), .beat("until"))

        // The snapping a scene's drags find, a pile's find too: its bars' ends and its markers.
        let targets = TimelineSnapping.targets(rows: rows, beats: markers, playhead: 0, end: s.fadeEnd, except: nil)
        XCTAssertTrue(targets.contains { abs($0 - 3.96) < 1e-9 })
        XCTAssertTrue(targets.contains { abs($0 - 2.1) < 1e-9 })
        XCTAssertTrue(targets.contains { abs($0 - (2.1 - 0.42)) < 1e-9 })
    }

    func testABarsDragWritesThatWindowsLandAlone() throws {
        let text = try text(), s = try schedule(text)
        let body = try apply(PileTimeline.move(window(2), by: 0.25, schedule: s), to: text)
        XCTAssertEqual(body.name, "Window 3 Land")
        XCTAssertEqual(body.changed, ["lands = [0.35, 1.0, 1.6, 2.1, 2.75, 3.25]", "lands = [0.35, 1.0, 1.85, 2.1, 2.75, 3.25]"])
        XCTAssertEqual(body.after.windows[2].land, 1.85)
        XCTAssertEqual(body.after.windows[2].takeOff, 1.85 - 0.42, accuracy: 1e-9)

        // Its land dot writes the land; its take-off dot puts the land a flight later.
        let end = try apply(PileTimeline.drag(window(5), dot: TimelineDot(.end, at: 3.25), to: 3.5, schedule: s), to: text)
        XCTAssertEqual(end.after.windows.map(\.land), [0.35, 1.0, 1.6, 2.1, 2.75, 3.5])
        let start = try apply(PileTimeline.drag(window(0), dot: TimelineDot(.start, at: 0), to: 0.2, schedule: s), to: text)
        XCTAssertEqual(start.after.windows[0].land, 0.62, accuracy: 1e-9)

        // No window takes off before 0.
        let early = try apply(PileTimeline.move(window(0), by: -5, schedule: s), to: text)
        XCTAssertEqual(early.after.windows[0].takeOff, 0, accuracy: 1e-9)

        XCTAssertThrowsError(try PileTimeline.move(.beat("snap"), by: 1, schedule: s).get())
        XCTAssertThrowsError(try PileTimeline.drag(window(0), dot: TimelineDot(.change(0), at: 0), to: 1, schedule: s).get())
    }

    func testAMarkersDragWritesSnapUntilOrTheFadesLength() throws {
        let text = try text(), s = try schedule(text)
        let snap = try apply(PileTimeline.moveMarker("snap", to: 4.1, schedule: s), to: text)
        XCTAssertEqual(snap.name, "Snap")
        XCTAssertEqual(snap.changed, ["snap = 3.96", "snap = 4.1"])

        // `until` moves and the fade keeps its length, so its end moves with it.
        let until = try apply(PileTimeline.moveMarker("until", to: 6.0, schedule: s), to: text)
        XCTAssertEqual(until.changed, ["until = 6.4", "until = 6"])
        XCTAssertEqual(until.after.fadeEnd, 6.35, accuracy: 1e-9)
        // …and it does not come before the snap.
        XCTAssertEqual(try apply(PileTimeline.moveMarker("until", to: 1, schedule: s), to: text).after.until, 3.96)

        let fade = try apply(PileTimeline.moveMarker("fade", to: 7.0, schedule: s), to: text)
        XCTAssertEqual(fade.name, "Fade")
        XCTAssertEqual(fade.changed, ["fade = 0.35", "fade = 0.6"])
        XCTAssertEqual(try apply(PileTimeline.moveMarker("fade", to: 2, schedule: s), to: text).after.fade, 0)

        XCTAssertEqual((try? PileTimeline.moveMarker("end", to: 1, schedule: s).get()).map(\.name), nil)

        // An arrow moves a marker or a window as its drag does.
        XCTAssertEqual(try apply(PileTimeline.nudge(.beat("snap"), by: 0.1, schedule: s), to: text).after.snap, 4.06, accuracy: 1e-9)
        XCTAssertEqual(try apply(PileTimeline.nudge(window(1), by: -0.1, schedule: s), to: text).after.windows[1].land, 0.9, accuracy: 1e-9)
    }

    func testAPileWithNoFadeWrittenGainsOneFromItsMarker() throws {
        let text = try text().replacingOccurrences(of: "fade = 0.35\n", with: "")
        let s = try schedule(text)
        XCTAssertEqual(s.fade, 0.35)
        let edit = try PileTimeline.moveMarker("fade", to: s.until + 0.5, schedule: s).get()
        let made = try Editing.preview(edit, on: try SceneFile(text: text))
        XCTAssertEqual(made.value(at: "fade") as? Double, 0.5)
        XCTAssertEqual(try schedule(made.text).fadeEnd, s.until + 0.5, accuracy: 1e-9)
    }

    func testTheDocumentPaneNamesTheFiveCellsAndWhereEachComesFrom() throws {
        let file = try SceneFile(text: try text() + "\n[cells]\n\"tray\" = [0, 0, 100, 100]\n")
        var bindings = Bindings()
        bindings.cells = ["slots.0": [0, 0, 1, 1], "slots.1": [0, 0, 1, 1]]
        let cells = PileTimeline.cells(in: file, bindings: bindings)
        XCTAssertEqual(cells.map(\.name), ["slots.0", "slots.1", "slots.2", "slots.3", "tray"])
        XCTAssertEqual(cells.map(\.given), [.bindings, .bindings, .none, .none, .scene])
        XCTAssertEqual(PileTimeline.cellsNote(cells), "Bindings beside the movie give slots.2, slots.3: until then each is drawn as a stand-in.")
        bindings.cells["slots.2"] = [0, 0, 1, 1]
        bindings.cells["slots.3"] = [0, 0, 1, 1]
        XCTAssertEqual(PileTimeline.cellsNote(PileTimeline.cells(in: file, bindings: bindings)), "The pile's four slots and its tray are all given.")
    }

    func testAPilesPartsAreMovedNotRemovedAndAScenesAreNotAPilesWindows() {
        XCTAssertEqual(PileTimeline.unremovable.message, "A pile's windows and times are moved, not removed")
        XCTAssertNil(PileTimeline.window(of: .act(thing: "shape[0]", act: "fly", entry: nil)))
        XCTAssertNil(PileTimeline.window(of: .act(thing: "lands[0]", act: "fly", entry: nil)))
    }

    func testAPilesPartStaysSelectedWhileThePileHasIt() throws {
        let s = try schedule(try text())
        XCTAssertEqual(PileTimeline.resolved(window(3), schedule: s), window(3))
        XCTAssertNil(PileTimeline.resolved(window(6), schedule: s))
        XCTAssertEqual(PileTimeline.resolved(.beat("fade"), schedule: s), .beat("fade"))
        XCTAssertNil(PileTimeline.resolved(.beat("plug"), schedule: s))
        XCTAssertNil(PileTimeline.resolved(.still("a"), schedule: s))
        XCTAssertNil(PileTimeline.resolved(nil, schedule: s))
    }
}
