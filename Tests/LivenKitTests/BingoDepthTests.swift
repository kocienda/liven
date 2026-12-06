import XCTest
@testable import LivenKit

/// Bingo's point in three dimensions, `[x, y, z]`, x right, y up and z toward the viewer, right-handed, a positive
/// turn counter-clockwise seen from its axis's tip: its arithmetic, its turns about each axis and its projection onto
/// the frame, each against values worked out by hand, and what refuses one.
final class BingoDepthTests: XCTestCase {
    func value(_ text: String) throws -> Bingo.Value {
        try Bingo.evaluate(text, in: Bingo.Scope())
    }

    func failure(_ text: String, line: UInt = #line) -> String {
        do {
            let v = try value(text)
            XCTFail("`\(text)` was not refused: \(v)", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    /// `v` is a point in three dimensions within a millionth of `x`, `y`, `z`.
    func assertNear(_ v: Bingo.Value, _ x: Double, _ y: Double, _ z: Double, line: UInt = #line) {
        guard case .point3(let a, let b, let c) = v else { return XCTFail("\(v) is not a point in three dimensions", line: line) }
        XCTAssertEqual(a, x, accuracy: 1e-12, line: line)
        XCTAssertEqual(b, y, accuracy: 1e-12, line: line)
        XCTAssertEqual(c, z, accuracy: 1e-12, line: line)
    }

    func testThreeNumbersAreAPointInThreeDimensionsWithItsArithmetic() throws {
        XCTAssertEqual(try value("= [1, 2, 3]"), .point3(1, 2, 3))
        XCTAssertEqual(try value("= [1, 2, 3] + [4, 5, 6] * 2"), .point3(9, 12, 15))
        XCTAssertEqual(try value("= 2 * [1, 2, 3] - [1, 1, 1]"), .point3(1, 3, 5))
        XCTAssertEqual(try value("= -[1, 2, 3]"), .point3(-1, -2, -3))
        XCTAssertEqual(try value("= [1, 2, 3] / 2"), .point3(0.5, 1, 1.5))
        XCTAssertEqual(try value("= [1, 2, 3]").kind, "a point in three dimensions")
        XCTAssertEqual(try value("= [1, 2, 3] / 2").description, "[0.5, 1, 1.5]")
        // A `sum` adds them as it adds points.
        XCTAssertEqual(try value("= sum(k, 3, [k, 1, 2 * k])"), .point3(3, 3, 6))
    }

    func testTheTurnsAtAQuarterAreExact() throws {
        XCTAssertEqual(try value("= roty([0, 0, 1], 90)"), .point3(1, 0, 0))
        // Looking down: a point at the top, which is +y, tips toward the viewer.
        XCTAssertEqual(try value("= rotx([0, 1, 0], 90)"), .point3(0, 0, 1))
        // Counter-clockwise in the frame: right goes to up, which is +y.
        XCTAssertEqual(try value("= rotz([1, 0, 0], 90)"), .point3(0, 1, 0))
        // Clockwise in the frame, as `tilt` turns, is a turn below 0: right goes to down.
        XCTAssertEqual(try value("= rotz([1, 0, 0], -90)"), .point3(0, -1, 0))
    }

    func testTheTurnsAtThirtyDegreesMatchTheHandWorkedValues() throws {
        let c = 3.0.squareRoot() / 2, s = 0.5
        // roty: [x·cos + z·sin, y, −x·sin + z·cos].
        assertNear(try value("= roty([0, 0, 1], 30)"), s, 0, c)
        assertNear(try value("= roty([2, -5, 0], 30)"), 2 * c, -5, -2 * s)
        // rotx: [x, y·cos − z·sin, y·sin + z·cos].
        assertNear(try value("= rotx([0, 1, 0], 30)"), 0, c, s)
        assertNear(try value("= rotx([7, 0, 2], 30)"), 7, -2 * s, 2 * c)
        // rotz: [x·cos − y·sin, x·sin + y·cos, z], with y up; the turns the frame sees clockwise are below 0.
        assertNear(try value("= rotz([1, 0, 0], -30)"), c, -s, 0)
        assertNear(try value("= rotz([0, -2, 4], -30)"), -2 * s, -2 * c, 4)
        assertNear(try value("= rotz([1, 0, 0], 30)"), c, s, 0)
    }

    func testProjectLaysAPointOnTheFrameAndLiftsTheNearerOnes() throws {
        // A point below the origin in depth is drawn below it, where the frame's y is larger.
        XCTAssertEqual(try value("= project([3, -4, 5])"), .point(3, 4))
        XCTAssertEqual(try value("= project([3, -4, 5], 0.1)"), .point(3, 6))
        XCTAssertEqual(try value("= project([3, 4, 5])"), .point(3, -4))
        // Its depth is the turned point's z.
        XCTAssertEqual(try value("= z(roty([1, 0, 0], 90))"), .number(-1))
    }

    func testThePointFunctionsReadAPointInThreeDimensions() throws {
        XCTAssertEqual(try value("= x([1, 2, 3])"), .number(1))
        XCTAssertEqual(try value("= y([1, 2, 3])"), .number(2))
        XCTAssertEqual(try value("= z([1, 2, 3])"), .number(3))
        XCTAssertEqual(try value("= len([2, 3, 6])"), .number(7))
        XCTAssertEqual(try value("= dist([1, 1, 1], [3, 4, 7])"), .number(7))
        XCTAssertEqual(try value("= unit([0, 3, 4])"), .point3(0, 0.6, 0.8))
        XCTAssertEqual(try value("= unit([0, 0, 0])"), .point3(0, 0, 0))
        XCTAssertEqual(try value("= dot([1, 2, 3], [4, 5, 6])"), .number(32))
        XCTAssertEqual(try value("= mix([0, 0, 0], [2, 4, 8], 0.25)"), .point3(0.5, 1, 2))
        // A point in two dimensions reads as it did.
        XCTAssertEqual(try value("= len([3, 4])"), .number(5))
        XCTAssertEqual(try value("= dot([1, 2], [3, 4])"), .number(11))
    }

    func testAPointAndAPointInThreeDimensionsAreRefusedTogether() {
        XCTAssertTrue(failure("= [1, 2] + [1, 2, 3]").contains("values that go together"))
        XCTAssertTrue(failure("= dist([1, 2], [1, 2, 3])").contains("values that go together"))
        XCTAssertTrue(failure("= mix([1, 2], [1, 2, 3], 0.5)").contains("values that go together"))
        XCTAssertTrue(failure("= x(1)").contains("`x(p)` takes one point, not a number"))
        XCTAssertTrue(failure("= z([1, 2])").contains("`z(p)` takes one point in three dimensions, not a point"))
        XCTAssertTrue(failure("= roty([1, 2], 90)").contains("a point in three dimensions and an angle"))
        XCTAssertTrue(failure("= [1, 2, 3] < 2").contains("a number for `<`"))
        XCTAssertEqual(try? value("= [1, 'a', 3]"), .list([.number(1), .word("a"), .number(3)]), "three parts not all numbers are a list")
    }

    func testEvalPrintsAPointInThreeDimensions() throws {
        XCTAssertEqual(try ValueText.eval("= roty([0, 0, 1], 90)"), "[1, 0, 0]")
    }

    func testNoFrameKeyTakesAPointInThreeDimensions() {
        let text = "size = [400, 300]\nfps = 30\nend = 1\n\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\nat = [100, 100]\nsize = 40\nframe = { at = \"= [1, 2, 3]\" }\n"
        do {
            _ = try loadDrawing(text: text, at: URL(fileURLWithPath: "/tmp/depth.toml"))
            XCTFail("not refused")
        } catch {
            XCTAssertTrue("\(error)".contains("a point for `frame.at`, not a point in three dimensions"), "\(error)")
        }
    }
}
