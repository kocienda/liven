import XCTest
import simd
import LivenEngine
@testable import LivenKit

/// `liven measure`'s clearance and folds, held to the faults written into the fixtures of `Fixtures/measure/`: a skin
/// that dips 2 px inside the ball under it, and a tube folded back through itself.
final class MeasureFixtureTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/measure")

    func reading(_ movie: String) throws -> SurfaceReading {
        try XCTUnwrap(try loadDrawing(scene: fixtures.appendingPathComponent(movie)) as? Scene).surfaceReading(at: 0)
    }

    /// The skin stands 4 px off the ball but in its dip, whose middle falls 6 px to 2 px inside it: the least clearance
    /// is -2 there, at the dip's address and its ring and place round, and only the dip's vertices are under 0.
    func testTheDipStandsTwoPxInsideTheBall() throws {
        let r = try reading("ball.liven")
        let c = SurfaceMeasures.clearance(of: try r.surface(called: "dipped/skin"), over: [try r.surface(called: "dipped/ball")], floor: 0)
        XCTAssertEqual(c.least, -2, accuracy: 0.1)
        XCTAssertGreaterThan(c.under, 0)
        let worst = try XCTUnwrap(c.worst.first)
        XCTAssertEqual(worst.along, 0.5, accuracy: 0.02)
        XCTAssertEqual(worst.around, 90, accuracy: 2)
        XCTAssertEqual(try XCTUnwrap(worst.ring).ring, 30, accuracy: 1)
        XCTAssertEqual(try XCTUnwrap(worst.ring).round, 45, accuracy: 1)
        XCTAssertEqual(simd_distance(worst.member, SIMD3(0, 0, 98)), 0, accuracy: 0.5)
        // Every place reported under the floor is in the dip, 20 degrees about its middle.
        for place in c.worst where place.value < 0 {
            let down = 30 + 120 * place.along - 90, round = place.around - 90
            XCTAssertLessThan((down * down + round * round).squareRoot(), 20, "\(place)")
        }
        // A floor below the dip's depth counts nothing.
        XCTAssertEqual(SurfaceMeasures.clearance(of: try r.surface(called: "dipped/skin"), over: [try r.surface(called: "dipped/ball")], floor: -2.3).under, 0)
        // With no dip the skin stands 4 px off the ball everywhere.
        let level = SurfaceMeasures.clearance(of: try r.surface(called: "level/skin"), over: [try r.surface(called: "level/ball")], floor: 0)
        XCTAssertEqual(level.least, 4, accuracy: 0.1)
        XCTAssertEqual(level.under, 0)
    }

    /// The folded tube turns back on itself at its middle ring and its two halves cross; the straight one does
    /// neither.
    func testTheFoldTurnsBackAndCrossesItself() throws {
        let r = try reading("fold.liven")
        let folded = SurfaceMeasures.folds(of: try r.surface(called: "folded/tube"), angle: 60)
        XCTAssertGreaterThan(folded.sharpest, 150)
        XCTAssertGreaterThan(folded.edges, 0)
        for place in folded.turns { XCTAssertEqual(place.along, 0.5, accuracy: 0.05, "\(place)") }
        XCTAssertGreaterThan(folded.crossings, 0)
        // Where the halves cross, the circles 24 apart with radii of 30 meet 12 up and 27.5 to either side.
        for place in folded.crossed {
            XCTAssertEqual(place.member.y, 12, accuracy: 1, "\(place)")
            XCTAssertEqual(abs(place.member.z), 27.5, accuracy: 1, "\(place)")
        }
        let straight = SurfaceMeasures.folds(of: try r.surface(called: "straight/tube"), angle: 60)
        XCTAssertEqual(straight.edges, 0)
        XCTAssertLessThan(straight.sharpest, 15)
        XCTAssertEqual(straight.crossings, 0)
    }

    /// A surface is named by its whole name or, where one answers, by its shape's own `id`; a name that answers
    /// several or none is refused with the names there are.
    func testASurfaceIsNamedByItsIdWhereOneAnswers() throws {
        let r = try reading("ball.liven")
        XCTAssertEqual(try r.surface(called: "dipped/skin").name, "dipped/skin")
        XCTAssertThrowsError(try r.surface(called: "skin")) { XCTAssertTrue("\($0)".contains("2 surfaces"), "\($0)") }
        XCTAssertThrowsError(try r.surface(called: "bone")) { XCTAssertTrue("\($0)".contains("dipped/ball"), "\($0)") }
    }
}
