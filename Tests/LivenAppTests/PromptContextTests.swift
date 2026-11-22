import CoreGraphics
import ImageIO
import LivenAppCore
import LivenKit
import XCTest

final class PromptContextTests: XCTestCase {
    func testTheContextSaysThePlayheadAndTheSelection() {
        let none = PromptContext(time: 2.5)
        XCTAssertEqual(none.lines(), ["The playhead is at 2.5 s.", "Nothing is selected on the canvas."])
        let one = PromptContext(time: 0, selection: ["shapes[7]"])
        XCTAssertEqual(one.lines(), ["The playhead is at 0 s.", "Selected on the canvas: `shapes[7]`. \"This\" or \"these\" in the request means it."])
        let two = PromptContext(time: 1.25, selection: ["shapes[7]", "groups.cable"])
        XCTAssertEqual(two.lines()[1], "Selected on the canvas: `shapes[7]`, `groups.cable`. \"This\" or \"these\" in the request means them.")
        XCTAssertEqual(two.text(before: "make these blue"), two.lines().joined(separator: "\n\n") + "\n\nmake these blue")
        XCTAssertEqual(PromptContext(time: nil).lines(), ["Nothing is selected on the canvas."])
    }

    func testTheMotionsNamedFollowThePrompt() {
        let plain = PromptContext(time: 1)
        XCTAssertEqual(plain.text(before: "make it !pop"), plain.lines().joined(separator: "\n\n") + "\n\nmake it !pop")
        let named = PromptContext(time: 1, motions: ["one", "two"])
        XCTAssertTrue(named.text(before: "make it !pop").hasSuffix("make it !pop\n\nMotion named in this prompt:\n\none\n\ntwo"))
        XCTAssertNotEqual(plain, named)
    }

    func testTheContextSaysWhereThePictureIs() {
        let context = PromptContext(time: 1)
        XCTAssertEqual(context.lines(picture: .attached).last, "The image is the canvas at the playhead, drawn as the scene stands now.")
        let file = URL(fileURLWithPath: "/tmp/Liven/abc/canvas-1.png")
        XCTAssertTrue(context.lines(picture: .file(file)).last!.contains("`/tmp/Liven/abc/canvas-1.png`. Read it"))
    }

    func testTheFrameIsScaledToAModestSize() {
        XCTAssertTrue(PromptFrame.size(width: 1920, height: 1080) == (800, 450))
        XCTAssertTrue(PromptFrame.size(width: 1080, height: 1920) == (450, 800))
        XCTAssertTrue(PromptFrame.size(width: 640, height: 360) == (640, 360))
    }

    /// The frame a scene draws, as `liven still` draws it, comes out a PNG of the modest size.
    func testTheFrameOfASceneIsAPNGOfTheModestSize() throws {
        let scene = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples/hello.toml")
        let drawing = try loadDrawing(scene: scene)
        let image = try drawing.image(at: 0.5, panels: [])
        let png = try XCTUnwrap(PromptFrame.png(image))
        XCTAssertEqual(Array(png.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
        let source = try XCTUnwrap(CGImageSourceCreateWithData(png as CFData, nil))
        let read = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        let expected = PromptFrame.size(width: image.width, height: image.height)
        XCTAssertEqual(read.width, expected.width)
        XCTAssertEqual(read.height, expected.height)
        XCTAssertLessThanOrEqual(max(read.width, read.height), PromptFrame.longest)
    }

    /// Through the API the frame is an image block ahead of the text, and the text carries the context.
    func testTheAPITurnCarriesTheFrameAndTheContext() throws {
        let frame = Data([0x89, 0x50, 0x4E, 0x47])
        let context = PromptContext(time: 3, selection: ["shapes[0]"], frame: frame)
        let turn = AnthropicAPI.userTurn(prompt: "make this one blue", scene: URL(fileURLWithPath: "/s/hello.toml"), text: "end = 1\n", context: context)
        let content = try XCTUnwrap(turn["content"] as? [[String: Any]])
        XCTAssertEqual(content.count, 2)
        XCTAssertEqual(content[0]["type"] as? String, "image")
        let source = try XCTUnwrap(content[0]["source"] as? [String: String])
        XCTAssertEqual(source, ["type": "base64", "media_type": "image/png", "data": frame.base64EncodedString()])
        let text = try XCTUnwrap(content[1]["text"] as? String)
        XCTAssertTrue(text.hasPrefix("The scene file is `/s/hello.toml`."))
        XCTAssertTrue(text.hasSuffix(context.text(before: "make this one blue", picture: .attached)))

        let bare = AnthropicAPI.userTurn(prompt: "hi", scene: URL(fileURLWithPath: "/s/hello.toml"), text: "")
        let only = try XCTUnwrap(bare["content"] as? [[String: Any]])
        XCTAssertEqual(only.map { $0["type"] as? String }, ["text"])
        XCTAssertFalse((only[0]["text"] as? String ?? "").contains("image is the canvas"))
    }

    /// Through Claude Code the frame is a file outside the scene's folder, which the session may read by name.
    func testClaudeCodeMayReadTheSessionsPictures() throws {
        let session = try XCTUnwrap(UUID(uuidString: "8F6DDE47-20E5-4BB6-BC62-05D36B72ADE4"))
        let pictures = ClaudeCode.pictures(session: session, in: URL(fileURLWithPath: "/private/var/tmp"))
        XCTAssertEqual(pictures.path, "/private/var/tmp/Liven/8f6dde47-20e5-4bb6-bc62-05d36b72ade4")
        let arguments = ClaudeCode.arguments(session: session, resuming: false, systemPrompt: "S", checker: nil, pictures: pictures)
        XCTAssertEqual(arguments[arguments.firstIndex(of: "--allowedTools")! + 1],
                       "Read,Edit,Write,Read(//private/var/tmp/Liven/8f6dde47-20e5-4bb6-bc62-05d36b72ade4/**)")
        XCTAssertEqual(arguments[arguments.firstIndex(of: "--tools")! + 1], "Read,Edit,Write")
    }

    /// Quitting the app takes every session's frames with it, and nothing else in the temporary folder.
    func testQuittingDiscardsTheFrames() throws {
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent("liven-discard-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: temporary) }
        let pictures = ClaudeCode.pictures(session: UUID(), in: temporary)
        try FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
        try Data([1]).write(to: pictures.appendingPathComponent("canvas-1.png"))
        let other = temporary.appendingPathComponent("other.txt")
        try Data([2]).write(to: other)
        ClaudeCode.discardAllPictures(in: temporary)
        XCTAssertFalse(FileManager.default.fileExists(atPath: temporary.appendingPathComponent("Liven").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: other.path))
    }
}
