import Underling
import LivenAppCore
import XCTest

final class AssistantTextTests: XCTestCase {
    func testTheAssistantsTextStartsOnItsStandardSizesAndIsKept() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "assistant-text-\(UUID().uuidString)"))
        let settings = Settings(defaults)
        // Both at 13 pt, and the prompt in the mono face, until Settings says otherwise.
        XCTAssertEqual(settings.assistantText, AssistantText(transcriptSize: 13, promptSize: 13, promptFace: .monospaced))

        settings.assistantText = AssistantText(transcriptSize: 12, promptSize: 17, promptFace: .proportional)
        XCTAssertEqual(Settings(defaults).assistantText, AssistantText(transcriptSize: 12, promptSize: 17, promptFace: .proportional))

        // A size outside the ones offered is held to them, and a face nobody knows is the mono one.
        defaults.set(99, forKey: "TranscriptTextSize")
        defaults.set(3, forKey: "PromptTextSize")
        defaults.set("comic", forKey: "PromptFace")
        XCTAssertEqual(Settings(defaults).assistantText, AssistantText(transcriptSize: 20, promptSize: 10, promptFace: .monospaced))
    }

    func testThePromptsLineNumbersAreOffUntilTurnedOnAndKept() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "assistant-text-\(UUID().uuidString)"))
        let settings = Settings(defaults)
        XCTAssertFalse(settings.assistantText.promptLineNumbers)
        XCTAssertFalse(AssistantText().promptLineNumbers)

        var text = settings.assistantText
        text.promptLineNumbers = true
        settings.assistantText = text
        XCTAssertTrue(Settings(defaults).assistantText.promptLineNumbers)
        XCTAssertEqual(defaults.object(forKey: "PromptLineNumbers") as? Bool, true)
        // The sizes and the face are kept beside it.
        XCTAssertEqual(Settings(defaults).assistantText, AssistantText(promptLineNumbers: true))
    }

    func testItsTokensCarryTheSizesAndTheFaceToUnderling() {
        let tokens = AssistantText(transcriptSize: 12, promptSize: 16, promptFace: .proportional).tokens
        XCTAssertEqual(tokens.body.pointSize, 12)
        XCTAssertEqual(tokens.name.pointSize, 11.4, accuracy: 0.001)
        XCTAssertEqual(tokens.entry.pointSize, 16)
        XCTAssertEqual(tokens.endLineSize, 10)
        XCTAssertEqual(tokens.stampSize, 11)
        XCTAssertFalse(tokens.entry.isFixedPitch)
        XCTAssertTrue(AssistantText().tokens.entry.isFixedPitch)
        XCTAssertEqual(PromptFace.allCases.map(\.title), ["Monospaced", "Proportional"])
    }
}
