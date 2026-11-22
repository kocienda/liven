import AppKit
import Underling
import XCTest

final class FormatsTests: XCTestCase {
    func testDurationsAreTugs() {
        XCTAssertEqual(UnderlingFormat.duration(0), "0ms")
        XCTAssertEqual(UnderlingFormat.duration(0.85), "850ms")
        XCTAssertEqual(UnderlingFormat.duration(4.27), "4.2s")
        XCTAssertEqual(UnderlingFormat.duration(9.99), "9.9s")
        XCTAssertEqual(UnderlingFormat.duration(42.6), "42s")
        XCTAssertEqual(UnderlingFormat.duration(187), "3m 07s")
        XCTAssertEqual(UnderlingFormat.duration(3_840), "1h 04m")
        XCTAssertEqual(UnderlingFormat.duration(-1), "0s")
        XCTAssertEqual(UnderlingFormat.duration(.nan), "0s")
    }

    func testTheClockShowsMinutesAndSecondsAndHoursOnlyPastAnHour() {
        XCTAssertEqual(UnderlingFormat.clock(7.9), "0m 07s")
        XCTAssertEqual(UnderlingFormat.clock(187), "3m 07s")
        XCTAssertEqual(UnderlingFormat.clock(3_727), "1h 02m 07s")
        XCTAssertEqual(UnderlingFormat.clock(-3), "0m 00s")
    }

    func testTokenCountsAreTugs() {
        XCTAssertEqual(UnderlingFormat.tokens(950), "950")
        XCTAssertEqual(UnderlingFormat.tokens(12_345), "12.3K")
        XCTAssertEqual(UnderlingFormat.tokens(1_250_000), "1.25M")
        XCTAssertEqual(UnderlingFormat.tokens(2_100_000_000), "2.10G")
        XCTAssertEqual(UnderlingFormat.tokens(-208_300), "\u{2212}208.3K")
    }

    func testAWindowDropsItsTrailingZero() {
        XCTAssertEqual(UnderlingFormat.tokenCap(200_000), "200K")
        XCTAssertEqual(UnderlingFormat.tokenCap(1_000_000), "1M")
        XCTAssertEqual(UnderlingFormat.tokenCap(1_500_000), "1.5M")
        XCTAssertEqual(UnderlingFormat.tokenCap(128_000), "128K")
        XCTAssertEqual(UnderlingFormat.tokenCap(500), "500")
    }

    func testAModelIdIsShortenedAsTugShortensIt() {
        XCTAssertEqual(UnderlingFormat.modelName("claude-opus-5-5"), "Opus 5.5")
        XCTAssertEqual(UnderlingFormat.modelName("claude-sonnet-4-6"), "Sonnet 4.6")
        XCTAssertEqual(UnderlingFormat.modelName("claude-haiku-4-5-20251001"), "Haiku 4.5")
        XCTAssertEqual(UnderlingFormat.modelName("claude-opus-4-8[1m]"), "Opus 4.8 \u{00B7} 1M")
        XCTAssertEqual(UnderlingFormat.modelName("claude-fable-5"), "Fable 5")
        XCTAssertEqual(UnderlingFormat.modelName("claude-opus"), "Opus")
        XCTAssertEqual(UnderlingFormat.modelName("claude-3-5-sonnet-20241022"), "claude-3-5-sonnet-20241022")
        XCTAssertEqual(UnderlingFormat.modelName("gpt-5"), "gpt-5")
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
            UnderlingFormat.stamp(date, now: now, calendar: calendar, locale: locale)
                .replacingOccurrences(of: "\u{202F}", with: " ")
        }
        XCTAssertEqual(stamp(at(2026, 11, 21, 0, 1)), "12:01 AM")
        XCTAssertEqual(stamp(at(2026, 11, 20, 23, 50)), "Yesterday, 11:50 PM")
        XCTAssertEqual(stamp(at(2026, 11, 16, 19, 16)), "Monday, 7:16 PM")
        XCTAssertEqual(stamp(at(2026, 8, 4, 19, 16)), "Aug 4, 7:16 PM")
        XCTAssertEqual(stamp(at(2025, 8, 4, 19, 16)), "Aug 4, 2025, 7:16 PM")
        XCTAssertEqual(stamp(at(2026, 11, 22, 9, 0)), "Nov 22, 9:00 AM")
    }

    func testTheWaveIsWhiteInTheDarkAndTheAccentInTheLight() throws {
        func resolved(_ name: NSAppearance.Name) throws -> NSColor? {
            var colour: NSColor?
            try XCTUnwrap(NSAppearance(named: name)).performAsCurrentDrawingAppearance {
                colour = UnderlingTokens.standard.wave.usingColorSpace(.sRGB)
            }
            return colour
        }
        XCTAssertEqual(try resolved(.darkAqua), NSColor.white.usingColorSpace(.sRGB))
        var accent: NSColor?
        try XCTUnwrap(NSAppearance(named: .aqua)).performAsCurrentDrawingAppearance {
            accent = NSColor.controlAccentColor.usingColorSpace(.sRGB)
        }
        XCTAssertEqual(try resolved(.aqua), accent)
    }

    func testTheTokensValueCarriesTugsMeasures() {
        let tokens = UnderlingTokens.standard
        // The transcript and the prompt entry are both set at 12, two under Tug's 14, the entry in the mono face.
        XCTAssertEqual(tokens.body.pointSize, 12)
        XCTAssertEqual(tokens.entry.pointSize, 12)
        XCTAssertTrue(tokens.entry.isFixedPitch)
        XCTAssertEqual(tokens.lineHeight, 1.5)
        // The name 0.95 of the body and the row's icon 1.2 of it, as Tug's are; the stamp a point under the body and
        // the end line two under it.
        XCTAssertEqual(tokens.name.pointSize, 11.4, accuracy: 0.001)
        XCTAssertEqual(tokens.stamp.pointSize, 11)
        XCTAssertEqual(tokens.endLineSize, 10)
        XCTAssertEqual(tokens.endLineGap, 9)
        XCTAssertEqual(tokens.rowIconSize, 14.4, accuracy: 0.001)
        // The status bar's cells are two points under Tug's 9 and 12.
        XCTAssertEqual(tokens.cellLabel.pointSize, 7)
        XCTAssertEqual(tokens.cellValue.pointSize, 10)
        XCTAssertEqual(tokens.heading(1).pointSize, 15, accuracy: 0.001)
        XCTAssertEqual(tokens.heading(3).pointSize, 12.6, accuracy: 0.001)
        XCTAssertEqual(tokens.heading(6).pointSize, tokens.heading(3).pointSize)
        // The icon stands flush left in a narrow gutter, near the transcript's edge.
        XCTAssertEqual(tokens.gutter, 20)
        XCTAssertEqual(tokens.listInset, 8)
        XCTAssertEqual(tokens.followSlack, 60)
        // Another body size takes the name, the stamp, the row's icon and the end line with it, and leaves the entry
        // alone.
        let larger = tokens.withBody(16)
        XCTAssertEqual(larger.body.pointSize, 16)
        XCTAssertEqual(larger.name.pointSize, 15.2, accuracy: 0.001)
        XCTAssertEqual(larger.rowIconSize, 19.2, accuracy: 0.001)
        XCTAssertEqual(larger.stampSize, 15)
        XCTAssertEqual(larger.endLineSize, 14)
        XCTAssertEqual(larger.endLineGap, 12)
        XCTAssertEqual(larger.copyIconSize, 15)
        XCTAssertEqual(larger.entry.pointSize, 12)
        var proportional = tokens
        proportional.entryMono = false
        XCTAssertFalse(proportional.entry.isFixedPitch)
    }
}
