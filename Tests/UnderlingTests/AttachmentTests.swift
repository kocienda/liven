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

    func testTheChipAndTheHeaderSayTheNameAndTheKindOrTheHostsWords() {
        let take = attachment(.audio, "/tmp/scene/take.m4a")
        XCTAssertEqual(UnderlingAttachmentText.chip(take), "take.m4a \u{2022} Audio")
        XCTAssertEqual(UnderlingAttachmentText.header(take), "take.m4a Audio")
        XCTAssertEqual(UnderlingAttachmentText.header(take, detail: "0:42"), "take.m4a 0:42")
        XCTAssertEqual(UnderlingAttachmentText.header(take, detail: ""), "take.m4a")
        XCTAssertEqual(UnderlingAttachmentText.remove(take), "Remove take.m4a")
    }

    // MARK: Drawn

    func testTheEntryShowsAChipPerAttachmentAndTakesThemOffWhenSent() throws {
        let entry = UnderlingEntryView()
        var changes = 0
        entry.onAttachments = { changes += 1 }
        let script = attachment(.text, "/tmp/scene/narration.txt")
        let take = attachment(.audio, "/tmp/scene/take.wav")
        entry.add(script)
        entry.add(take)
        entry.add(script)
        XCTAssertEqual(entry.attachmentRow.chips.map(\.text), ["narration.txt \u{2022} Text", "take.wav \u{2022} Audio"])
        XCTAssertEqual(changes, 2)
        // The chip's button takes its attachment off.
        let chip = try XCTUnwrap(entry.attachmentRow.chips.first)
        chip.removeButton.performClick(nil)
        XCTAssertEqual(entry.attachments.items, [take])
        XCTAssertEqual(entry.attachmentRow.chips.count, 1)
        XCTAssertEqual(entry.takeAttachments(), [take])
        XCTAssertTrue(entry.attachmentRow.chips.isEmpty)
        XCTAssertTrue(entry.attachments.isEmpty)
    }

    func testFilesOfferedToTheEntryStandAsTheHostTakesThemAndTheRestAreRefused() async {
        let entry = await MainActor.run { UnderlingEntryView() }
        let refused = expectation(description: "refused")
        let taken = expectation(description: "taken")
        await MainActor.run {
            entry.accepting = { url in url.pathExtension == "txt" ? Attachment(kind: .text, url: url) : nil }
            entry.onRefused = { url in
                XCTAssertEqual(url.lastPathComponent, "still.png")
                refused.fulfill()
            }
            entry.onAttachments = { taken.fulfill() }
            XCTAssertNotNil(entry.textView.onFiles)
            entry.attach([URL(fileURLWithPath: "/tmp/still.png"), URL(fileURLWithPath: "/tmp/narration.txt")])
        }
        await fulfillment(of: [refused, taken], timeout: 5)
        let names = await MainActor.run { entry.attachments.items.map(\.name) }
        XCTAssertEqual(names, ["narration.txt"])
        // An entry whose host takes no files leaves a dropped file to the text view.
        let plain = await MainActor.run { UnderlingEntryView() }
        let onFiles = await MainActor.run { plain.textView.onFiles }
        XCTAssertNil(onFiles)
    }

    func testAPromptsAttachmentsAreDrawnUnderItWithTheHostsWordsAndBody() throws {
        let view = UnderlingTranscriptView()
        let script = attachment(.text, "/tmp/scene/narration.txt")
        let take = attachment(.audio, "/tmp/scene/take.m4a")
        let body = NSView()
        view.attachmentDetail = { $0.kind == .audio ? "0:42" : nil }
        view.attachmentBody = { $0.kind == .audio ? body : nil }
        var transcript = Transcript()
        transcript.begin("", attachments: [script, take], at: sent)
        view.show(transcript)
        let user = view.rows[0].user
        let blocks = user.attachmentBlocks
        XCTAssertEqual(blocks.map(\.headerText), ["narration.txt Text", "take.m4a 0:42"])
        XCTAssertEqual(blocks.map(\.hasBody), [false, true])
        XCTAssertTrue(blocks[1].clip.body === body)
        XCTAssertTrue(blocks[1].isOpen)
        // A prompt sent with attachments and no words shows no words.
        XCTAssertEqual(user.prompt?.isHidden, true)
        // The chevron folds the host's body; the header with none has nothing to fold.
        blocks[1].toggle()
        XCTAssertFalse(blocks[1].isOpen)
        blocks[0].toggle()
        XCTAssertTrue(blocks[0].isOpen)
    }
}
