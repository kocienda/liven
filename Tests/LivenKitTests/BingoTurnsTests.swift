import XCTest
import simd
import LivenEngine
@testable import LivenKit

/// Bingo keeps its own bodies for `rotx`, `roty`, `rotz` and `project`, which the flat program calls natively; these
/// hold each to the engine's math, `Turn3` about each axis and `Transform3.frame`'s turn of y, so the two can never
/// come to disagree about the hand of the axes or the sense of a turn.
final class BingoTurnsTests: XCTestCase {
    /// A spread of points: the axes, both signs, off-axis and far.
    let points: [Point3] = [
        Point3(1, 0, 0), Point3(0, 1, 0), Point3(0, 0, 1), Point3(-1, 0, 0), Point3(0, -1, 0), Point3(0, 0, -1),
        Point3(1, 2, 3), Point3(-3.5, 0.25, 7), Point3(120, -48, -360), Point3(0.001, -0.002, 0.003),
    ]

    /// A spread of angles in degrees: the quarter turns, small ones, odd ones and past a whole turn either way.
    let angles: [Double] = [0, 1, -1, 30, 45, -60, 90, 135, 180, -180, 270, 359, 400, -725.5, 0.125, 17.3]

    func formula(_ p: Point3) -> String { "[\(p.x), \(p.y), \(p.z)]" }

    func point3(_ text: String, line: UInt) throws -> Point3? {
        guard case .point3(let x, let y, let z) = try Bingo.evaluate(text, in: Bingo.Scope()) else {
            XCTFail("`\(text)` is not a point in three dimensions", line: line)
            return nil
        }
        return Point3(x, y, z)
    }

    func assertNear(_ a: Point3, _ b: Point3, _ what: String, line: UInt = #line) {
        let tolerance = 1e-12 * max(1, simd_length(b.vector))
        XCTAssertEqual(a.x, b.x, accuracy: tolerance, what, line: line)
        XCTAssertEqual(a.y, b.y, accuracy: tolerance, what, line: line)
        XCTAssertEqual(a.z, b.z, accuracy: tolerance, what, line: line)
    }

    func testTurnsAboutEachAxisAreTheEnginesTurns() throws {
        let axes: [(name: String, turn: (Double) -> Turn3)] = [("rotx", Turn3.x), ("roty", Turn3.y), ("rotz", Turn3.z)]
        for (name, turn) in axes {
            for p in points {
                for a in angles {
                    let expected = turn(a * .pi / 180).turned(p)
                    let text = "= \(name)(\(formula(p)), \(a))"
                    if let got = try point3(text, line: #line) {
                        assertNear(got, expected, text)
                    }
                }
            }
        }
    }

    func testProjectWithNoLiftIsTheFramesTurnOfY() throws {
        let frame = Transform3.frame(height: 0)
        for p in points {
            let text = "= project(\(formula(p)))"
            guard case .point(let x, let y) = try Bingo.evaluate(text, in: Bingo.Scope()) else {
                return XCTFail("`\(text)` is not a point")
            }
            guard let laid = frame.applied(to: p) else { return XCTFail("the frame's turn of y lost \(p)") }
            XCTAssertEqual(x, laid.x, accuracy: 1e-12, text)
            XCTAssertEqual(y, laid.y, accuracy: 1e-12, text)
        }
    }
}
