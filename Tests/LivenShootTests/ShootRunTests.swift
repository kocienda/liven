import XCTest

/// `liven shoot run` end to end: the built command conducting a shoot against the fake subject launched as a process of
/// the built `liven-shoot-fakes`, with a setup program of its own, and the bundle it leaves or does not.
final class ShootRunTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-shoot-run-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")
        try FileManager.default.copyItem(at: fixtures.appendingPathComponent("overture.liven"), to: scratch.appendingPathComponent("overture.liven"))
        let anchors: [String: Any] = ["css:.strip": [12, 40, 300, 24], "css:.bar": [20, 100, 40, 200]]
        try JSONSerialization.data(withJSONObject: anchors).write(to: scratch.appendingPathComponent("anchors.json"))
        let script = [
            #"{"method": "window.get"}"#,
            #"{"method": "anchor", "name": "rail", "rect": [0, 28, 48, 800]}"#,
            #"{"method": "note", "name": "view", "value": {"x": 1}}"#,
        ]
        try Data((script.joined(separator: "\n") + "\n").utf8).write(to: scratch.appendingPathComponent("setup.jsonl"))
        try writeShoot { $0 }
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    var built: URL { Bundle(for: ShootRunTests.self).bundleURL.deletingLastPathComponent() }
    var shootFile: URL { scratch.appendingPathComponent("fake.shoot.toml") }
    var bundle: URL { scratch.appendingPathComponent("fake-shoot") }
    var partial: URL { scratch.appendingPathComponent("fake-shoot.partial") }

    /// Writes the fixture's copy with its two placeholders filled, and `change` made to its text.
    func writeShoot(_ change: (String) -> String) throws {
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/fake.shoot.toml")
        let text = try String(contentsOf: fixture, encoding: .utf8)
            .replacingOccurrences(of: "@FAKES@", with: built.appendingPathComponent("liven-shoot-fakes").path)
            .replacingOccurrences(of: "@DIR@", with: scratch.path)
        try change(text).write(to: shootFile, atomically: true, encoding: .utf8)
    }

    func process(_ arguments: [String]) -> (Process, Pipe, Pipe) {
        let process = Process()
        process.executableURL = built.appendingPathComponent("liven")
        process.environment = ProcessInfo.processInfo.environment.merging(["LIVEN_DISK_CACHE": "off"]) { $1 }
        process.arguments = arguments
        process.currentDirectoryURL = scratch
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        return (process, out, err)
    }

    func finish(_ process: Process, _ out: Pipe, _ err: Pipe) -> (status: Int32, out: String, err: String) {
        let outData = out.fileHandleForReading.readDataToEndOfFile()
        let errData = err.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: outData, as: UTF8.self), String(decoding: errData, as: UTF8.self))
    }

    func run(_ arguments: [String]) throws -> (status: Int32, out: String, err: String) {
        let (p, out, err) = process(arguments)
        try p.run()
        return finish(p, out, err)
    }

    /// The fake subject's requests in order, by method.
    func logged() throws -> [String] {
        let text = try String(contentsOf: scratch.appendingPathComponent("subject.log"), encoding: .utf8)
        return try text.split(separator: "\n").map { line in
            let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])
            return try XCTUnwrap(object["method"] as? String)
        }
    }

    /// Tug's launch contract as a shoot file reads clean; `shoot check` launches nothing, so no Tug is needed.
    func testTugShootFileChecks() throws {
        let tug = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/tug.shoot.toml")
        let result = try run(["shoot", "check", tug.path])
        XCTAssertEqual(result.status, 0, result.err)
        XCTAssertTrue(result.out.contains(#""acts":1"#) && result.out.contains(#""anchors":1"#), result.out)
    }

    func testRunWritesTheBundle() throws {
        let result = try run(["shoot", "run", shootFile.path])
        XCTAssertEqual(result.status, 0, result.err)
        let line = try XCTUnwrap(result.out.split(separator: "\n").last)
        let summary = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])
        XCTAssertEqual(summary["bundle"] as? String, bundle.path)
        XCTAssertEqual(summary["anchors"] as? Int, 3)
        XCTAssertEqual(summary["acts"] as? Int, 2)
        XCTAssertEqual(summary["marks"] as? Int, 2)
        XCTAssertEqual(summary["notes"] as? Int, 1)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(summary["late"] as? Double), 0)

        let data = try Data(contentsOf: bundle.appendingPathComponent("shoot.json"))
        let record = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let anchors = try XCTUnwrap(record["anchors"] as? [String: [String: Any]])
        XCTAssertEqual(anchors["rail"]?["by"] as? String, "setup")
        XCTAssertEqual(anchors["strip"]?["rect"] as? [Double], [12, 40, 300, 24])
        XCTAssertEqual(anchors["bars.0"]?["rect"] as? [Double], [20, 100, 40, 200])
        XCTAssertEqual((record["notes"] as? [String: Any])?["view"] as? [String: Int], ["x": 1])
        let marks = try XCTUnwrap(record["marks"] as? [String: Double])
        XCTAssertEqual(Set(marks.keys), ["palette", "land"])
        let acts = try XCTUnwrap(record["acts"] as? [[String: Any]])
        XCTAssertEqual(acts.map { $0["verb"] as? String }, ["act", "fake.echo"])
        for act in acts {
            XCTAssertGreaterThanOrEqual(try XCTUnwrap(act["sent"] as? Double), try XCTUnwrap(act["at"] as? Double))
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: partial.path))

        let log = try logged()
        let sized = try XCTUnwrap(log.firstIndex(of: "window.setContentSize"))
        let waited = try XCTUnwrap(log.firstIndex(of: "wait"))
        XCTAssertEqual(Array(log[(sized + 1)..<waited]), ["window.get"], "the setup program's requests come between")
        let after = Array(log[(waited + 1)...])
        XCTAssertEqual(after, ["locate", "locate", "window.get", "act", "fake.echo", "quit"])
    }

    func testFailedRunLeavesNoBundle() throws {
        try writeShoot { $0.replacingOccurrences(of: #""bars.0" = "css:.bar""#, with: #""bars.0" = "css:.nowhere""#) }
        let result = try run(["shoot", "run", shootFile.path])
        XCTAssertEqual(result.status, 1, result.err)
        XCTAssertTrue(result.err.contains("liven: shoot: measure:"), result.err)
        XCTAssertTrue(result.err.contains("bars.0"), result.err)
        XCTAssertFalse(FileManager.default.fileExists(atPath: bundle.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: partial.path))
        XCTAssertEqual(try logged().last, "quit")
    }

    func testInterruptQuitsTheSubject() throws {
        try writeShoot { text in
            text.replacingOccurrences(of: #"end = "land""#, with: "end = 62") + "\n[[act]]\nat = 60\nkind = \"key\"\nkey = \"a\"\n"
        }
        let (p, out, err) = process(["shoot", "run", shootFile.path])
        try p.run()
        let log = scratch.appendingPathComponent("subject.log").path
        let measuring = expectation(for: NSPredicate { _, _ in
            (try? String(contentsOfFile: log, encoding: .utf8))?.contains(#""method":"locate""#) ?? false
        }, evaluatedWith: nil)
        wait(for: [measuring], timeout: 60)
        p.interrupt()
        let result = finish(p, out, err)
        XCTAssertEqual(result.status, 130, result.err)
        XCTAssertTrue(result.err.contains("interrupted"), result.err)
        XCTAssertEqual(try logged().last, "quit")
        XCTAssertFalse(try logged().contains("act"), "the act at 60 s was never sent")
        XCTAssertFalse(FileManager.default.fileExists(atPath: bundle.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: partial.path))
    }

    func testRunThenBind() throws {
        let shot = try run(["shoot", "run", shootFile.path])
        XCTAssertEqual(shot.status, 0, shot.err)
        let png = scratch.appendingPathComponent("still.png").path
        let movie = scratch.appendingPathComponent("overture.liven").path
        let bound = try run(["still", movie, "--at", "2", "--out", png, "--bind", bundle.path, "--shoot-view", "0,0,1280,828"])
        XCTAssertEqual(bound.status, 0, bound.err)
        XCTAssertTrue(FileManager.default.fileExists(atPath: png))
    }
}
