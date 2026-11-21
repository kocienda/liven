import LivenAppCore
import XCTest

/// The words the Settings window shows: the AI connection's status row, Test Connection's answer, the onion
/// skin's steps, and the Presets row with what Install and Remove say.
final class SettingsTextTests: XCTestCase {
    func testClaudeCodesStatusIsShortWithTheAccountInTheTooltip() {
        XCTAssertEqual(SettingsText.status(.signedIn(email: "someone@example.com", plan: "max")),
                       ConnectionStatus(tone: .ready, text: "Signed in · Max", tooltip: "Signed in as someone@example.com"))
        XCTAssertEqual(SettingsText.status(.signedIn(email: nil, plan: nil)), ConnectionStatus(tone: .ready, text: "Signed in"))
        XCTAssertEqual(SettingsText.status(.signedOut), ConnectionStatus(tone: .needed, text: "Not signed in"))
        XCTAssertEqual(SettingsText.status(.notInstalled), ConnectionStatus(tone: .needed, text: "Not installed"))
        XCTAssertEqual(SettingsText.status(.noAnswer), ConnectionStatus(tone: .unknown, text: "No answer"))
        XCTAssertEqual(SettingsText.status(nil as ClaudeCodeState?), ConnectionStatus(tone: .unknown, text: "Checking…"))
    }

    func testTheAPIsStatusSaysWhetherAKeyIsKept() {
        XCTAssertEqual(SettingsText.status(keySet: true), ConnectionStatus(tone: .ready, text: "Key stored"))
        XCTAssertEqual(SettingsText.status(keySet: false), ConnectionStatus(tone: .needed, text: "No key"))
    }

    func testATestThatRepliedSaysHowLongTheReplyTook() {
        XCTAssertEqual(SettingsText.replied(after: 1.26), "Replied in 1.3 s")
        XCTAssertEqual(SettingsText.replied(after: 0.04), "Replied in under 0.1 s")
        XCTAssertEqual(SettingsText.replied(after: 12), "Replied in 12.0 s")
    }

    func testATestThatFailedSaysItsErrorInOneLine() {
        XCTAssertEqual(SettingsText.failed("No key is set.\nMake one in the Console."), "No key is set.")
        XCTAssertEqual(SettingsText.failed("\n  \n  The API answered 401  \nmore"), "The API answered 401")
        XCTAssertEqual(SettingsText.failed(""), "The test failed.")
        let long = String(repeating: "word ", count: 40)
        let cut = SettingsText.failed(long)
        XCTAssertLessThanOrEqual(cut.count, 90)
        XCTAssertTrue(cut.hasSuffix("…"))
    }

    func testTheOnionSkinsStepsAreOneToTenAndTheOneSet() {
        XCTAssertEqual(SettingsText.onionSteps(including: 3), Array(1...10))
        XCTAssertEqual(SettingsText.onionSteps(including: 24), Array(1...10) + [24])
        XCTAssertEqual(SettingsText.frames(1), "1 frame")
        XCTAssertEqual(SettingsText.frames(4), "4 frames")
    }

    var tug: Preset {
        get throws {
            let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            return try Preset(folder: package.appendingPathComponent("App/Presets/tug"))
        }
    }

    func testThePresetsRowSaysInstallOrRemoveAndWhetherItIsInstalled() throws {
        let tug = try tug
        XCTAssertEqual(SettingsText.presetAction(installed: false), "Install")
        XCTAssertEqual(SettingsText.presetAction(installed: true), "Remove")
        XCTAssertEqual(SettingsText.presetLine(tug, installed: false), tug.about)
        XCTAssertEqual(SettingsText.presetLine(tug, installed: true), "Installed. " + tug.about)
    }

    func testInstallNamesTheLibrarysFilesItWouldReplaceByTheirPathsInIt() throws {
        let tug = try tug
        let library = Library(URL(fileURLWithPath: "/tmp/lib", isDirectory: true))
        XCTAssertEqual(SettingsText.needsLibrary(tug).message, "Installing Tug needs a library")
        XCTAssertEqual(SettingsText.replacing(tug, [URL(fileURLWithPath: "/tmp/lib/styles/paper.toml")], in: library),
                       SettingsText.Alert(message: "Installing Tug replaces 1 file in the library",
                                          info: "This file differs from Tug’s and will be replaced:\nstyles/paper.toml"))
        XCTAssertEqual(SettingsText.replacing(tug, [URL(fileURLWithPath: "/tmp/lib/styles/paper.toml"), URL(fileURLWithPath: "/tmp/lib/styles/tug.toml")], in: library).message,
                       "Installing Tug replaces 2 files in the library")
        XCTAssertEqual(SettingsText.relative(URL(fileURLWithPath: "/elsewhere/a.toml"), in: library), "/elsewhere/a.toml")
    }

    func testRemoveSaysWhichFilesItKeptAndNothingWhereItKeptNone() throws {
        let tug = try tug
        let library = Library(URL(fileURLWithPath: "/tmp/lib", isDirectory: true))
        XCTAssertNil(SettingsText.removed(tug, left: [], in: library))
        XCTAssertEqual(SettingsText.removed(tug, left: [URL(fileURLWithPath: "/tmp/lib/styles/paper.toml")], in: library),
                       SettingsText.Alert(message: "Tug is removed, and 1 file is kept",
                                          info: "It was changed after Tug installed it, so it stays in the library:\nstyles/paper.toml"))
        XCTAssertEqual(SettingsText.removed(tug, left: [URL(fileURLWithPath: "/tmp/lib/a.toml"), URL(fileURLWithPath: "/tmp/lib/b.toml")], in: library)?.message,
                       "Tug is removed, and 2 files are kept")
    }
}
