import LivenShoot
import LivenShootFakes
import XCTest

/// A setup program staging the subject through Liven's shoot socket: the built `liven-shoot-fakes setup` run as the
/// program, against an in-process fake subject.
final class SetupTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-setup-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    /// The built `liven-shoot-fakes`, beside the test bundle.
    var fakes: URL {
        Bundle(for: SetupTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven-shoot-fakes")
    }

    final class Holder: @unchecked Sendable { var fake: FakeSubject? }

    /// Runs a shoot whose setup program plays `script`, with `anchors` in the shoot file.
    func shoot(script: [[String: Any]], anchors: [String: String] = ["strip": "css:.strip"]) throws -> (Result<ShootRecord, Error>, [String]) {
        let lines = try script.map { String(decoding: try JSONSerialization.data(withJSONObject: $0, options: [.sortedKeys]), as: UTF8.self) }
        try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: scratch.appendingPathComponent("s.jsonl"))
        let values: [String: Any] = [
            "subject": ["app": FakeSubject.bundleID, "env": ["LIVEN_FAKE_SOCKET": "{socket}"], "size": [640, 480]],
            "setup": ["command": [fakes.path, "setup", "--script", "s.jsonl"], "timeout": 60],
            "anchors": anchors,
            "act": [["at": 0.05, "kind": "key", "keys": "a"]],
        ]
        let (read, problems) = ShootSpec.read(values, file: scratch.appendingPathComponent("t.shoot.toml"), beats: nil)
        XCTAssertEqual(problems, [])
        let holder = Holder()
        let conductor = Conductor(spec: try XCTUnwrap(read)) { sockets, _ in
            let fake = try FakeSubject(path: sockets.subject, anchors: ["css:.strip": [12, 40, 300, 24]])
            holder.fake = fake
            return (CooperativeSubject(client: try WireClient.connect(path: sockets.subject, timeout: 5)), nil)
        }
        let result = Result { try conductor.run() }
        return (result, try XCTUnwrap(holder.fake).log.map(\.method))
    }

    func testProgramStagesThroughLiven() throws {
        let (result, log) = try shoot(script: [
            ["method": "window.get"],
            ["method": "fake.echo", "word": "hi"],
            ["method": "anchor", "name": "rail", "rect": [0, 28, 48, 800]],
            ["method": "note", "name": "view", "value": ["x": 1]],
            ["method": "quit", "expect_error": true],
        ])
        let record = try result.get()
        XCTAssertEqual(record.anchors["rail"]?.by, "setup")
        XCTAssertEqual(record.anchors["rail"]?.rect.array, [0, 28, 48, 800])
        XCTAssertEqual(record.anchors["strip"]?.by, "locate")
        XCTAssertEqual((record.notes["view"] as? [String: Any])?["x"] as? Int, 1)
        let sized = try XCTUnwrap(log.firstIndex(of: "window.setContentSize"))
        let waited = try XCTUnwrap(log.firstIndex(of: "wait"))
        XCTAssertEqual(Array(log[(sized + 1)..<waited]), ["window.get", "fake.echo"])
        XCTAssertEqual(log.filter { $0 == "quit" }.count, 1)
        XCTAssertEqual(log.last, "quit")
    }

    func testFailingProgramFailsStage() throws {
        let (result, log) = try shoot(script: [["method": "locate", "anchor": "css:.nowhere"]])
        XCTAssertThrowsError(try result.get()) { error in
            XCTAssertEqual(error as? ShootFailure, ShootFailure(phase: "stage", reason: "the setup program exited 1"))
        }
        XCTAssertFalse(log.contains("wait"))
        XCTAssertEqual(log.last, "quit")
    }

    func testAnchorInBothIsRefused() throws {
        let (result, _) = try shoot(script: [["method": "anchor", "name": "strip", "rect": [0, 0, 10, 10]]])
        XCTAssertThrowsError(try result.get()) { error in
            let failure = error as? ShootFailure
            XCTAssertEqual(failure?.phase, "measure")
            XCTAssertTrue(failure?.reason.contains("strip") ?? false, "\(error)")
        }
    }
}
