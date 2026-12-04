import LivenAppCore
import XCTest

/// Which of the Property Inspector's sections show for a window and its selection, and how the list starts.
final class InspectorSectionsTests: XCTestCase {
    private typealias S = InspectorSections

    func testTheDefaultOrderIsTheSelectionsSectionsThenTheScenes() {
        XCTAssertEqual(S.order.map(\.title), [
            "Shared", "Font", "Arrange", "Position", "Size", "Rotate", "Clock", "In Each Frame", "Params", "Face", "Acts", "Note",
            "States", "Document", "Markers", "Stills", "Data", "References", "Cells", "Style",
            "View", "Params",
        ])
        XCTAssertEqual(Set(S.order).count, InspectorSection.allCases.count, "every section once")
    }

    func testClockInEachFrameMarkersDataReferencesAndCellsStartClosed() {
        XCTAssertEqual(S.closed, [.clock, .inEachFrame, .markers, .data, .references, .cells])
    }

    func testTheIdentifiersTheArrangementIsKeptUnderAreFixed() {
        XCTAssertEqual(InspectorSection.inEachFrame.rawValue, "in-each-frame")
        XCTAssertEqual(InspectorSection.castMemberParams.rawValue, "cast-member-params")
        XCTAssertEqual(InspectorSection.document.rawValue, "document")
        XCTAssertEqual(InspectorSection.markers.rawValue, "markers")
    }

    func testAShapesFieldsAreTitledByItsKind() {
        XCTAssertEqual(InspectorSection.title(kind: "text"), "Text")
        XCTAssertEqual(InspectorSection.title(kind: "rect"), "Rect")
    }

    func testWithNothingSelectedASceneShowsItsOwnSections() {
        let plain = S.Situation(window: .scene)
        XCTAssertEqual(S.listed(plain), [.document, .markers, .references, .style])
        let full = S.Situation(window: .scene, stills: true, data: true, statesOffered: true, statesLive: true)
        XCTAssertEqual(S.listed(full), [.states, .document, .markers, .stills, .data, .references, .style])
    }

    func testAPileHasItsCellsAndAJSONSceneHasNoStates() {
        XCTAssertEqual(S.listed(.init(window: .pile)), [.document, .markers, .references, .cells, .style])
        XCTAssertEqual(S.listed(.init(window: .json)), [.document, .markers, .references, .style])
    }

    func testASceneThatDidNotOpenShowsWhatSaysSo() {
        let broken = S.Situation(window: .pile, opened: false, data: true)
        XCTAssertEqual(S.listed(broken), [.document, .markers, .style], "no references, data or cells of a drawing that is not there")
    }

    func testEveryScenesWindowListsItsMarkersAndACastMembersNone() {
        // Shown with no markers too, since the section's plus is how the first is made; never in a cast member's.
        for window in [S.Window.scene, .pile, .json] {
            XCTAssertEqual(S.shown(.init(window: window))[.markers], .shown)
            XCTAssertEqual(S.shown(.init(window: window, opened: false))[.markers], .shown)
        }
        XCTAssertNil(S.shown(.init(window: .castMember))[.markers])
        XCTAssertEqual(InspectorSection.markers.title, "Markers")
    }

    func testStatesFollowsTheStateChoiceRules() {
        XCTAssertNil(S.shown(.init(window: .scene, statesOffered: false, statesLive: true))[.states], "absent where not offered")
        XCTAssertEqual(S.shown(.init(window: .scene, statesOffered: true, statesLive: false))[.states], .dimmed)
        XCTAssertEqual(S.shown(.init(window: .scene, statesOffered: true, statesLive: true))[.states], .shown)
        XCTAssertEqual(S.shown(.init(window: .scene))[.document], .shown)
    }

    func testOneShapeAddsItsSectionsAndTheScenesStay() {
        let text = S.Situation(window: .scene, selected: .shape(kind: "text"))
        XCTAssertEqual(S.listed(text), [.fields, .font, .position, .size, .rotate, .inEachFrame, .acts, .note,
                                        .document, .markers, .references, .style])
        let rect = S.Situation(window: .scene, selected: .shape(kind: "rect"))
        XCTAssertEqual(S.listed(rect).prefix(4), [.fields, .position, .size, .rotate], "only a text has Font")
        let bare = S.Situation(window: .scene, selected: .shape(kind: "nothing-known"))
        XCTAssertEqual(S.listed(bare).first, .position, "a kind with no fields of its own has no fields section")
    }

    func testAGroupAndACastMembersUseHaveAClock() {
        XCTAssertEqual(S.listed(.init(window: .scene, selected: .group)).prefix(7),
                       [.position, .size, .rotate, .clock, .inEachFrame, .acts, .note])
        XCTAssertEqual(S.listed(.init(window: .scene, selected: .castMemberUse(params: true))).prefix(8),
                       [.position, .size, .rotate, .clock, .inEachFrame, .params, .acts, .note])
        XCTAssertFalse(S.listed(.init(window: .scene, selected: .castMemberUse(params: false))).contains(.params))
    }

    func testAPersonHasAFaceSectionAfterItsParams() {
        XCTAssertEqual(S.listed(.init(window: .scene, selected: .castMemberUse(params: true, face: true))).prefix(9),
                       [.position, .size, .rotate, .clock, .inEachFrame, .params, .face, .acts, .note])
        XCTAssertEqual(InspectorSection.face.title, "Face")
        XCTAssertEqual(InspectorSection.face.rawValue, "face")
        // A violin has params and no face; a shape and a group never have one.
        XCTAssertFalse(S.listed(.init(window: .scene, selected: .castMemberUse(params: true))).contains(.face))
        XCTAssertFalse(S.listed(.init(window: .scene, selected: .shape(kind: "rect"))).contains(.face))
        XCTAssertFalse(S.listed(.init(window: .scene, selected: .group)).contains(.face))
        XCTAssertFalse(StateFields.allows(.face), "a state holds no face, so the section is held while one is shown")
    }

    func testAMemberShownAloneHasAFaceSectionToLookWith() {
        // A cast member's window showing a person: its face first, then View and Params.
        XCTAssertEqual(S.listed(.init(window: .castMember, looking: true)), [.face, .view, .castMemberParams])
        // The Audition with a person's row selected: the face, then the movie's own sections.
        XCTAssertEqual(S.listed(.init(window: .scene, looking: true)).prefix(2), [.face, .document])
        XCTAssertFalse(S.listed(.init(window: .scene)).contains(.face), "with nothing selected and no member shown alone, no face")
    }

    func testSeveralThingsShowWhatTheyShareAndAreArrangedTogether() {
        XCTAssertEqual(S.listed(.init(window: .scene, selected: .several(shared: true))).prefix(3),
                       [.fields, .arrange, .document])
        XCTAssertEqual(S.listed(.init(window: .scene, selected: .several(shared: false))).first, .arrange)
    }

    func testACastMembersWindowHasViewAndItsParamsAndNoScenesSections() {
        XCTAssertEqual(S.listed(.init(window: .castMember)), [.view, .castMemberParams])
        let text = S.Situation(window: .castMember, selected: .shape(kind: "text"), statesOffered: false)
        XCTAssertEqual(S.listed(text), [.fields, .position, .size, .rotate, .inEachFrame, .acts, .note, .view, .castMemberParams],
                       "a cast member's text sets its face among its fields")
    }
}
