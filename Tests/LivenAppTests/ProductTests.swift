import Foundation
import LivenAppCore
import XCTest

/// The folders an app keeps for itself are named from its product name: Liven's are where they always were, and
/// Liven-debug's are beside them, under its own name.
final class ProductTests: XCTestCase {
    func testAnAppIsNamedByItsBundleAndAnythingElseIsLiven() {
        let debug = URL(fileURLWithPath: "/tmp/.build/Debug/Liven-debug.app")
        XCTAssertEqual(Product.name(bundle: debug, info: ["CFBundleName": "Liven-debug"]), "Liven-debug")
        XCTAssertEqual(Product.name(bundle: URL(fileURLWithPath: "/tmp/Liven.app"), info: ["CFBundleName": "Liven"]), "Liven")
        // The command and the tests run from no app bundle, whatever an Info.plist beside them says.
        XCTAssertEqual(Product.name(bundle: URL(fileURLWithPath: "/usr/local/bin"), info: ["CFBundleName": "xctest"]), "Liven")
        XCTAssertEqual(Product.name(bundle: debug, info: nil), "Liven")
        XCTAssertEqual(Product.name(bundle: debug, info: ["CFBundleName": ""]), "Liven")
        XCTAssertEqual(Product.name, "Liven")
    }

    func testTheReleaseAppsFoldersAreWhereTheyWere() {
        XCTAssertTrue(Drafts().root.path.hasSuffix("Library/Application Support/Liven/Drafts"))
        XCTAssertTrue(TranscriptStore.standardRoot.path.hasSuffix("Library/Application Support/Liven/Transcripts"))
        XCTAssertTrue(ClaudeCode.workFolder().path.hasSuffix("Library/Application Support/Liven/Claude"))
        let session = UUID(uuidString: "8F6DDE47-20E5-4BB6-BC62-05D36B72ADE4")!
        XCTAssertEqual(ClaudeCode.pictures(session: session, in: URL(fileURLWithPath: "/private/var/tmp")).path,
                       "/private/var/tmp/Liven/8f6dde47-20e5-4bb6-bc62-05d36b72ade4")
    }

    func testTheDebugAppKeepsItsOwnFolders() throws {
        let name = "Liven-debug"
        XCTAssertTrue(Drafts.standardRoot(product: name).path.hasSuffix("Library/Application Support/Liven-debug/Drafts"))
        XCTAssertTrue(TranscriptStore.standardRoot(product: name).path.hasSuffix("Library/Application Support/Liven-debug/Transcripts"))
        XCTAssertTrue(ClaudeCode.workFolder(product: name).path.hasSuffix("Library/Application Support/Liven-debug/Claude"))

        // Its temporary pictures too, so clearing one app's leaves the other's.
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent("product-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: temporary) }
        let session = UUID()
        let debug = ClaudeCode.pictures(session: session, in: temporary, product: name)
        let release = ClaudeCode.pictures(session: session, in: temporary)
        XCTAssertEqual(debug.deletingLastPathComponent().lastPathComponent, "Liven-debug")
        try FileManager.default.createDirectory(at: debug, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: release, withIntermediateDirectories: true)
        ClaudeCode.discardAllPictures(in: temporary, product: name)
        XCTAssertFalse(FileManager.default.fileExists(atPath: debug.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: release.path))
    }
}
