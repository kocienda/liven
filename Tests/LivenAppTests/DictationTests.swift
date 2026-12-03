import XCTest
@testable import LivenAppCore

final class DictationTests: XCTestCase {
    func testTheItemSaysWhetherItStartsOrStops() {
        XCTAssertEqual(Dictation.title(dictating: false), "Start Dictation")
        XCTAssertEqual(Dictation.title(dictating: true), "Stop Dictation")
    }

    func testCommandDDictatesAndDuplicateTakesShiftCommandD() {
        XCTAssertEqual(Dictation.key, "d")
        XCTAssertEqual(Dictation.duplicateKey, "d")
    }

    func testItIsOfferedWithTextHoldingTheKeysAndAlwaysWhileDictating() {
        XCTAssertTrue(Dictation.enabled(textHasKeys: true, dictating: false))
        XCTAssertFalse(Dictation.enabled(textHasKeys: false, dictating: false))
        XCTAssertTrue(Dictation.enabled(textHasKeys: false, dictating: true))
        XCTAssertTrue(Dictation.enabled(textHasKeys: true, dictating: true))
    }

    func testAppKitsOwnItemIsTurnedOffByItsDefault() {
        XCTAssertEqual(Dictation.disabledSystemItem, "NSDisabledDictationMenuItem")
    }
}
