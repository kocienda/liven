import Underling
import XCTest

final class NarrationTests: XCTestCase {
    private let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")

    /// A file's JSON as plain values, so two files compare by what they say rather than how they are laid out.
    private func json(_ data: Data) throws -> NSDictionary {
        try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? NSDictionary)
    }

    private func assertRoundTrip(_ name: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let original = try Data(contentsOf: fixtures.appendingPathComponent(name))
        let narration = try Narration.decode(original)
        let written = try narration.encoded()
        XCTAssertEqual(try json(written), try json(original), "\(name) came back changed", file: file, line: line)
        XCTAssertEqual(try Narration.decode(written), narration, file: file, line: line)
        let text = String(decoding: written, as: UTF8.self)
        XCTAssertFalse(text.contains("\"heard\""), file: file, line: line)
        XCTAssertFalse(text.contains("\"estimated\""), file: file, line: line)
    }

    func testPhrasosSampleComesBackUnchanged() throws {
        try assertRoundTrip("example.words.json")
        let narration = try Narration.load(fixtures.appendingPathComponent("example.words.json"))
        XCTAssertEqual(narration.source, "example.wav")
        XCTAssertEqual(narration.locale, "en-US")
        XCTAssertEqual(narration.duration, 4.576)
        XCTAssertEqual(narration.words.first, Narration.Word("This", 0.12, 0.42))
        XCTAssertFalse(narration.estimated)
        XCTAssertFalse(narration.words.contains { $0.heard })
    }

    func testAVidsCaptionFileWithBreaksComesBackUnchanged() throws {
        try assertRoundTrip("short-atoms.words.json")
        let narration = try Narration.load(fixtures.appendingPathComponent("short-atoms.words.json"))
        XCTAssertEqual(narration.words.filter(\.break).count, 2)
    }

    func testBothMarksAreWrittenWhenSetAndReadBack() throws {
        let narration = Narration(source: "script.md", duration: 1.2, locale: "en-US", words: [
            Narration.Word("Hello", 0, 0.4),
            Narration.Word("there", 0.4, 0.8, heard: true),
            Narration.Word("friend", 0.8, 1.2, break: true),
        ], estimated: true)
        let written = try narration.encoded()
        let object = try json(written)
        XCTAssertEqual(object["estimated"] as? Bool, true)
        let words = try XCTUnwrap(object["words"] as? [NSDictionary])
        XCTAssertNil(words[0]["heard"])
        XCTAssertNil(words[0]["break"])
        XCTAssertEqual(words[1]["heard"] as? Bool, true)
        XCTAssertEqual(words[2]["break"] as? Bool, true)
        XCTAssertNil(words[2]["heard"])
        XCTAssertEqual(try Narration.decode(written), narration)
    }

    /// A word's `estimated`, a stretch rewritten after the take, is written only when set and read back; a correction
    /// carries it, since it copies the word.
    func testAWordsEstimatedMarkIsWrittenOnlyWhenSetAndRidesThroughACorrection() throws {
        let narration = Narration(source: "take.wav", duration: 1.2, locale: "en-US", words: [
            Narration.Word("Hello", 0, 0.4),
            Narration.Word("there", 0.4, 0.8, estimated: true),
            Narration.Word("friend", 0.8, 1.2, heard: true),
        ])
        let written = try narration.encoded()
        let object = try json(written)
        XCTAssertNil(object["estimated"])
        let words = try XCTUnwrap(object["words"] as? [NSDictionary])
        XCTAssertNil(words[0]["estimated"])
        XCTAssertEqual(words[1]["estimated"] as? Bool, true)
        XCTAssertNil(words[2]["estimated"])
        XCTAssertEqual(try Narration.decode(written), narration)
        let corrected = try XCTUnwrap(narration.applying(.text(1, "here")))
        XCTAssertEqual(corrected.words[1].text, "here")
        XCTAssertTrue(corrected.words[1].estimated)
    }

    func testAKeyTheReaderDoesNotKnowIsIgnored() throws {
        let text = """
        {"source": "take.wav", "duration": 2, "locale": "en-GB", "speaker": "Ken",
         "words": [{"text": "Hi", "start": 0.1, "end": 0.5, "confidence": 0.9}]}
        """
        let narration = try Narration.decode(Data(text.utf8))
        XCTAssertEqual(narration, Narration(source: "take.wav", duration: 2, locale: "en-GB",
                                            words: [Narration.Word("Hi", 0.1, 0.5)]))
    }
}
