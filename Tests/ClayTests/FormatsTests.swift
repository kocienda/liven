import Clay
import XCTest

final class FormatsTests: XCTestCase {
    func testDurationsAreTugs() {
        XCTAssertEqual(ClayFormat.duration(0), "0ms")
        XCTAssertEqual(ClayFormat.duration(0.85), "850ms")
        XCTAssertEqual(ClayFormat.duration(4.27), "4.2s")
        XCTAssertEqual(ClayFormat.duration(9.99), "9.9s")
        XCTAssertEqual(ClayFormat.duration(42.6), "42s")
        XCTAssertEqual(ClayFormat.duration(187), "3m 07s")
        XCTAssertEqual(ClayFormat.duration(3_840), "1h 04m")
        XCTAssertEqual(ClayFormat.duration(-1), "0s")
        XCTAssertEqual(ClayFormat.duration(.nan), "0s")
    }

    func testTheClockShowsMinutesAndSecondsAndHoursOnlyPastAnHour() {
        XCTAssertEqual(ClayFormat.clock(7.9), "0m 07s")
        XCTAssertEqual(ClayFormat.clock(187), "3m 07s")
        XCTAssertEqual(ClayFormat.clock(3_727), "1h 02m 07s")
        XCTAssertEqual(ClayFormat.clock(-3), "0m 00s")
    }

    func testTokenCountsAreTugs() {
        XCTAssertEqual(ClayFormat.tokens(950), "950")
        XCTAssertEqual(ClayFormat.tokens(12_345), "12.3K")
        XCTAssertEqual(ClayFormat.tokens(1_250_000), "1.25M")
        XCTAssertEqual(ClayFormat.tokens(2_100_000_000), "2.10G")
        XCTAssertEqual(ClayFormat.tokens(-208_300), "\u{2212}208.3K")
    }

    func testAWindowDropsItsTrailingZero() {
        XCTAssertEqual(ClayFormat.tokenCap(200_000), "200K")
        XCTAssertEqual(ClayFormat.tokenCap(1_000_000), "1M")
        XCTAssertEqual(ClayFormat.tokenCap(1_500_000), "1.5M")
        XCTAssertEqual(ClayFormat.tokenCap(128_000), "128K")
        XCTAssertEqual(ClayFormat.tokenCap(500), "500")
    }

    func testAModelIdIsShortenedAsTugShortensIt() {
        XCTAssertEqual(ClayFormat.modelName("claude-opus-5-5"), "Opus 5.5")
        XCTAssertEqual(ClayFormat.modelName("claude-sonnet-4-6"), "Sonnet 4.6")
        XCTAssertEqual(ClayFormat.modelName("claude-haiku-4-5-20251001"), "Haiku 4.5")
        XCTAssertEqual(ClayFormat.modelName("claude-opus-4-8[1m]"), "Opus 4.8 \u{00B7} 1M")
        XCTAssertEqual(ClayFormat.modelName("claude-fable-5"), "Fable 5")
        XCTAssertEqual(ClayFormat.modelName("claude-opus"), "Opus")
        XCTAssertEqual(ClayFormat.modelName("claude-3-5-sonnet-20241022"), "claude-3-5-sonnet-20241022")
        XCTAssertEqual(ClayFormat.modelName("gpt-5"), "gpt-5")
    }

    func testAStampNamesItsDayAsAPersonWould() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "America/Los_Angeles"))
        let locale = Locale(identifier: "en_US")
        func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
        }
        let now = at(2026, 11, 21, 0, 5)
        func stamp(_ date: Date) -> String {
            // The clock's space before AM or PM is a narrow no-break space in newer ICU; read it as a space.
            ClayFormat.stamp(date, now: now, calendar: calendar, locale: locale)
                .replacingOccurrences(of: "\u{202F}", with: " ")
        }
        XCTAssertEqual(stamp(at(2026, 11, 21, 0, 1)), "12:01 AM")
        XCTAssertEqual(stamp(at(2026, 11, 20, 23, 50)), "Yesterday, 11:50 PM")
        XCTAssertEqual(stamp(at(2026, 11, 16, 19, 16)), "Monday, 7:16 PM")
        XCTAssertEqual(stamp(at(2026, 8, 4, 19, 16)), "Aug 4, 7:16 PM")
        XCTAssertEqual(stamp(at(2025, 8, 4, 19, 16)), "Aug 4, 2025, 7:16 PM")
        XCTAssertEqual(stamp(at(2026, 11, 22, 9, 0)), "Nov 22, 9:00 AM")
    }

    func testTheTokensValueCarriesTugsMeasures() {
        let tokens = ClayTokens.standard
        XCTAssertEqual(tokens.body.pointSize, 14)
        XCTAssertEqual(tokens.lineHeight, 1.5)
        // Tug's sizes: the name 0.95 of the body, the stamp and the end line 12, the row's icon 1.2 of the body.
        XCTAssertEqual(tokens.name.pointSize, 13.3, accuracy: 0.001)
        XCTAssertEqual(tokens.stamp.pointSize, 12)
        XCTAssertEqual(tokens.endLineSize, 12)
        XCTAssertEqual(tokens.rowIconSize, 16.8, accuracy: 0.001)
        XCTAssertEqual(tokens.cellLabel.pointSize, 9)
        XCTAssertEqual(tokens.cellValue.pointSize, 12)
        XCTAssertEqual(tokens.heading(1).pointSize, 17.5, accuracy: 0.001)
        XCTAssertEqual(tokens.heading(3).pointSize, 14.7, accuracy: 0.001)
        XCTAssertEqual(tokens.heading(6).pointSize, tokens.heading(3).pointSize)
        XCTAssertEqual(tokens.gutter, 36)
        XCTAssertEqual(tokens.followSlack, 60)
    }
}
