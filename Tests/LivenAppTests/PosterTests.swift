import LivenKit
import XCTest
@testable import LivenAppCore

/// A movie's poster frame as Score ▸ Set Poster Frame at Playhead and Clear Poster Frame write it, against the text of
/// a real movie, and what the engine reads from it.
final class PosterTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var helloURL: URL { package.appendingPathComponent("Examples/hello.toml") }

    private func hello() throws -> SceneFile {
        try SceneFile(text: try String(contentsOf: helloURL, encoding: .utf8))
    }

    private func made(_ edit: Edit, on file: SceneFile) throws -> SceneFile {
        var f = file
        try edit.make(&f)
        return f
    }

    private func poster(of file: SceneFile) throws -> Double? {
        try loadDrawing(text: file.text, at: helloURL).poster
    }

    func testSetPosterWritesSecondsAwayFromAMarker() throws {
        let file = try hello()
        XCTAssertNil(Poster.text(in: file))
        XCTAssertNil(try poster(of: file))
        let set = Poster.set(at: 2.6789, fps: 30, in: file)
        XCTAssertEqual(set.name, "Set Poster Frame")
        let one = try made(set, on: file)
        XCTAssertEqual(one.value(at: "poster") as? Double, 2.68)
        XCTAssertEqual(Poster.text(in: one), "2.68")
        XCTAssertEqual(Poster.time(in: one), 2.68)
        XCTAssertEqual(try poster(of: one), 2.68)
        // Set again, it moves; it is never before 0.
        let two = try made(Poster.set(at: -1, fps: 30, in: one), on: one)
        XCTAssertEqual(two.value(at: "poster") as? Int, 0)
    }

    func testSetPosterOnAMarkerNamesTheMarker() throws {
        let file = try hello()
        // `answer` is at 2.1; within half a frame it is the marker's name, so it follows the marker.
        let one = try made(Poster.set(at: 2.11, fps: 30, in: file), on: file)
        XCTAssertEqual(one.value(at: "poster") as? String, "answer")
        XCTAssertEqual(Poster.time(in: one), 2.1)
        XCTAssertEqual(try poster(of: one), 2.1)
        // Past half a frame it is seconds.
        let two = try made(Poster.set(at: 2.13, fps: 30, in: file), on: file)
        XCTAssertEqual(two.value(at: "poster") as? Double, 2.13)
    }

    func testClearPosterTakesItOut() throws {
        let one = try made(Poster.set(at: 1, fps: 30, in: try hello()), on: try hello())
        let cleared = try made(Poster.clear, on: one)
        XCTAssertNil(cleared.value(at: "poster"))
        XCTAssertEqual(cleared.text, try hello().text)
    }

    func testTheFlagMovesInTheTermsItIsWrittenInAndDeleteClearsIt() throws {
        let file = try hello()
        // No poster: nothing to move or remove, and the flag's part is dropped.
        if case .success = Poster.move(by: 1, in: file) { XCTFail("moved a poster the movie does not write") }
        if case .success = Poster.remove(in: file) { XCTFail("removed a poster the movie does not write") }
        XCTAssertNil(TimelinePart.poster.resolved(rows: [], beats: [], poster: nil, selection: Selection()))
        XCTAssertEqual(TimelinePart.poster.resolved(rows: [], beats: [], poster: 1, selection: Selection()), .poster)

        // On a marker, a drag keeps the marker and writes the offset; in seconds, it stays seconds, never before 0.
        let marked = try made(Poster.set(at: 2.1, fps: 30, in: file), on: file)
        let dragged = try made(try Poster.move(by: 0.25, in: marked).get(), on: marked)
        XCTAssertEqual(dragged.value(at: "poster") as? String, "answer+0.25")
        XCTAssertEqual(Poster.time(in: dragged), 2.35)
        let seconds = try made(Poster.set(at: 1, fps: 30, in: file), on: file)
        let nudged = try made(try TimelineParts.nudge(.poster, by: -5, rows: [], in: seconds).get(), on: seconds)
        XCTAssertEqual(Poster.time(in: nudged), 0)

        // Delete with the flag selected is Clear Poster Frame.
        let removed = try TimelineParts.remove(.poster, in: seconds).get()
        XCTAssertEqual(removed.name, "Clear Poster Frame")
        XCTAssertNil(try made(removed, on: seconds).value(at: "poster"))
    }

    func testABadPosterIsRefused() throws {
        var file = try hello()
        try file.set("nowhere", at: SceneFile.Address([.key("poster")]))
        XCTAssertThrowsError(try loadDrawing(text: file.text, at: helloURL))
    }
}
