import XCTest
@testable import PartsKit

/// A look is of pictures drawn at that moment: whatever lies in scratch beforehand, a swapped or a shrunk sheet, the
/// looker is shown what the tool has just drawn, and the look's line carries each picture's digest.
extension AgentLooksTests {
    func testTheColdLookIsShownTheSheetItDrewAndNotTheOneThatLay() throws {
        try checkout { subject in
            var looks = Looks(subject: subject)
            try looks.recordRaw("go on", date: "d")
            try Data("a lone photograph, swapped in".utf8).write(to: URL(fileURLWithPath: "\(subject.scratch)/judge.png"))
            let agent = FakeAgent(answer: "1=yes\n2=yes")
            let entry = try looks.cold(agent: agent, date: "d", draw: drawAim(subject, "the aim as drawn now"))
            XCTAssertEqual(agent.seen, [[Data("the aim as drawn now".utf8)]])
            XCTAssertEqual(entry.field("drawn"), Passes.digest("\(subject.scratch)/judge.png"))
            XCTAssertNotEqual(entry.field("drawn"), "", "the line carries the picture's digest")
        }
    }

    func testAColdLookWhoseSheetIsNotDrawnRecordsNothing() throws {
        try checkout { subject in
            var looks = Looks(subject: subject)
            try looks.recordRaw("go on", date: "d")
            let agent = FakeAgent(answer: "1=yes\n2=yes")
            XCTAssertThrowsError(try looks.cold(agent: agent, date: "d", draw: {}), "a sheet left in scratch is not drawn")
            XCTAssertTrue(agent.prompts.isEmpty)
        }
    }

    func testTheCaptionlessLookIsShownTheModelAsItStands() throws {
        try checkout { subject in
            try pass(subject, "p1")
            try Data("a picture shrunk to 20 px".utf8).write(to: URL(fileURLWithPath: "\(Sheets(subject: subject).folder("p1"))/alone.png"))
            let agent = FakeAgent(answer: "A knob.\nreal=yes")
            var looks = Looks(subject: subject)
            let entry = try looks.captionless(pass: "p1", agent: agent, date: "d", draw: { pass in
                try Data("drawn now".utf8).write(to: URL(fileURLWithPath: "\(Sheets(subject: subject).folder(pass))/alone.png"))
            })
            XCTAssertEqual(agent.seen, [[Data("drawn now".utf8)]])
            XCTAssertEqual(entry.field("drawn"), Passes.digest("\(Sheets(subject: subject).folder("p1"))/alone.png"))
        }
    }
}

extension PassTests {
    func testKeepShowsTheLookerBothSheetsDrawnNowTheBeforeFromThePassesCopy() throws {
        try building { subject in
            var passes = Passes(subject: subject)
            try passes.begin(date: "d")
            try edit("x = 2\n")
            let sheets = Sheets(subject: subject)
            for folder in ["p1", "p1-before", "start"] {
                try FileManager.default.createDirectory(atPath: sheets.folder(folder), withIntermediateDirectories: true)
                try Data("left in scratch".utf8).write(to: URL(fileURLWithPath: "\(sheets.folder(folder))/judge.png"))
            }
            let agent = FakeAgent.picksThePass()
            let (kept, _) = try passes.keep(agent: agent, date: "d", draw: drawModel(subject), afterFirst: true)
            XCTAssertTrue(kept)
            XCTAssertEqual(agent.seen, [[Data("x = 2\n".utf8), Data("x = 1\n".utf8)], [Data("x = 1\n".utf8), Data("x = 2\n".utf8)]],
                           "a is the pass as it stands, b the model as the pass began, both drawn in the keep, then the two changed over")
            XCTAssertEqual(model(), "x = 2\n", "the model file is put back after the before is drawn")
            let line = try XCTUnwrap(Looks(subject: subject).entries.last { $0.kind == "paired" })
            XCTAssertEqual(line.field("drawn"), [Passes.digest("\(sheets.folder("p1"))/a.png"), Passes.digest("\(sheets.folder("p1"))/b.png")].joined(separator: ","))
        }
    }

    func testTheModelFileIsPutBackWhenTheBeforeCannotBeDrawn() throws {
        try building { subject in
            var passes = Passes(subject: subject)
            try passes.begin(date: "d")
            try edit("x = 2\n")
            let failing: (String) throws -> Void = { pass in
                if pass.hasSuffix("-before") { throw PartsError("liven could not draw") }
                try drawModel(subject)(pass)
            }
            XCTAssertThrowsError(try passes.keep(agent: FakeAgent(answer: "pick=a\nfault: flat"), date: "d", draw: failing))
            XCTAssertEqual(model(), "x = 2\n", "the pass's change is still in the file")
            XCTAssertEqual(Passes(subject: subject).inFlight?.name, "p1")
        }
    }

    func testTheCaptionlessLookWaitsWhileAPassIsInFlight() throws {
        try building { subject in
            var passes = Passes(subject: subject)
            try passes.begin(date: "d")
            try edit("x = 2\n")
            try passes.keep(agent: FakeAgent.picksThePass(), date: "d", draw: drawModel(subject), afterFirst: true)
            try passes.begin(date: "d")
            try edit("x = 3\n")
            var looks = Looks(subject: subject)
            XCTAssertThrowsError(try looks.captionless(pass: "p1", agent: FakeAgent(answer: "A knob.\nreal=yes"), date: "d", draw: drawModel(subject))) { error in
                XCTAssertTrue("\(error)".contains("in flight"), "\(error)")
            }
        }
    }
}
