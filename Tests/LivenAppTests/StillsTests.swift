import LivenKit
import XCTest
@testable import LivenAppCore

/// A scene's named moments as the ruler changes them: added at the playhead, moved in the terms they are written in,
/// renamed and removed, each one edit against the text of a real scene.
final class StillsTests: XCTestCase {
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

    private func stills(of file: SceneFile) throws -> [SceneSchedule.Still] {
        try XCTUnwrap(try loadDrawing(text: file.text, at: helloURL) as? Scene).schedule.stills
    }

    func testAddStillNamesItAndStartsTheTable() throws {
        let file = try hello()
        XCTAssertEqual(Stills.names(in: file), [])
        XCTAssertEqual(Stills.freshName(in: file), "still")
        let add = Stills.add("still", at: 1.2345)
        XCTAssertEqual(add.name, "Add Still")
        let one = try made(add, on: file)
        XCTAssertEqual(one.value(at: "stills.still") as? Double, 1.23)
        XCTAssertTrue(one.text.contains("[stills]\nstill = 1.23\n"), one.text)
        XCTAssertEqual(try stills(of: one), [.init(name: "still", time: 1.23)])
        // The next is `still2`, then `still3`; a time before 0 is 0, and a whole second is written whole.
        XCTAssertEqual(Stills.freshName(in: one), "still2")
        let two = try made(Stills.add("still2", at: -3), on: one)
        XCTAssertEqual(two.value(at: "stills.still2") as? Int, 0)
        XCTAssertEqual(Stills.freshName(in: two), "still3")
        XCTAssertEqual(Stills.names(in: two), ["still", "still2"])
        XCTAssertEqual(try stills(of: two).map(\.name), ["still2", "still"])
        // No frame of the scene changes.
        let before = try loadDrawing(text: file.text, at: helloURL), after = try loadDrawing(text: two.text, at: helloURL)
        XCTAssertEqual(before.until, after.until)
        XCTAssertEqual(try before.image(at: 1.23, panels: []).dataProvider?.data as Data?, try after.image(at: 1.23, panels: []).dataProvider?.data as Data?)
        // Undone in one step: the edit path gives the file back whole.
        XCTAssertEqual(try Editing.preview(add, on: file).text, one.text)
    }

    func testANameIsLettersDigitsAndUnderscoreAndTakenOnce() throws {
        let file = try made(Stills.add("poster", at: 1), on: try hello())
        XCTAssertNil(Stills.refusal(of: "end_card2", in: file))
        XCTAssertNotNil(Stills.refusal(of: "", in: file))
        XCTAssertNotNil(Stills.refusal(of: "the end", in: file))
        XCTAssertNotNil(Stills.refusal(of: "a+1", in: file))
        XCTAssertNotNil(Stills.refusal(of: "a.b", in: file))
        XCTAssertEqual(Stills.refusal(of: "poster", in: file)?.message, "There is a still named `poster` already")
        XCTAssertNil(Stills.refusal(of: "poster", in: file, renaming: "poster"))
        XCTAssertThrowsError(try made(Stills.add("poster", at: 2), on: file))
        XCTAssertThrowsError(try made(Stills.add("no good", at: 2), on: file))
    }

    func testMoveKeepsTheTermsTheTimeIsWrittenIn() throws {
        var file = try hello()
        try file.set(1.0, at: "beats.land")
        try file.set(2, at: "stills.plain")
        try file.set("land", at: "stills.on_beat")
        try file.set("land+0.25", at: "stills.after")
        XCTAssertEqual(Stills.time(of: "plain", in: file), 2)
        XCTAssertEqual(Stills.time(of: "on_beat", in: file), 1)
        XCTAssertEqual(Stills.time(of: "after", in: file), 1.25)
        XCTAssertEqual(Stills.text(of: "after", in: file), "land+0.25")
        XCTAssertEqual(Stills.text(of: "plain", in: file), "2")

        let plain = try Stills.move("plain", by: 0.456, in: file).get()
        XCTAssertEqual(plain.name, "Move Still")
        XCTAssertEqual(try made(plain, on: file).value(at: "stills.plain") as? Double, 2.46)
        // On a beat it keeps the beat and gains an offset, so it still follows the beat.
        let onBeat = try made(try Stills.move("on_beat", by: 0.5, in: file).get(), on: file)
        XCTAssertEqual(onBeat.value(at: "stills.on_beat") as? String, "land+0.5")
        let back = try made(try Stills.move("after", by: -0.25, in: file).get(), on: file)
        XCTAssertEqual(back.value(at: "stills.after") as? String, "land")
        let before = try made(try Stills.move("after", by: -0.75, in: file).get(), on: file)
        XCTAssertEqual(before.value(at: "stills.after") as? String, "land-0.5")
        XCTAssertEqual(try stills(of: before).first { $0.name == "after" }?.time, 0.5)
        // Never before 0, whatever the terms.
        XCTAssertEqual(try made(try Stills.move("plain", by: -9, in: file).get(), on: file).value(at: "stills.plain") as? Int, 0)
        XCTAssertEqual(try made(try Stills.move("after", by: -9, in: file).get(), on: file).value(at: "stills.after") as? String, "land-1")
        // A still the file does not have, or one on a beat it does not write, is not moved.
        XCTAssertThrowsError(try Stills.move("none", by: 1, in: file).get())
        try file.set("nowhere+1", at: "stills.lost")
        XCTAssertNil(Stills.time(of: "lost", in: file))
        XCTAssertThrowsError(try Stills.move("lost", by: 1, in: file).get())
    }

    func testRenameChangesTheKeyInPlace() throws {
        var file = try hello()
        try file.set(1, at: "stills.first")
        try file.set(2, at: "stills.second")
        try file.set(3, at: "stills.third")
        let edit = try Stills.rename("second", to: "poster", in: file).get()
        XCTAssertEqual(edit.name, "Rename Still")
        let renamed = try made(edit, on: file)
        XCTAssertEqual(renamed.text, file.text.replacingOccurrences(of: "second = 2", with: "poster = 2"))
        XCTAssertEqual(try stills(of: renamed).map(\.name), ["first", "poster", "third"])
        // Its own name is no change; a name taken, a name that is none and a still that is not there are refused.
        XCTAssertEqual(try made(try Stills.rename("second", to: "second", in: file).get(), on: file).text, file.text)
        XCTAssertThrowsError(try Stills.rename("second", to: "third", in: file).get())
        XCTAssertThrowsError(try Stills.rename("second", to: "two words", in: file).get())
        XCTAssertThrowsError(try Stills.rename("none", to: "poster", in: file).get())
    }

    func testRemoveTakesTheKeyAndAddAfterItGivesTheFileBack() throws {
        let file = try hello()
        let one = try made(Stills.add("still", at: 1), on: file)
        let two = try made(Stills.add("still2", at: 2), on: one)
        let edit = try Stills.remove("still2", in: two).get()
        XCTAssertEqual(edit.name, "Remove Still")
        XCTAssertEqual(try made(edit, on: two).text, one.text)
        XCTAssertThrowsError(try Stills.remove("still2", in: one).get())
        // Without its last still the scene still reads.
        let none = try made(try Stills.remove("still", in: one).get(), on: one)
        XCTAssertEqual(Stills.names(in: none), [])
        XCTAssertEqual(try stills(of: none), [])
    }

    func testTheStillOnAFrameIsTheEarliestThatNamesIt() {
        let stills: [SceneSchedule.Still] = [.init(name: "a", time: 1), .init(name: "b", time: 1.01), .init(name: "c", time: 2.5)]
        XCTAssertEqual(Stills.still(onFrame: 30, of: stills, fps: 30)?.name, "a")
        XCTAssertEqual(Stills.still(onFrame: 75, of: stills, fps: 30)?.name, "c")
        XCTAssertNil(Stills.still(onFrame: 31, of: stills, fps: 30))
        XCTAssertNil(Stills.still(onFrame: 0, of: [], fps: 30))
    }
}
