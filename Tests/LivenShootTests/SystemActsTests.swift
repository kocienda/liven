import LivenShoot
import LivenShootFakes
import XCTest

/// A system subject's acts and waits as a shoot file writes them, what is refused of them, and the conductor's hold on
/// the front of the screen: brought to the front before perform, let go after it however it ended, and a stop by hand
/// ending the shoot with its reason.
final class SystemActsTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("system-acts-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private var file: URL { folder.appendingPathComponent("acts.shoot.toml") }

    private func values(_ acts: [[String: Any]], adapter: String = "system") -> [String: Any] {
        var subject: [String: Any] = ["app": "com.apple.TextEdit", "size": [640, 480]]
        if adapter == "system" {
            subject["adapter"] = "system"
        } else {
            subject["env"] = ["S": "{socket}"]
        }
        return [
            "pictures": false,
            "subject": subject,
            "anchors": [
                "text": ["role": "textArea"],
                "bold": ["role": "checkBox", "description": "bold"],
            ] as [String: Any],
            "act": acts,
        ]
    }

    private func read(_ acts: [[String: Any]], adapter: String = "system") -> (ShootSpec?, [String]) {
        let (spec, problems) = ShootSpec.read(values(acts, adapter: adapter), file: file, beats: nil)
        return (spec, problems.map(\.where))
    }

    func testReadsEveryActAndWaitASystemSubjectTakes() throws {
        let (read, problems) = read([
            ["at": 0.5, "kind": "press", "anchor": "bold"],
            ["at": 1, "kind": "set", "anchor": "text", "value": "Hello"],
            ["at": 1.5, "kind": "menu", "path": ["Format", "Font", "Bold"]],
            ["at": 2, "kind": "key", "key": "Return"],
            ["at": 2.5, "kind": "key", "key": "s", "modifiers": ["cmd"]],
            ["at": 3, "kind": "type", "text": "Seen at a beat.", "delayMs": 40],
            ["at": 3.5, "kind": "click", "anchor": "text"],
            ["at": 4, "kind": "click", "x": 20, "y": 60, "clickCount": 2],
            ["at": 4.5, "kind": "drag", "from": ["x": 10, "y": 50], "to": ["x": 200, "y": 50], "steps": 8],
            ["at": 5, "verb": "wait", "condition": "exists", "anchor": "bold", "timeoutMs": 2000],
            ["at": 5.5, "verb": "wait", "condition": "quiet", "quietMs": 300],
            ["at": 6, "verb": "locate", "anchor": "text"],
        ])
        XCTAssertEqual(problems, [])
        let spec = try XCTUnwrap(read)
        let bold = try XCTUnwrap(spec.anchors.first { $0.name == "bold" }).anchor
        let text = try XCTUnwrap(spec.anchors.first { $0.name == "text" }).anchor

        // An anchor is named by the file and handed to the adapter as its query; the name stays in the record.
        XCTAssertEqual(spec.acts[0].fields["anchor"] as? String, "bold")
        XCTAssertEqual(spec.acts[0].fields["query"] as? String, bold)
        XCTAssertEqual(spec.acts[1].fields["query"] as? String, text)
        XCTAssertEqual(spec.acts[6].fields["query"] as? String, text)
        XCTAssertEqual(spec.acts[9].fields["query"] as? String, bold)
        XCTAssertEqual(spec.acts[11].fields["query"] as? String, text)
        XCTAssertNil(spec.acts[7].fields["query"])
        XCTAssertEqual(spec.acts.map { $0.fields["kind"] as? String ?? $0.verb! },
                       ["press", "set", "menu", "key", "key", "type", "click", "click", "drag", "wait", "wait", "locate"])
        XCTAssertFalse(spec.background)
        // A control with no title is found by its description, the words a screen reader says.
        XCTAssertEqual(AnchorQuery(anchor: bold)?.steps, [AnchorQuery.Step(role: "AXCheckBox", description: "bold")])
        XCTAssertEqual(AnchorQuery(anchor: bold)?.text, "AXCheckBox (bold)")
        let step = AnchorQuery.Step(role: "AXCheckBox", description: "bold")
        XCTAssertTrue(step.matches(role: "AXCheckBox", title: nil, identifier: nil, value: "0", description: "bold"))
        XCTAssertFalse(step.matches(role: "AXCheckBox", title: "bold", identifier: nil, value: nil, description: "italic"))
    }

    func testRefusesWhatASystemSubjectCannotPerform() {
        let cases: [([String: Any], String)] = [
            (["kind": "press"], "act[0].anchor"),
            (["kind": "press", "anchor": "nowhere"], "act[0].anchor"),
            (["kind": "set", "anchor": "text"], "act[0].value"),
            (["kind": "menu", "path": ["Format"], "identifier": "bold"], "act[0].identifier"),
            (["kind": "menu", "path": [] as [String]], "act[0].path"),
            (["kind": "key", "key": "Hyper"], "act[0].key"),
            (["kind": "key", "key": "s", "modifiers": ["meta"]], "act[0].modifiers"),
            (["kind": "type"], "act[0].text"),
            (["kind": "type", "text": "x", "from": "clipboard"], "act[0].from"),
            (["kind": "click"], "act[0]"),
            (["kind": "click", "anchor": "text", "x": 1, "y": 2], "act[0]"),
            (["kind": "click", "x": 1, "y": 2, "button": "middle"], "act[0].button"),
            (["kind": "drag", "from": ["x": 1], "to": ["x": 2, "y": 2]], "act[0].from"),
            (["kind": "hover", "x": 1, "y": 2], "act[0].kind"),
            (["verb": "wait"], "act[0].condition"),
            (["verb": "wait", "condition": "idle"], "act[0].condition"),
            (["verb": "wait", "condition": "exists"], "act[0].anchor"),
            (["verb": "wait", "condition": "settled", "anchor": "text"], "act[0].anchor"),
            (["verb": "wait", "condition": "settled", "quietMs": 100], "act[0].quietMs"),
            (["verb": "locate", "anchor": "nowhere"], "act[0].anchor"),
        ]
        for (act, place) in cases {
            var timed = act
            timed["at"] = 1
            let (spec, problems) = read([timed])
            XCTAssertNil(spec, "\(act)")
            XCTAssertEqual(problems, [place], "\(act)")
        }
    }

    func testAnActionIsASystemSubjectsAlone() {
        let (spec, problems) = read([["at": 1, "kind": "press", "anchor": "bold"]], adapter: "cooperative")
        XCTAssertNil(spec)
        XCTAssertEqual(problems, ["anchors.bold", "anchors.text", "act[0].kind"])
    }

    func testASystemShootCannotRunInTheBackground() throws {
        var system = values([])
        system["background"] = true
        let (refused, problems) = ShootSpec.read(system, file: file, beats: nil)
        XCTAssertNil(refused)
        XCTAssertEqual(problems.map(\.where), ["background"])

        var cooperative = values([], adapter: "cooperative")
        cooperative["anchors"] = nil
        cooperative["background"] = true
        let (read, none) = ShootSpec.read(cooperative, file: file, beats: nil)
        XCTAssertEqual(none, [])
        XCTAssertEqual(read?.background, true)
    }

    func testKeysByNameAndCharacter() {
        XCTAssertEqual(SystemKeys.code(for: "Return")?.code, 36)
        XCTAssertEqual(SystemKeys.code(for: "escape")?.code, 53)
        XCTAssertEqual(SystemKeys.code(for: "s").map { [Int($0.code), $0.shift ? 1 : 0] }, [1, 0])
        XCTAssertEqual(SystemKeys.code(for: "S").map { [Int($0.code), $0.shift ? 1 : 0] }, [1, 1])
        XCTAssertEqual(SystemKeys.code(for: "?").map { [Int($0.code), $0.shift ? 1 : 0] }, [44, 1])
        XCTAssertNil(SystemKeys.code(for: "é"))
        XCTAssertNil(SystemKeys.code(for: "ab"))
        XCTAssertEqual(SystemKeys.flags(["cmd", "shift"]), [.maskCommand, .maskShift])
        XCTAssertNil(SystemKeys.flags(["cmd", "fn"]))
    }

    // MARK: The conductor's hold on the screen

    /// The fake subject, reached through the cooperative adapter, behind a hold on the screen that records what it was
    /// asked and may stop the shoot by hand or refuse to begin.
    final class Holding: Subject, HoldsTheScreen, @unchecked Sendable {
        let inner: Subject
        var calls: [String] = []
        var stopAfter: Double?
        var refuse = false
        /// Whether its hello leaves out `background`, as a subject that cannot be driven unattended does.
        var foreground = false

        init(_ inner: Subject) { self.inner = inner }

        func performBegins(stop: @escaping (String) -> Void) throws {
            calls.append("begins")
            if refuse { throw SystemSubjectError("the stop key could not be armed") }
            if let stopAfter {
                DispatchQueue.global().asyncAfter(deadline: .now() + stopAfter) { stop("stopped by the stop key (Escape)") }
            }
        }

        func performEnds() { calls.append("ends") }

        func hello() throws -> Hello {
            let hello = try inner.hello()
            guard foreground else { return hello }
            var raw = hello.raw
            raw["capabilities"] = hello.capabilities.filter { $0 != "background" }
            return try CoreAnswers.hello(raw)
        }
        func window() throws -> WindowState { try inner.window() }
        func setContentSize(width: Double, height: Double) throws -> [Double] {
            try inner.setContentSize(width: width, height: height)
        }
        func locate(_ anchor: String) throws -> Rect { try inner.locate(anchor) }
        func act(_ fields: [String: Any]) throws -> Any {
            calls.append("act")
            return try inner.act(fields)
        }
        func wait(_ condition: String, timeout: Double) throws -> Bool { try inner.wait(condition, timeout: timeout) }
        func call(_ verb: String, _ fields: [String: Any], timeout: Double) throws -> Any {
            if verb == "quit" { calls.append("quit") }
            return try inner.call(verb, fields, timeout: timeout)
        }
        func quit() throws {
            calls.append("quit")
            try inner.quit()
        }
    }

    private func conducted(_ holding: @escaping (Subject) -> Holding, acts: [[String: Any]], end: Double,
                           background: Bool = false) throws -> (Conductor, () -> Holding?) {
        var values: [String: Any] = [
            "subject": ["app": FakeSubject.bundleID, "env": ["LIVEN_FAKE_SOCKET": "{socket}"], "size": [640, 480]],
            "act": acts, "end": end, "pictures": false,
        ]
        if background { values["background"] = true }
        let (read, problems) = ShootSpec.read(values, file: file, beats: nil)
        XCTAssertEqual(problems, [])
        let spec = try XCTUnwrap(read)
        let made = Made()
        let conductor = Conductor(spec: spec) { sockets, _ in
            made.fake = try FakeSubject(path: sockets.subject, anchors: [:])
            let subject = holding(CooperativeSubject(client: try WireClient.connect(path: sockets.subject, timeout: 5)))
            made.holding = subject
            return (subject, nil)
        }
        return (conductor, { made.holding })
    }

    final class Made: @unchecked Sendable {
        var fake: FakeSubject?
        var holding: Holding?
    }

    func testTheScreenIsHeldForPerformAndLetGoAfter() throws {
        let (conductor, holding) = try conducted({ Holding($0) }, acts: [["at": 0.05, "kind": "key", "keys": "a"]],
                                                 end: 0.1)
        _ = try conductor.run()
        XCTAssertEqual(holding()?.calls, ["begins", "act", "ends", "quit"])
    }

    func testTheStopKeyEndsTheShootWithItsReason() throws {
        let (conductor, holding) = try conducted({
            let held = Holding($0)
            held.stopAfter = 0.05
            return held
        }, acts: [["at": 5, "kind": "key", "keys": "a"]], end: 6)
        XCTAssertThrowsError(try conductor.run()) { error in
            XCTAssertEqual(error as? ShootFailure,
                           ShootFailure(phase: "perform", reason: "stopped by the stop key (Escape)"))
        }
        XCTAssertEqual(holding()?.calls, ["begins", "ends", "quit"])
    }

    func testNoStopKeyNoPerform() throws {
        let (conductor, holding) = try conducted({
            let held = Holding($0)
            held.refuse = true
            return held
        }, acts: [["at": 0.05, "kind": "key", "keys": "a"]], end: 0.1)
        XCTAssertThrowsError(try conductor.run()) { error in
            XCTAssertEqual((error as? ShootFailure)?.phase, "perform")
        }
        XCTAssertEqual(holding()?.calls, ["begins", "quit"])
    }

    func testABackgroundShootNeedsASubjectThatDeclaresIt() throws {
        // The fake declares `background`, so a background shoot runs against it.
        let (conductor, _) = try conducted({ Holding($0) }, acts: [], end: 0.05, background: true)
        _ = try conductor.run()

        let (refused, _) = try conducted({
            let held = Holding($0)
            held.foreground = true
            return held
        }, acts: [], end: 0.05, background: true)
        XCTAssertThrowsError(try refused.run()) { error in
            XCTAssertEqual((error as? ShootFailure)?.phase, "launch")
            XCTAssertTrue("\(error)".contains("does not declare `background`"), "\(error)")
        }
    }

    /// A menu path names an item by its title, and by the words before its tab where an app writes its key
    /// equivalent into the title, as Sublime Text does.
    func testMenuTitleAnswersTheWordsBeforeATab() {
        XCTAssertTrue(SystemSubject.menuTitle("Upper Case", answers: "Upper Case"))
        XCTAssertTrue(SystemSubject.menuTitle("Upper Case\t⌘K, ⌘U", answers: "Upper Case"))
        XCTAssertFalse(SystemSubject.menuTitle("Upper Case\t⌘K, ⌘U", answers: "Upper"))
        XCTAssertFalse(SystemSubject.menuTitle("Upper Cases", answers: "Upper Case"))
        XCTAssertFalse(SystemSubject.menuTitle(nil, answers: "Upper Case"))
    }
}
