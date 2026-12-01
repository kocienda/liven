import LivenKit
import XCTest
@testable import LivenAppCore

/// The state a window's canvas shows: Rest and the file's states in written order, a choice that falls back to Rest
/// when the state leaves the file, a go's marker choosing its state, and the picture drawn as `still --state` draws it.
final class StateChoiceTests: XCTestCase {
    /// `zoom` is written before `focus`, which sorts after it, so the order is the file's and not the alphabet's.
    let text = """
        size = [200, 100]
        end = 3

        [state.zoom]
        a = { at = [150, 50] }

        [state.focus]
        a = { at = [20, 50], opacity = 0.5 }

        [[go]]
        to = "focus"
        at = 1
        dur = 0.5

        [[go]]
        to = "rest"
        at = 2
        dur = 0.5

        [[shape]]
        kind = "rect"
        id = "a"
        at = [100, 50]
        size = [10, 10]
        color = "#ff0000"

        """

    func file(_ text: String) throws -> SceneFile { try SceneFile(text: text) }

    func testTheStatesAreListedInTheOrderTheFileWritesThem() throws {
        let f = try file(text)
        XCTAssertEqual(StateChoice.states(in: f), ["zoom", "focus"])
        XCTAssertEqual(StateChoice.items(in: f), [
            StateChoice.Item(title: "Rest", state: nil),
            StateChoice.Item(title: "zoom", state: "zoom"),
            StateChoice.Item(title: "focus", state: "focus"),
        ])
    }

    func testAFileWithNoStatesOffersRestAlone() throws {
        let f = try file("size = [200, 100]\n")
        XCTAssertEqual(StateChoice.states(in: f), [])
        XCTAssertEqual(StateChoice.items(in: f), [StateChoice.Item(title: "Rest", state: nil)])
        XCTAssertEqual(StateChoice.items(in: nil), [StateChoice.Item(title: "Rest", state: nil)])
    }

    func testAStateWrittenWithDottedKeysIsListed() throws {
        let f = try file("size = [200, 100]\n\n[state.wide]\na.at = [1, 2]\n")
        XCTAssertEqual(StateChoice.states(in: f), ["wide"])
    }

    func testAChosenStateStandsWhileTheFileWritesIt() throws {
        XCTAssertEqual(StateChoice.resolved("focus", in: try file(text)), "focus")
        XCTAssertNil(StateChoice.resolved(nil, in: try file(text)))
        XCTAssertNil(StateChoice.resolved("rest", in: try file(text)))
    }

    func testAStateRemovedFromTheTextFallsBackToRest() throws {
        let removed = text.replacingOccurrences(of: "[state.focus]\na = { at = [20, 50], opacity = 0.5 }\n", with: "")
            .replacingOccurrences(of: "to = \"focus\"", with: "to = \"zoom\"")
        XCTAssertEqual(StateChoice.states(in: try file(removed)), ["zoom"])
        XCTAssertNil(StateChoice.resolved("focus", in: try file(removed)))
    }

    func testAStateRenamedInTheTextFallsBackToRest() throws {
        let renamed = text.replacingOccurrences(of: "focus", with: "close")
        XCTAssertNil(StateChoice.resolved("focus", in: try file(renamed)))
        XCTAssertEqual(StateChoice.resolved("close", in: try file(renamed)), "close")
    }

    func testAGosMarkerChoosesTheStateItGoesTo() throws {
        let f = try file(text)
        XCTAssertEqual(StateChoice.chosen(byGo: 0, in: f), "focus")
        // A go to `rest` chooses Rest, and a go the file does not write chooses nothing.
        XCTAssertNil(StateChoice.chosen(byGo: 1, in: f))
        XCTAssertNil(StateChoice.chosen(byGo: 2, in: f))
    }

    func testTheControlIsOfferedToAScene() throws {
        let f = try file(text)
        XCTAssertTrue(StateChoice.offered(file: f, isCastMember: false, isPile: false))
        XCTAssertFalse(StateChoice.offered(file: f, isCastMember: true, isPile: false))
        XCTAssertFalse(StateChoice.offered(file: f, isCastMember: false, isPile: true))
        XCTAssertFalse(StateChoice.offered(file: nil, isCastMember: false, isPile: false))
    }

    func testTheEditorHeaderIsEveryScenesAndTheStateControlIsTheStages() {
        XCTAssertTrue(StateChoice.headed(isCastMember: false))
        XCTAssertFalse(StateChoice.headed(isCastMember: true))
        XCTAssertTrue(StateChoice.live(drawn: true, script: false))
        XCTAssertFalse(StateChoice.live(drawn: true, script: true))
        XCTAssertFalse(StateChoice.live(drawn: false, script: false))
    }

    func testTheStoryboardIsOfferedForABreakdownOnly() {
        XCTAssertTrue(StateChoice.storyboarded(isCastMember: false, breakdown: true))
        XCTAssertFalse(StateChoice.storyboarded(isCastMember: false, breakdown: false))
        XCTAssertFalse(StateChoice.storyboarded(isCastMember: true, breakdown: true))
        XCTAssertFalse(StateChoice.storyboarded(isCastMember: true, breakdown: false))
    }

    func testTheStoryboardIsAWindowPartAfterTheScriptOnFive() {
        XCTAssertEqual(WindowPart.storyboard.title, "Storyboard")
        XCTAssertEqual(WindowPart.storyboard.key, "5")
        XCTAssertEqual(WindowPart.allCases.map(\.title), ["Stage", "Script", "Storyboard", "Control Panel", "Cast", "Breakdown",
                                                           "Score", "Property Inspector", "Library Palette"])
        let keys = WindowPart.allCases.map(\.key).filter { !$0.isEmpty }
        XCTAssertEqual(Set(keys).count, keys.count, "no two parts share a key")
    }

    func testTheStageShowsTheChosenStateOnlyWhereTheSectionTakesAChoice() {
        XCTAssertEqual(StateChoice.shown("focus", offered: true, live: true), "focus")
        XCTAssertNil(StateChoice.shown("focus", offered: true, live: false), "under the Script the tint goes")
        XCTAssertNil(StateChoice.shown("focus", offered: false, live: true))
        XCTAssertNil(StateChoice.shown(nil, offered: true, live: true))
    }

    func testTheSectionSelectsTheChosenRowAndSaysItWhileClosed() throws {
        let items = StateChoice.items(in: try file(text))
        XCTAssertEqual(StateChoice.row(of: nil, in: items), 0)
        XCTAssertEqual(StateChoice.row(of: "focus", in: items), 2)
        XCTAssertEqual(StateChoice.row(of: "gone", in: items), 0, "a state the file no longer writes is Rest")
        XCTAssertEqual(StateChoice.detail(nil), "Rest")
        XCTAssertEqual(StateChoice.detail("zoom"), "zoom")
    }

    func testRestCannotBeRenamedAndAStateCan() throws {
        let items = StateChoice.items(in: try file(text))
        XCTAssertEqual(items.map(StateChoice.renames), [false, true, true])
    }

    func testTheBandNamesTheState() {
        XCTAssertTrue(StateChoice.band("focus").contains("[state.focus]"))
        XCTAssertTrue(StateChoice.band("focus").contains("\u{201C}focus\u{201D}"))
    }

    /// The picture a chosen state shows is the scene as it stands in that state, whatever the time: the thing at
    /// its state's place, where the drawing in time has it at rest at 0.
    func testTheChosenStatesPictureIsTheSceneInThatState() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("states.liven")
        try text.write(to: url, atomically: true, encoding: .utf8)
        let f = try SceneFile(contentsOf: url)

        let picture = try SceneLoad.draw(f, with: OpenOptions(), picture: "focus").get().drawing
        XCTAssertTrue(picture.isStill)
        let inState = try XCTUnwrap((picture as? Scene)?.layout(at: 0).items.first?.outline)
        let time = try SceneLoad.draw(f, with: OpenOptions()).get().drawing
        let atRest = try XCTUnwrap((time as? Scene)?.layout(at: 0).items.first?.outline)
        XCTAssertEqual(inState.x - atRest.x, -80, accuracy: 0.001)
        XCTAssertEqual(inState.y - atRest.y, 0, accuracy: 0.001)
    }
}
