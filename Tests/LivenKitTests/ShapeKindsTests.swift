import LivenKit
import XCTest

/// The vocabulary: which kinds and choreographies the engine marks as a preset's to bring, and what `liven shapes`
/// prints, which names no product of anyone's.
final class ShapeKindsTests: XCTestCase {
    func testThePillMarkAndWaveAreAPresetsAndThePileIsToo() {
        XCTAssertEqual(ShapeKinds.all.filter(\.preset).map(\.name), ["pill", "mark", "wave"])
        for kind in ["pill", "mark", "wave"] { XCTAssertTrue(ShapeKinds.isPresets(kind), kind) }
        for kind in ["rect", "picture", "no-such-kind"] { XCTAssertFalse(ShapeKinds.isPresets(kind), kind) }
        XCTAssertEqual(Choreographies.all, ["scene", "pile"])
        XCTAssertEqual(Choreographies.presets, ["pile"])
    }

    func testTheShapesListingSaysNothingOfTugAndListsEveryKind() {
        let listing = ShapeKinds.listing
        XCTAssertFalse(listing.localizedCaseInsensitiveContains("tug"), listing)
        XCTAssertFalse(listing.contains("a PNG"))
        for kind in ShapeKinds.all { XCTAssertTrue(listing.contains("\(kind.name.padding(toLength: 8, withPad: " ", startingAt: 0)) \(kind.summary)"), kind.name) }
        XCTAssertTrue(listing.hasSuffix("a cast member's use takes them too, with cast-member, id, with and size"))
    }
}
