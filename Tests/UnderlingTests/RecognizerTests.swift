import Underling
import XCTest

final class RecognizerTests: XCTestCase {
    private let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")

    /// Phraso's sample take, heard here, gives the words Phraso heard in it, at the same times.
    func testTheSampleTakeIsHeardAsPhrasoHeardIt() async throws {
        try XCTSkipUnless(Recognizer.isAvailable, "speech recognition is not available on this Mac")
        let hasModel = await Recognizer.hasModel(for: "en-US")
        try XCTSkipUnless(hasModel, "the en-US speech model is not installed on this Mac")

        let expected = try Narration.load(fixtures.appendingPathComponent("example.words.json"))
        let heard = try await Recognizer.recognize(fixtures.appendingPathComponent("example.wav"), locale: "en-US")

        XCTAssertEqual(heard.locale, "en-US")
        XCTAssertEqual(heard.duration, expected.duration, accuracy: 0.01)
        XCTAssertEqual(heard.words.map(\.text), expected.words.map(\.text))
        XCTAssertTrue(heard.words.allSatisfy(\.heard), "every recognized word is marked heard")
        XCTAssertFalse(heard.estimated)
        for (word, want) in zip(heard.words, expected.words) {
            XCTAssertEqual(word.start, want.start, accuracy: 0.1, "\(word.text) starts")
            XCTAssertEqual(word.end, want.end, accuracy: 0.1, "\(word.text) ends")
        }
    }
}
