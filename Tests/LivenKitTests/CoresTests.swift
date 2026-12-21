import Foundation
@testable import LivenKit
import XCTest

final class CoresTests: XCTestCase {
    func testEachGivesResultsInIndexOrder() {
        let expected = (0..<1000).map { $0 * 3 + 1 }
        for workers in [1, 12] {
            XCTAssertEqual(Cores.each(1000, workers: workers) { $0 * 3 + 1 }, expected, "\(workers) workers")
        }
        XCTAssertEqual(Cores.each(0, workers: 12) { $0 }, [])
        XCTAssertEqual(Cores.each(1, workers: 12) { $0 }, [0])
    }

    func testChunksCoverEveryIndexOnce() {
        // 13 and 25 on 12 workers are the counts the old ceiling split ran past the end on.
        for count in [0, 1, 7, 13, 25, 1000] {
            for workers in [1, 3, 12] {
                let ranges = Cores.chunks(count, workers: workers) { $0 }
                XCTAssertEqual(ranges.flatMap { Array($0) }, Array(0..<count), "\(count) on \(workers)")
                if count > 0 {
                    XCTAssertFalse(ranges.contains { $0.isEmpty }, "\(count) on \(workers): an empty range")
                }
                XCTAssertEqual(ranges.count, count <= 1 || workers <= 1 ? 1 : min(workers, count))
            }
        }
    }

    func testSplittingIsThisThreadsAndRestored() {
        XCTAssertEqual(Cores.workers, Cores.performance)
        XCTAssertFalse(Cores.ignoresFloors)
        Cores.splitting(workers: 3, ignoringFloors: true) {
            XCTAssertEqual(Cores.workers, 3)
            XCTAssertTrue(Cores.ignoresFloors)
            var other = 0
            var otherFloors = true
            let done = DispatchSemaphore(value: 0)
            let thread = Thread {
                other = Cores.workers
                otherFloors = Cores.ignoresFloors
                done.signal()
            }
            thread.start()
            done.wait()
            XCTAssertEqual(other, Cores.performance)
            XCTAssertFalse(otherFloors)
            Cores.splitting(workers: 5) {
                XCTAssertEqual(Cores.workers, 5)
                XCTAssertFalse(Cores.ignoresFloors)
            }
            XCTAssertEqual(Cores.workers, 3)
            XCTAssertTrue(Cores.ignoresFloors)
        }
        XCTAssertEqual(Cores.workers, Cores.performance)
        XCTAssertFalse(Cores.ignoresFloors)
        Cores.splitting(workers: 0) { XCTAssertEqual(Cores.workers, 1) }
    }

    func testANestedSplitTakesItsShareOfTheCores() {
        XCTAssertEqual(Cores.shared(12), 12, "a thread no split made has every core")
        // Twelve bodies on twelve workers: each body's own split runs on its thread alone.
        let many = Cores.each(12, workers: 12) { _ in Cores.shared(12) }
        XCTAssertEqual(many, Array(repeating: 1, count: 12))
        let ranges = Cores.each(12, workers: 12) { _ in Cores.chunks(100, workers: 12) { $0 }.count }
        XCTAssertEqual(ranges, Array(repeating: 1, count: 12))
        // Two bodies on twelve: six each, and a split inside one of those six divides them again.
        let two = Cores.each(2, workers: 12) { _ in Cores.shared(12) }
        XCTAssertEqual(two, [6, 6])
        let deeper = Cores.each(2, workers: 12) { _ in Cores.each(3, workers: 12) { _ in Cores.shared(12) } }
        XCTAssertEqual(deeper, [[2, 2, 2], [2, 2, 2]])
        // A body alone in its split keeps the split's workers, and the results are what one thread gives.
        XCTAssertEqual(Cores.each(1, workers: 12) { _ in Cores.shared(12) }, [12])
        let nested = Cores.each(12, workers: 12) { i in Cores.each(50, workers: 12) { $0 + i } }
        XCTAssertEqual(nested, (0..<12).map { i in (0..<50).map { $0 + i } })
        XCTAssertEqual(Cores.shared(12), 12, "the calling thread's share is untouched")
    }
}
