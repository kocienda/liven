import CoreGraphics
import Foundation
@testable import LivenAppCore
import Underling
import XCTest

final class AttachingTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("attaching-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// The short take the recognizer is tested on.
    private var take: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("UnderlingTests/Fixtures/example.wav")
    }

    private func write(_ name: String, _ text: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testTheRoleUnderATileAndTheOfferOverTheStrip() {
        let script = Attachment(kind: .text, url: URL(fileURLWithPath: "/w/narration.txt"))
        let take = Attachment(kind: .audio, url: URL(fileURLWithPath: "/w/take.m4a"))
        let still = Attachment(kind: .image, url: URL(fileURLWithPath: "/w/still.png"))
        XCTAssertEqual([script, take, still].map(Attaching.role(of:)), ["Narration", "Narration", "Reference"])
        let url = { URL(fileURLWithPath: "/w/" + $0) }
        XCTAssertEqual(Attaching.offer(for: [url("narration.txt")]), "Narration from narration.txt")
        XCTAssertEqual(Attaching.offer(for: [url("take.m4a")]), "Narration from take.m4a")
        XCTAssertEqual(Attaching.offer(for: [url("still.png")]), "Reference picture")
        XCTAssertEqual(Attaching.offer(for: [url("bundle.zip")]), "bundle.zip can’t be attached: drop it on the text to link it")
        XCTAssertEqual(Attaching.offer(for: [url("take.m4a"), url("still.png")]), "Narration from take.m4a · Reference picture")
        XCTAssertTrue(Attaching.refusal(url("bundle.zip")).hasPrefix("bundle.zip can’t be attached"))
        XCTAssertTrue(Attaching.refusal(url("bundle.zip")).contains("Link it instead"))
    }

    func testAScriptIsTakenAsText() async throws {
        for name in ["narration.txt", "script.md"] {
            let url = try write(name, "Every scene starts with a single word.")
            let attachment = await Attaching.attachment(for: url)
            XCTAssertEqual(attachment?.kind, .text, name)
            XCTAssertEqual(attachment?.name, name)
            XCTAssertEqual(attachment?.path, url.path)
        }
    }

    func testATakeIsTakenAsAudioByItsSoundNotItsName() async throws {
        let attachment = await Attaching.attachment(for: take)
        XCTAssertEqual(attachment?.kind, .audio)
        XCTAssertEqual(attachment?.name, "example.wav")
        // The same recording under a name that says nothing is still a take.
        let renamed = folder.appendingPathComponent("take")
        try FileManager.default.copyItem(at: take, to: renamed)
        let unnamed = await Attaching.attachment(for: renamed)
        XCTAssertEqual(unnamed?.kind, .audio)
    }

    /// A picture ImageIO reads is taken as an image, which goes with the prompt as a reference.
    func testAPictureIsTakenAsAReference() async throws {
        let ctx = try XCTUnwrap(CGContext(data: nil, width: 4, height: 3, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let png = try XCTUnwrap(ctx.makeImage().flatMap { PromptFrame.png($0) })
        let url = folder.appendingPathComponent("board.png")
        try png.write(to: url)
        let attachment = await Attaching.attachment(for: url)
        XCTAssertEqual(attachment?.kind, .image)
        XCTAssertEqual(attachment?.name, "board.png")
        XCTAssertFalse(Narrating.narrates([try XCTUnwrap(attachment)]), "a picture never becomes the narration")
    }

    func testWhatHasNoWordsAndNoSoundIsRefused() async throws {
        let noise = try write("take.wav", "not a recording")
        let picture = try write("still.png", "not a picture either")
        let archive = try write("bundle.zip", "zip")
        for url in [noise, picture, archive, folder!, folder.appendingPathComponent("missing.txt")] {
            let attachment = await Attaching.attachment(for: url)
            XCTAssertNil(attachment, url.lastPathComponent)
        }
        XCTAssertEqual(Attaching.refusal(picture),
                       "still.png can’t be attached: the strip takes a script, a take or a picture. Link it instead.")
    }
}
