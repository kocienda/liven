import LivenKit
import XCTest
@testable import LivenAppCore

/// What a state lets the inspector and the commands change: a field of a key a state holds and nothing else, and no
/// command that adds, removes or reorders things.
final class StateFieldsTests: XCTestCase {
    /// Every kind's fields: those of a state's keys stay live, and the rest are disabled.
    func testOnlyTheFieldsOfAStatesKeysStayLiveForEveryKind() {
        let held: Set<String> = ["at", "size", "scale", "tilt", "skew", "opacity", "color", "stroke", "stroke_width", "d"]
        for kind in ShapeKinds.all.map(\.name) {
            let fields = ShapeFields.of(kind).map(\.key)
            XCTAssertEqual(StateFields.live(of: kind), fields.filter(held.contains), kind)
            for key in fields where !held.contains(key) { XCTAssertFalse(StateFields.allows(key: key), "\(kind).\(key)") }
        }
    }

    func testATextsTextAndARadiusAreChangedAtRest() {
        XCTAssertTrue(ShapeFields.of("text").map(\.key).contains("text"))
        XCTAssertFalse(StateFields.live(of: "text").contains("text"))
        XCTAssertTrue(StateFields.live(of: "text").contains("color"))
        XCTAssertTrue(ShapeFields.of("rect").map(\.key).contains("radius"))
        XCTAssertFalse(StateFields.live(of: "rect").contains("radius"))
        XCTAssertEqual(StateFields.live(of: "path").filter { $0 == "d" }, ShapeFields.of("path").map(\.key).filter { $0 == "d" })
    }

    /// The fields a state keeps live are the keys an edit in a state writes into it, and no others.
    func testTheLiveKeysAreTheKeysAStateEditWrites() {
        XCTAssertEqual(StateFields.keys, Set(StateEditing.shapeKeys + StateEditing.groupKeys))
    }

    func testTheArrangeSectionsAStateAllows() {
        let live = StateFields.Section.allCases.filter(StateFields.allows)
        XCTAssertEqual(live, [.position, .size, .rotate, .skew, .opacity])
    }

    func testTheNoteSaysWhatIsChangedAtRest() {
        XCTAssertTrue(StateFields.note.contains("where a thing is and how it is painted"))
        XCTAssertTrue(StateFields.note.contains("text"))
        XCTAssertTrue(StateFields.note.contains("radius"))
        XCTAssertTrue(StateFields.note.contains("Rest"))
    }

    func testEveryCommandThatAddsRemovesOrReordersWaitsForRest() {
        for command in StateFields.Command.allCases {
            XCTAssertTrue(StateFields.allows(command, in: nil))
            XCTAssertNil(StateFields.refusal(command, in: nil))
            XCTAssertFalse(StateFields.allows(command, in: "focus"))
            let why = try? XCTUnwrap(StateFields.refusal(command, in: "focus"))
            XCTAssertTrue(why?.contains("choose Rest") == true)
            XCTAssertTrue(why?.contains("\u{201C}focus\u{201D}") == true)
        }
    }
}
