import Foundation
@testable import LivenKit
import XCTest

final class PainterSwitchTests: XCTestCase {
    func testCoreGraphicsIsThePainterUnlessTheEnvironmentNamesTheGPU() {
        XCTAssertEqual(Painter.named(in: [:]), .coreGraphics)
        XCTAssertEqual(Painter.named(in: ["LIVEN_PAINTER": "cg"]), .coreGraphics)
        XCTAssertEqual(Painter.named(in: ["LIVEN_PAINTER": "metal"]), .coreGraphics)
        XCTAssertEqual(Painter.named(in: ["LIVEN_PAINTER": "gpu"]), .gpu)
        // With nothing set for the thread or the process, the painter is the environment's.
        XCTAssertEqual(Painter.current, Painter.fromEnvironment)
    }

    func testDuringSetsThePainterForItsBodyAndPutsBackWhatWasThere() throws {
        let outer = Painter.current
        let inside = Painter.during(.gpu) { Painter.current }
        XCTAssertEqual(inside, .gpu)
        XCTAssertEqual(Painter.current, outer)
        Painter.during(.gpu) {
            XCTAssertEqual(Painter.during(.coreGraphics) { Painter.current }, .coreGraphics)
            XCTAssertEqual(Painter.current, .gpu)
        }
        XCTAssertEqual(Painter.current, outer)
        // A body that throws leaves nothing set behind it.
        XCTAssertThrowsError(try Painter.during(.gpu) { throw LivenError("stop") })
        XCTAssertEqual(Painter.current, outer)
    }

    func testAThreadsPainterIsNotReadOnAnother() {
        let outer = Painter.current
        Painter.during(.gpu) {
            var other: Painter?
            let done = DispatchSemaphore(value: 0)
            let thread = Thread {
                other = Painter.current
                done.signal()
            }
            thread.start()
            done.wait()
            XCTAssertEqual(other, outer)
            XCTAssertEqual(Painter.current, .gpu)
        }
    }

    func testUseSetsTheProcessAndAThreadsOwnSettingWinsOverIt() {
        defer { Painter.use(nil) }
        Painter.use(.gpu)
        XCTAssertEqual(Painter.current, .gpu)
        XCTAssertEqual(Painter.during(.coreGraphics) { Painter.current }, .coreGraphics)
        Painter.use(.coreGraphics)
        XCTAssertEqual(Painter.current, .coreGraphics)
        Painter.use(nil)
        XCTAssertEqual(Painter.current, Painter.fromEnvironment)
    }
}
