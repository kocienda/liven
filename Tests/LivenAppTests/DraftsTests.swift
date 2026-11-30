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

    func testDraftsOnDiskAreListedOldestFirstLessThoseHeld() throws {
        let drafts = Drafts(root: root)
        XCTAssertEqual(drafts.all(), [])
        let a = try drafts.make("a\n")
        let b = try drafts.make("b\n", ext: "json")
        // What is beside a draft's scene is no scene, and a folder with none is no draft.
        try "{}".write(to: a.deletingLastPathComponent().appendingPathComponent("Untitled.words.json"), atomically: true, encoding: .utf8)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("empty"), withIntermediateDirectories: true)
        let made = Date(timeIntervalSince1970: 1_000_000)
        try FileManager.default.setAttributes([.creationDate: made], ofItemAtPath: b.deletingLastPathComponent().path)
        try FileManager.default.setAttributes([.creationDate: made.addingTimeInterval(60)], ofItemAtPath: a.deletingLastPathComponent().path)
        XCTAssertEqual(drafts.all().map(\.standardizedFileURL), [b, a].map(\.standardizedFileURL))
        XCTAssertEqual(drafts.unheld(by: [b]).map(\.standardizedFileURL), [a.standardizedFileURL])
    }

    func testADraftAnOlderBuildNumberedIsStillFound() throws {
        let drafts = Drafts(root: root)
        let folder = root.appendingPathComponent("old", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let scene = folder.appendingPathComponent("Untitled 2.liven")
        try "x".write(to: scene, atomically: true, encoding: .utf8)
        XCTAssertEqual(drafts.all().map(\.standardizedFileURL), [scene.standardizedFileURL])
    }

    func testADraftAnotherRunningAppClaimedIsLeftAndADeadClaimCountsForNothing() throws {
        let drafts = Drafts(root: root)
        let a = try drafts.make("a\n")
        drafts.claim(a)
        XCTAssertFalse(drafts.isClaimedElsewhere(a))
        // Process 1 is always running; this test is not it.
        drafts.claim(a, pid: 1)
        XCTAssertTrue(drafts.isClaimedElsewhere(a))
        XCTAssertEqual(drafts.unheld(by: []), [])
        // No process has an id this large.
        drafts.claim(a, pid: Int32.max - 1)
        XCTAssertFalse(drafts.isClaimedElsewhere(a))
        XCTAssertEqual(drafts.unheld(by: []).map(\.standardizedFileURL), [a.standardizedFileURL])
    }

    func testADraftIsWrittenInAFolderOfItsOwnAndRemovedWithIt() throws {
        let drafts = Drafts(root: root)
        let a = try drafts.make("size = [1080, 1920]\n")
        let b = try drafts.make("size = [1080, 1920]\n")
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
