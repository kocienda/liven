import XCTest
@testable import LivenKit

/// What the built-in moves bring their things, held to the rule that a move's carriage is the least that makes the
/// move read: `settle` where a thing stops, `roll` on what rolls and `face` on a dart, and never `stretch` or `trail`,
/// which a movie writes on the one thing whose point is that motion. And the strength a carriage behavior has where
/// its use writes none.
final class TrimmedCarriageTests: XCTestCase {
    /// Every built-in move that brings any carriage, with exactly what it brings.
    static let brought: [String: [String]] = [
        "toss-in": ["settle"],
        "roll-in": ["roll", "settle"],
        "hop-in": ["settle"],
        "dart-in": ["settle", "face"],
        "dart-out": ["face"],
        "roll-out": ["roll"],
        "toss": ["settle"],
        "roll": ["roll", "settle"],
        "hop": ["settle"],
        "dart": ["settle", "face"],
        "step-aside": ["settle"],
    ]

    func testEachBuiltInMoveBringsTheLeastThatMakesItRead() throws {
        var found: [String: [String]] = [:]
        for move in MotionCatalog.builtIn where !move.carriage.isEmpty {
            // A bare name: the strength is each behavior's own default.
            found[move.name] = try move.carriage.map { try XCTUnwrap($0 as? String, "\(move.name) writes an amount") }
        }
        XCTAssertEqual(found, Self.brought)
    }

    func testNoBuiltInMoveBringsStretchOrTrail() {
        let carriage = Set(BehaviorCatalog.builtIn.filter { $0.family == "carriage" }.map(\.name))
        for move in MotionCatalog.builtIn {
            let names = move.carriage.compactMap(Move.carriageName)
            XCTAssertEqual(names.count, move.carriage.count, move.name)
            XCTAssertFalse(names.contains("stretch"), "\(move.name) brings stretch")
            XCTAssertFalse(names.contains("trail"), "\(move.name) brings trail")
            XCTAssertTrue(carriage.isSuperset(of: names), "\(move.name) brings \(names)")
        }
    }

    func testAMoveClaimsNoLawItsCarriageNoLongerServes() {
        // `trail` was the one thing in a move that served overlapping action.
        for move in MotionCatalog.builtIn where Self.brought[move.name] != nil || ["drop", "hop-out", "toss-out", "fall"].contains(move.name) {
            XCTAssertFalse(move.laws.map(\.rawValue).contains("overlapping-action"), move.name)
        }
        // `stretch` was the one thing that deformed these as they went; a hop and a drop still give by their own acts.
        for name in ["toss-in", "hop-in", "dart-in", "dart-out", "toss-out", "toss", "dart", "fall"] {
            let move = MotionCatalog.builtIn.first { $0.name == name }!
            XCTAssertFalse(move.laws.map(\.rawValue).contains("squash-and-stretch"), name)
        }
    }
}
