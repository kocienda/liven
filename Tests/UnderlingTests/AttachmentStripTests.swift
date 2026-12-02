import AppKit
import AVFoundation
import CoreGraphics
import ImageIO
@testable import Underling
import UniformTypeIdentifiers
import XCTest

/// The strip of tiles under the prompt, and what each tile says of its file.
final class AttachmentStripTests: XCTestCase {
    private func attachment(_ kind: Attachment.Kind, _ path: String) -> Attachment {
        Attachment(kind: kind, url: URL(fileURLWithPath: path))
    }

    func testTheTilesFollowTheAttachmentsAndAPendingTileGivesWayToTheAnswer() {
        let strip = UnderlingAttachmentStripView()
        let script = attachment(.text, "/tmp/a/narration.txt"), take = attachment(.audio, "/tmp/a/take.wav")
        strip.show([script, take])
        XCTAssertEqual(strip.tiles.compactMap(\.attachment), [script, take])
        XCTAssertEqual(strip.frame.height, 0, "laid out by its constraint, not yet")
        strip.show([take])
        XCTAssertEqual(strip.tiles.compactMap(\.attachment), [take])

        // A file being read stands after the attachments; taken, its tile goes and the attachment's stands.
        let taken = strip.addPending(URL(fileURLWithPath: "/tmp/a/still.png"))
        let refused = strip.addPending(URL(fileURLWithPath: "/tmp/a/archive.zip"))
        XCTAssertEqual(strip.tiles.map(\.isPending), [false, true, true])
        strip.resolve(taken)
        let still = attachment(.image, "/tmp/a/still.png")
        strip.show([take, still])
        // Refused, it says why in place, with Link Instead, and is never an attachment.
        strip.refuse(refused, words: "archive.zip can’t be attached")
        XCTAssertEqual(strip.tiles.map(\.url.lastPathComponent), ["take.wav", "still.png", "archive.zip"])
        XCTAssertEqual(strip.tiles.map(\.isRefused), [false, false, true])
        XCTAssertEqual(strip.tiles.compactMap(\.attachment), [take, still])
        let refusal = strip.tiles[2]
        XCTAssertTrue(refusal.showsRemove, "a refusal's ✕ always shows")
        var linked: [URL] = []
        strip.onLinkInstead = { linked.append($0) }
        refusal.linkInstead()
        XCTAssertEqual(linked.map(\.lastPathComponent), ["archive.zip"])
        XCTAssertEqual(strip.tiles.count, 2, "Link Instead takes the refusal away")
    }

    func testARefusalWrapsOntoSeveralLines() throws {
        let strip = UnderlingAttachmentStripView()
        let words = "bundle.zip can’t be attached: the strip takes a script, a take or a picture. Link it instead."
        strip.refuse(strip.addPending(URL(fileURLWithPath: "/tmp/a/bundle.zip")), words: words)
        let tile = strip.tiles[0]
        let label = try XCTUnwrap(tile.subviews.compactMap { $0 as? NSTextField }.first { $0.stringValue == words })
        let line = try XCTUnwrap(label.font).boundingRectForFont.height
        XCTAssertGreaterThan(label.intrinsicContentSize.height, line * 1.5, "the refusal is read whole, not cut to a line")
    }

    func testARefusalLeavesOnItsOwn() {
        let strip = UnderlingAttachmentStripView()
        strip.refusalLife = 0.05
        strip.refuse(strip.addPending(URL(fileURLWithPath: "/tmp/a/archive.zip")), words: "no")
        XCTAssertEqual(strip.tiles.count, 1)
        let gone = expectation(description: "gone")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { gone.fulfill() }
        wait(for: [gone], timeout: 2)
        XCTAssertTrue(strip.tiles.isEmpty)
    }

    func testDeleteOnASelectedTileTakesItsAttachmentOff() {
        let strip = UnderlingAttachmentStripView()
        let script = attachment(.text, "/tmp/a/narration.txt"), take = attachment(.audio, "/tmp/a/take.wav")
        var removed: [UUID] = []
        strip.onRemove = { removed.append($0) }
        strip.show([script, take])
        XCTAssertFalse(strip.acceptsFirstResponder, "nothing selected, no keys")
        strip.tiles[0].hovering = true
        XCTAssertTrue(strip.tiles[0].showsRemove, "an attachment's ✕ shows under the pointer")
        strip.select(strip.tiles[1])
        XCTAssertTrue(strip.tiles[1].isSelected)
        XCTAssertTrue(strip.acceptsFirstResponder)
        strip.deleteSelected()
        XCTAssertEqual(removed, [take.id])
        XCTAssertNil(strip.selected)
    }

    func testAClickOnATilesWordsIsTheTilesAndItsButtonsStayTheirs() throws {
        let strip = UnderlingAttachmentStripView()
        strip.frame = NSRect(x: 0, y: 0, width: 400, height: 140)
        strip.show([attachment(.text, "/tmp/a/narration.txt")])
        strip.layoutSubtreeIfNeeded()
        let tile = strip.tiles[0]
        let parent = try XCTUnwrap(tile.superview)
        func at(_ view: NSView) -> NSPoint { parent.convert(NSPoint(x: view.bounds.midX, y: view.bounds.midY), from: view) }
        XCTAssertTrue(tile.hitTest(at(tile.nameLabel)) === tile, "a label inside a tile never takes its click")
        tile.hovering = true
        tile.layoutSubtreeIfNeeded()
        XCTAssertTrue(tile.hitTest(at(tile.removeButton)) === tile.removeButton)
    }

    func testAReadOnlyStripHasNoRemoveAndTakesNoDelete() {
        let strip = UnderlingAttachmentStripView(readOnly: true)
        let script = attachment(.text, "/tmp/a/narration.txt")
        var removed: [UUID] = []
        strip.onRemove = { removed.append($0) }
        strip.show([script])
        let tile = strip.tiles[0]
        tile.hovering = true
        XCTAssertFalse(tile.showsRemove)
        strip.select(tile)
        XCTAssertFalse(strip.acceptsFirstResponder)
        strip.deleteSelected()
        tile.remove()
        XCTAssertTrue(removed.isEmpty)
        XCTAssertEqual(strip.tiles.count, 1)
    }

    func testTheDropTargetSaysTheHostsWordsAndLightsOverTheStrip() {
        let strip = UnderlingAttachmentStripView()
        XCTAssertNil(strip.targetWords)
        strip.showDropTarget("Narration from take.wav")
        XCTAssertEqual(strip.targetWords, "Narration from take.wav")
        strip.lightDropTarget(true)
        XCTAssertTrue(strip.isTargetLit)
        strip.showDropTarget(nil)
        XCTAssertNil(strip.targetWords)
        XCTAssertFalse(strip.isTargetLit)
    }

    // MARK: What a tile says

    func testAScriptsSummaryIsItsFirstSpokenLineAndItsLines() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tiles-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("script.md")
        try "# The title\nEvery scene starts with **one** word.\nThen another.\n".write(to: url, atomically: true, encoding: .utf8)
        let summary = await UnderlingTileSummary.read(Attachment(kind: .text, url: url))
        XCTAssertEqual(summary.firstWords, "Every scene starts with one word.")
        XCTAssertEqual(summary.lines, 3)
        XCTAssertEqual(summary.caption, "3 lines")
        let long = UnderlingTileSummary.script(String(repeating: "word ", count: 30))
        XCTAssertEqual(long.firstWords.count, UnderlingTileSummary.firstWordsLimit)
        XCTAssertTrue(long.firstWords.hasSuffix("…"))
    }

    func testATakesSummaryIsItsLengthAndItsPeaks() async throws {
        let take = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/example.wav")
        let summary = await UnderlingTileSummary.read(Attachment(kind: .audio, url: take))
        let length = try XCTUnwrap(summary.length)
        let asset = try await AVURLAsset(url: take).load(.duration).seconds
        XCTAssertEqual(length, asset, accuracy: 0.05)
        XCTAssertEqual(summary.peaks.count, UnderlingTileSummary.peakCount)
        XCTAssertEqual(summary.peaks.max(), 1)
    }

    func testAPicturesSummaryIsItsSize() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("tile-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: url) }
        let context = try XCTUnwrap(CGContext(data: nil, width: 40, height: 30, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        let summary = await UnderlingTileSummary.read(Attachment(kind: .image, url: url))
        XCTAssertEqual(summary.pixels?.width, 40)
        XCTAssertEqual(summary.pixels?.height, 30)
        XCTAssertEqual(summary.caption, "40 × 30")
    }
}
