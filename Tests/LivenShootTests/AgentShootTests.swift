import LivenShoot
import LivenShootFakes
import XCTest

/// A shoot handed to Liven's agent: the shoot file's `pictures`, the conductor's filming of perform, the bundle's
/// `pictures` made from a recording, and the agent's three shoot verbs over a socket against the fake subject, with a
/// filming that writes a frame rather than a recorder, which needs a screen and a grant.
final class AgentShootTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-agent-shoot-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    static let anchors: [String: [Double]] = ["css:.strip": [12, 40, 300, 24]]

    func values(pictures: Any? = nil, end: Double = 0.3) -> [String: Any] {
        var v: [String: Any] = [
            "subject": ["app": FakeSubject.bundleID, "env": ["LIVEN_FAKE_SOCKET": "{socket}"], "size": [640, 480]],
            "anchors": ["strip": "css:.strip"],
            "act": [["at": 0.1, "kind": "key", "key": "k"]],
            "end": end,
        ]
        if let pictures { v["pictures"] = pictures }
        return v
    }

    func spec(_ values: [String: Any]) throws -> ShootSpec {
        let (spec, problems) = ShootSpec.read(values, file: scratch.appendingPathComponent("t.shoot.toml"), beats: nil)
        XCTAssertEqual(problems, [])
        return try XCTUnwrap(spec)
    }

    /// The fakes made, kept for the test's length.
    final class Fakes: @unchecked Sendable {
        let lock = NSLock()
        var made: [FakeSubject] = []
        func keep(_ fake: FakeSubject) { lock.withLock { made.append(fake) } }
    }
    let fakes = Fakes()

    func conductor(_ spec: ShootSpec) -> Conductor {
        Conductor(spec: spec) { [fakes] sockets, _ in
            fakes.keep(try FakeSubject(path: sockets.subject, anchors: Self.anchors))
            return (CooperativeSubject(client: try WireClient.connect(path: sockets.subject, timeout: 5)), nil)
        }
    }

    /// A filming that keeps what it was told and writes one frame into its staging folder.
    final class FakeFilming: ShootFilming, @unchecked Sendable {
        let staging: URL
        var told: [String] = []
        var window: WindowState?
        var failStart = false

        init(staging: URL) { self.staging = staging }

        func start(subject: Hello, window: WindowState, pid: Int32?, stop: @escaping (String) -> Void) throws {
            if failStart { throw RecorderError("no window") }
            told.append("start \(subject.bundleID)")
            self.window = window
            let frames = staging.appendingPathComponent(ShootPictures.folder)
            try FileManager.default.createDirectory(at: frames, withIntermediateDirectories: true)
            try Data("png".utf8).write(to: frames.appendingPathComponent("frame-00000.png"))
        }

        func performStarted(at time: Double) { told.append("perform") }

        func stop() throws -> ShootRecord.Pictures {
            told.append("stop")
            let recording = Recording(filter: .application, rate: 60, origin: 10, length: 1,
                                      frames: [.init(file: "frame-00000.png", time: 0.25)], scale: 2)
            return ShootRecord.Pictures(object: ShootPictures.object(recording, offset: 0.2, movie: nil),
                                        files: [(staging.appendingPathComponent(ShootPictures.folder), ShootPictures.folder)])
        }

        func abandon() {
            told.append("abandon")
            try? FileManager.default.removeItem(at: staging)
        }
    }

    // MARK: The shoot file

    func testPicturesDefaultToTheApplicationAsFrames() throws {
        XCTAssertEqual(try spec(values()).pictures, ShootSpec.Pictures())
        XCTAssertEqual(try spec(values(pictures: true)).pictures, ShootSpec.Pictures())
        XCTAssertNil(try spec(values(pictures: false)).pictures)
        let table = try spec(values(pictures: ["filter": "window", "movie": "prores", "fps": 60, "cursor": true,
                                               "shadow": true])).pictures
        XCTAssertEqual(table, ShootSpec.Pictures(filter: .window, movie: "prores", fps: 60, cursor: true, shadow: true))
    }

    func testBadPicturesAreNamed() {
        let (spec, problems) = ShootSpec.read(values(pictures: ["filter": "screen", "movie": "gif", "fps": 0,
                                                                 "cursor": "yes", "sound": true]),
                                              file: scratch.appendingPathComponent("t.shoot.toml"), beats: nil)
        XCTAssertNil(spec)
        XCTAssertEqual(problems.map(\.where).sorted(),
                       ["pictures.cursor", "pictures.filter", "pictures.fps", "pictures.movie", "pictures.sound"])
    }

    // MARK: The conductor's filming

    func testFilmingStartsOnTheMeasuredWindowAndEndsInTheBundle() throws {
        let staging = scratch.appendingPathComponent("b.recording")
        let filming = FakeFilming(staging: staging)
        let c = conductor(try spec(values()))
        c.filming = filming
        let record = try c.run()
        XCTAssertEqual(filming.told, ["start \(FakeSubject.bundleID)", "perform", "stop"])
        XCTAssertEqual(filming.window?.windows, record.window.windows)
        let bundle = scratch.appendingPathComponent("b")
        try record.write(to: bundle)
        XCTAssertTrue(FileManager.default.fileExists(atPath: bundle.appendingPathComponent("frames/frame-00000.png").path))
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(
            with: Data(contentsOf: bundle.appendingPathComponent("shoot.json"))) as? [String: Any])
        let pictures = try XCTUnwrap(json["pictures"] as? [String: Any])
        XCTAssertEqual(pictures["folder"] as? String, "frames")
        let frame = try XCTUnwrap((pictures["frames"] as? [[String: Any]])?.first)
        XCTAssertEqual(try XCTUnwrap(frame["time"] as? Double), 0.05, accuracy: 1e-9)
        XCTAssertEqual(record.summary(bundle: bundle)["frames"] as? Int, 1)
    }

    func testAFailedShootAbandonsItsFilming() throws {
        let filming = FakeFilming(staging: scratch.appendingPathComponent("b.recording"))
        var values = values()
        values["act"] = [["at": 0.1, "verb": "fake.missing"]]
        let c = conductor(try spec(values))
        c.filming = filming
        XCTAssertThrowsError(try c.run())
        XCTAssertTrue(filming.told.isEmpty, "a verb the subject lacks stops the shoot before filming")

        let failing = FakeFilming(staging: scratch.appendingPathComponent("c.recording"))
        failing.failStart = true
        let d = conductor(try spec(self.values()))
        d.filming = failing
        XCTAssertThrowsError(try d.run()) { error in
            XCTAssertEqual((error as? ShootFailure)?.phase, "perform")
        }
    }

    func testCancelDuringPerformAbandons() throws {
        let filming = FakeFilming(staging: scratch.appendingPathComponent("b.recording"))
        let c = conductor(try spec(values(end: 5)))
        c.filming = filming
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.5) { c.cancel() }
        XCTAssertThrowsError(try c.run())
        XCTAssertEqual(filming.told.last, "abandon")
        XCTAssertFalse(FileManager.default.fileExists(atPath: filming.staging.path))
    }

    // MARK: The pictures

    func testPicturesAreInPerformSeconds() {
        let recording = Recording(filter: .window, rate: 60, origin: 100, length: 2,
                                  frames: [.init(file: "a.png", time: 0.1), .init(file: "b.png", time: 0.6)],
                                  events: [.init(time: 0, kind: .started, width: 10, height: 10)],
                                  content: Rect(x: 4, y: 6, w: 100, h: 80), scale: 2)
        let o = ShootPictures.object(recording, offset: 0.5, movie: "pictures.mov")
        XCTAssertEqual((o["frames"] as? [[String: Any]])?.compactMap { $0["time"] as? Double }.map { ($0 * 1e6).rounded() / 1e6 },
                       [-0.4, 0.1])
        XCTAssertEqual((o["events"] as? [[String: Any]])?.first?["time"] as? Double, -0.5)
        XCTAssertEqual(o["start"] as? Double, -0.5)
        XCTAssertEqual(o["origin"] as? [Double], [8, 12])
        XCTAssertEqual(o["movie"] as? String, "pictures.mov")
        XCTAssertNil(o["source"])
    }

    func testAMovieStartsWithWhatPerformOpenedOn() {
        let frames: [Recording.Frame] = [.init(file: "a", time: 0.1), .init(file: "b", time: 0.4), .init(file: "c", time: 0.9)]
        XCTAssertEqual(ShootPictures.movieFrames(frames, offset: 0.5).map(\.file), ["b", "c"])
        XCTAssertEqual(ShootPictures.movieFrames(frames, offset: 0.5).map(\.time).map { ($0 * 1e6).rounded() / 1e6 }, [0, 0.4])
        XCTAssertEqual(ShootPictures.movieFrames(frames, offset: 0.1).map(\.file), ["a", "b", "c"])
    }

    // MARK: The agent's verbs

    func serve(grant: Bool = true, end: Double = 0.3) throws -> (WireServer, WireClient, AgentShoots) {
        let shoots = AgentShoots(
            read: { file, beats in
                let (spec, problems) = ShootSpec.read(self.values(end: end), file: file, beats: beats)
                guard let spec else { throw RecorderError(problems.map(\.description).joined(separator: "; ")) }
                return spec
            },
            grants: { AgentGrants(screenRecording: grant, accessibility: false) },
            film: { _, staging in FakeFilming(staging: staging) },
            make: { self.conductor($0) })
        let path = "/tmp/liven-test-\(UUID().uuidString.prefix(8)).sock"
        let server = try WireServer(path: path, onClose: { shoots.clientClosed() }) { method, fields in
            shoots.answer(method, fields) ?? .failure(.failed(method, "no verb \(method)"))
        }
        return (server, try WireClient.connect(path: path, timeout: 5), shoots)
    }

    func testTheAgentConductsAndWritesTheBundle() throws {
        let (server, client, shoots) = try serve()
        defer { server.stop() }
        let bundle = scratch.appendingPathComponent("t-shoot")
        let summary = try AgentClient.conduct(on: client, file: scratch.appendingPathComponent("t.shoot.toml"),
                                              beats: nil, out: bundle) { false }
        XCTAssertEqual(summary["bundle"] as? String, bundle.path)
        XCTAssertEqual(summary["frames"] as? Int, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: bundle.appendingPathComponent("shoot.json").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: bundle.appendingPathComponent("frames/frame-00000.png").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: ShootPictures.staging(for: bundle).path))
        XCTAssertFalse(shoots.isBusy)
    }

    func testAShootWithoutTheGrantIsRefusedBeforeLaunch() throws {
        let (server, client, shoots) = try serve(grant: false)
        defer { server.stop() }
        XCTAssertThrowsError(try AgentClient.conduct(on: client, file: scratch.appendingPathComponent("t.shoot.toml"),
                                                     beats: nil, out: scratch.appendingPathComponent("t-shoot")) { false }) { error in
            let failure = error as? ShootFailure
            XCTAssertEqual(failure?.phase, "launch")
            XCTAssertEqual(failure?.reason, AgentShoots.noGrant)
        }
        XCTAssertFalse(shoots.isBusy)
    }

    func testACancelledShootQuitsAndLeavesNoBundle() throws {
        let (server, client, _) = try serve()
        defer { server.stop() }
        let bundle = scratch.appendingPathComponent("t-shoot")
        // The `serve` reader's shoot ends at 0.3 s; a cancel asked at once lands well before.
        XCTAssertThrowsError(try AgentClient.conduct(on: client, file: scratch.appendingPathComponent("t.shoot.toml"),
                                                     beats: nil, out: bundle) { true }) { error in
            XCTAssertEqual((error as? ShootFailure)?.reason, "interrupted")
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: bundle.path))
    }

    func testOneShootAtATime() throws {
        let (server, client, _) = try serve()
        defer { server.stop() }
        let fields: [String: Any] = ["file": scratch.appendingPathComponent("t.shoot.toml").path,
                                     "out": scratch.appendingPathComponent("t-shoot").path]
        _ = try client.call("shoot", fields, timeout: 5)
        XCTAssertThrowsError(try client.call("shoot", fields, timeout: 5))
        while ((try client.call("shoot.wait", ["timeoutMs": 250], timeout: 5)) as? [String: Any])?["done"] as? Bool != true {}
        XCTAssertThrowsError(try client.call("shoot.wait", ["timeoutMs": 10], timeout: 5), "an outcome is told once")
    }

    /// A command that goes away mid-shoot takes its shoot with it: the shoot is cancelled, its subject quit, and the
    /// agent is idle again, with no outcome kept for anyone.
    func testAClientThatDisconnectsMidShootCancelsIt() throws {
        let (server, client, shoots) = try serve(end: 30)
        defer { server.stop() }
        let bundle = scratch.appendingPathComponent("t-shoot")
        _ = try client.call("shoot", ["file": scratch.appendingPathComponent("t.shoot.toml").path, "out": bundle.path],
                            timeout: 5)
        XCTAssertTrue(shoots.isBusy)
        client.close()
        let deadline = Date().addingTimeInterval(15)
        while shoots.isBusy, Date() < deadline { usleep(50_000) }
        XCTAssertFalse(shoots.isBusy, "the shoot outlived the command that started it")
        XCTAssertFalse(FileManager.default.fileExists(atPath: bundle.path))
        XCTAssertTrue(fakes.lock.withLock { fakes.made.allSatisfy { $0.log.contains { $0.method == "quit" } } })

        // The next command finds the agent free and no stale outcome waiting.
        let next = try WireClient.connect(path: server.path, timeout: 5)
        XCTAssertThrowsError(try next.call("shoot.wait", ["timeoutMs": 10], timeout: 5))
    }
}
