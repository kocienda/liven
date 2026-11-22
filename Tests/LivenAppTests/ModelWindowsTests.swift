import Underling
import LivenAppCore
import XCTest

final class ModelWindowsTests: XCTestCase {
    func testEveryModelTheAPIOffersHasAWindow() {
        XCTAssertEqual(ModelWindows.window(for: AnthropicAPI.defaultModel), 1_000_000)
        for model in AnthropicAPI.fallbackModels {
            XCTAssertNotNil(ModelWindows.window(for: model), model)
        }
    }

    func testAnIdIsReadWithoutItsDateAndWithItsMillion() {
        XCTAssertEqual(ModelWindows.window(for: "claude-haiku-4-5"), 200_000)
        XCTAssertEqual(ModelWindows.window(for: "claude-haiku-4-5-20251001"), 200_000)
        XCTAssertEqual(ModelWindows.window(for: "claude-opus-4-8[1m]"), 1_000_000)
        XCTAssertNil(ModelWindows.window(for: "gpt-5"))
        XCTAssertNil(ModelWindows.window(for: "claude-unknown-9-20990101"))
    }

    func testTheBarReadsLivensTableForATurnThatReportedNoWindow() {
        var transcript = Transcript()
        transcript.begin("p")
        transcript.apply(.model("claude-haiku-4-5-20251001"))
        transcript.apply(.usage(Usage(input: 160_000)))
        let status = UnderlingStatus(transcript, window: ModelWindows.window(for:))
        XCTAssertEqual(status.context, "160.0K / 200K")
        XCTAssertEqual(status.level, .caution)
    }
}
