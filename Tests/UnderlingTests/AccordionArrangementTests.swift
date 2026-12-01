@testable import Underling
import XCTest

final class AccordionArrangementTests: XCTestCase {
    private func arranged(_ ids: [String]) -> UnderlingAccordionArrangement {
        var arrangement = UnderlingAccordionArrangement()
        for id in ids { arrangement.insert(id) }
        return arrangement
    }

    func testItemsStandInTheOrderTheyWereAddedOrPut() {
        var arrangement = arranged(["a", "b", "c"])
        XCTAssertEqual(arrangement.items, ["a", "b", "c"])
        XCTAssertTrue(arrangement.insert("x", at: 1))
        XCTAssertEqual(arrangement.items, ["a", "x", "b", "c"])
        XCTAssertFalse(arrangement.insert("a"), "an item already held is not held twice")
        XCTAssertEqual(arrangement.items, ["a", "x", "b", "c"])
    }

    func testAHiddenItemKeepsItsPlace() {
        var arrangement = arranged(["a", "b", "c"])
        XCTAssertTrue(arrangement.setHidden(true, for: "b"))
        XCTAssertFalse(arrangement.setHidden(true, for: "b"))
        XCTAssertEqual(arrangement.visible, ["a", "c"])
        XCTAssertEqual(arrangement.items, ["a", "b", "c"])
        arrangement.move(at: 0, to: 2)
        arrangement.setHidden(false, for: "b")
        XCTAssertEqual(arrangement.visible, ["b", "c", "a"])
    }

    func testAMoveTakesTheIndexTheItemStandsAtOnceMoved() {
        var arrangement = arranged(["a", "b", "c", "d"])
        XCTAssertTrue(arrangement.move(at: 0, to: 2))
        XCTAssertEqual(arrangement.items, ["b", "c", "a", "d"])
        XCTAssertTrue(arrangement.move(at: 3, to: 0))
        XCTAssertEqual(arrangement.items, ["d", "b", "c", "a"])
        XCTAssertFalse(arrangement.move(at: 1, to: 1))
        XCTAssertFalse(arrangement.move(at: 0, to: 4))
        XCTAssertFalse(arrangement.move(at: -1, to: 0))
    }

    func testAVisibleIndexNamesItsItemAmongTheHidden() {
        var arrangement = arranged(["a", "b", "c", "d"])
        arrangement.setHidden(true, for: "a")
        arrangement.setHidden(true, for: "c")
        XCTAssertEqual(arrangement.itemIndex(forVisibleIndex: 0), 1)
        XCTAssertEqual(arrangement.itemIndex(forVisibleIndex: 1), 3)
        XCTAssertEqual(arrangement.itemIndex(forVisibleIndex: 2), 3, "the end is after the last visible item")
        XCTAssertNil(arrangement.itemIndex(forVisibleIndex: 3))
        XCTAssertNil(UnderlingAccordionArrangement().itemIndex(forVisibleIndex: 0))
    }

    func testAMoveTargetPutsAnItemAtAPlaceAmongTheOthersShown() {
        var arrangement = arranged(["a", "hidden", "b", "c"])
        arrangement.setHidden(true, for: "hidden")
        // The others shown, without c, are a and b: c to the top, between them, or where it is.
        XCTAssertEqual(arrangement.moveTarget("c", toVisibleIndex: 0), 0)
        XCTAssertEqual(arrangement.moveTarget("c", toVisibleIndex: 1), 2, "before b, after the hidden item")
        XCTAssertNil(arrangement.moveTarget("c", toVisibleIndex: 2), "where it stands")
        XCTAssertEqual(arrangement.moveTarget("a", toVisibleIndex: 2), 3, "after c, the last shown")
        XCTAssertNil(arrangement.moveTarget("a", toVisibleIndex: 3))
        XCTAssertNil(arrangement.moveTarget("a", toVisibleIndex: -1))
        XCTAssertNil(arrangement.moveTarget("nobody", toVisibleIndex: 0))
        let to = arrangement.moveTarget("a", toVisibleIndex: 1)!
        arrangement.move(at: 0, to: to)
        XCTAssertEqual(arrangement.visible, ["b", "a", "c"])
    }

    func testCollapsingOneAndAll() {
        var arrangement = UnderlingAccordionArrangement()
        arrangement.insert("a")
        arrangement.insert("b", collapsed: true)
        arrangement.insert("pinned", collapsed: true, canCollapse: false)
        arrangement.insert("c")
        XCTAssertTrue(arrangement.isCollapsed("b"))
        XCTAssertFalse(arrangement.isCollapsed("pinned"), "an item that cannot collapse is open whatever it asks")
        XCTAssertFalse(arrangement.setCollapsed(true, for: "pinned"))
        XCTAssertFalse(arrangement.setCollapsed(true, for: "b"), "nothing changed")
        XCTAssertFalse(arrangement.setCollapsed(true, for: "nobody"))
        XCTAssertTrue(arrangement.canSetAll(collapsed: true))
        XCTAssertEqual(arrangement.setAllCollapsed(true), ["a", "c"])
        XCTAssertFalse(arrangement.canSetAll(collapsed: true))
        XCTAssertEqual(arrangement.setAllCollapsed(false), ["a", "b", "c"])
        XCTAssertFalse(arrangement.canSetAll(collapsed: false))
    }

    func testCollapseAllReachesHiddenItemsToo() {
        var arrangement = arranged(["a", "b"])
        arrangement.setHidden(true, for: "b")
        XCTAssertEqual(arrangement.setAllCollapsed(true), ["a", "b"])
        XCTAssertTrue(arrangement.isCollapsed("b"))
    }

    func testARemovedItemReturnsToItsPlaceAndItsState() {
        var arrangement = arranged(["a", "b", "c"])
        arrangement.setCollapsed(true, for: "b")
        arrangement.setHidden(true, for: "b")
        XCTAssertTrue(arrangement.remove("b"))
        XCTAssertFalse(arrangement.remove("b"))
        XCTAssertEqual(arrangement.items, ["a", "c"])
        arrangement.insert("b", collapsed: false)
        XCTAssertEqual(arrangement.items, ["a", "b", "c"])
        XCTAssertTrue(arrangement.isCollapsed("b"), "what it was is kept over what it asks")
        XCTAssertFalse(arrangement.isHidden("b"), "hidden is the host's to say each time")
    }

    func testAnItemPutBetweenTwoStandsBetweenThemWhateverIsAbsentThere() {
        var arrangement = arranged(["a", "gone", "b"])
        arrangement.remove("gone")
        arrangement.insert("new", at: 1)
        XCTAssertEqual(arrangement.items, ["a", "new", "b"])
        arrangement.insert("gone")
        XCTAssertEqual(arrangement.items, ["a", "gone", "new", "b"], "gone returns right after a, where it stood")
    }

    func testWhatAnAutosaveWritesAndReadsBack() {
        var arrangement = arranged(["a", "b", "c"])
        arrangement.move(at: 2, to: 0)
        arrangement.setCollapsed(true, for: "a")
        arrangement.remove("b")
        let saved = arrangement.saved
        XCTAssertEqual(saved, .init(order: ["c", "a", "b"], collapsed: ["a"]), "a removed item is still saved")
        XCTAssertEqual(UnderlingAccordionArrangement.Saved(plist: saved.plist), saved)
        XCTAssertNil(UnderlingAccordionArrangement.Saved(plist: "nonsense"))
        XCTAssertNil(UnderlingAccordionArrangement.Saved(plist: ["collapsed": ["a"]]))
        XCTAssertEqual(UnderlingAccordionArrangement.Saved(plist: ["order": ["a"]]), .init(order: ["a"], collapsed: []))
    }

    func testARestoreBeforeTheItemsPlacesThemAsTheyAreAdded() {
        var arrangement = UnderlingAccordionArrangement()
        arrangement.restore(.init(order: ["c", "a", "b"], collapsed: ["a"]))
        arrangement.insert("a")
        arrangement.insert("b", collapsed: true)
        arrangement.insert("c")
        XCTAssertEqual(arrangement.items, ["c", "a", "b"])
        XCTAssertTrue(arrangement.isCollapsed("a"))
        XCTAssertFalse(arrangement.isCollapsed("b"), "the saved state wins over the default it is added with")
    }

    func testAnItemTheSavedOrderNeverSawTakesThePlaceItWasAddedAt() {
        var arrangement = UnderlingAccordionArrangement()
        arrangement.restore(.init(order: ["c", "a", "b"], collapsed: []))
        arrangement.insert("a")
        arrangement.insert("new", collapsed: true)
        arrangement.insert("c", at: 0)
        XCTAssertEqual(arrangement.items, ["c", "a", "new"])
        XCTAssertTrue(arrangement.isCollapsed("new"))
        arrangement.insert("b")
        XCTAssertEqual(arrangement.items, ["c", "a", "new", "b"],
                       "new was put after the last item held, a, which is before b's saved place")
    }

    func testARestoreAfterTheItemsReordersThemAndKeepsTheUnseenNearTheirNeighbors() {
        var arrangement = arranged(["first", "a", "new", "b", "c"])
        arrangement.setCollapsed(true, for: "new")
        arrangement.setCollapsed(true, for: "c")
        arrangement.restore(.init(order: ["c", "ghost", "b", "a", "a"], collapsed: ["b", "ghost"]))
        XCTAssertEqual(arrangement.items, ["first", "c", "b", "a", "new"])
        XCTAssertEqual(arrangement.order, ["first", "c", "ghost", "b", "a", "new"])
        XCTAssertTrue(arrangement.isCollapsed("b"))
        XCTAssertFalse(arrangement.isCollapsed("c"), "saved open")
        XCTAssertTrue(arrangement.isCollapsed("new"), "never saved, keeps its own")
        arrangement.insert("ghost")
        XCTAssertEqual(arrangement.items, ["first", "c", "ghost", "b", "a", "new"])
        XCTAssertTrue(arrangement.isCollapsed("ghost"), "a saved identifier with no item is kept for its return")
    }

    func testARestoredItemThatCannotCollapseStaysOpen() {
        var arrangement = UnderlingAccordionArrangement()
        arrangement.insert("pinned", canCollapse: false)
        arrangement.restore(.init(order: ["pinned"], collapsed: ["pinned"]))
        XCTAssertFalse(arrangement.isCollapsed("pinned"))
    }

    func testTheUserDefaultsKeepItUnderItsName() throws {
        let suite = "UnderlingAccordionArrangementTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertNil(UnderlingAccordionArrangement.Saved.load("Inspector", from: defaults))
        let saved = UnderlingAccordionArrangement.Saved(order: ["b", "a"], collapsed: ["a"])
        saved.store("Inspector", in: defaults)
        XCTAssertEqual(UnderlingAccordionArrangement.Saved.load("Inspector", from: defaults), saved)
        XCTAssertNil(UnderlingAccordionArrangement.Saved.load("Other", from: defaults))
    }
}
