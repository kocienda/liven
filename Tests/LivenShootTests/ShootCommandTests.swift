import XCTest

/// `liven shoot check`: the built command run on a shoot file and its movie, read for its exit, its stdout and its
/// stderr.
final class ShootCommandTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-shoot-command-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")
        for name in ["overture.liven", "overture.shoot.toml"] {
            try FileManager.default.copyItem(at: fixtures.appendingPathComponent(name), to: scratch.appendingPathComponent(name))
        }
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    /// The built `liven`, beside the test bundle.
    var liven: URL {
        Bundle(for: ShootCommandTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven")
    }

    struct Run { var status: Int32; var out: String; var err: String }

    func run(_ arguments: [String]) throws -> Run {
        let process = Process()
        process.executableURL = liven
        process.environment = ProcessInfo.processInfo.environment.merging(["LIVEN_DISK_CACHE": "off"]) { $1 }
        process.arguments = arguments
        process.currentDirectoryURL = scratch
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        try process.run()
        let outData = out.fileHandleForReading.readDataToEndOfFile()
        let errData = err.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return Run(status: process.terminationStatus, out: String(decoding: outData, as: UTF8.self),
                   err: String(decoding: errData, as: UTF8.self))
    }

    func testCheckPassesTheFixture() throws {
        let result = try run(["shoot", "check", scratch.appendingPathComponent("overture.shoot.toml").path])
        XCTAssertEqual(result.status, 0, result.err)
        let line = try XCTUnwrap(result.out.split(separator: "\n").last)
        let summary = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])
        XCTAssertEqual(summary["acts"] as? Int, 2)
        XCTAssertEqual(summary["marks"] as? Int, 2)
        XCTAssertEqual(summary["anchors"] as? Int, 2)
        XCTAssertEqual(summary["length"] as? Double, 7)
        XCTAssertEqual(summary["setup"] as? Bool, false)
        // `snap+0.25` lands at 1.5 and `land` at 6: the beats came from the movie.
        XCTAssertTrue(result.err.contains("1.500  act key mark palette"), result.err)
        XCTAssertTrue(result.err.contains("4.500  fake.echo"), result.err)
        XCTAssertTrue(result.err.contains("6.000  mark land"), result.err)
    }

    func testCheckNamesEachProblem() throws {
        let file = scratch.appendingPathComponent("overture.shoot.toml")
        var text = try String(contentsOf: file, encoding: .utf8)
        text = text.replacingOccurrences(of: "at = \"snap+0.25\"", with: "at = \"snip+0.25\"")
        text = text.replacingOccurrences(of: "end = \"out\"", with: "end = \"out\"\nspeed = 2")
        try Data(text.utf8).write(to: file)
        let result = try run(["shoot", "check", file.path])
        XCTAssertEqual(result.status, 1)
        XCTAssertTrue(result.err.contains("act[0].at: names the beat \"snip\""), result.err)
        XCTAssertTrue(result.err.contains("speed: is not a key"), result.err)
        XCTAssertEqual(result.out, "")
    }

    func testCheckRefusesAWrongName() throws {
        let wrong = scratch.appendingPathComponent("x.toml")
        try FileManager.default.copyItem(at: scratch.appendingPathComponent("overture.shoot.toml"), to: wrong)
        let named = try run(["shoot", "check", wrong.path])
        XCTAssertEqual(named.status, 1)
        XCTAssertTrue(named.err.contains("a shoot file's name ends `.shoot.toml`"), named.err)
        let bare = try run(["shoot"])
        XCTAssertEqual(bare.status, 2)
        XCTAssertTrue(bare.err.contains("liven shoot check"), bare.err)
    }
}
