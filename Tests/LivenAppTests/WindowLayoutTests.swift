import CoreGraphics
import LivenAppCore
import XCTest

final class WindowLayoutTests: XCTestCase {
    let least = CGSize(width: 480, height: 300)

    func testAWindowOpensAtSixElevenFourOnABigScreen() {
        let opening = WindowLayout.opening(screen: CGSize(width: 2000, height: 1200), sidebarShown: true,
                                           inspectorShown: true, inspector: 286, least: least)
        // 1300 across at most and 55% of the screen down (the user's call, 2026-11-22: 1500 and 85% opened too big):
        // the sidebar 6/21 of it, the canvas 11/21, the inspector as wide as its panes; the sidebar never under its
        // least, the width its status bar needs for all three cells (the user's call, 2026-11-23).
        let sidebar = max(371, SidebarWidth.least)
        XCTAssertEqual(opening.sidebar, sidebar)
        XCTAssertEqual(opening.content.width, sidebar + 681 + 286)
        XCTAssertEqual(opening.content.height, 660)
    }

    func testASmallerScreenGivesASmallerWindowInTheSameShares() {
        let opening = WindowLayout.opening(screen: CGSize(width: 1400, height: 860), sidebarShown: true,
                                           inspectorShown: true, inspector: 286, least: least)
        // 92% of 1400 is 1288 across: the sidebar 368, the canvas 675; the sidebar never under its least, the width its
        // status bar needs for all three cells (the user's call, 2026-11-23).
        let sidebar = max(368, SidebarWidth.least)
        XCTAssertEqual(opening.sidebar, sidebar)
        XCTAssertEqual(opening.content.width, sidebar + 675 + 286)
        XCTAssertEqual(opening.content.height, 473)
    }

    func testAHiddenPanelTakesItsShareOutOfTheWindow() {
        let opening = WindowLayout.opening(screen: CGSize(width: 2000, height: 1200), sidebarShown: false,
                                           inspectorShown: false, inspector: 286, least: least)
        XCTAssertEqual(opening.content.width, 681)
    }

    func testAWindowOpensAtTheSizeTheLastWasLeftAtWithinTheScreen() {
        let screen = CGSize(width: 2000, height: 1200)
        let kept = WindowLayout.opening(screen: screen, sidebarShown: true, inspectorShown: true, inspector: 286,
                                        least: least, kept: CGSize(width: 1100, height: 900))
        XCTAssertEqual(kept.content, CGSize(width: 1100, height: 900))
        let huge = WindowLayout.opening(screen: screen, sidebarShown: true, inspectorShown: true, inspector: 286,
                                        least: least, kept: CGSize(width: 5000, height: 100))
        XCTAssertEqual(huge.content, CGSize(width: 2000, height: least.height))
    }

    func testATinyScreenStillGivesTheLeastAndTheSidebarItsLimit() {
        let opening = WindowLayout.opening(screen: CGSize(width: 600, height: 300), sidebarShown: true,
                                           inspectorShown: false, inspector: 286, least: least)
        XCTAssertEqual(opening.sidebar, SidebarWidth.least)
        XCTAssertEqual(opening.content.width, least.width + SidebarWidth.least)
        XCTAssertEqual(opening.content.height, least.height)
    }
}
