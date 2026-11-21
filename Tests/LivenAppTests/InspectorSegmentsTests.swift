import LivenAppCore
import XCTest

/// Which of Format, Acts and Document the inspector shows as the selection moves and the toolbar chooses.
final class InspectorSegmentsTests: XCTestCase {
    func testWithNothingSelectedOnlyDocumentIsOfferedAndShows() {
        var s = InspectorSegments()
        XCTAssertEqual(s.shown, .document)
        XCTAssertFalse(s.offers(.format))
        XCTAssertFalse(s.offers(.acts))
        XCTAssertTrue(s.offers(.document))
        s.choose(.format)
        XCTAssertEqual(s.shown, .document, "a segment not offered is refused")
        s.choose(.acts)
        XCTAssertEqual(s.shown, .document)
    }

    func testSelectingSomethingShowsFormatAndSelectingNothingGoesBackToDocument() {
        var s = InspectorSegments()
        s.selected(true)
        XCTAssertEqual(s.shown, .format)
        XCTAssertTrue(InspectorSegment.allCases.allSatisfy(s.offers))
        s.selected(false)
        XCTAssertEqual(s.shown, .document)
        XCTAssertFalse(s.offers(.format))
    }

    func testActsChosenWithASelectionIsKeptForTheNextSelection() {
        var s = InspectorSegments()
        s.selected(true)
        s.choose(.acts)
        XCTAssertEqual(s.shown, .acts)
        s.selected(true)
        XCTAssertEqual(s.shown, .acts, "another thing selected keeps Acts")
        s.selected(false)
        XCTAssertEqual(s.shown, .document, "nothing selected shows Document whatever was kept")
        s.selected(true)
        XCTAssertEqual(s.shown, .acts, "and the next selection comes back to Acts")
    }

    func testChoosingFormatOrDocumentWithASelectionLetsActsGo() {
        var s = InspectorSegments()
        s.selected(true)
        s.choose(.acts)
        s.choose(.format)
        s.selected(true)
        XCTAssertEqual(s.shown, .format)

        s.choose(.acts)
        s.choose(.document)
        XCTAssertEqual(s.shown, .document, "Document can be looked at with something selected")
        s.selected(true)
        XCTAssertEqual(s.shown, .format, "and the next selection shows Format, Acts being no longer the last chosen")
    }

    func testDocumentChosenWithNothingSelectedChangesNothingKept() {
        var s = InspectorSegments()
        s.selected(true)
        s.choose(.acts)
        s.selected(false)
        s.choose(.document)
        s.selected(true)
        XCTAssertEqual(s.shown, .acts)
    }

    func testTheSegmentsAreTitledAsTheToolbarShowsThem() {
        XCTAssertEqual(InspectorSegment.allCases.map(\.title), ["Format", "Acts", "Document"])
    }
}
