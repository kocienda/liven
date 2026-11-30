@testable import LivenAppCore
import LivenKit
import XCTest

/// Draw order by dragging a row among its siblings, over `Examples/chirp.toml`, whose top-level rows are
/// `group.cable` (shapes 0 to 5), the MacBook `shape[6]`, `group.terminal` (shapes 7 to 12) and the phone's use
/// `shape[13]`.
final class TimelineReorderingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var chirpURL: URL { package.appendingPathComponent("Examples/chirp.toml") }

    private func rows(_ file: SceneFile) throws -> [TimelineRow] {
        let scene = try XCTUnwrap(try loadDrawing(text: file.text, at: chirpURL) as? Scene)
        return TimelineRows.make(scene.schedule, file: file)
    }

    private func row(_ address: SceneFile.Address, _ rows: [TimelineRow]) throws -> TimelineRow {
        try XCTUnwrap(rows.first { $0.address == address })
    }

    /// The file after the drop, and where the dragged row went.
    private func drop(_ address: SceneFile.Address, _ place: TimelineReordering.Place, in file: SceneFile) throws -> (SceneFile, SceneFile.Address) {
        let rows = try rows(file)
        let (edit, moved) = try TimelineReordering.move(try row(address, rows), to: place, rows: rows, in: file).get()
        XCTAssertEqual(edit.name, "Reorder")
        var after = file
        try edit.make(&after)
        return (after, moved)
    }

    /// Each row's name, top down, which follows the thing wherever its address goes.
    private func names(_ file: SceneFile) throws -> [String] { try rows(file).map(\.name) }

    func testAShapesRowMovesItsEntry() throws {
        let file = try SceneFile(contentsOf: chirpURL)
        let before = try names(file)
        let (after, moved) = try drop("shape[6]", .after("group.terminal"), in: file)
        XCTAssertEqual(moved, "shape[12]")
        XCTAssertEqual(try rows(after).map(\.caption), ["group.cable"] + (0...5).map { "shape[\($0)]" } + ["group.terminal"] + (6...11).map { "shape[\($0)]" } + ["shape[12]", "shape[13]"])
        // The MacBook now draws after the terminal, over it; everything else keeps its order.
        var expected = before
        expected.insert(expected.remove(at: 7), at: 14)
        XCTAssertEqual(try names(after), expected)
        XCTAssertEqual(try row(moved, try rows(after)).name, "mac")
    }

    func testAGroupsRowMovesEveryEntryOfTheGroupTogether() throws {
        let file = try SceneFile(contentsOf: chirpURL)
        let terminal = try rows(file).filter { $0.parent == "group.terminal" }.map(\.name)
        let (after, moved) = try drop("group.terminal", .before("group.cable"), in: file)
        XCTAssertEqual(moved, "group.terminal")
        let rows = try rows(after)
        XCTAssertEqual(rows.map(\.caption).prefix(7), ["group.terminal"] + (0...5).map { "shape[\($0)]" })
        XCTAssertEqual(rows.filter { $0.parent == "group.terminal" }.map(\.name), terminal, "the group's shapes keep their order")
        XCTAssertEqual(rows.filter { $0.parent == "group.terminal" }.map(\.caption), (0...5).map { "shape[\($0)]" })
        XCTAssertEqual(rows.filter { $0.parent == "group.cable" }.map(\.caption), (6...11).map { "shape[\($0)]" })
        XCTAssertEqual(rows.last?.name, "phone")
    }

    func testACastMembersUseMovesAsOneEntry() throws {
        let file = try SceneFile(contentsOf: chirpURL)
        let (after, moved) = try drop("shape[13]", .before("group.cable"), in: file)
        XCTAssertEqual(moved, "shape[0]")
        XCTAssertEqual(after.value(at: "shape[0].cast-member") as? String, "phone")
        XCTAssertEqual(try rows(after).first?.name, "phone")
        // The draw order changed and nothing else did: the same entries, the same text in each.
        XCTAssertEqual(after.text.count, file.text.count)
    }

    func testARowMovesAmongTheRowsOfItsOwnGroup() throws {
        let file = try SceneFile(contentsOf: chirpURL)
        let cable = try rows(file).filter { $0.parent == "group.cable" }.map(\.name)
        let (after, moved) = try drop("shape[4]", .before("shape[1]"), in: file)
        XCTAssertEqual(moved, "shape[1]")
        var expected = cable
        expected.insert(expected.remove(at: 4), at: 1)
        XCTAssertEqual(try rows(after).filter { $0.parent == "group.cable" }.map(\.name), expected)
    }

    func testTheRefusals() throws {
        var file = try SceneFile(contentsOf: chirpURL)
        let rows = try rows(file)
        // Not among its siblings: into or out of a group is its `in`'s.
        XCTAssertThrowsError(try TimelineReordering.move(try row("shape[3]", rows), to: .before("shape[6]"), rows: rows, in: file).get()) { error in
            XCTAssertEqual("\(error)", "`shape[3]` moves among the rows of its own group: its `in` puts it in another")
        }
        // A locked row, by its own lock or its group's.
        try file.set(true, at: "group.cable.lock")
        let locked = try self.rows(file)
        for address: SceneFile.Address in ["group.cable", "shape[2]"] {
            XCTAssertThrowsError(try TimelineReordering.move(try row(address, locked), to: .after("group.terminal"), rows: locked, in: file).get()) { error in
                XCTAssertEqual("\(error)", "`\(address)` is locked: unlock it with its lock to move it")
            }
        }
        // A group with no shapes has no place in the draw order.
        let empty = try SceneFile(text: file.text + "\n[group.nothing]\nat = [0, 0]\n")
        let all = try self.rows(empty)
        XCTAssertThrowsError(try TimelineReordering.move(try row("group.nothing", all), to: .before("shape[6]"), rows: all, in: empty).get()) { error in
            XCTAssertEqual("\(error)", "`group.nothing` has no shapes in it, so it has no place in the draw order")
        }
    }

    func testWhereADraggedRowLands() throws {
        let file = try SceneFile(contentsOf: chirpURL)
        var rows = try rows(file)
        func place(_ address: SceneFile.Address, _ gap: Int, _ shown: [TimelineRow]? = nil) throws -> TimelineReordering.Place? {
            TimelineReordering.place(of: try row(address, rows), at: gap, in: shown ?? rows)
        }
        // Above the first row; between the cable's last shape and the MacBook, which is the MacBook's own place.
        XCTAssertEqual(try place("shape[13]", 0), .before("group.cable"))
        XCTAssertEqual(try place("shape[13]", 7), .before("shape[6]"))
        XCTAssertNil(try place("shape[6]", 7))
        XCTAssertNil(try place("shape[6]", 8))
        // Under the last row: after the phone's use, which is where the phone is.
        XCTAssertEqual(try place("shape[6]", rows.count), .after("shape[13]"))
        XCTAssertNil(try place("shape[13]", rows.count))
        // A shape of the cable lands among the cable's shapes, and nowhere outside the group.
        XCTAssertEqual(try place("shape[3]", 7), .after("shape[5]"))
        XCTAssertEqual(try place("shape[3]", 1), .before("shape[0]"))
        XCTAssertNil(try place("shape[3]", 8))
        XCTAssertNil(try place("shape[3]", 0))
        // Among the terminal's shapes the gap closes the terminal; with the terminal closed, the gap under its row
        // is the phone's.
        XCTAssertEqual(try place("group.cable", 9), .after("group.terminal"))
        let shown = TimelineRows.visible(rows, closed: ["group.terminal"])
        XCTAssertEqual(try place("group.cable", 9, shown), .before("shape[13]"))
        // A locked row lands nowhere.
        var locked = file
        try locked.set(true, at: "shape[6].lock")
        rows = try self.rows(locked)
        XCTAssertNil(try place("shape[6]", 0))
    }
}
