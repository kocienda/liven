@testable import Underling
import XCTest

final class StatusTests: XCTestCase {
    private let sent = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func testBeforeAnyTurnTheBarIsIdle() {
        let status = UnderlingStatus(Transcript())
        XCTAssertEqual(status.state, .idle)
        XCTAssertEqual(status.time, "0m 00s")
        XCTAssertEqual(status.context, "\u{2013}")
        XCTAssertEqual(status.level, .normal)
    }

    func testTheCellsFollowTheRunningTurn() {
        var transcript = Transcript()
        transcript.begin("p", at: sent)
        transcript.apply(.model("claude-opus-5-5"))
        transcript.apply(.text("Hello"))
        let running = UnderlingStatus(transcript, now: sent.addingTimeInterval(7.9))
        XCTAssertEqual(running.state, .streaming)
        XCTAssertEqual(running.time, "0m 07s")
        XCTAssertEqual(running.context, "\u{2013}")
        transcript.apply(.usage(Usage(input: 100, cacheRead: 123_300)))
        // The window comes from the host when the connection reports none, and the used figure alone without one.
        XCTAssertEqual(UnderlingStatus(transcript, now: sent).context, "123.4K")
        XCTAssertEqual(UnderlingStatus(transcript, now: sent, window: { _ in 200_000 }).context, "123.4K / 200K")
        transcript.apply(.window(1_000_000))
        XCTAssertEqual(UnderlingStatus(transcript, now: sent, window: { _ in 200_000 }).context, "123.4K / 1M")
        transcript.finish(.finished, at: sent.addingTimeInterval(187))
        let done = UnderlingStatus(transcript, now: sent.addingTimeInterval(500))
        XCTAssertEqual(done.state, .done)
        XCTAssertEqual(done.time, "3m 07s")
    }

    func testANewTurnKeepsTheContextTheLastOneLeft() {
        var transcript = Transcript()
        transcript.begin("p", at: sent)
        transcript.apply(.usage(Usage(input: 50_000)))
        transcript.apply(.window(200_000))
        transcript.finish(.finished, at: sent.addingTimeInterval(1))
        transcript.begin("again", at: sent.addingTimeInterval(10))
        let status = UnderlingStatus(transcript, now: sent.addingTimeInterval(12))
        XCTAssertEqual(status.state, .waiting)
        XCTAssertEqual(status.time, "0m 02s")
        XCTAssertEqual(status.context, "50.0K / 200K")
    }

    func testContextTurnsCautionAtThreeQuartersAndDangerAtNineTenths() {
        XCTAssertEqual(UnderlingStatus.context(used: 149_999, window: 200_000).1, .normal)
        XCTAssertEqual(UnderlingStatus.context(used: 150_000, window: 200_000).1, .caution)
        XCTAssertEqual(UnderlingStatus.context(used: 179_999, window: 200_000).1, .caution)
        XCTAssertEqual(UnderlingStatus.context(used: 180_000, window: 200_000).1, .danger)
        XCTAssertEqual(UnderlingStatus.context(used: 900_000, window: nil).1, .normal)
        XCTAssertEqual(UnderlingStatus.context(used: 5, window: 0).0, "5")
    }

    func testTheBarShowsItsCells() {
        let bar = UnderlingStatusBarView()
        bar.windowSize = { _ in 200_000 }
        var transcript = Transcript()
        transcript.begin("p", at: sent)
        transcript.apply(.model("claude-opus-5-5"))
        transcript.apply(.usage(Usage(input: 190_000)))
        bar.show(transcript, now: sent.addingTimeInterval(65))
        XCTAssertEqual(bar.shown.state, "Waiting")
        XCTAssertEqual(bar.shown.time, "1m 05s")
        XCTAssertEqual(bar.shown.context, "190.0K / 200K")
        XCTAssertEqual(bar.status.level, .danger)
    }

    func testEachCellKeepsItsWidthAsItsValueChanges() {
        // Tug's 18ch, 15ch and 14ch, counted in a zero of the row's face.
        let widths: UnderlingStatusCell.Widths = (18, 15, 14)
        XCTAssertEqual(UnderlingStatusCell.state.width(widths, zero: 6), 108)
        XCTAssertEqual(UnderlingStatusCell.time.width(widths, zero: 6), 90)
        XCTAssertEqual(UnderlingStatusCell.context.width(widths, zero: 6), 84)
        XCTAssertEqual(UnderlingStatusCell.state.width(widths, zero: 5.9), 107, "rounded up to whole points")
        // TIME goes first when the three do not fit, as it does in Tug.
        XCTAssertEqual(UnderlingStatusCell.shown(in: 334, widths: widths, zero: 6, gap: 26), UnderlingStatusCell.allCases)
        XCTAssertEqual(UnderlingStatusCell.shown(in: 333, widths: widths, zero: 6, gap: 26), [.state, .context])

        let bar = UnderlingStatusBarView()
        bar.windowSize = { _ in 1_000_000 }
        let before = bar.cellWidths
        var transcript = Transcript()
        transcript.begin("p", at: sent)
        transcript.apply(.model("claude-opus-5-5"))
        transcript.apply(.usage(Usage(input: 253_600)))
        bar.show(transcript, now: sent.addingTimeInterval(3_725))
        XCTAssertEqual(bar.shown.context, "253.6K / 1M")
        XCTAssertEqual(bar.cellWidths, before, "a value that changes never moves a cell")
        transcript.finish(.finished, at: sent.addingTimeInterval(4_000))
        bar.show(transcript)
        XCTAssertEqual(bar.cellWidths, before)
    }

    func testContextsWindowStandsApartAfterItsSlash() {
        XCTAssertEqual(UnderlingStatus.contextParts("253.6K / 1M").used, "253.6K")
        XCTAssertEqual(UnderlingStatus.contextParts("253.6K / 1M").window, " / 1M")
        XCTAssertEqual(UnderlingStatus.contextParts("5").used, "5")
        XCTAssertNil(UnderlingStatus.contextParts("5").window)
    }
}
