import XCTest
@testable import PartsKit

/// An agent that answers as it is told and keeps what it was handed: the pictures' names, and their bytes as they
/// stood when it looked. With `then` it gives that answer to every look after its first, as the second agent of a
/// pass paired both ways round does.
final class FakeAgent: LookAgent {
    var answer: String
    var then: String?
    var reads: Bool
    private(set) var prompts: [String] = []
    private(set) var handed: [[String]] = []
    private(set) var seen: [[Data]] = []

    init(answer: String, then: String? = nil, reads: Bool = true) { (self.answer, self.then, self.reads) = (answer, then, reads) }

    /// An agent that picks the pass in both orders of a `keep` whose first order shows the pass as `a`: `a`, then `b`.
    static func picksThePass(fault: String = "flat") -> FakeAgent {
        FakeAgent(answer: "pick=a\nfault: \(fault)", then: "pick=b\nfault: \(fault)")
    }

    func look(prompt: String, pictures: [(name: String, path: String)]) throws -> AgentReply {
        prompts.append(prompt)
        handed.append(pictures.map(\.name))
        seen.append(pictures.map { FileManager.default.contents(atPath: $0.path) ?? Data() })
        let text = prompts.count > 1 ? then ?? answer : answer
        return AgentReply(text: text, readPictures: reads, seconds: 4.8, costUSD: 0.1308, model: "claude-test")
    }
}

/// Draws the aim's judge sheet as `look cold` asks, its bytes the text given.
func drawAim(_ subject: Subject, _ text: String = "the aim") -> () throws -> Void {
    {
        try FileManager.default.createDirectory(atPath: subject.scratch, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: URL(fileURLWithPath: "\(subject.scratch)/judge.png"))
    }
}

/// Draws a pass's pictures as `Sheets.pass` would, from the model file as it stands: `judge.png` and `alone.png` each
/// hold the model's bytes, so a picture changes exactly when the model does.
func drawModel(_ subject: Subject) -> (String) throws -> Void {
    { pass in
        let folder = Sheets(subject: subject).folder(pass)
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        let model = subject.model.flatMap { FileManager.default.contents(atPath: $0) } ?? Data()
        try model.write(to: URL(fileURLWithPath: "\(folder)/judge.png"))
        try model.write(to: URL(fileURLWithPath: "\(folder)/alone.png"))
    }
}

final class AgentLooksTests: XCTestCase {
    func checkout(_ body: (Subject) throws -> Void) throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("parts-\(UUID().uuidString)").path
        let was = fm.currentDirectoryPath
        try fm.createDirectory(atPath: root + "/parts", withIntermediateDirectories: true)
        fm.changeCurrentDirectoryPath(root)
        defer {
            fm.changeCurrentDirectoryPath(was)
            try? fm.removeItem(atPath: root)
        }
        try "method cage-grid\nview front\n".write(toFile: "parts/knob.spec", atomically: true, encoding: .utf8)
        let subject = try Subject(name: "knob")
        let method = CageGridMethod(subject: subject)
        try fm.createDirectory(atPath: method.folder, withIntermediateDirectories: true)
        try fm.createDirectory(atPath: subject.scratch, withIntermediateDirectories: true)
        try "row 0;0;0 | 1;0;0\n".write(toFile: method.cageSpec, atomically: true, encoding: .utf8)
        try "a\nb\n".write(toFile: "\(method.folder)/list.txt", atomically: true, encoding: .utf8)
        try Data().write(to: URL(fileURLWithPath: "\(subject.scratch)/judge.png"))
        var ledger = Ledger(subject: subject)
        try ledger.recordCheck(passed: true, digest: subject.digest(), date: "d")
        try body(subject)
    }

    /// A pass's sheets and the ledger's order for them, `a.png` the later pass.
    func pass(_ subject: Subject, _ name: String) throws {
        let folder = Sheets(subject: subject).folder(name)
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        for picture in ["a", "b", "alone"] { try Data().write(to: URL(fileURLWithPath: "\(folder)/\(picture).png")) }
        var ledger = Ledger(subject: subject)
        try ledger.append("pair", "\(name) p0 a=after", date: "d")
    }

    func testTheToolRunsTheColdLookAndRecordsWhatTheAgentSaid() throws {
        try checkout { subject in
            var looks = Looks(subject: subject)
            try looks.recordRaw("go on", date: "d")
            let agent = FakeAgent(answer: "1=yes\n2=no\nthe front row is too flat")
            let entry = try looks.cold(agent: agent, date: "d", draw: drawAim(subject))
            XCTAssertEqual(entry.answers, [1: true, 2: false])
            XCTAssertEqual(entry.field("secs"), "4.8")
            XCTAssertEqual(entry.field("model"), "claude-test")
            XCTAssertTrue(entry.rest.hasSuffix("-- 1=yes 2=no the front row is too flat"), "the agent's answer whole")
            XCTAssertEqual(agent.handed, [["judge"]], "the sheet goes under a neutral name")
            XCTAssertTrue(agent.prompts[0].contains("{judge}"))
            XCTAssertFalse(agent.prompts[0].contains("scratch/"), "the words name no path of the checkout")
            XCTAssertNotNil(looks.coldStanding())
        }
    }

    func testAnAgentThatReadNoPictureOrAnsweredAmissRecordsNothing() throws {
        try checkout { subject in
            var looks = Looks(subject: subject)
            try looks.recordRaw("go on", date: "d")
            XCTAssertThrowsError(try looks.cold(agent: FakeAgent(answer: "1=yes\n2=yes", reads: false), date: "d", draw: drawAim(subject)))
            XCTAssertThrowsError(try looks.cold(agent: FakeAgent(answer: "1=yes, and the rest is fine"), date: "d", draw: drawAim(subject)))
            XCTAssertNil(Looks(subject: subject).coldStanding())
            XCTAssertEqual(Ledger(subject: subject).lines("look").count, 1, "only the user's raw look")
        }
    }

    func testTheColdLookStillHoldsTheChainsRefusals() throws {
        try checkout { subject in
            var looks = Looks(subject: subject)
            let agent = FakeAgent(answer: "1=yes\n2=yes")
            XCTAssertThrowsError(try looks.cold(agent: agent, date: "d", draw: drawAim(subject)), "no raw look yet") { error in
                XCTAssertTrue("\(error)".contains("raw"))
            }
            XCTAssertTrue(agent.prompts.isEmpty, "no agent is started for a refused look")
        }
    }

    func testThePairedLookIsTurnedIntoWhichPassWonByTheLedgersOrder() throws {
        try checkout { subject in
            try pass(subject, "p1")
            var looks = Looks(subject: subject)
            let agent = FakeAgent(answer: "pick=b\nfault: the tip is too round\nbecause")
            let entry = try looks.paired(pass: "p1", agent: agent, date: "d")
            XCTAssertEqual(entry.field("pick"), "b")
            XCTAssertEqual(entry.field("better"), "before", "a.png is the later pass, so b is the earlier")
            XCTAssertEqual(entry.fault, "the tip is too round")
            XCTAssertEqual(agent.handed, [["a", "b"]])
            XCTAssertFalse(agent.prompts[0].contains("p1"), "the agent is not told which pass is which")
            XCTAssertThrowsError(try looks.paired(pass: "p1", agent: agent, date: "d"), "one paired look a pass")
            XCTAssertThrowsError(try looks.paired(pass: "p2", agent: agent, date: "d"), "no pair is recorded for it")
            XCTAssertThrowsError(try looks.paired(pass: "p1", agent: FakeAgent(answer: "pick=a"), date: "d"))
        }
    }

    func testTheCaptionlessLookIsToldNothingOfTheSubject() throws {
        try checkout { subject in
            try pass(subject, "p1")
            var looks = Looks(subject: subject)
            let agent = FakeAgent(answer: "A pale rubber knob.\nreal=no")
            let entry = try looks.captionless(pass: "p1", agent: agent, date: "d", draw: drawModel(subject))
            XCTAssertEqual(entry.field("real"), "no")
            XCTAssertFalse(agent.prompts[0].contains("knob"))
            XCTAssertEqual(agent.handed, [["picture"]])
            XCTAssertThrowsError(try looks.captionless(pass: "p1", agent: agent, date: "d", draw: drawModel(subject)))
        }
    }

    func testTheHeadlessAgentsStreamIsReadForItsReadsTimeAndCost() throws {
        let stream = """
        {"type":"system","subtype":"init","model":"claude-opus-5-5"}
        {"type":"assistant","message":{"content":[{"type":"tool_use","name":"Read","input":{"file_path":"/t/a.png"}}]}}
        {"type":"assistant","message":{"content":[{"type":"text","text":"pick=a"}]}}
        {"type":"result","subtype":"success","is_error":false,"duration_ms":4826,"total_cost_usd":0.1307812,"result":"pick=a\\nfault: flat"}
        """
        let one = try HeadlessAgent.read(stream: stream, pictures: ["/t/a.png"])
        XCTAssertEqual(one, AgentReply(text: "pick=a\nfault: flat", readPictures: true, seconds: 4.826, costUSD: 0.1307812, model: "claude-opus-5-5"))
        XCTAssertFalse(try HeadlessAgent.read(stream: stream, pictures: ["/t/a.png", "/t/b.png"]).readPictures, "b was never read")
        XCTAssertThrowsError(try HeadlessAgent.read(stream: "{\"type\":\"system\"}", pictures: []), "no result")
    }
}
