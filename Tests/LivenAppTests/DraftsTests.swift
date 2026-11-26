import Foundation
import LivenAppCore
import XCTest

final class DraftsTests: XCTestCase {
    private var root: URL!

    override func setUp() {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("drafts-\(UUID().uuidString)")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root)
    }

    func testNamesSkipWhatIsOpen() {
        XCTAssertEqual(Drafts.name(taken: []), "Untitled")
        XCTAssertEqual(Drafts.name(taken: ["chirp"]), "Untitled")
        XCTAssertEqual(Drafts.name(taken: ["Untitled"]), "Untitled 2")
        XCTAssertEqual(Drafts.name(taken: ["Untitled", "Untitled 2", "Untitled 4"]), "Untitled 3")
    }

    func testADraftIsWrittenInAFolderOfItsOwnAndRemovedWithIt() throws {
        let drafts = Drafts(root: root)
        let a = try drafts.make("size = [1080, 1920]\n", name: "Untitled")
        let b = try drafts.make("size = [1080, 1920]\n", name: "Untitled")
        XCTAssertEqual(a.lastPathComponent, "Untitled.liven")
        XCTAssertNotEqual(a.deletingLastPathComponent(), b.deletingLastPathComponent())
        XCTAssertTrue(drafts.contains(a))
        XCTAssertEqual(try String(contentsOf: a, encoding: .utf8), "size = [1080, 1920]\n")

        let beside = a.deletingLastPathComponent().appendingPathComponent("props", isDirectory: true)
        try FileManager.default.createDirectory(at: beside, withIntermediateDirectories: true)
        drafts.remove(a)
        XCTAssertFalse(FileManager.default.fileExists(atPath: a.deletingLastPathComponent().path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: b.path))
    }

    func testAFileElsewhereIsNoDraftAndIsLeft() throws {
        let drafts = Drafts(root: root)
        let elsewhere = root.deletingLastPathComponent().appendingPathComponent("scene-\(UUID().uuidString).liven")
        try "x".write(to: elsewhere, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: elsewhere) }
        XCTAssertFalse(drafts.contains(elsewhere))
        drafts.remove(elsewhere)
        XCTAssertTrue(FileManager.default.fileExists(atPath: elsewhere.path))
    }
}
