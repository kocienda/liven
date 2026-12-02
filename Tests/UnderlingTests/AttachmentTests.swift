import AppKit
@testable import Underling
import XCTest

final class AttachmentTests: XCTestCase {
    private let sent = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func attachment(_ kind: Attachment.Kind, _ path: String) -> Attachment {
        Attachment(kind: kind, url: URL(fileURLWithPath: path))
    }

    // MARK: The model

    func testATurnCarriesItsAttachmentsThroughBeginAndAKeptTranscript() throws {
        var transcript = Transcript()
        let script = attachment(.text, "/tmp/scene/narration.txt")
        let take = attachment(.audio, "/tmp/scene/take.m4a")
        transcript.begin("Use this narration", attachments: [script, take], at: sent)
        XCTAssertEqual(transcript.turns[0].attachments, [script, take])
        XCTAssertEqual(transcript.turns[0].attachments.map(\.name), ["narration.txt", "take.m4a"])
        let kept = try JSONDecoder().decode(Transcript.self, from: JSONEncoder().encode(transcript))
        XCTAssertEqual(kept, transcript)
    }

    func testATranscriptKeptBeforeAttachmentsReadsEveryTurnWithNone() throws {
        var transcript = Transcript()
        transcript.begin("Make the title bigger", at: sent)
        transcript.apply(.text("Done."))
        transcript.finish(.finished, at: sent.addingTimeInterval(4))
        // As a transcript was written before turns had attachments: the key is not there at all.
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(transcript)) as? [String: Any])
        var turns = try XCTUnwrap(json["turns"] as? [[String: Any]])
        XCTAssertNotNil(turns[0]["attachments"])
        turns[0].removeValue(forKey: "attachments")
        json["turns"] = turns
        let old = try JSONSerialization.data(withJSONObject: json)
        let read = try JSONDecoder().decode(Transcript.self, from: old)
        XCTAssertEqual(read.turns[0].attachments, [])
        XCTAssertEqual(read, transcript)
    }

    // MARK: The entry's list

    func testAFileAttachedTwiceStandsOnceAndRemoveAndTakeEmptyTheList() {
        var list = UnderlingAttachmentList()
        let script = attachment(.text, "/tmp/scene/narration.txt")
        XCTAssertTrue(list.add(script))
        XCTAssertFalse(list.add(attachment(.text, "/tmp/scene/./narration.txt")))
        let take = attachment(.audio, "/tmp/scene/take.wav")
        XCTAssertTrue(list.add(take))
        XCTAssertEqual(list.items, [script, take])
        list.remove(script.id)
        XCTAssertEqual(list.items, [take])
        XCTAssertTrue(list.add(script))
        XCTAssertEqual(list.take(), [take, script])
        XCTAssertTrue(list.isEmpty)
    }

    func testAFilesTypeSuggestsItsKind() {
        let guesses = ["narration.txt", "script.md", "take.wav", "take.m4a", "take.mp3", "clip.mov", "clip.mp4", "still.png",
                       "archive.zip", "noextension"].map { Attachment.Kind.guess(for: URL(fileURLWithPath: "/tmp/" + $0)) }
        XCTAssertEqual(guesses, [.text, .text, .audio, .audio, .audio, .audio, .audio, .image, .file, .file])
    }

    func testTheHeaderSaysTheNameAndTheKindOrTheHostsWords() {
        let take = attachment(.audio, "/tmp/scene/take.m4a")
        XCTAssertEqual(UnderlingAttachmentText.header(take), "take.m4a Audio")
        XCTAssertEqual(UnderlingAttachmentText.header(take, detail: "0:42"), "take.m4a 0:42")
        XCTAssertEqual(UnderlingAttachmentText.header(take, detail: ""), "take.m4a")
        XCTAssertEqual(UnderlingAttachmentText.remove(take), "Remove take.m4a")
    }

    // MARK: Drawn

    func testTheEntryShowsATilePerAttachmentAndTakesThemOffWhenSent() throws {
        let entry = UnderlingEntryView()
        var changes = 0
        entry.onAttachments = { changes += 1 }
        entry.role = { $0.kind == .audio ? "Narration" : nil }
        let script = attachment(.text, "/tmp/scene/narration.txt")
        let take = attachment(.audio, "/tmp/scene/take.wav")
        entry.add(script)
        entry.add(take)
        entry.add(script)
        XCTAssertEqual(entry.strip.tiles.map(\.nameLabel.stringValue), ["narration.txt", "take.wav"])
        XCTAssertEqual(entry.strip.tiles.map(\.roleLabel.stringValue), ["", "Narration"])
        XCTAssertEqual(changes, 2)
        // The tile's ✕ takes its attachment off.
        let tile = try XCTUnwrap(entry.strip.tiles.first)
        tile.remove()
        XCTAssertEqual(entry.attachments.items, [take])
        XCTAssertEqual(entry.strip.tiles.count, 1)
        XCTAssertEqual(entry.takeAttachments(), [take])
        XCTAssertTrue(entry.strip.tiles.isEmpty)
        XCTAssertTrue(entry.attachments.isEmpty)
    }

    func testAFileTheHostRefusesIsLinkedWhereTheTextLinksFiles() async {
        let entry = await MainActor.run { UnderlingEntryView() }
        let taken = expectation(description: "taken")
        await MainActor.run {
            entry.textView.linksFiles = true
            entry.accepting = { url in url.pathExtension == "txt" ? Attachment(kind: .text, url: url) : nil }
            entry.onAttachments = { taken.fulfill() }
            entry.attach([URL(fileURLWithPath: "/tmp/turns.pdf"), URL(fileURLWithPath: "/tmp/narration.txt")])
        }
        await fulfillment(of: [taken], timeout: 5)
        let (names, tiles, links) = await MainActor.run {
            (entry.attachments.items.map(\.name), entry.strip.tiles.map(\.url.lastPathComponent), entry.textView.links.map(\.url.lastPathComponent))
        }
        XCTAssertEqual(names, ["narration.txt"])
        XCTAssertEqual(tiles, ["narration.txt"], "a refused file leaves no tile")
        XCTAssertEqual(links, ["turns.pdf"], "it is linked in the text instead")
    }

    func testFilesOfferedToTheEntryStandAsTheHostTakesThemAndTheRestAreRefusedInPlace() async {
        let entry = await MainActor.run { UnderlingEntryView() }
        let taken = expectation(description: "taken")
        await MainActor.run {
            entry.accepting = { url in url.pathExtension == "txt" ? Attachment(kind: .text, url: url) : nil }
            entry.refusal = { "\($0.lastPathComponent) is not taken" }
            entry.onAttachments = { taken.fulfill() }
            entry.attach([URL(fileURLWithPath: "/tmp/still.png"), URL(fileURLWithPath: "/tmp/narration.txt")])
            // Each stands as a file being read until the host answers.
            XCTAssertEqual(entry.strip.tiles.map(\.isPending), [true, true])
        }
        await fulfillment(of: [taken], timeout: 5)
        let (names, tiles) = await MainActor.run {
            (entry.attachments.items.map(\.name), entry.strip.tiles.map { ($0.url.lastPathComponent, $0.isRefused, $0.isPending) })
        }
        XCTAssertEqual(names, ["narration.txt"])
        // The refused file says why on its own tile, and never joins the attachments.
        XCTAssertEqual(tiles.map(\.0), ["narration.txt", "still.png"])
        XCTAssertEqual(tiles.map(\.1), [false, true])
        XCTAssertEqual(tiles.map(\.2), [false, false])
        // A file dropped on the text is a link where the host links files, and the text view's where it does not;
        // either way it never joins the attachments.
        let file = URL(fileURLWithPath: "/tmp/narration.txt")
        let (linked, left) = await MainActor.run { () -> (Bool, Bool) in
            let plain = UnderlingEntryView()
            entry.textView.linksFiles = true
            return (entry.textView.drop([file], at: 0), plain.textView.drop([file], at: 0))
        }
        XCTAssertTrue(linked)
        XCTAssertFalse(left)
        let after = await MainActor.run { (entry.textView.links.map(\.url), entry.attachments.items.map(\.name)) }
        XCTAssertEqual(after.0, [file])
        XCTAssertEqual(after.1, ["narration.txt"])
    }

    func testAPromptsAttachmentsAreDrawnUnderItAsTilesWithTheHostsBodyBelow() throws {
        let view = UnderlingTranscriptView()
        let script = attachment(.text, "/tmp/scene/narration.txt")
        let take = attachment(.audio, "/tmp/scene/take.m4a")
        let body = NSView()
        view.attachmentDetail = { $0.kind == .audio ? "0:42" : nil }
        view.attachmentBody = { $0.kind == .audio ? body : nil }
        view.attachmentRole = { _ in "Narration" }
        var transcript = Transcript()
        transcript.begin("", attachments: [script, take], at: sent)
        view.show(transcript)
        let user = view.rows[0].user
        // A tile each, read-only, with the host's role.
        let strip = try XCTUnwrap(user.attachmentStrip)
        XCTAssertTrue(strip.readOnly)
        XCTAssertEqual(strip.tiles.map(\.nameLabel.stringValue), ["narration.txt", "take.m4a"])
        XCTAssertEqual(strip.tiles.map(\.roleLabel.stringValue), ["Narration", "Narration"])
        // A block only for the attachment the host gives a body.
        let blocks = user.attachmentBlocks
        XCTAssertEqual(blocks.map(\.headerText), ["take.m4a 0:42"])
        XCTAssertTrue(blocks[0].clip.body === body)
        XCTAssertTrue(blocks[0].isOpen)
        // A prompt sent with attachments and no words shows no words.
        XCTAssertEqual(user.prompt?.isHidden, true)
        // The chevron folds the host's body.
        blocks[0].toggle()
        XCTAssertFalse(blocks[0].isOpen)
    }
}
