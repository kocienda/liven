import XCTest
@testable import LivenAppCore

/// The File menu's table: what the Export submenu holds and in what order, the exports' key equivalents, and that the
/// library is not chosen from File.
final class FileMenuTests: XCTestCase {
    /// Eight items of its own, which Open Recent makes nine: the brief's File menu, Import… on the chord ⌥⇧⌘I.
    func testTheMenuIsTheEightCommandsInOrder() {
        XCTAssertEqual(FileMenu.Command.allCases, [.new, .newCastMember, .open, .close, .save, .saveAs, .importFile, .export])
        XCTAssertEqual(FileMenu.Command.allCases.count + 1, 9, "with Open Recent")
        XCTAssertEqual(FileMenu.Command.importFile.title, "Import…")
        let chord = FileMenu.Command.importFile
        XCTAssertEqual([chord.key, chord.shift ? "shift" : "", chord.option ? "option" : ""], ["i", "shift", "option"])
    }

    func testTheExportSubmenuHoldsTheSevenExportsInOrder() {
        XCTAssertEqual(FileMenu.Export.menuTitle, "Export")
        XCTAssertEqual(FileMenu.Export.allCases.map(\.title),
                       ["Video…", "Frames…", "Frame…", "Stills…", "Shots…", "Storyboard…", "Folder…"])
        XCTAssertEqual(FileMenu.Command.export.title, "Export")
        XCTAssertEqual(FileMenu.Command.allCases.last, .export)
    }

    func testTheFirstThreeExportsKeepTheirKeys() {
        func keys(_ export: FileMenu.Export) -> [String] {
            [export.key, export.shift ? "shift" : "", export.option ? "option" : ""]
        }
        XCTAssertEqual(keys(.video), ["e", "", ""])
        XCTAssertEqual(keys(.frames), ["e", "shift", ""])
        XCTAssertEqual(keys(.frame), ["e", "", "option"])
        for export in [FileMenu.Export.stills, .shots, .storyboard, .folder] {
            XCTAssertEqual(keys(export), ["", "", ""], export.title)
        }
    }

    func testTheLibraryIsNotChosenFromFile() {
        for command in FileMenu.Command.allCases {
            XCTAssertFalse(command.title.contains("Library"), command.title)
        }
    }

    func testCloseFollowsOpen() {
        let commands = FileMenu.Command.allCases
        let open = commands.firstIndex(of: .open)
        XCTAssertNotNil(open)
        XCTAssertEqual(open.map { commands[$0 + 1] }, .close)
    }

    func testNoTwoItemsShareAKeyEquivalent() {
        var seen = Set<String>()
        let all = FileMenu.Command.allCases.map { ($0.key, $0.shift, $0.option) }
            + FileMenu.Export.allCases.map { ($0.key, $0.shift, $0.option) }
        for (key, shift, option) in all where !key.isEmpty {
            let chord = "\(key)\(shift ? "+shift" : "")\(option ? "+option" : "")"
            XCTAssertTrue(seen.insert(chord).inserted, chord)
        }
    }
}
