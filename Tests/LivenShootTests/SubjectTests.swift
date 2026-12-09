import Foundation
import LivenShoot
import LivenShootFakes
import XCTest

final class SubjectTests: XCTestCase {
    private var sockets: ShootSockets!

    override func setUpWithError() throws {
        sockets = try ShootSockets.make(id: UUID().uuidString.lowercased())
    }

    override func tearDown() {
        sockets.remove()
    }

    /// The built `liven-shoot-fakes`, beside the test bundle.
    static var fakes: URL {
        Bundle(for: SubjectTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven-shoot-fakes")
    }

    func testCooperativeAdapterOverFake() throws {
        let fake = try FakeSubject(path: sockets.subject, anchors: ["css:.strip": [12, 40, 300, 24]])
        defer { fake.stop() }
        let subject = CooperativeSubject(client: try WireClient.connect(path: sockets.subject, timeout: 2))

        let hello = try subject.hello()
        XCTAssertEqual(hello.protocol, 1)
        XCTAssertEqual(hello.bundleID, FakeSubject.bundleID)
        XCTAssertEqual(hello.capabilities, ["background", "clip"])
        XCTAssertEqual(hello.verbs, FakeSubject.coreVerbs + ["fake.echo"])

        XCTAssertEqual(try subject.setContentSize(width: 1280, height: 800), [1280, 800])
        let window = try subject.window()
        XCTAssertEqual(window.content, [1280, 800])
        XCTAssertEqual(window.frame, [0, 0, 1280, 828])
        XCTAssertEqual(window.scale, 2)
        XCTAssertEqual(window.windows, [1])

        XCTAssertEqual(try subject.locate("css:.strip"), Rect(x: 12, y: 40, w: 300, h: 24))
        let acted = try XCTUnwrap(subject.act(["kind": "key", "key": "k", "modifiers": ["cmd"]]) as? [String: Any])
        XCTAssertNotNil(acted["uptimeMs"] as? Double)
        XCTAssertTrue(try subject.wait("settled", timeout: 1))
        let echoed = try XCTUnwrap(subject.call("fake.echo", ["card": "main"], timeout: 2) as? [String: Any])
        XCTAssertEqual(echoed["card"] as? String, "main")

        try subject.quit()
        fake.waitUntilQuit()
        XCTAssertEqual(fake.log.map(\.method), ["hello", "window.setContentSize", "window.get", "locate", "act", "wait",
                                                "fake.echo", "quit"])
        XCTAssertEqual(fake.log[4].fields["key"] as? String, "k")
        XCTAssertEqual(fake.log[5].fields["timeoutMs"] as? Int, 1000, "a wait's deadline goes in milliseconds")
    }

    func testDecoderNamesTheMissingField() {
        let answer: [String: Any] = ["contentSize": ["width": 800, "height": 600],
                                     "frame": ["x": 0, "y": 0, "width": 800, "height": 628], "windowNumbers": [1]]
        XCTAssertThrowsError(try CoreAnswers.window(answer)) { error in
            let text = "\(error)"
            XCTAssertTrue(text.contains("window.get") && text.contains("scale"), text)
        }
        XCTAssertThrowsError(try CoreAnswers.locate(["x": 1, "y": 2, "width": 3])) { error in
            XCTAssertTrue("\(error)".contains("locate") && "\(error)".contains("height"), "\(error)")
        }
        XCTAssertThrowsError(try CoreAnswers.hello(["protocol": 1, "name": "Fake", "bundle_id": "x", "version": "1",
                                                    "capabilities": [String](), "verbs": [String]()])) { error in
            XCTAssertTrue("\(error)".contains("bundleId"), "\(error)")
        }
        XCTAssertThrowsError(try CoreAnswers.wait(["held": 1])) { error in
            XCTAssertTrue("\(error)".contains("held"), "\(error)")
        }
        XCTAssertThrowsError(try CoreAnswers.window(["contentSize": ["width": true, "height": 600],
                                                     "frame": ["x": 0, "y": 0, "width": 1, "height": 1], "scale": 2,
                                                     "windowNumbers": [1]]))
    }

    func testLaunchesTheFakeAsACommand() throws {
        let launch = SubjectLaunch(kind: .command([Self.fakes.path, "subject"]),
                                   env: ["LIVEN_FAKE_SOCKET": "{socket}", "LIVEN_SHOOT_ID": "{id}"],
                                   baseFolder: URL(fileURLWithPath: NSTemporaryDirectory()))
        XCTAssertTrue(launch.namesSocket)
        XCTAssertEqual(launch.environment(socket: "/s", id: "i"), ["LIVEN_FAKE_SOCKET": "/s", "LIVEN_SHOOT_ID": "i"])
        let launched = try launch.launch(socket: sockets.subject, id: "a1b2c3d4", spawner: LocalSpawner())
        let subject = CooperativeSubject(client: try WireClient.connect(path: sockets.subject, timeout: 10))
        XCTAssertEqual(try subject.hello().name, FakeSubject.name)
        try subject.quit()
        launched.stop(within: 10)
        XCTAssertFalse(launched.isRunning)
    }

    func testRefusesACommandThatIsNotAProgram() {
        let launch = SubjectLaunch(kind: .command(["no-such-program"]), env: ["S": "{socket}"],
                                   baseFolder: URL(fileURLWithPath: NSTemporaryDirectory()))
        XCTAssertThrowsError(try launch.launch(socket: sockets.subject, id: "x", spawner: LocalSpawner())) { error in
            XCTAssertTrue("\(error)".contains("no-such-program"), "\(error)")
        }
    }
}
