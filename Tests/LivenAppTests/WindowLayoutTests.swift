import CoreGraphics
import LivenAppCore
import XCTest

final class WindowLayoutTests: XCTestCase {
    let least = CGSize(width: 480, height: 300)

    func testAWindowOpensAtSixElevenFourOnABigScreen() {
        let opening = WindowLayout.opening(screen: CGSize(width: 2000, height: 1200), sidebarShown: true,
                                           inspectorShown: true, inspector: 286, least: least)
        // 1500 across at most: the sidebar 6/21 of it, the canvas 11/21, the inspector as wide as its panes.
        XCTAssertEqual(opening.sidebar, 429)
        XCTAssertEqual(opening.content.width, 429 + 786 + 286)
        XCTAssertEqual(opening.content.height, 1020)
    }

    func testASmallerScreenGivesASmallerWindowInTheSameShares() {
        let opening = WindowLayout.opening(screen: CGSize(width: 1400, height: 860), sidebarShown: true,
                                           inspectorShown: true, inspector: 286, least: least)
        // 92% of 1400 is 1288 across: the sidebar 368, the canvas 675.
        XCTAssertEqual(opening.sidebar, 368)
        XCTAssertEqual(opening.content.width, 368 + 675 + 286)
        XCTAssertEqual(opening.content.height, 731)
    }

    func testAHiddenPanelTakesItsShareOutOfTheWindow() {
        let opening = WindowLayout.opening(screen: CGSize(width: 2000, height: 1200), sidebarShown: false,
                                           inspectorShown: false, inspector: 286, least: least)
        XCTAssertEqual(opening.content.width, 786)
    }

    func testATinyScreenStillGivesTheLeastAndTheSidebarItsLimit() {
        let opening = WindowLayout.opening(screen: CGSize(width: 600, height: 300), sidebarShown: true,
                                           inspectorShown: false, inspector: 286, least: least)
        XCTAssertEqual(opening.sidebar, SidebarWidth.least)
        XCTAssertEqual(opening.content.width, least.width + SidebarWidth.least)
        XCTAssertEqual(opening.content.height, least.height)
    }
}
