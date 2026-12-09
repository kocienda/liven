import LivenShoot
import LivenShootFakes
import XCTest

/// The conductor's four phases against an in-process fake subject: their order, the record they leave, and that the
/// subject is always quit and the sockets always removed.
final class ConductorTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-conductor-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    static let anchors: [String: [Double]] = ["css:.strip": [12, 40, 300, 24], "css:.bar": [20, 80, 40, 10]]

    func spec(acts: [[String: Any]], anchors: [String: String] = ["strip": "css:.strip", "bars.0": "css:.bar"],
              end: Double? = nil) throws -> ShootSpec {
        var values: [String: Any] = [
            "subject": ["app": FakeSubject.bundleID, "env": ["LIVEN_FAKE_SOCKET": "{socket}"], "size": [640, 480]],
            "anchors": anchors,
            "act": acts,
        ]
        if let end { values["end"] = end }
        let (spec, problems) = ShootSpec.read(values, file: scratch.appendingPathComponent("t.shoot.toml"), beats: nil)
        XCTAssertEqual(problems, [])
        return try XCTUnwrap(spec)
    }

    /// A fake made on the conductor's subject socket, reached through the cooperative adapter.
    final class Holder: @unchecked Sendable {
        var fake: FakeSubject?
        var onRequest: ((String) -> Void)?
    }

    func conductor(_ spec: ShootSpec, _ holder: Holder) -> Conductor {
        Conductor(spec: spec) { sockets, _ in
            let fake = try FakeSubject(path: sockets.subject, anchors: Self.anchors)
            fake.onRequest = holder.onRequest
            holder.fake = fake
            return (CooperativeSubject(client: try WireClient.connect(path: sockets.subject, timeout: 5)), nil)
        }
    }

    let acts: [[String: Any]] = [
        ["at": 0.05, "kind": "key", "key": "k", "modifiers": ["cmd"], "mark": "palette"],
        ["at": 0.1, "verb": "fake.echo", "word": "hi"],
        ["at": 0.15, "mark": "land"],
    ]

    func testPhasesInOrder() throws {
        let holder = Holder()
        _ = try conductor(try spec(acts: acts), holder).run()
        let log = try XCTUnwrap(holder.fake).log
        XCTAssertEqual(log.map(\.method), ["hello", "window.setContentSize", "wait", "locate", "locate", "window.get",
                                           "act", "fake.echo", "quit"])
        XCTAssertEqual(log[1].fields["width"] as? Double, 640)
        XCTAssertEqual(log[1].fields["height"] as? Double, 480)
        XCTAssertEqual(log[2].fields["condition"] as? String, "settled")
        XCTAssertEqual(log[3].fields["anchor"] as? String, "css:.bar")     // bars.0 before strip
        XCTAssertEqual(log[4].fields["anchor"] as? String, "css:.strip")
    }

    func testRecordHoldsWhatHappened() throws {
        let holder = Holder()
        let record = try conductor(try spec(acts: acts, end: 0.3), holder).run()
        XCTAssertEqual(record.window.content, [640, 480])
        XCTAssertEqual(record.anchors.count, 2)
        for anchor in record.anchors.values { XCTAssertEqual(anchor.by, "locate") }
        XCTAssertEqual(record.anchors["strip"]?.rect.array, [12, 40, 300, 24])
        XCTAssertEqual(record.acts.map(\.verb), ["act", "fake.echo"])
        for act in record.acts {
            XCTAssertGreaterThanOrEqual(act.sent, act.at)
            XCTAssertGreaterThanOrEqual(act.answered, act.sent)
        }
        XCTAssertEqual(record.acts.map(\.at), record.acts.map(\.at).sorted())
        XCTAssertEqual(record.marks["land"], 0.15)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(record.marks["palette"]), 0.05)
        XCTAssertGreaterThanOrEqual(record.length, 0.3)
        XCTAssertNotNil(record.acts[0].value as? [String: Any])
    }

    func testUnknownAppVerbStopsBeforeStaging() throws {
        let holder = Holder()
        let run = conductor(try spec(acts: [["at": 0.1, "verb": "fake.nope"]]), holder)
        XCTAssertThrowsError(try run.run()) { error in
            let failure = error as? ShootFailure
            XCTAssertEqual(failure?.phase, "launch")
            XCTAssertTrue(failure?.reason.contains("fake.nope") ?? false, "\(error)")
        }
        let log = try XCTUnwrap(holder.fake).log.map(\.method)
        XCTAssertFalse(log.contains("window.setContentSize"))
        XCTAssertEqual(log.last, "quit")
    }

    func testFailedLocateStillQuits() throws {
        let holder = Holder()
        let run = conductor(try spec(acts: acts, anchors: ["strip": "css:.strip", "lost": "css:.nowhere"]), holder)
        XCTAssertThrowsError(try run.run()) { error in
            let failure = error as? ShootFailure
            XCTAssertEqual(failure?.phase, "measure")
            XCTAssertTrue(failure?.reason.contains("lost") ?? false, "\(error)")
        }
        XCTAssertEqual(try XCTUnwrap(holder.fake).log.last?.method, "quit")
        let folder = try XCTUnwrap(run.sockets).folder
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder))
    }

    func testCancelStillQuits() throws {
        let holder = Holder()
        let located = expectation(description: "the fake was asked to locate")
        located.assertForOverFulfill = false
        holder.onRequest = { if $0 == "locate" { located.fulfill() } }
        let run = conductor(try spec(acts: [["at": 60, "kind": "key", "key": "a"]], anchors: ["strip": "css:.strip"]),
                            holder)
        let finished = expectation(description: "the run returned")
        let outcome = Outcome()
        DispatchQueue.global().async {
            do { _ = try run.run() } catch { outcome.error = error }
            finished.fulfill()
        }
        wait(for: [located], timeout: 30)
        run.cancel()
        wait(for: [finished], timeout: 30)
        // A cancel is honoured before the next call to the subject, so it ends the phase it lands in: here measure,
        // or perform where measure finished first.
        let failure = try XCTUnwrap(outcome.error as? ShootFailure)
        XCTAssertEqual(failure.reason, "interrupted")
        XCTAssertTrue(["measure", "perform"].contains(failure.phase), failure.phase)
        XCTAssertEqual(try XCTUnwrap(holder.fake).log.last?.method, "quit")
        XCTAssertFalse(FileManager.default.fileExists(atPath: try XCTUnwrap(run.sockets).folder))
    }

    final class Outcome: @unchecked Sendable { var error: Error? }

    func testBundleWrittenWhole() throws {
        let holder = Holder()
        let record = try conductor(try spec(acts: acts), holder).run()
        let bundle = scratch.appendingPathComponent("overture-shoot")
        try record.write(to: bundle)
        try record.write(to: bundle)     // over a bundle already there
        XCTAssertTrue(FileManager.default.fileExists(atPath: bundle.appendingPathComponent("shoot.json").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: scratch.appendingPathComponent("overture-shoot.partial").path))
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(
            with: Data(contentsOf: bundle.appendingPathComponent("shoot.json"))) as? [String: Any])
        XCTAssertEqual(json["shoot"] as? Int, 1)
        XCTAssertTrue(json["pictures"] is NSNull)
        XCTAssertTrue(json["movie"] is NSNull)
        XCTAssertEqual((json["subject"] as? [String: Any])?["name"] as? String, FakeSubject.name)
    }
}
