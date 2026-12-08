import XCTest
@testable import LivenShoot

/// Liven's agent as the command sees it: where it sits in a Liven.app, the one bundle id every build gives it, its
/// socket, the grants and hello it answers with, and what `liven grants` prints of them.
final class AgentTests: XCTestCase {
    private static let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    func testTheAgentSitsInTheAppTheCommandOrTheAppRunsFrom() {
        let app = URL(fileURLWithPath: "/Applications/Liven.app")
        let agent = app.appendingPathComponent("Contents/Helpers/LivenAgent.app")
        XCTAssertEqual(LivenAgent.bundled(beside: app.appendingPathComponent("Contents/Resources/liven")), agent)
        XCTAssertEqual(LivenAgent.bundled(beside: app.appendingPathComponent("Contents/MacOS/Liven")), agent)
        XCTAssertNil(LivenAgent.bundled(beside: URL(fileURLWithPath: "/usr/local/bin/liven")))
        XCTAssertNil(LivenAgent.bundled(beside: URL(fileURLWithPath: "/tmp/.build/debug/liven")))
    }

    func testTheAgentsPlistGivesTheOneBundleIDAndNoWindow() throws {
        let url = Self.package.appendingPathComponent("App/Agent-Info.plist")
        let plist = try XCTUnwrap(NSDictionary(contentsOf: url) as? [String: Any])
        XCTAssertEqual(plist["CFBundleIdentifier"] as? String, LivenAgent.bundleID)
        XCTAssertEqual(plist["CFBundleExecutable"] as? String, "LivenAgent")
        XCTAssertEqual(plist["LSUIElement"] as? Bool, true)
        XCTAssertEqual(LivenAgent.bundleID, "com.kocienda.liven.agent")
    }

    func testTheBundlingScriptPutsTheAgentWhereTheCommandLooks() throws {
        let script = try String(contentsOf: Self.package.appendingPathComponent("Scripts/bundle-agent.sh"), encoding: .utf8)
        XCTAssertTrue(script.contains("$APP/" + LivenAgent.place), "the script and LivenAgent.place disagree")
        XCTAssertTrue(script.contains("--options runtime"), "the agent is signed with the hardened runtime")
        XCTAssertTrue(script.contains("liven\" grants --install"), "every build installs and registers the agent")
    }

    func testTheAppAndTheCommandAreSignedWithTheHardenedRuntime() throws {
        let build = try String(contentsOf: Self.package.appendingPathComponent("build"), encoding: .utf8)
        let signs = build.components(separatedBy: "\n").filter { $0.hasPrefix("codesign ") }
        XCTAssertEqual(signs.count, 2, "build signs the bundled liven and the app")
        for line in signs { XCTAssertTrue(line.contains("--options runtime"), line) }
        let project = try String(contentsOf: Self.package.appendingPathComponent("Liven.xcodeproj/project.pbxproj"), encoding: .utf8)
        XCTAssertEqual(project.components(separatedBy: "ENABLE_HARDENED_RUNTIME = YES;").count - 1, 2, "both configurations")
        XCTAssertFalse(project.contains("ENABLE_HARDENED_RUNTIME = NO;"))
        XCTAssertTrue(project.contains("codesign --force --options runtime"), "Xcode's copy of liven is signed with it too")
        XCTAssertFalse(project.contains("CODE_SIGN_ENTITLEMENTS"), "no entitlements until a build proves one is needed")
    }

    func testTheInstalledAgentRunsOutsideAnyApp() {
        XCTAssertTrue(LivenAgent.installed.path.hasSuffix("/Library/Application Support/Liven/Agent/LivenAgent.app"))
        XCTAssertFalse(LivenAgent.installed.deletingLastPathComponent().path.contains(".app"),
                       "an agent nested in another app has its Screen Recording charged to that app")
    }

    func testAnInstalledAgentIsTheSameOnlyWhenItsBytesAre() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("agent-same-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        func make(_ name: String, executable: String) throws -> URL {
            let app = root.appendingPathComponent(name)
            try FileManager.default.createDirectory(at: app.appendingPathComponent("Contents/MacOS"), withIntermediateDirectories: true)
            try Data(executable.utf8).write(to: app.appendingPathComponent("Contents/MacOS/LivenAgent"))
            try Data("plist".utf8).write(to: app.appendingPathComponent("Contents/Info.plist"))
            return app
        }
        let bundled = try make("a.app", executable: "one")
        XCTAssertTrue(LivenAgent.same(bundled, try make("b.app", executable: "one")))
        XCTAssertFalse(LivenAgent.same(bundled, try make("c.app", executable: "two")))
        XCTAssertFalse(LivenAgent.same(bundled, root.appendingPathComponent("missing.app")))
    }

    func testTheSocketIsShortOwnerNamedAndUnderTmp() {
        XCTAssertEqual(LivenAgent.folder, "/tmp/liven-\(getuid())-agent")
        XCTAssertEqual(LivenAgent.socket, LivenAgent.folder + "/agent.sock")
        XCTAssertLessThanOrEqual(LivenAgent.socket.utf8.count, ShootSockets.longestPath)
    }

    func testGrantsReadBackWhatTheyWrite() {
        let grants = AgentGrants(screenRecording: true, accessibility: false)
        XCTAssertEqual(AgentGrants(grants.raw), grants)
        XCTAssertNil(grants.raw["accessibilityAnswers"])
        let proved = AgentGrants(screenRecording: true, accessibility: true, accessibilityAnswers: true)
        XCTAssertEqual(AgentGrants(proved.raw), proved)
        XCTAssertEqual(grants.missing, [.accessibility])
        XCTAssertNil(AgentGrants(["screenRecording": true]))
        XCTAssertEqual(AgentGrants.Grant(rawValue: "screen-recording"), .screenRecording)
        XCTAssertEqual(AgentGrants.Grant.accessibility.settings.absoluteString,
                       "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    func testHelloSaysWhetherTheAgentOwnsItsGrants() {
        let own = AgentHello(agent: LivenAgent.bundleID, path: "/A/LivenAgent.app", pid: 12, responsible: LivenAgent.bundleID)
        XCTAssertEqual(AgentHello(own.raw), own)
        XCTAssertTrue(own.ownsItsGrants)
        var borrowed = own
        borrowed.responsible = "dev.tugapp.app"
        XCTAssertFalse(borrowed.ownsItsGrants)
    }

    func testTheReportSaysEachGrantWhoHoldsItAndThatItIsAskedAgain() {
        let hello = AgentHello(agent: LivenAgent.bundleID, path: "/A/LivenAgent.app", pid: 12, responsible: LivenAgent.bundleID)
        let text = GrantsReport.text(AgentGrants(screenRecording: true, accessibility: false), hello: hello)
        let lines = text.components(separatedBy: "\n")
        XCTAssertEqual(lines[0], "Screen Recording  granted")
        XCTAssertEqual(lines[1], "Accessibility     not granted")
        XCTAssertTrue(text.contains("Held by Liven's agent, com.kocienda.liven.agent, at /A/LivenAgent.app."))
        XCTAssertTrue(text.contains("about once a month"))
        XCTAssertTrue(text.contains("liven grants --request"))
        XCTAssertFalse(text.contains("charges the agent's requests to"))
        XCTAssertTrue(text.contains("Accessibility drives an app that knows nothing of Liven"))
        XCTAssertTrue(text.contains("To grant Accessibility by hand, turn on LivenAgent in System Settings ▸ Privacy & "
            + "Security ▸ Accessibility, which `liven grants --open accessibility` opens."))
        XCTAssertFalse(text.contains("To grant Screen Recording"))

        var borrowed = hello
        borrowed.responsible = "dev.tugapp.app"
        let all = GrantsReport.text(AgentGrants(screenRecording: true, accessibility: true), hello: borrowed)
        XCTAssertTrue(all.contains("macOS charges the agent's requests to dev.tugapp.app"))
        XCTAssertFalse(all.contains("liven grants --request"))
        XCTAssertFalse(all.contains("refused the agent's read"))
    }

    func testTheReportSaysWhenAGrantedAccessibilityIsNotHonored() {
        let hello = AgentHello(agent: LivenAgent.bundleID, path: "/A/LivenAgent.app", pid: 12, responsible: LivenAgent.bundleID)
        let refused = GrantsReport.text(AgentGrants(screenRecording: true, accessibility: true, accessibilityAnswers: false),
                                        hello: hello)
        XCTAssertTrue(refused.contains("macOS reports Accessibility as granted but refused the agent's read of another app"))
        let honored = GrantsReport.text(AgentGrants(screenRecording: true, accessibility: true, accessibilityAnswers: true),
                                        hello: hello)
        XCTAssertFalse(honored.contains("refused the agent's read"))
    }
}
