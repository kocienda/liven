import XCTest
@testable import LivenAppCore

/// The bar over the Stage: each kind's look and lifetime, a partial done, and which message shows when several stand.
final class BarMessageTests: XCTestCase {
    func testOnlyAFailureIsRedAndMonospaced() {
        for kind in BarMessage.Kind.allCases {
            let message = BarMessage(kind, "words")
            XCTAssertEqual(message.tint == .red, kind == .failure, "\(kind)")
            XCTAssertEqual(message.monospaced, kind == .failure, "\(kind)")
        }
    }

    func testEachKindHasItsTintIconAndLifetime() {
        XCTAssertEqual(BarMessage.failure("x").symbol, "xmark.octagon.fill")
        XCTAssertEqual(BarMessage.failure("x").lifetime, .untilItReads)
        XCTAssertEqual(BarMessage.progress("x").tint, .gray)
        XCTAssertNil(BarMessage.progress("x").symbol, "progress turns a spinner")
        XCTAssertEqual(BarMessage.progress("x").lifetime, .untilFinished)
        XCTAssertEqual(BarMessage.note("x").tint, .gray)
        XCTAssertEqual(BarMessage.note("x").symbol, "info.circle.fill")
        XCTAssertEqual(BarMessage.note("x").lifetime, .whileItHolds)
        XCTAssertEqual(BarMessage.refusal("x").tint, .amber)
        XCTAssertEqual(BarMessage.refusal("x").symbol, "hand.raised.fill")
        XCTAssertEqual(BarMessage.refusal("x").lifetime, .untilNextPress)
        XCTAssertEqual(BarMessage.guide("x").tint, .accent)
        XCTAssertEqual(BarMessage.guide("x").symbol, "pencil.tip")
        XCTAssertEqual(BarMessage.guide("x").lifetime, .whileModeIsOn)
        XCTAssertEqual(BarMessage.done("x").tint, .green)
        XCTAssertEqual(BarMessage.done("x").symbol, "checkmark.circle.fill")
        XCTAssertEqual(BarMessage.done("x").lifetime, .fades(seconds: 4))
    }

    func testOnlyADoneCloses() {
        for kind in BarMessage.Kind.allCases {
            XCTAssertEqual(BarMessage(kind, "words").closable, kind == .done, "\(kind)")
        }
    }

    func testAPartialDoneIsAmberWithAWarningAndFadesTheSame() {
        let partial = BarMessage.done("Added `x`, without: y", partial: true)
        XCTAssertEqual(partial.tint, .amber)
        XCTAssertEqual(partial.symbol, "exclamationmark.triangle.fill")
        XCTAssertEqual(partial.lifetime, .fades(seconds: 4))
        XCTAssertTrue(partial.closable)
    }

    func testOnlyADoneCanBePartial() {
        XCTAssertFalse(BarMessage(.refusal, "x", partial: true).partial)
        XCTAssertEqual(BarMessage(.refusal, "x", partial: true).tint, .amber)
        XCTAssertFalse(BarMessage(.failure, "x", partial: true).partial)
    }

    func testTheFirstMessageStandingShows() {
        let hint = BarMessage.guide("hint")
        let notice = BarMessage.done("notice")
        func show(failure: String? = nil, progress: String? = nil, hint: BarMessage? = nil, notice: BarMessage? = nil,
                  castMember: Bool = false, beats: String? = nil, style: String? = nil) -> BarMessage? {
            BarMessage.showing(failure: failure, progress: progress, hint: hint, notice: notice,
                               isCastMember: castMember, missingBeats: beats, styleNote: style)
        }
        XCTAssertEqual(show(failure: "broke", progress: "baking", hint: hint, notice: notice, style: "style"), .failure("broke"))
        XCTAssertEqual(show(progress: "baking", hint: hint, notice: notice, style: "style"), .progress("baking"))
        XCTAssertEqual(show(hint: hint, notice: notice, style: "style"), hint)
        XCTAssertEqual(show(notice: notice, style: "style"), notice)
        XCTAssertEqual(show(style: "style"), .note("style"))
        XCTAssertNil(show())
    }

    func testACastMemberShowsItsMissingBeatsAndNeverTheStyleNote() {
        XCTAssertEqual(BarMessage.showing(failure: nil, progress: nil, hint: nil, notice: nil,
                                          isCastMember: true, missingBeats: "beats", styleNote: "style"), .note("beats"))
        XCTAssertNil(BarMessage.showing(failure: nil, progress: nil, hint: nil, notice: nil,
                                        isCastMember: true, missingBeats: nil, styleNote: "style"))
        XCTAssertEqual(BarMessage.showing(failure: nil, progress: nil, hint: nil, notice: nil,
                                          isCastMember: false, missingBeats: "beats", styleNote: "style"), .note("style"))
    }
}
