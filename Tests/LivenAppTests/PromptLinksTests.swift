import CoreGraphics
import Foundation
import ImageIO
@testable import LivenAppCore
import Underling
import UniformTypeIdentifiers
import XCTest

/// What each connection is sent of a prompt's links: the paths through Claude Code, the words and pictures through the
/// API, and every link that cannot go refused at once.
final class PromptLinksTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-links-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func file(_ name: String, _ text: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func prompt(_ urls: URL...) -> String {
        "look at " + urls.map(UnderlingLinks.text(for:)).joined(separator: " and ") + " please"
    }

    /// A PNG of `width` by `height` of noise, so it does not compress away.
    private func picture(_ name: String, width: Int, height: Int) throws -> URL {
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(red: 0.2, green: 0.5, blue: 0.8, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try XCTUnwrap(context.makeImage())
        let url = folder.appendingPathComponent(name)
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return url
    }

    func testThroughClaudeCodeEveryLinkIsItsPathAndNothingIsRead() throws {
        let notes = try file("notes.md", "hello")
        let sub = folder.appendingPathComponent("sub dir")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        let sent = try PromptLinks.read(prompt(notes, sub), connection: .claudeCode)
        XCTAssertEqual(sent.text, "look at `\(notes.path)` and `\(sub.path)` please")
        XCTAssertEqual(sent.files.map(\.kind), [.named, .named])
        XCTAssertEqual(sent.files.map(\.url.path), [notes.path, sub.path])
    }

    func testALinkToNothingIsRefusedThroughEither() throws {
        let gone = try file("gone.txt", "x")
        try FileManager.default.removeItem(at: gone)
        for connection in AIConnectionKind.allCases {
            XCTAssertThrowsError(try PromptLinks.read(prompt(gone), connection: connection)) { error in
                XCTAssertEqual((error as? PromptLinks.Problems)?.problems, ["`gone.txt` is linked, but nothing is there now."])
            }
        }
    }

    func testThroughTheAPIATextFileGoesAsItsWords() throws {
        let notes = try file("notes.md", "# Notes\n\nthe words\n")
        let sent = try PromptLinks.read(prompt(notes), connection: .anthropicAPI)
        XCTAssertEqual(sent.files, [PromptLinks.Linked(url: notes, kind: .text("# Notes\n\nthe words\n"))])
    }

    func testThroughTheAPIALargePictureIsScaledToTheLongestSide() throws {
        let big = try picture("big.png", width: 4000, height: 3000)
        let sent = try PromptLinks.read(prompt(big), connection: .anthropicAPI)
        guard case .picture(let data, let mediaType) = try XCTUnwrap(sent.files.first).kind else { return XCTFail("not a picture") }
        XCTAssertEqual(mediaType, "image/png")
        let source = try XCTUnwrap(CGImageSourceCreateWithData(data as CFData, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(image.width, 2576)
        XCTAssertEqual(image.height, 1932)
    }

    func testThroughTheAPIAZipAndAFolderAreRefusedTogether() throws {
        let zip = folder.appendingPathComponent("bundle.zip")
        try Data([0x50, 0x4B, 0x03, 0x04, 0x00, 0x00, 0x08, 0x00]).write(to: zip)
        let sub = folder.appendingPathComponent("parts")
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        XCTAssertThrowsError(try PromptLinks.read(prompt(zip, sub), connection: .anthropicAPI)) { error in
            let problems = error as? PromptLinks.Problems
            XCTAssertEqual(problems?.problems, [
                "`bundle.zip` is neither text nor a picture, which is all the Anthropic API connection can read.",
                "`parts` is a folder, which the Anthropic API connection cannot read; Claude Code can.",
            ])
            XCTAssertTrue(problems?.description.hasPrefix("The prompt links 2 files that cannot be sent, so nothing was sent:") == true)
        }
    }

    func testThroughTheAPITextOver256KBIsRefused() throws {
        let long = try file("long.txt", String(repeating: "word ", count: 300 * 1024 / 5))
        XCTAssertThrowsError(try PromptLinks.read(prompt(long), connection: .anthropicAPI)) { error in
            XCTAssertEqual((error as? PromptLinks.Problems)?.problems, ["`long.txt` is more than 256 KB of text."])
        }
    }

    /// A chip opens a scene as a document, a cast member as one, and anything else as the Finder would.
    func testWhatAChipOpens() throws {
        let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples")
        XCTAssertEqual(LinkOpening.target(of: examples.appendingPathComponent("fireworks.liven")), .scene)
        XCTAssertEqual(LinkOpening.target(of: examples.appendingPathComponent("hello.toml")), .scene)
        XCTAssertEqual(LinkOpening.target(of: examples.appendingPathComponent("props/phone.toml")), .castMember)
        XCTAssertEqual(LinkOpening.target(of: try picture("p.png", width: 4, height: 4)), .other)
        XCTAssertEqual(LinkOpening.target(of: folder), .other)
    }

    func testAMentionInsideAPathIsBlanked() throws {
        let odd = folder.appendingPathComponent("#hello !fly")
        let text = "put " + UnderlingLinks.text(for: odd) + " #there"
        let bare = PromptLinks.blanked(text)
        XCTAssertEqual((bare as NSString).length, (text as NSString).length)
        XCTAssertFalse(bare.contains("@"))
        XCTAssertTrue(bare.hasSuffix(" #there"))
    }
}
