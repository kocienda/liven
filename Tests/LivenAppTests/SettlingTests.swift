import Foundation
import LivenAppCore
import XCTest

/// The turn queue: what runs at once, what waits for the turn in flight, and in what order.
final class SettlingTests: XCTestCase {
    /// A turn that logs its start and keeps its `landed` for the test to call.
    final class Turns {
        var log: [String] = []
        var pending: [String: () -> Void] = [:]

        func start(_ name: String) -> (_ landed: @escaping () -> Void) -> Void {
            { landed in
                self.log.append("start \(name)")
                self.pending[name] = landed
            }
        }

        func land(_ name: String) {
            let landed = pending.removeValue(forKey: name)!
            landed()
        }
    }

    func testABodyRunsAtOnceWhenIdleAndAfterTheTurnOtherwise() {
        let settling = Settling(), turns = Turns()
        settling.whenSettled { turns.log.append("first") }
        XCTAssertEqual(turns.log, ["first"])
        settling.turn(turns.start("a"))
        settling.whenSettled { turns.log.append("second") }
        settling.whenSettled { turns.log.append("third") }
        XCTAssertEqual(turns.log, ["first", "start a"])
        turns.land("a")
        XCTAssertEqual(turns.log, ["first", "start a", "second", "third"])
        XCTAssertFalse(settling.isSettling)
    }

    func testABodyThatStartsATurnStopsTheDrain() {
        let settling = Settling(), turns = Turns()
        settling.turn(turns.start("a"))
        settling.whenSettled {
            turns.log.append("edit")
            settling.turn(turns.start("b"))
        }
        settling.whenSettled { turns.log.append("after") }
        turns.land("a")
        XCTAssertEqual(turns.log, ["start a", "edit", "start b"])
        XCTAssertTrue(settling.inFlight)
        turns.land("b")
        XCTAssertEqual(turns.log, ["start a", "edit", "start b", "after"])
        XCTAssertFalse(settling.isSettling)
    }

    func testTurnsQueuedRunInOrder() {
        let settling = Settling(), turns = Turns()
        settling.turn(turns.start("a"))
        settling.turn(turns.start("b"))
        settling.whenSettled { turns.log.append("body") }
        settling.turn(turns.start("c"))
        XCTAssertEqual(turns.log, ["start a"])
        turns.land("a")
        XCTAssertEqual(turns.log, ["start a", "start b"])
        turns.land("b")
        XCTAssertEqual(turns.log, ["start a", "start b", "body", "start c"])
        turns.land("c")
        XCTAssertFalse(settling.isSettling)
    }

    func testTwoLoadsQueuedBehindATurnStartOnceAndBothContinuationsRun() {
        let settling = Settling(), turns = Turns()
        settling.turn(turns.start("edit"))
        settling.load(turns.start("load 1"), then: { turns.log.append("then 1") })
        settling.load(turns.start("load 2"), then: { turns.log.append("then 2") })
        turns.land("edit")
        XCTAssertEqual(turns.log, ["start edit", "start load 1"])
        turns.land("load 1")
        XCTAssertEqual(turns.log, ["start edit", "start load 1", "then 1", "then 2"])
        XCTAssertFalse(settling.isSettling)
    }

    func testALoadRunningIsNotMergedWithALoadAskedAfterItStarts() {
        let settling = Settling(), turns = Turns()
        settling.load(turns.start("load 1"), then: { turns.log.append("then 1") })
        settling.load(turns.start("load 2"), then: { turns.log.append("then 2") })
        XCTAssertEqual(turns.log, ["start load 1"])
        turns.land("load 1")
        XCTAssertEqual(turns.log, ["start load 1", "then 1", "start load 2"])
        turns.land("load 2")
        XCTAssertEqual(turns.log, ["start load 1", "then 1", "start load 2", "then 2"])
    }

    func testALoadIsNotMergedAcrossABody() {
        let settling = Settling(), turns = Turns()
        settling.turn(turns.start("edit"))
        settling.load(turns.start("load 1"), then: {})
        settling.whenSettled { turns.log.append("body") }
        settling.load(turns.start("load 2"), then: {})
        turns.land("edit")
        turns.land("load 1")
        XCTAssertEqual(turns.log, ["start edit", "start load 1", "body", "start load 2"])
    }

    func testIsSettlingAndOnChangeFollowTheQueue() {
        let settling = Settling(), turns = Turns()
        var seen: [Bool] = []
        settling.onChange = { seen.append(settling.isSettling) }
        XCTAssertFalse(settling.isSettling)
        settling.whenSettled {}
        XCTAssertEqual(seen, [])
        settling.turn(turns.start("a"))
        XCTAssertTrue(settling.isSettling)
        settling.turn(turns.start("b"))
        XCTAssertEqual(seen, [true])
        turns.land("a")
        XCTAssertTrue(settling.isSettling)
        XCTAssertEqual(seen, [true])
        turns.land("b")
        XCTAssertFalse(settling.isSettling)
        XCTAssertEqual(seen, [true, false])
    }

    func testABodyRunFromTheQueueMayRunNowAndRunsItsOwnBodyAtOnce() {
        let settling = Settling(), turns = Turns()
        XCTAssertTrue(settling.mayRunNow)
        settling.turn(turns.start("a"))
        XCTAssertFalse(settling.mayRunNow)
        settling.whenSettled {
            XCTAssertTrue(settling.mayRunNow)
            settling.whenSettled { turns.log.append("again") }
            turns.log.append("first")
        }
        settling.whenSettled { turns.log.append("second") }
        turns.land("a")
        XCTAssertEqual(turns.log, ["start a", "again", "first", "second"])
    }

    func testATurnThatLandsAsItStartsLetsTheQueueGoOn() {
        let settling = Settling()
        var log: [String] = []
        settling.turn { landed in log.append("a"); landed() }
        settling.whenSettled { log.append("body") }
        XCTAssertEqual(log, ["a", "body"])
        XCTAssertFalse(settling.isSettling)
    }

    func testTheUndoManagerWaitsWhileSettling() {
        let undo = SettlingUndoManager()
        undo.groupsByEvent = false
        var settling = false
        var undone = 0
        undo.settling = { settling }
        undo.beginUndoGrouping()
        undo.registerUndo(withTarget: self) { _ in undone += 1 }
        undo.endUndoGrouping()
        XCTAssertTrue(undo.canUndo)
        settling = true
        XCTAssertFalse(undo.canUndo)
        undo.undo()
        XCTAssertEqual(undone, 0)
        settling = false
        XCTAssertTrue(undo.canUndo)
        undo.undo()
        XCTAssertEqual(undone, 1)
    }
}
