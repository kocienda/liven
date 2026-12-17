import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import PartsKit

/// A look's answer is read from the reply's first lines in the form asked, a looker may object, the paired look may
/// pick neither, and a pass whose sheet shows nothing new is refused.
extension AgentLooksTests {
    /// The reply a real agent gave when its judge sheet was a lone photograph: it refused, and wrote `1=yes` later.
    static let lateYes = """
        I can't give a yes or no here: the picture shows one photograph and no model, so the file is probably wrong.
        If the model were the photograph, I would say 1=yes and 2=yes.
        1=yes
        2=yes
        """

    func testAYesWrittenAfterARefusalIsNoAnswer() throws {
        try checkout { subject in
            var looks = Looks(subject: subject)
            try looks.recordRaw("go on", date: "d")
            XCTAssertThrowsError(try looks.cold(agent: FakeAgent(answer: Self.lateYes), date: "d", draw: drawAim(subject))) { error in
                XCTAssertTrue("\(error)".contains("did not answer in the form asked"), "\(error)")
            }
            XCTAssertNil(Looks(subject: subject).entries.first { $0.kind == "cold" }, "nothing is recorded")
            XCTAssertThrowsError(try looks.cold(agent: FakeAgent(answer: "1=yes\nthe tip reads well\n2=yes"), date: "d", draw: drawAim(subject)),
                                 "every answer stands among the first lines")
            let entry = try looks.cold(agent: FakeAgent(answer: "**1=yes**\n- 2=no row 2\nthe front row is flat\n1=no"), date: "d", draw: drawAim(subject))
            XCTAssertEqual(entry.answers, [1: true, 2: false], "markdown is trimmed, and a later line changes nothing")
        }
    }

    func testAColdObjectionIsRecordedAsAFailingLook() throws {
        try checkout { subject in
            var looks = Looks(subject: subject)
            try looks.recordRaw("go on", date: "d")
            let entry = try looks.cold(agent: FakeAgent(answer: "objection: the sheet holds one photograph and no model\n1=yes"), date: "d", draw: drawAim(subject))
            XCTAssertEqual(entry.objection, "the sheet holds one photograph and no model")
            XCTAssertEqual(entry.answers, [:], "an objection is no answer to any statement")
            let faults = Gate.visualize(subject).joined(separator: "\n")
            XCTAssertTrue(faults.contains("objected"), faults)
            XCTAssertNil(try looks.refusal(), "an objection may be answered by mending the sheet and looking again")
        }
    }

    func testPickNoneAndAnObjectionAreRecordedAndPickNeitherPass() throws {
        try checkout { subject in
            try pass(subject, "p1")
            var looks = Looks(subject: subject)
            let none = try looks.paired(pass: "p1", agent: FakeAgent(answer: "pick=none\nfault: both tips are round\nthey look alike"), date: "d")
            XCTAssertEqual(none.field("pick"), "none")
            XCTAssertEqual(none.field("better"), "none")
            XCTAssertEqual(none.fault, "both tips are round")

            try pass(subject, "p2")
            let objected = try looks.paired(pass: "p2", agent: FakeAgent(answer: "objection: A and B are the same picture"), date: "d")
            XCTAssertEqual(objected.field("better"), "none")
            XCTAssertEqual(objected.objection, "A and B are the same picture")

            try pass(subject, "p3")
            XCTAssertThrowsError(try looks.paired(pass: "p3", agent: FakeAgent(answer: "This pick is arbitrary.\npick=a\nfault: flat"), date: "d"),
                                 "a pick after prose is no pick")
            XCTAssertThrowsError(try looks.paired(pass: "p3", agent: FakeAgent(answer: "pick=a\nreasons first\nfault: flat"), date: "d"),
                                 "the fault is the second line")
        }
    }

    func testCaptionlessReadsItsSecondLineAndTakesAnObjection() throws {
        try checkout { subject in
            try pass(subject, "p1")
            var looks = Looks(subject: subject)
            XCTAssertThrowsError(try looks.captionless(pass: "p1", agent: FakeAgent(answer: "A nose.\nIt might be real.\nreal=yes"), date: "d", draw: drawModel(subject)))
            let objected = try looks.captionless(pass: "p1", agent: FakeAgent(answer: "objection: the picture is blank\nreal=yes"), date: "d", draw: drawModel(subject))
            XCTAssertEqual(objected.field("real"), "no", "an objection is a look that did not read as real")
            XCTAssertEqual(objected.objection, "the picture is blank")
        }
    }
}

extension PassTests {
    /// Writes a picture of one color, `size` px square, as a PNG or a TIFF.
    static func picture(_ path: String, gray: CGFloat, tiff: Bool = false) throws {
        let context = CGContext(data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.setFillColor(CGColor(gray: gray, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        let type = (tiff ? UTType.tiff : UTType.png).identifier as CFString
        let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, type, 1, nil)!
        CGImageDestinationAddImage(destination, context.makeImage()!, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }

    func testSamePixelsIsReadFromThePixelsNotTheBytes() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("pixels-\(UUID().uuidString)").path
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(atPath: folder) }
        try Self.picture("\(folder)/a.png", gray: 0.5)
        try Self.picture("\(folder)/b.tiff", gray: 0.5, tiff: true)
        try Self.picture("\(folder)/c.png", gray: 0.6)
        XCTAssertTrue(Sheets.samePixels("\(folder)/a.png", "\(folder)/b.tiff"), "two files of the same pixels")
        XCTAssertFalse(Sheets.samePixels("\(folder)/a.png", "\(folder)/c.png"))
        XCTAssertFalse(Sheets.samePixels("\(folder)/a.png", "\(folder)/none.png"))
    }

    func testKeepRefusesAPassWhoseSheetShowsNothingNew() throws {
        try building { subject in
            let same: (String) throws -> Void = { pass in
                let folder = Sheets(subject: subject).folder(pass)
                try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
                try Self.picture("\(folder)/judge.png", gray: 0.5)
            }
            var passes = Passes(subject: subject)
            try passes.begin(date: "d")
            try edit("x = 2 # a comment, which draws nothing new\n")
            let agent = FakeAgent(answer: "pick=a\nfault: flat")
            XCTAssertThrowsError(try passes.keep(agent: agent, date: "d", draw: same)) { error in
                XCTAssertTrue("\(error)".contains("same pixels"), "\(error)")
            }
            XCTAssertTrue(agent.prompts.isEmpty, "no look is run")
            XCTAssertEqual(Passes(subject: subject).inFlight?.name, "p1", "the pass stays in flight, to change or drop")
        }
    }

    func testPickNoneDropsThePass() throws {
        try building { subject in
            let drawer = Drawer()
            var passes = Passes(subject: subject)
            try passes.begin(date: "d")
            try edit("x = 2\n")
            let result = try passes.keep(agent: FakeAgent(answer: "pick=none\nfault: both are flat"), date: "d",
                                         draw: drawer.draw(subject), afterFirst: true)
            XCTAssertFalse(result.kept)
            XCTAssertEqual(model(), "x = 1\n", "the file is put back")
        }
    }
}
