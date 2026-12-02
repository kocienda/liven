import AppKit
import Underling
@testable import LivenAppCore
import XCTest

/// Where a scene's transcript is kept, and what a save writes and a load gives back.
final class TranscriptStoreTests: XCTestCase {
    var temporary: URL!

    override func setUpWithError() throws {
        temporary = FileManager.default.temporaryDirectory.appendingPathComponent("liven-transcripts-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: temporary, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: temporary)
    }

    func testATranscriptIsKeptInAFolderNamedByTheScenesPathAndNeverBesideIt() {
        XCTAssertTrue(TranscriptStore.standardRoot.path.hasSuffix("Library/Application Support/Liven/Transcripts"))
        let store = TranscriptStore(root: temporary.appendingPathComponent("root"))
        let scene = URL(fileURLWithPath: "/work/Scenes/hello.liven")
        let folder = store.folder(for: scene)
        XCTAssertEqual(folder.deletingLastPathComponent().path, store.root.path)
        XCTAssertEqual(folder.lastPathComponent.count, 32)
        // The same file reached another way is the same folder; another file is another.
        XCTAssertEqual(store.folder(for: URL(fileURLWithPath: "/work/Scenes/../Scenes/./hello.liven")), folder)
        XCTAssertNotEqual(store.folder(for: URL(fileURLWithPath: "/work/Scenes/other.liven")), folder)
    }

    func testASaveThenALoadGivesTheTranscriptBackWithItsPicturesKept() throws {
        let store = TranscriptStore(root: temporary.appendingPathComponent("root"))
        let scene = temporary.appendingPathComponent("hello.liven")
        // A picture in a temporary folder, as a connection leaves it.
        let drawn = temporary.appendingPathComponent("session/frame-t2.png")
        try FileManager.default.createDirectory(at: drawn.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data([0x89, 0x50, 0x4E, 0x47]).write(to: drawn)

        var transcript = Transcript()
        transcript.begin("make it bigger", at: Date(timeIntervalSince1970: 1000))
        transcript.apply(.text("Done."))
        transcript.apply(.toolStarted(id: "t1", name: "Edit"))
        transcript.apply(.toolPresented(id: "t1", ToolPresentation(title: "Edit scene", target: "", result: "+1 \u{2212}1",
                                                                    body: .diff(old: "a\n", new: "b\n"))))
        transcript.apply(.toolFinished(id: "t1", result: "ok", failed: false))
        transcript.apply(.toolStarted(id: "t2", name: "draw_frame"))
        transcript.apply(.toolPresented(id: "t2", ToolPresentation(title: "Draw frame at 1 s", target: "", result: "",
                                                                    body: .image(path: drawn.path))))
        transcript.apply(.toolFinished(id: "t2", result: nil, failed: false))
        transcript.finish(.finished, at: Date(timeIntervalSince1970: 1010))

        let saved = try store.save(transcript, for: scene)
        // The connection's folder goes at quit; the kept copy stays.
        try FileManager.default.removeItem(at: drawn.deletingLastPathComponent())
        let loaded = store.load(for: scene)
        XCTAssertEqual(loaded, saved)
        XCTAssertEqual(loaded.turns.first?.prompt, "make it bigger")
        XCTAssertEqual(loaded.turns.first?.replyText, "Done.")
        let calls = loaded.turns[0].blocks.compactMap { block -> ToolCall? in
            if case .tool(let call) = block.kind { return call } else { return nil }
        }
        XCTAssertEqual(calls.first?.presentation?.body, .diff(old: "a\n", new: "b\n"))
        let kept = store.picturesFolder(for: scene).appendingPathComponent("t2.png")
        XCTAssertEqual(calls.last?.presentation?.body, .image(path: kept.path))
        XCTAssertEqual(try Data(contentsOf: kept), Data([0x89, 0x50, 0x4E, 0x47]))
        // The folder names its scene for a person looking in it.
        let named = try String(contentsOf: store.folder(for: scene).appendingPathComponent("scene.txt"), encoding: .utf8)
        XCTAssertEqual(named, scene.standardizedFileURL.path + "\n")
        // Saving again leaves a picture already kept where it is.
        XCTAssertEqual(try store.save(loaded, for: scene), loaded)
    }

    func testATurnRunningWhenSavedIsKeptAsStoppedAndNothingIsKeptOfNoTurns() throws {
        let store = TranscriptStore(root: temporary.appendingPathComponent("root"))
        let scene = temporary.appendingPathComponent("hello.liven")
        try store.save(Transcript(), for: scene)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.folder(for: scene).path))
        XCTAssertEqual(store.load(for: scene), Transcript())

        var transcript = Transcript()
        transcript.begin("p")
        transcript.apply(.toolStarted(id: "t1", name: "Bash"))
        try store.save(transcript, for: scene, at: Date(timeIntervalSince1970: 5))
        let loaded = store.load(for: scene)
        XCTAssertEqual(loaded.turns.last?.outcome, .stopped)
        XCTAssertEqual(loaded.turns.last?.end, Date(timeIntervalSince1970: 5))
        guard case .tool(let call)? = loaded.turns.last?.blocks.last?.kind else { return XCTFail("no call") }
        XCTAssertEqual(call.state, .failed)
        // A transcript that does not read is no transcript.
        try Data("{".utf8).write(to: store.transcriptFile(for: scene))
        XCTAssertEqual(store.load(for: scene), Transcript())
    }

    /// A picture pasted with no file behind it is kept as a PNG under the scene's pasted folder, and Save As… links
    /// the copy's prompts to the copies while a link elsewhere stays as it was.
    func testAPastedPictureIsKeptAndSaveAsRelinksIt() throws {
        let store = TranscriptStore(root: temporary.appendingPathComponent("root"))
        let scene = temporary.appendingPathComponent("hello.liven"), other = temporary.appendingPathComponent("copy.liven")
        let image = NSImage(size: NSSize(width: 3, height: 3))
        image.lockFocus()
        NSColor.blue.setFill()
        NSRect(x: 0, y: 0, width: 3, height: 3).fill()
        image.unlockFocus()
        let tiff = try XCTUnwrap(image.tiffRepresentation)
        let kept = try store.keepPasted(tiff, for: scene)
        XCTAssertEqual(kept.deletingLastPathComponent().standardizedFileURL, store.pastedFolder(for: scene).standardizedFileURL)
        XCTAssertEqual(kept.pathExtension, "png")
        XCTAssertNotNil(NSImage(contentsOf: kept))
        XCTAssertThrowsError(try store.keepPasted(Data("not a picture".utf8), for: scene))

        let elsewhere = URL(fileURLWithPath: "/tmp/notes.md")
        var transcript = Transcript()
        transcript.begin("look at " + UnderlingLinks.text(for: kept) + " and " + UnderlingLinks.text(for: elsewhere), at: Date(timeIntervalSince1970: 1))
        try store.save(transcript, for: scene)
        try store.copy(from: scene, to: other)
        let copied = try XCTUnwrap(store.load(for: other).turns.first?.prompt)
        let moved = store.pastedFolder(for: other).appendingPathComponent(kept.lastPathComponent)
        XCTAssertEqual(UnderlingLinks.ranges(in: copied).map { $0.url.standardizedFileURL }, [moved.standardizedFileURL, elsewhere])
        XCTAssertTrue(FileManager.default.fileExists(atPath: moved.path))
    }

    /// A cast member's conversation is its own, kept as a scene's is: its transcript, the conversation to resume and its AI
    /// settings load back for the same file, apart from the scene beside it, and Clear Transcript removes them.
    func testACastMemberKeepsItsTranscriptConversationAndSettingsAsASceneDoes() throws {
        let store = TranscriptStore(root: temporary.appendingPathComponent("root"))
        let scene = temporary.appendingPathComponent("card.liven")
        let castMember = temporary.appendingPathComponent("props/robin.toml")
        XCTAssertNotEqual(store.folder(for: castMember), store.folder(for: scene))

        var transcript = Transcript()
        transcript.begin("draw a robin", at: Date(timeIntervalSince1970: 1000))
        transcript.apply(.text("I drew a robin."))
        transcript.finish(.finished, at: Date(timeIntervalSince1970: 1010))
        _ = try store.save(transcript, for: castMember)
        try store.saveConversation(Conversation(claudeSession: "8f6dde47-20e5-4bb6-bc62-05d36b72ade4"), for: castMember)
        let ai = SceneAI(settings: AISettings(model: "sonnet", effort: .medium, mode: .manual))
        try store.saveSceneAI(ai, for: castMember)

        XCTAssertEqual(store.load(for: castMember).turns.first?.replyText, "I drew a robin.")
        XCTAssertEqual(store.loadConversation(for: castMember).claudeSession, "8f6dde47-20e5-4bb6-bc62-05d36b72ade4")
        XCTAssertEqual(store.loadSceneAI(for: castMember), ai)
        XCTAssertTrue(store.load(for: scene).turns.isEmpty)
        XCTAssertEqual(store.loadSceneAI(for: scene), SceneAI())

        store.clear(for: castMember)
        XCTAssertTrue(store.load(for: castMember).turns.isEmpty)
        XCTAssertTrue(store.loadConversation(for: castMember).isEmpty)
        XCTAssertEqual(store.loadSceneAI(for: castMember), SceneAI())
    }
}
