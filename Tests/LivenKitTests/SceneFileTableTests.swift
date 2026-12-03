@testable import LivenKit
import XCTest

/// A table's whole section inserted, removed and moved in a scene file: its header, its key lines, every table and
/// array of tables under it and the note above it travel together, and nothing else in the text changes.
final class SceneFileTableTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func example() throws -> String {
        try String(contentsOf: package.appendingPathComponent("Examples/shots.liven"), encoding: .utf8)
    }

    /// The text from the line that starts with `from` up to the line that starts with `to`, or to the end.
    private func stretch(_ text: String, from: String, to: String?) throws -> Range<String.Index> {
        let start = try XCTUnwrap(text.range(of: "\n" + from)).lowerBound
        let lower = text.index(after: start)
        guard let to else { return lower..<text.endIndex }
        let end = try XCTUnwrap(text.range(of: "\n" + to, range: lower..<text.endIndex)).lowerBound
        return lower..<text.index(after: end)
    }

    private let three = """
    size = [100, 100]

    # About a.
    [shot.a]
    kind = "graphic"  # the first

    [[shot.a.shape]]
    kind = "rect"

    [shot.a.group.g]
    at = [1, 2]

    # About b,
    # on two lines.
    [shot.b]
    kind = "camera"

    [shot.c]
    kind = "graphic"

    [[shot.c.shape]]
    kind = "disc"

    """

    func testRemovingAShotTakesItsWholeSectionAndNothingElse() throws {
        let text = try example()
        var file = try SceneFile(text: text)
        try file.removeTable(at: "shot.numbers")
        // Its note, its header and keys and every `[[shot.numbers.shape]]`, with the blank line after them.
        let gone = try stretch(text, from: "# The numbers stand on the left half", to: "# A line over the speaker")
        var expected = text
        expected.removeSubrange(gone)
        XCTAssertEqual(file.text, expected)
        XCTAssertTrue(text[gone].contains("[[shot.numbers.shape]]"))
        XCTAssertFalse(file.text.contains("shot.numbers"))
        XCTAssertEqual(file.keys(at: "shot"), ["open", "hello", "quiet", "back", "close"])
        // The scene still reads as a movie with shots of five shots.
        XCTAssertEqual((file.value(at: "shot.quiet.kind") as? String), "overlay")
    }

    func testRemovingTheLastSectionTakesTheBlankLineBeforeIt() throws {
        var file = try SceneFile(text: three)
        try file.removeTable(at: "shot.c")
        XCTAssertEqual(file.text, String(three[..<three.range(of: "\n[shot.c]")!.lowerBound]))
        // In a file that does not end its last line, what is left does not end its last line either.
        let open = String(three.dropLast())
        var unended = try SceneFile(text: open)
        try unended.removeTable(at: "shot.c")
        XCTAssertEqual(unended.text, String(three[..<three.range(of: "\n\n[shot.c]")!.lowerBound]))
        // A section between two others leaves one blank line between them.
        var middle = try SceneFile(text: three)
        try middle.removeTable(at: "shot.b")
        XCTAssertEqual(middle.text, three.replacingOccurrences(of: "# About b,\n# on two lines.\n[shot.b]\nkind = \"camera\"\n\n", with: ""))
    }

    func testMovingAShotExchangesTheSectionsAndMovingBackRestoresTheText() throws {
        var file = try SceneFile(text: three)
        try file.moveTable(at: "shot.c", before: "shot.a")
        XCTAssertEqual(file.keys(at: "shot"), ["c", "a", "b"])
        XCTAssertEqual(file.text, """
        size = [100, 100]

        [shot.c]
        kind = "graphic"

        [[shot.c.shape]]
        kind = "disc"

        # About a.
        [shot.a]
        kind = "graphic"  # the first

        [[shot.a.shape]]
        kind = "rect"

        [shot.a.group.g]
        at = [1, 2]

        # About b,
        # on two lines.
        [shot.b]
        kind = "camera"

        """)
        try file.moveTable(at: "shot.c", after: "shot.b")
        XCTAssertEqual(file.text, three)
        // A note travels with its section, and a section moved between two keeps one blank line on each side.
        try file.moveTable(at: "shot.b", before: "shot.a")
        XCTAssertEqual(file.keys(at: "shot"), ["b", "a", "c"])
        XCTAssertTrue(file.text.hasPrefix("size = [100, 100]\n\n# About b,\n# on two lines.\n[shot.b]\nkind = \"camera\"\n\n# About a.\n[shot.a]\n"))
        try file.moveTable(at: "shot.b", after: "shot.a")
        XCTAssertEqual(file.text, three)
        try file.moveTable(at: "shot.a", after: "shot.b")
        XCTAssertEqual(file.keys(at: "shot"), ["b", "a", "c"])
        XCTAssertEqual((file.value(at: "shot.a.shape") as? [[String: Any]])?.count, 1)
        try file.moveTable(at: "shot.a", before: "shot.b")
        XCTAssertEqual(file.text, three)
        // Where it already stands, nothing is written.
        try file.moveTable(at: "shot.a", before: "shot.b")
        try file.moveTable(at: "shot.c", after: "shot.b")
        XCTAssertEqual(file.text, three)
    }

    func testMovingAShotOfTheExampleAndBackRestoresItCharacterForCharacter() throws {
        let text = try example()
        var file = try SceneFile(text: text)
        try file.moveTable(at: "shot.numbers", before: "shot.hello")
        XCTAssertEqual(file.keys(at: "shot"), ["open", "numbers", "hello", "quiet", "back", "close"])
        XCTAssertEqual(file.text.count, text.count)
        try file.moveTable(at: "shot.numbers", before: "shot.quiet")
        XCTAssertEqual(file.text, text)
        try file.moveTable(at: "shot.open", after: "shot.close")
        XCTAssertEqual(file.keys(at: "shot"), ["hello", "numbers", "quiet", "back", "close", "open"])
        try file.moveTable(at: "shot.open", before: "shot.hello")
        XCTAssertEqual(file.text, text)
    }

    func testMovingInAFileThatDoesNotEndItsLastLineKeepsItSo() throws {
        let open = String(three.dropLast())
        var file = try SceneFile(text: open)
        try file.moveTable(at: "shot.c", before: "shot.b")
        XCTAssertEqual(file.keys(at: "shot"), ["a", "c", "b"])
        XCTAssertTrue(file.text.hasSuffix("[shot.b]\nkind = \"camera\""))
        try file.moveTable(at: "shot.c", after: "shot.b")
        XCTAssertEqual(file.text, open)
    }

    func testInsertingATableAfterASectionAndAtTheEnd() throws {
        var file = try SceneFile(text: three)
        try file.insertTable("shot.new", pairs: [("kind", "camera"), ("note", "A new shot")], after: "shot.a")
        XCTAssertEqual(file.keys(at: "shot"), ["a", "new", "b", "c"])
        XCTAssertEqual(file.text, three.replacingOccurrences(of: "at = [1, 2]\n\n", with: "at = [1, 2]\n\n[shot.new]\nkind = \"camera\"\nnote = \"A new shot\"\n\n"))
        // At the file's end, after the last section and one blank line.
        var end = try SceneFile(text: three)
        try end.insertTable("shot.last", pairs: [("kind", "graphic"), ("length", 2.0)], after: nil)
        XCTAssertEqual(end.text, three + "\n[shot.last]\nkind = \"graphic\"\nlength = 2\n")
        var after = try SceneFile(text: three)
        try after.insertTable("shot.last", pairs: [("kind", "graphic")], after: "shot.c")
        XCTAssertEqual(after.text, three + "\n[shot.last]\nkind = \"graphic\"\n")
        // A file that does not end its last line still does not.
        var unended = try SceneFile(text: String(three.dropLast()))
        try unended.insertTable("shot.last", pairs: [("kind", "graphic")], after: nil)
        XCTAssertEqual(unended.text, three + "\n[shot.last]\nkind = \"graphic\"")
        // A file that already ends in a blank line gets no second one; an empty file gets the table alone.
        var spaced = try SceneFile(text: three + "\n")
        try spaced.insertTable("shot.last", pairs: [("kind", "graphic")], after: nil)
        XCTAssertEqual(spaced.text, three + "\n[shot.last]\nkind = \"graphic\"\n")
        var empty = try SceneFile(text: "")
        try empty.insertTable("shots", pairs: [("scrim", 0.5)], after: nil)
        XCTAssertEqual(empty.text, "[shots]\nscrim = 0.5\n")
        // The example takes a shot after its last and still reads.
        var scene = try SceneFile(text: try example())
        try scene.insertTable("shot.more", pairs: [("kind", "graphic"), ("length", 1.0)], after: "shot.close")
        XCTAssertEqual(scene.keys(at: "shot")?.last, "more")
        XCTAssertTrue(scene.text.hasSuffix("\n\n[shot.more]\nkind = \"graphic\"\nlength = 1\n"))
    }

    func testWhatIsNotOneSectionIsRefusedAndTheTextIsUnchanged() throws {
        func refused(_ text: String, _ expect: String, _ edit: (inout SceneFile) throws -> Void, line: UInt = #line) throws {
            var file = try SceneFile(text: text)
            XCTAssertThrowsError(try edit(&file), line: line) { XCTAssertEqual("\($0)", expect, line: line) }
            XCTAssertEqual(file.text, text, line: line)
        }
        // A section written in two places.
        let apart = "[shot.a]\nkind = \"graphic\"\n\n[shot.b]\nkind = \"camera\"\n\n[[shot.a.shape]]\nkind = \"rect\"\n"
        let twice = "`shot.a`: is written in more than one place: move it in the text"
        try refused(apart, twice) { try $0.removeTable(at: "shot.a") }
        try refused(apart, twice) { try $0.moveTable(at: "shot.a", after: "shot.b") }
        try refused(apart, twice) { try $0.moveTable(at: "shot.b", before: "shot.a") }
        try refused(apart, twice) { try $0.insertTable("shot.c", pairs: [("kind", "camera")], after: "shot.a") }
        // An inline table, and a table written by dotted keys.
        let inline = "[shot]\na = { kind = \"graphic\" }\n\n[shot.b]\nkind = \"camera\"\n"
        try refused(inline, "`shot.a`: is written as an inline table: edit it in the text") { try $0.removeTable(at: "shot.a") }
        try refused(inline, "`shot.a`: is written as an inline table: edit it in the text") { try $0.moveTable(at: "shot.a", after: "shot.b") }
        let dotted = "[shot]\na.kind = \"graphic\"\n\n[shot.b]\nkind = \"camera\"\n"
        try refused(dotted, "`shot.a`: is written by dotted keys: edit it in the text") { try $0.removeTable(at: "shot.a") }
        // An address that names nothing, a value, an array of tables and an element.
        try refused(three, "`shot.z`: the file has nothing there") { try $0.removeTable(at: "shot.z") }
        try refused(three, "`shot.z`: the file has nothing there") { try $0.moveTable(at: "shot.z", before: "shot.a") }
        try refused(three, "`shot.z`: the file has nothing there") { try $0.moveTable(at: "shot.a", before: "shot.z") }
        try refused(three, "`shot.z`: the file has nothing there") { try $0.insertTable("shot.n", pairs: [], after: "shot.z") }
        try refused(three, "`size`: is not a table") { try $0.removeTable(at: "size") }
        try refused(three, "`shot.a.shape`: is an array of tables, not a table") { try $0.removeTable(at: "shot.a.shape") }
        try refused(three, "`shot.a.shape[0]`: a table is named by keys alone") { try $0.removeTable(at: "shot.a.shape[0]") }
        // A table the file has already, and a table moved beside itself or its own part.
        try refused(three, "`shot.b`: the file has one already") { try $0.insertTable("shot.b", pairs: [], after: nil) }
        try refused(three, "`shot.a`: cannot be moved beside `shot.a`, which is itself or holds it or is held by it") { try $0.moveTable(at: "shot.a", before: "shot.a") }
        try refused(three, "`shot.a`: cannot be moved beside `shot.a.group.g`, which is itself or holds it or is held by it") { try $0.moveTable(at: "shot.a", after: "shot.a.group.g") }
    }
}
