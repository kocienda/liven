import Foundation
import LivenAppCore
import LivenKit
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

        /// The stop each load was started with, by name.
        var stops: [String: LoadStop] = [:]

        /// A load that logs its start and keeps its stop and its `landed` for the test.
        func load(_ name: String) -> Settling.Load {
            { stop, landed in
                self.stops[name] = stop
                self.start(name)(landed)
            }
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
        settling.load(turns.load("load 1"), then: { turns.log.append("then 1") })
        settling.load(turns.load("load 2"), then: { turns.log.append("then 2") })
        turns.land("edit")
        XCTAssertEqual(turns.log, ["start edit", "start load 1"])
        turns.land("load 1")
        XCTAssertEqual(turns.log, ["start edit", "start load 1", "then 1", "then 2"])
        XCTAssertFalse(settling.isSettling)
    }

    func testALoadRunningIsNotMergedWithALoadAskedAfterItStarts() {
        let settling = Settling(), turns = Turns()
        settling.load(turns.load("load 1"), then: { turns.log.append("then 1") })
        settling.load(turns.load("load 2"), then: { turns.log.append("then 2") })
        XCTAssertEqual(turns.log, ["start load 1"])
        turns.land("load 1")
        XCTAssertEqual(turns.log, ["start load 1", "then 1", "start load 2"])
        turns.land("load 2")
        XCTAssertEqual(turns.log, ["start load 1", "then 1", "start load 2", "then 2"])
    }

    func testALoadIsNotMergedAcrossABody() {
        let settling = Settling(), turns = Turns()
        settling.turn(turns.start("edit"))
        settling.load(turns.load("load 1"), then: {})
        settling.whenSettled { turns.log.append("body") }
        settling.load(turns.load("load 2"), then: {})
        turns.land("edit")
        turns.land("load 1")
        XCTAssertEqual(turns.log, ["start edit", "start load 1", "body", "start load 2"])
    }

    func testALoadAskedWhileALoadRunsStopsTheStaleOne() {
        let settling = Settling(), turns = Turns()
        settling.load(turns.load("load 1"), then: { turns.log.append("then 1") })
        XCTAssertFalse(turns.stops["load 1"]!.isStopped)
        settling.load(turns.load("load 2"), then: { turns.log.append("then 2") })
        XCTAssertTrue(turns.stops["load 1"]!.isStopped)
        // The stopped load still lands, its continuation run, and the newer one starts unstopped.
        turns.land("load 1")
        XCTAssertEqual(turns.log, ["start load 1", "then 1", "start load 2"])
        XCTAssertFalse(turns.stops["load 2"]!.isStopped)
        turns.land("load 2")
        XCTAssertFalse(settling.isSettling)
    }

    /// While a load runs, or waits behind an edit's turn, the window's line says a newer change stops it; with none, no load.
    func testWhetherALoadIsUnderWay() {
        let settling = Settling(), turns = Turns()
        XCTAssertFalse(settling.loading)
        settling.turn(turns.start("edit"))
        XCTAssertFalse(settling.loading, "an edit's turn alone is no load")
        settling.load(turns.load("load 1"), then: {})
        XCTAssertTrue(settling.loading, "a load waits behind the edit")
        turns.land("edit")
        XCTAssertTrue(settling.loading, "the load is in flight")
        settling.load(turns.load("load 2"), then: {})
        XCTAssertTrue(turns.stops["load 1"]!.isStopped, "a newer change's load stops it")
        turns.land("load 1")
        XCTAssertTrue(settling.loading)
        turns.land("load 2")
        XCTAssertFalse(settling.loading)
        XCTAssertEqual(Baking.reading("chirp.liven", load: true), "Reading chirp.liven… a newer change to its files stops this read and starts it again")
        XCTAssertEqual(Baking.reading("chirp.liven", load: false), "Reading chirp.liven…")
    }

    func testALoadRunsWholeWhereABodyOrATurnWaitsBehindIt() {
        let settling = Settling(), turns = Turns()
        settling.load(turns.load("load 1"), then: {})
        settling.whenSettled { turns.log.append("body") }
        settling.load(turns.load("load 2"), then: {})
        XCTAssertFalse(turns.stops["load 1"]!.isStopped)
        turns.land("load 1")
        turns.land("load 2")
        settling.load(turns.load("load 3"), then: {})
        settling.turn(turns.start("edit"))
        settling.load(turns.load("load 4"), then: {})
        XCTAssertFalse(turns.stops["load 3"]!.isStopped)
        // A turn in flight is no load, and is never stopped.
        turns.land("load 3")
        settling.load(turns.load("load 5"), then: {})
        XCTAssertNil(turns.stops["load 4"])
        XCTAssertEqual(turns.log.last, "start edit")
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
