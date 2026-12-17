import XCTest
@testable import PartsKit

final class ContoursTests: XCTestCase {
    let text = """
    # a note

    left closed
    -0.2 0.0
    -0.4 1.0

    right soft
    0.1 0.0
    0.3 1.0
    """

    func testReadsCurvesAndMarks() throws {
        let file = try ContourFile(text: text, file: "t.txt")
        XCTAssertEqual(file.curves.map(\.name), ["left", "right"])
        XCTAssertEqual(file.curves[0].marks, ["closed"])
        XCTAssertEqual(file.curves[1].points.count, 2)
    }

    func testByReadsTheMeanOfTwoSides() throws {
        let file = try ContourFile(text: text, file: "t.txt")
        let list = try ListSpec(line: "side front by y 0 1 0.5 left right", place: "spec:1")
        let value = try list.value { _ in (file, "t.txt") }
        XCTAssertEqual(value.toml, "[[0, 0.150], [1, 0.250], [2, 0.350]]")
    }

    func testRawKeepsThePoints() throws {
        let file = try ContourFile(text: text, file: "t.txt")
        let list = try ListSpec(line: "l front raw left", place: "spec:1")
        XCTAssertEqual(try list.value { _ in (file, "t.txt") }.toml, "[[-0.200, 0.000], [-0.400, 1.000]]")
    }

    func testRefusesAKeyTheCurveDoesNotReach() throws {
        let file = try ContourFile(text: text, file: "t.txt")
        let list = try ListSpec(line: "side front by y 0 2 0.5 left", place: "spec:1")
        XCTAssertThrowsError(try list.value { _ in (file, "t.txt") })
    }

    func testWritesBetweenTheMarkersAlone() throws {
        let member = "a = 1\n\(ContourLists.begin)\nold = 2\n\(ContourLists.end)\nb = 3"
        let written = try ContourLists.written(member: member, memberPath: "m.toml", lists: ["new = 4"])
        XCTAssertEqual(written, "a = 1\n\(ContourLists.begin)\nnew = 4\n\(ContourLists.end)\nb = 3")
        XCTAssertThrowsError(try ContourLists.written(member: "a = 1", memberPath: "m.toml", lists: []))
    }
}
