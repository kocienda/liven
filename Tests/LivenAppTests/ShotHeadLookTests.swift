import XCTest
@testable import LivenAppCore

final class ShotHeadLookTests: XCTestCase {
    typealias Look = ShotHeadLook

    func testTheOutlineShowsOnlyWhileTheHeadItselfHoldsTheKeys() {
        XCTAssertEqual(Look(.init(selected: true, keys: .head)).edge, Look.Paint(.accent, 0.4))
        XCTAssertNil(Look(.init(selected: true, keys: .field)).edge, "a field's own box says where the keys are")
        XCTAssertNil(Look(.init(selected: true, keys: .elsewhere)).edge)
    }

    func testAClickIntoAFieldDrawsTheSelectedTintBesideTheFieldsBox() {
        // A click on a field selects the shot and gives the field the keys in one gesture: the look read after it is
        // the selected one, with no outline, the same as after a click on the head but for the outline.
        let field = Look(.init(selected: true, keys: .field))
        let head = Look(.init(selected: true, keys: .head))
        XCTAssertEqual(field.ground, Look.Paint(.accent, 0.10))
        XCTAssertEqual(field.bar, Look.Paint(.accent, 0.24))
        XCTAssertEqual(field.ground, head.ground)
        XCTAssertEqual(field.bar, head.bar)
    }

    func testTheKeysChangeOnlyTheOutline() {
        for selected in [false, true] {
            for current in [false, true] {
                for broken in [false, true] {
                    let looks = [Look.Keys.head, .field, .elsewhere].map {
                        Look(.init(selected: selected, current: current, broken: broken, keys: $0))
                    }
                    XCTAssertEqual(Set(looks.map(\.bar.alpha)).count, 1)
                    XCTAssertEqual(Set(looks.map { $0.ground?.alpha ?? -1 }).count, 1)
                }
            }
        }
    }

    func testTheCurrentTintStaysUnderTheSelectedOne() {
        XCTAssertEqual(Look(.init(current: true)).bar, Look.Paint(.accent, 0.16))
        XCTAssertNil(Look(.init(current: true)).ground)
        XCTAssertEqual(Look(.init(selected: true, current: true)).bar, Look.Paint(.accent, 0.24))
    }

    func testABrokenShotIsInTheCautionToneUnlessSelected() {
        XCTAssertEqual(Look(.init(broken: true)).bar, Look.Paint(.caution, 0.14))
        XCTAssertEqual(Look(.init(broken: true)).ground, Look.Paint(.caution, 0.06))
        XCTAssertEqual(Look(.init(selected: true, broken: true)).bar.tone, .accent)
        XCTAssertEqual(Look(.init()).bar, Look.Paint(.label, 0.07))
        XCTAssertNil(Look(.init()).ground)
    }
}
