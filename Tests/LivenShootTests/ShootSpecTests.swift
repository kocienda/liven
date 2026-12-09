import Foundation
import LivenShoot
import XCTest

final class ShootSpecTests: XCTestCase {
    private var folder: URL!
    private let beats: [String: Double] = ["snap": 1.25, "land": 6, "out": 7]

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("shoot-spec-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stage = folder.appendingPathComponent("stage")
        try "#!/bin/sh\nexit 0\n".write(to: stage, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: stage.path)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private var file: URL { folder.appendingPathComponent("overture.shoot.toml") }

    /// Spec S02's example, as the TOML reader gives it.
    private func example() -> [String: Any] {
        [
            "movie": "overture.liven",
            "from": 0,
            "end": "out",
            "subject": [
                "app": "dev.tugapp.app.apptest",
                "args": [String](),
                "env": ["TUGAPP_TEST_SOCKET": "{socket}", "TUG_INSTANCE_ID": "apptest-shoot-{id}"],
                "size": [1280, 800],
                "launch_timeout": 60,
                "settle_timeout": 30,
            ] as [String: Any],
            "setup": ["command": ["./stage"], "timeout": 300] as [String: Any],
            "anchors": ["strip": "css:.strip", "bars.0": "card:main css:.bar"],
            "act": [
                ["at": "snap+0.25", "kind": "key", "key": "k", "modifiers": ["cmd"], "mark": "palette"],
                ["at": 4.5, "verb": "tug.driveSession", "card": "main"],
                ["at": "land", "mark": "land"],
            ] as [[String: Any]],
        ]
    }

    func testReadsAFullFile() throws {
        let (read, problems) = ShootSpec.read(example(), file: file, beats: beats)
        XCTAssertEqual(problems, [])
        let spec = try XCTUnwrap(read)
        XCTAssertEqual(spec.movie?.lastPathComponent, "overture.liven")
        XCTAssertEqual(spec.from, 0)
        XCTAssertEqual(spec.subject.launch.kind, .app("dev.tugapp.app.apptest"))
        XCTAssertEqual(spec.subject.size, [1280, 800])
        XCTAssertEqual(spec.setup?.command, [folder.appendingPathComponent("stage").standardizedFileURL.path])
        XCTAssertEqual(spec.setup?.timeout, 300)
        XCTAssertEqual(spec.anchors.map(\.name), ["bars.0", "strip"])

        XCTAssertEqual(spec.acts.map(\.at), [1.5, 4.5, 6])
        XCTAssertEqual(spec.acts[0].time, "snap+0.25")
        XCTAssertEqual(spec.acts[0].verb, "act")
        XCTAssertEqual(spec.acts[0].fields["key"] as? String, "k")
        XCTAssertNil(spec.acts[0].fields["at"])
        XCTAssertEqual(spec.acts[0].mark, "palette")
        XCTAssertEqual(spec.acts[1].verb, "tug.driveSession")
        XCTAssertEqual(spec.acts[1].fields as? [String: String], ["card": "main"])
        XCTAssertNil(spec.acts[2].verb)
        XCTAssertEqual(spec.acts[2].mark, "land")
        XCTAssertEqual(spec.end, 7)
        XCTAssertEqual(spec.appVerbs, ["tug.driveSession"])
    }

    func testFromShiftsEveryTime() throws {
        var values = example()
        values["from"] = "snap"
        let (read, problems) = ShootSpec.read(values, file: file, beats: beats)
        XCTAssertEqual(problems, [])
        let spec = try XCTUnwrap(read)
        XCTAssertEqual(spec.from, 1.25)
        XCTAssertEqual(spec.acts.map(\.at), [0.25, 3.25, 4.75])
        XCTAssertEqual(spec.end, 5.75)

        var acts = values["act"] as! [[String: Any]]
        acts.append(["at": 1.0, "kind": "click", "x": 5, "y": 5])
        values["act"] = acts
        let (refused, refusals) = ShootSpec.read(values, file: file, beats: beats)
        XCTAssertNil(refused)
        XCTAssertEqual(refusals.map(\.where), ["act[3].at"])
    }

    func testAnEndBeforeTheLastActIsRefused() {
        var values = example()
        values["end"] = 5
        let (read, problems) = ShootSpec.read(values, file: file, beats: beats)
        XCTAssertNil(read)
        XCTAssertEqual(problems.map(\.where), ["end"])
    }

    func testCoreActFieldsAreChecked() {
        var values = example()
        values["act"] = [
            ["at": 1, "kind": "key", "keys": "cmd+k"],
            ["at": 2, "kind": "click", "x": "left"],
            ["at": 3, "kind": "drag", "from": ["x": 1, "y": 2], "to": [3, 4]],
        ] as [[String: Any]]
        let (read, problems) = ShootSpec.read(values, file: file, beats: beats)
        XCTAssertNil(read)
        let places = Set(problems.map(\.where))
        XCTAssertTrue(places.isSuperset(of: ["act[0].key", "act[1].x", "act[1].y", "act[2].to"]), "\(problems)")
    }

    func testAHelloProtocolMustBeAWholeNumber() {
        let base: [String: Any] = ["name": "Fake", "bundleId": "dev.liven.fake", "version": "1",
                                   "capabilities": [String](), "verbs": [String]()]
        XCTAssertNoThrow(try CoreAnswers.hello(base.merging(["protocol": 1]) { $1 }))
        XCTAssertThrowsError(try CoreAnswers.hello(base.merging(["protocol": 1.5]) { $1 }))
        XCTAssertThrowsError(try CoreAnswers.hello(base.merging(["protocol": "1"]) { $1 }))
    }

    func testCollectsEveryProblem() {
        var values = example()
        values["camera"] = "wide"
        var subject = values["subject"] as! [String: Any]
        subject["size"] = [0, 10]
        subject["command"] = ["./stage"]
        subject["env"] = ["TUG_INSTANCE_ID": "apptest-shoot-{id}"]
        values["subject"] = subject
        values["act"] = [
            ["at": 1, "kind": "wiggle"],
            ["at": "nope", "kind": "key", "key": "a"],
            ["at": 2, "mark": "here"],
            ["at": 3, "mark": "here"],
        ] as [[String: Any]]
        let (read, problems) = ShootSpec.read(values, file: file, beats: beats)
        XCTAssertNil(read)
        XCTAssertEqual(Set(problems.map(\.where)),
                       ["camera", "subject", "subject.env", "subject.size", "act[0].kind", "act[1].at", "act[3].mark"])
        XCTAssertEqual(problems.count, 7, "\(problems)")
    }

    func testBeatWithoutMovie() {
        var values = example()
        values["movie"] = nil
        values["end"] = nil
        let (read, problems) = ShootSpec.read(values, file: file, beats: nil)
        XCTAssertNil(read)
        XCTAssertEqual(problems.map(\.where), ["act[0].at", "act[2].at"])
        XCTAssertTrue(problems.allSatisfy { $0.what.contains("names no movie") }, "\(problems)")
    }

    func testTimes() {
        XCTAssertEqual(ShootTime.parse(2), .seconds(2))
        XCTAssertEqual(ShootTime.parse(2.5), .seconds(2.5))
        XCTAssertEqual(ShootTime.parse("snap"), .beat(name: "snap", offset: 0))
        XCTAssertEqual(ShootTime.parse("snap+0.3"), .beat(name: "snap", offset: 0.3))
        XCTAssertEqual(ShootTime.parse("snap-0.25"), .beat(name: "snap", offset: -0.25))
        XCTAssertEqual(ShootTime.parse("bar-2", beats: ["bar-2": 3]), .beat(name: "bar-2", offset: 0))
        XCTAssertEqual(ShootTime.parse("bar-2"), .beat(name: "bar", offset: -2))
        XCTAssertNil(ShootTime.parse(true))
        XCTAssertEqual(ShootTime.parse("snap+0.3")?.resolve(beats: beats) ?? 0, 1.55, accuracy: 1e-9)
        XCTAssertNil(ShootTime.parse("gone")?.resolve(beats: beats))
    }
}
