import LivenAppCore
import LivenKit
import XCTest

/// The note's round trip through the inspector's field, against the text of the examples.
final class NotingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func example(_ name: String) throws -> String {
        try String(contentsOf: package.appendingPathComponent("Examples/\(name).toml"), encoding: .utf8)
    }

    private func made(_ typed: String, _ address: SceneFile.Address, on text: String) throws -> String {
        try Editing.preview(Noting.edit(typed, of: address), on: try SceneFile(text: text)).text
    }

    func testANoteIsReadChangedAndPutBack() throws {
        let original = try example("hello")
        let file = try SceneFile(text: original)
        let was = "The numeral stands on the middle block; the check mark takes its place."
        XCTAssertEqual(Noting.text(of: "shape[3]", in: file), was)
        XCTAssertEqual(Noting.text(of: "shape[0]", in: file), "")
        XCTAssertEqual(Noting.edit("x", of: "shape[3]").name, "Note")

        // Typed again as it is, nothing changes.
        XCTAssertEqual(try made(was, "shape[3]", on: original), original)
        // Two lines replace the one, and only the comment changes.
        let two = try made("The numeral.\nIt counts the blocks.  \n\n", "shape[3]", on: original)
        XCTAssertEqual(two, original.replacingOccurrences(of: "# " + was + "\n", with: "# The numeral.\n# It counts the blocks.\n"))
        XCTAssertEqual(Noting.text(of: "shape[3]", in: try SceneFile(text: two)), "The numeral.\nIt counts the blocks.")
        // And the first note typed back gives the file as it was.
        XCTAssertEqual(try made(was, "shape[3]", on: two), original)
    }

    func testANoteIsAddedWhereThereWasNoneAndEmptiedAway() throws {
        let original = try example("hello")
        let added = try made("The first block.", "shape[0]", on: original)
        XCTAssertEqual(added, original.replacingOccurrences(of: "\n[[shape]]\nlike = \"block\"\ncolor = \"blue\"", with: "\n# The first block.\n[[shape]]\nlike = \"block\"\ncolor = \"blue\""))
        XCTAssertEqual(try made("", "shape[0]", on: added), original)
        XCTAssertEqual(try made("  \n", "shape[0]", on: added), original)
        // Emptying a note that is not there changes nothing.
        XCTAssertEqual(try made("", "shape[0]", on: original), original)
        // Emptied, the numeral's note goes with its line.
        let gone = try made("", "shape[3]", on: original)
        XCTAssertEqual(gone, original.replacingOccurrences(of: "# The numeral stands on the middle block; the check mark takes its place.\n", with: ""))
    }

    func testAGroupAndATrailingNoteAreNotedToo() throws {
        let original = try example("chirp")
        let file = try SceneFile(text: original)
        // A note the file writes after the header stays there while it is one line.
        XCTAssertEqual(Noting.text(of: "shape[1]", in: file), "out from the plug")
        let one = try made("out of the plug", "shape[1]", on: original)
        XCTAssertEqual(one, original.replacingOccurrences(of: "# out from the plug", with: "# out of the plug"))
        // A group with none gains one above its header, and loses it again.
        XCTAssertEqual(Noting.text(of: "group.cable", in: file), "")
        let noted = try made("The cable, from the Mac to the phone.", "group.cable", on: original)
        XCTAssertEqual(noted, original.replacingOccurrences(of: "[group.cable]\n", with: "# The cable, from the Mac to the phone.\n[group.cable]\n"))
        XCTAssertEqual(try made("", "group.cable", on: noted), original)
        // A cast member's use is an entry like any other.
        XCTAssertEqual(Noting.text(of: "shape[13]", in: try SceneFile(text: try made("The phone.", "shape[13]", on: original))), "The phone.")
    }

    func testWhatIsTypedIsTidied() {
        XCTAssertEqual(Noting.tidy("\n one \t\n\ntwo\n\n"), " one\n\ntwo")
        XCTAssertEqual(Noting.tidy("   "), "")
    }
}
