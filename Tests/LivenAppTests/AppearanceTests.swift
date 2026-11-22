import LivenAppCore
import XCTest

final class AppearanceTests: XCTestCase {
    func testTheAppFollowsTheSystemUntilLightOrDarkIsChosenAndKeepsTheChoice() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "appearance-\(UUID().uuidString)"))
        XCTAssertEqual(Settings(defaults).appearance, .system)
        Settings(defaults).appearance = .dark
        XCTAssertEqual(Settings(defaults).appearance, .dark)
        defaults.set("sepia", forKey: "Appearance")
        XCTAssertEqual(Settings(defaults).appearance, .system)
        XCTAssertEqual(AppAppearance.allCases.map(\.title), ["System", "Light", "Dark"])
    }
}
