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
}
