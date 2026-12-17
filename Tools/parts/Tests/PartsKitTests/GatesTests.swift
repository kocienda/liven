import XCTest
@testable import PartsKit

final class GatesTests: XCTestCase {
    /// A checkout in a temporary folder, the current directory for the test, since every path of the chain is
    /// relative to the checkout's root.
    func checkout(spec: String = "method cage-grid\nview front\n", _ body: (Subject, CageGridMethod) throws -> Void) throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("parts-\(UUID().uuidString)").path
        let was = fm.currentDirectoryPath
        try fm.createDirectory(atPath: root + "/parts", withIntermediateDirectories: true)
        fm.changeCurrentDirectoryPath(root)
        defer {
            fm.changeCurrentDirectoryPath(was)
            try? fm.removeItem(atPath: root)
        }
        try spec.write(toFile: "parts/knob.spec", atomically: true, encoding: .utf8)
        let subject = try Subject(name: "knob")
        let method = CageGridMethod(subject: subject)
        try fm.createDirectory(atPath: method.folder, withIntermediateDirectories: true)
        try fm.createDirectory(atPath: subject.scratch, withIntermediateDirectories: true)
        try body(subject, method)
    }

    func passCheck(_ subject: Subject) throws {
        var ledger = Ledger(subject: subject)
        try ledger.recordCheck(passed: true, digest: subject.digest(), date: "d")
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
        let part = Kind.part
        XCTAssertEqual(Standing("Visualize", kind: part), .at(part.step("visualize")))
        XCTAssertEqual(Standing("Block, for the user", kind: part), .forUser(part.step("block")))
        XCTAssertEqual(Standing("done", kind: part), .done)
        XCTAssertNil(Standing("Visualize (in progress)", kind: part))
        XCTAssertEqual(Standing.forUser(part.step("vary")).text, "Vary, for the user")
    }

    func testTheStateLineMovesAndNothingElseDoes() throws {
        try checkout { files, method in
            try baton(state: "Gather").write(toFile: files.baton, atomically: true, encoding: .utf8)
            var read = try Baton(subject: files)
            XCTAssertEqual(try read.standing(), .at(Kind.part.step("gather")))
            try read.set(.forUser(Kind.part.step("visualize")))
            XCTAssertEqual(read.text, baton(state: "Visualize, for the user"))
        }
    }

    func testASectionWithABlankOrAMissingPathIsNotFinished() throws {
        try checkout { files, method in
            try baton(state: "Gather").write(toFile: files.baton, atomically: true, encoding: .utf8)
            let read = try Baton(subject: files)
            XCTAssertEqual(read.faults(in: Kind.part.step("gather")).count, 1, "the folder it names is not there")
            XCTAssertTrue(read.faults(in: Kind.part.step("look"))[0].contains("blank left from the template"))
            try FileManager.default.createDirectory(atPath: "scratch/knob/photos/front/a", withIntermediateDirectories: true)
            XCTAssertTrue(read.faults(in: Kind.part.step("gather"))[0].contains("holds nothing"), "an empty folder of photographs is no work")
            try writePicture("scratch/knob/photos/front/a/1.png")
            XCTAssertEqual(read.faults(in: Kind.part.step("gather")), [])
        }
    }

    func testSendingBackWritesOneDatedLine() throws {
        try checkout { files, method in
            try baton(state: "Look").write(toFile: files.baton, atomically: true, encoding: .utf8)
            var read = try Baton(subject: files)
            try read.sendBack(from: Kind.part.step("look"), to: Kind.part.step("gather"), why: "no profile", date: "2026-01-02")
            XCTAssertTrue(read.text.contains("## Sent back\n\n- 2026-01-02: from Look to Gather: no profile\n"))
            XCTAssertFalse(read.text.contains("<date:"))
        }
    }

    func testALookIsRefusedWithoutACheckAndARawLook() throws {
        try checkout { files, method in
            try "row 0;0;0 | 1;0;0\nrow 0;1;0 | 1;1;0\n".write(toFile: method.cageSpec, atomically: true, encoding: .utf8)
            try "the tip is forward of the base\n".write(toFile: "\(method.folder)/list.txt", atomically: true, encoding: .utf8)
            var looks = Looks(subject: files)
            XCTAssertTrue(try XCTUnwrap(looks.refusal()).contains("check has not passed"))
            try passCheck(files)
            XCTAssertTrue(try XCTUnwrap(looks.refusal()).contains("raw"))
            try looks.recordRaw("fine, go on", date: "2026-01-02")
            XCTAssertNil(try looks.refusal())
            XCTAssertTrue(try looks.coldPrompt().contains("1. the tip is forward of the base"))
        }
    }

    func testAThirdMendOfOneConstructionIsRefused() throws {
        try checkout { files, method in
            func mend(_ rows: String) throws {
                try rows.write(toFile: method.cageSpec, atomically: true, encoding: .utf8)
                try passCheck(files)
            }
            try "a\nb\n".write(toFile: "\(method.folder)/list.txt", atomically: true, encoding: .utf8)
            try mend("row 0;0;0 | 1;0;0\n")
            var looks = Looks(subject: files)
            try looks.recordRaw("go on", date: "d")
            try cold(&looks, "1=yes\n2=no")
            XCTAssertTrue(try XCTUnwrap(looks.refusal()).contains("already recorded"))
            try mend("row 0;0;0 | 2;0;0\n")
            XCTAssertNil(try looks.refusal(), "one mend of a no is allowed")
            try cold(&looks, "1=yes\n2=no")
            try mend("row 0;0;0 | 3;0;0\n")
            XCTAssertTrue(try XCTUnwrap(looks.refusal()).contains("statement 2 (b)"), "the same grid, moved a third time")
            try mend("row 0;0;0 | 3;0;0 | 4;0;0\n")
            XCTAssertTrue(try XCTUnwrap(looks.refusal()).contains("raw"), "a new construction starts with the user's raw look")
        }
    }

    /// Runs a cold look through an agent that answers as given, with a judge sheet for it to read.
    func cold(_ looks: inout Looks, _ answer: String) throws {
        try Data().write(to: URL(fileURLWithPath: "\(looks.subject.scratch)/judge.png"))
        try looks.cold(agent: FakeAgent(answer: answer), date: "d")
    }

    func testTheViewsAreTheSpecsAndNotTheFilesNames() throws {
        try checkout(spec: "method cage-grid\nview front\nview profile\n") { subject, _ in
            let fm = FileManager.default
            try fm.createDirectory(atPath: subject.pairs, withIntermediateDirectories: true)
            try fm.createDirectory(atPath: subject.contours, withIntermediateDirectories: true)
            for name in ["front.jpg", "profile.jpg", "below-35.jpg"] {
                try writePicture("\(subject.pairs)/\(name)")
            }
            for view in ["front", "profile"] {
                try "outline\n0 0\n1 1\n".write(toFile: "\(subject.contours)/\(view).txt", atomically: true, encoding: .utf8)
            }
            XCTAssertEqual(subject.views, ["front", "profile"])
            XCTAssertEqual(Gate.look(subject), [], "a photograph of an undeclared view is no view")
            XCTAssertEqual(Gate.measure(subject), [], "an undeclared view wants no contour file")
            try fm.removeItem(atPath: "\(subject.pairs)/profile.jpg")
            try fm.removeItem(atPath: "\(subject.contours)/profile.txt")
            XCTAssertEqual(Gate.look(subject).count, 1)
            XCTAssertTrue(Gate.look(subject)[0].contains("`profile`"))
            XCTAssertTrue(Gate.measure(subject)[0].contains("`profile`"))
        }
        try checkout(spec: "") { subject, _ in
            XCTAssertTrue(Gate.look(subject)[0].contains("declares no view"), "no spec line, no views")
        }
        XCTAssertThrowsError(try Subject(name: "knob", spec: "view front\nview front\n"))
        XCTAssertThrowsError(try Subject(name: "knob", spec: "views front profile\n"))
        XCTAssertThrowsError(try Subject(name: "knob", spec: "method clay\n"))
        XCTAssertThrowsError(try Subject(name: "knob", spec: "kind tree\n"))
    }

    func testTheCheckReadsOnlyDeclaredViews() throws {
        try checkout { _, method in
            try "ground #000000\nview front 0 0 1 1\nview below 0 0 1 1\n".write(toFile: method.viewsSpec, atomically: true, encoding: .utf8)
            XCTAssertThrowsError(try ContourCheck(method: method)) { error in
                XCTAssertTrue("\(error)".contains("`below` is no view"))
            }
            try "ground #000000\n".write(toFile: method.viewsSpec, atomically: true, encoding: .utf8)
            XCTAssertTrue(try ContourCheck(method: method).problems.contains { $0.contains("`front` has no `view` line") })
        }
    }

    func testAStillOlderThanTheMemberIsRefused() throws {
        try checkout { _, method in
            let fm = FileManager.default
            try "ground #000000\nview front 0 0 1 1\n".write(toFile: method.viewsSpec, atomically: true, encoding: .utf8)
            try "[cast-member]\n".write(toFile: method.member, atomically: true, encoding: .utf8)
            try "size = [10, 10]\n".write(toFile: method.movie("front"), atomically: true, encoding: .utf8)
            try fm.createDirectory(atPath: method.stills, withIntermediateDirectories: true)
            XCTAssertEqual(method.staleStills(), ["front"], "a still not drawn is stale")
            fm.createFile(atPath: method.still("front"), contents: Data())
            let past = Date(timeIntervalSinceNow: -3600)
            try fm.setAttributes([.modificationDate: past], ofItemAtPath: method.still("front"))
            XCTAssertEqual(method.staleStills(), ["front"], "a still older than the member is stale")
            XCTAssertTrue(try ContourCheck(method: method).problems.contains { $0.contains("older than") })
            for path in [method.member, method.movie("front")] {
                try fm.setAttributes([.modificationDate: past.addingTimeInterval(-60)], ofItemAtPath: path)
            }
            XCTAssertEqual(method.staleStills(), [])
            try fm.setAttributes([.modificationDate: Date()], ofItemAtPath: method.movie("front"))
            XCTAssertEqual(method.staleStills(), ["front"], "a still older than its view's movie is stale")
        }
    }

    func testTheDigestReadsTheListAndEveryViewsMovie() throws {
        try checkout { subject, method in
            let before = subject.digest()
            try "the tip is forward\n".write(toFile: "\(method.folder)/list.txt", atomically: true, encoding: .utf8)
            let listed = subject.digest()
            XCTAssertNotEqual(before, listed)
            try "size = [10, 10]\n".write(toFile: method.movie("front"), atomically: true, encoding: .utf8)
            XCTAssertNotEqual(listed, subject.digest())
        }
    }

    func testTheCageGridSaysWhatItCannotCheck() throws {
        try checkout { subject, method in
            XCTAssertEqual(subject.method()?.name, "cage-grid")
            XCTAssertFalse(method.cannotCheck.isEmpty)
            XCTAssertEqual(method.commands, ["lists", "cage"])
        }
        try checkout(spec: "view front\n") { subject, _ in
            XCTAssertNil(subject.method())
            XCTAssertThrowsError(try Looks(subject: subject).refusal(), "no method, no look")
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
