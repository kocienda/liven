import XCTest
@testable import PartsKit

final class GatesTests: XCTestCase {
    /// A checkout in a temporary folder, the current directory for the test, since every path of the chain is
    /// relative to the checkout's root.
    func checkout(_ body: (PartFiles) throws -> Void) throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("parts-\(UUID().uuidString)").path
        let was = fm.currentDirectoryPath
        try fm.createDirectory(atPath: root + "/parts", withIntermediateDirectories: true)
        fm.changeCurrentDirectoryPath(root)
        defer {
            fm.changeCurrentDirectoryPath(was)
            try? fm.removeItem(atPath: root)
        }
        let files = PartFiles(part: "knob")
        try fm.createDirectory(atPath: files.folder, withIntermediateDirectories: true)
        try fm.createDirectory(atPath: files.scratch, withIntermediateDirectories: true)
        try body(files)
    }

    func baton(state: String) -> String {
        """
        # Knob

        **Region:** none · **State:** \(state) · **Sits on:** nothing

        ## 1. Gather

        | Row | Folders |
        |---|---|
        | front | `scratch/knob/photos/front/a/` |

        ## 2. Look

        <the forms, in plain words>

        ## Sent back

        <date: from which step to which, and why>

        ## Appendices
        """
    }

    func testStandingReadsAndWrites() throws {
        XCTAssertEqual(Standing("Visualize"), .at(.visualize))
        XCTAssertEqual(Standing("Block, for the user"), .forUser(.block))
        XCTAssertEqual(Standing("done"), .done)
        XCTAssertNil(Standing("Visualize (in progress)"))
        XCTAssertEqual(Standing.forUser(.vary).text, "Vary, for the user")
    }

    func testTheStateLineMovesAndNothingElseDoes() throws {
        try checkout { files in
            try baton(state: "Gather").write(toFile: files.baton, atomically: true, encoding: .utf8)
            var read = try Baton(files: files)
            XCTAssertEqual(try read.standing(), .at(.gather))
            try read.set(.forUser(.visualize))
            XCTAssertEqual(read.text, baton(state: "Visualize, for the user"))
        }
    }

    func testASectionWithABlankOrAMissingPathIsNotFinished() throws {
        try checkout { files in
            try baton(state: "Gather").write(toFile: files.baton, atomically: true, encoding: .utf8)
            let read = try Baton(files: files)
            XCTAssertEqual(read.faults(in: .gather).count, 1, "the folder it names is not there")
            XCTAssertTrue(read.faults(in: .look)[0].contains("blank left from the template"))
            try FileManager.default.createDirectory(atPath: "scratch/knob/photos/front/a", withIntermediateDirectories: true)
            XCTAssertEqual(read.faults(in: .gather), [])
        }
    }

    func testSendingBackWritesOneDatedLine() throws {
        try checkout { files in
            try baton(state: "Look").write(toFile: files.baton, atomically: true, encoding: .utf8)
            var read = try Baton(files: files)
            try read.sendBack(from: .look, to: .gather, why: "no profile", date: "2026-01-02")
            XCTAssertTrue(read.text.contains("## Sent back\n\n- 2026-01-02: from Look to Gather: no profile\n"))
            XCTAssertFalse(read.text.contains("<date:"))
        }
    }

    func testALookIsRefusedWithoutACheckAndARawLook() throws {
        try checkout { files in
            try "row 0;0;0 | 1;0;0\nrow 0;1;0 | 1;1;0\n".write(toFile: files.cageSpec, atomically: true, encoding: .utf8)
            try "the tip is forward of the base\n".write(toFile: files.list, atomically: true, encoding: .utf8)
            var looks = Looks(files: files)
            XCTAssertTrue(try XCTUnwrap(looks.refusal()).contains("contour check"))
            try "pass \(files.digest())\n".write(toFile: files.checkRecord, atomically: true, encoding: .utf8)
            XCTAssertTrue(try XCTUnwrap(looks.refusal()).contains("raw"))
            try looks.record(kind: "raw", rest: "fine, go on", date: "2026-01-02")
            XCTAssertNil(try looks.refusal())
            XCTAssertTrue(try looks.prompt(judge: "/x/judge.png").contains("1. the tip is forward of the base"))
        }
    }

    func testAThirdMendOfOneConstructionIsRefused() throws {
        try checkout { files in
            func mend(_ rows: String) throws {
                try rows.write(toFile: files.cageSpec, atomically: true, encoding: .utf8)
                try "pass \(files.digest())\n".write(toFile: files.checkRecord, atomically: true, encoding: .utf8)
            }
            try "a\nb\n".write(toFile: files.list, atomically: true, encoding: .utf8)
            try mend("row 0;0;0 | 1;0;0\n")
            var looks = Looks(files: files)
            try looks.record(kind: "raw", rest: "go on", date: "d")
            try looks.record(kind: "cold", rest: "1=yes 2=no", date: "d")
            XCTAssertTrue(try XCTUnwrap(looks.refusal()).contains("already recorded"))
            try mend("row 0;0;0 | 2;0;0\n")
            XCTAssertNil(try looks.refusal(), "one mend of a no is allowed")
            try looks.record(kind: "cold", rest: "1=yes 2=no", date: "d")
            try mend("row 0;0;0 | 3;0;0\n")
            XCTAssertTrue(try XCTUnwrap(looks.refusal()).contains("statement 2 (b)"), "the same grid, moved a third time")
            try mend("row 0;0;0 | 3;0;0 | 4;0;0\n")
            XCTAssertTrue(try XCTUnwrap(looks.refusal()).contains("raw"), "a new construction starts with the user's raw look")
        }
    }

    func testAListIsUsedOnlyAsAWholeWord() {
        XCTAssertTrue(ContourCheck.names("pout", in: "y(item(pout, 3))"))
        XCTAssertFalse(ContourCheck.names("pout", in: "y(item(spout, 3)) + pouty"))
    }

    func testAPointsDistanceToAClosedLine() {
        let square: [(x: Double, y: Double)] = [(0, 0), (10, 0), (10, 10), (0, 10)]
        XCTAssertEqual(ContourCheck.distance((5, 5), to: square), 5, accuracy: 1e-9)
        XCTAssertEqual(ContourCheck.distance((0, 4), to: square), 0, accuracy: 1e-9, "the line closes")
    }
}
