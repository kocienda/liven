import Underling
import LivenAppCore
import XCTest

final class EditorTabsTests: XCTestCase {
    func testTabsStartSoftAndFourWideAndAreKept() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "editor-tabs-\(UUID().uuidString)"))
        let settings = Settings(defaults)
        // Tug's defaults until Settings ▸ Editing says otherwise.
        XCTAssertEqual(settings.editorTabs, EditorTabs(soft: true, width: 4))

        settings.editorTabs = EditorTabs(soft: false, width: 8)
        XCTAssertEqual(Settings(defaults).editorTabs, EditorTabs(soft: false, width: 8))
        XCTAssertEqual(defaults.object(forKey: Settings.softTabsKey) as? Bool, false)
        XCTAssertEqual(defaults.integer(forKey: Settings.tabWidthKey), 8)

        // A width outside the ones offered is held to them.
        defaults.set(40, forKey: Settings.tabWidthKey)
        XCTAssertEqual(Settings(defaults).editorTabs.width, 16)
        defaults.set(-3, forKey: Settings.tabWidthKey)
        XCTAssertEqual(Settings(defaults).editorTabs.width, 4)
    }

    func testTheTabsAreUnderlingsTabs() {
        XCTAssertEqual(EditorTabs(soft: false, width: 2).underling, UnderlingLineEditing.Tabs(soft: false, width: 2))
        XCTAssertEqual(EditorTabs(width: 0).width, 1)
    }
}
