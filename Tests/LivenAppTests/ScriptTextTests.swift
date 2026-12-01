import LivenAppCore
import XCTest

final class ScriptTextTests: XCTestCase {
    func testTheScriptsTextStartsMonospacedAt15AndIsKept() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "script-text-\(UUID().uuidString)"))
        let settings = Settings(defaults)
        XCTAssertEqual(settings.scriptText, ScriptText(face: .monospaced, size: 15))
        // The face and size the Script has always been set in.
        XCTAssertEqual(settings.scriptText.font, NSFont.monospacedSystemFont(ofSize: 15, weight: .regular))

        settings.scriptText = ScriptText(face: .serif, size: 18)
        XCTAssertEqual(Settings(defaults).scriptText, ScriptText(face: .serif, size: 18))
        XCTAssertEqual(Settings(defaults).scriptText.font.pointSize, 18)
    }

    func testASizeIsHeldWithinTheOnesOffered() throws {
        XCTAssertEqual(ScriptText(size: 4).size, 11)
        XCTAssertEqual(ScriptText(size: 90).size, 24)
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "script-text-\(UUID().uuidString)"))
        defaults.set(200, forKey: "ScriptTextSize")
        XCTAssertEqual(Settings(defaults).scriptText.size, 24)
    }

    func testEachFaceIsItsOwnFamily() {
        let fonts = ScriptFace.allCases.map { ScriptText(face: $0, size: 15).font }
        XCTAssertEqual(Set(fonts.map(\.fontName)).count, ScriptFace.allCases.count)
        XCTAssertTrue(fonts[0].isFixedPitch)
    }
}
