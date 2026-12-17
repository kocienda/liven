import XCTest
@testable import LivenShoot
import LivenKit

/// A shoot bundle's two sides: `ShootRecord` writes `shoot.json`, and `LivenKit`'s `Bindings(shoot:view:)`, which
/// knows nothing of the shoot module, reads it back as a movie's crops, point and cells. And the built `liven` binding a
/// movie to a bundle, where the movie's `tuck` to an anchor's cell holds only with it.
final class BundleBindingsTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-bundle-bindings-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    /// A record with one window and the anchors given, written as a bundle under the scratch folder.
    func writeBundle(frame: [Double], scale: Double, anchors: [String: [Double]]) throws -> URL {
        let hello = try CoreAnswers.hello(["protocol": 1, "name": "Fake", "bundleId": "dev.liven.fake", "version": "1",
                                           "capabilities": [String](), "verbs": [String]()])
        let window = try CoreAnswers.window(["contentSize": ["width": frame[2], "height": frame[3] - 28],
                                             "frame": ["x": frame[0], "y": frame[1], "width": frame[2], "height": frame[3]],
                                             "scale": scale, "windowNumbers": [1]])
        let record = ShootRecord(
            id: "0123456789abcdef", started: Date(timeIntervalSince1970: 0), subject: hello, window: window,
            anchors: anchors.mapValues { r in ShootRecord.Anchor(rect: Rect(x: r[0], y: r[1], w: r[2], h: r[3]), by: "locate", anchor: "css:.x") },
            marks: [:], acts: [], notes: [:], length: 1, movie: nil, from: 0)
        let folder = scratch.appendingPathComponent("take")
        try record.write(to: folder)
        return folder
    }

    func testWriterAndReaderAgree() throws {
        let bundle = try writeBundle(frame: [0, 0, 800, 628], scale: 2, anchors: ["strip": [10, 20, 100, 40]])
        XCTAssertTrue(Bindings.isShootBundle(bundle))
        let bindings = try Bindings(shoot: bundle, view: [100, 50, 400, 314])
        XCTAssertEqual(bindings.crops["strip"], [20, 40, 200, 80])
        XCTAssertEqual(bindings.point, 2)
        XCTAssertEqual(bindings.cells["strip"], [105, 60, 50, 20])
        XCTAssertNil(bindings.source)
    }

    func testNoViewNoCells() throws {
        let bundle = try writeBundle(frame: [0, 0, 800, 628], scale: 2, anchors: ["strip": [10, 20, 100, 40]])
        let bindings = try Bindings(shoot: bundle, view: nil)
        XCTAssertEqual(bindings.cells, [:])
        XCTAssertEqual(bindings.crops["strip"], [20, 40, 200, 80])
    }

    func testPicturesOriginAndSource() throws {
        let bundle = try writeBundle(frame: [0, 0, 800, 628], scale: 2, anchors: ["strip": [10, 20, 100, 40]])
        let file = bundle.appendingPathComponent("shoot.json")
        var object = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        object["pictures"] = ["source": "pictures/frame-%05d.png", "origin": [30, 12]]
        try JSONSerialization.data(withJSONObject: object).write(to: file)
        let bindings = try Bindings(shoot: bundle, view: nil)
        XCTAssertEqual(bindings.crops["strip"], [50, 52, 200, 80])
        XCTAssertEqual(bindings.source, bundle.appendingPathComponent("pictures/frame-%05d.png").path)
    }

    func testAnotherVersionIsRefused() throws {
        let bundle = try writeBundle(frame: [0, 0, 800, 628], scale: 2, anchors: [:])
        let file = bundle.appendingPathComponent("shoot.json")
        var object = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        object["shoot"] = 2
        try JSONSerialization.data(withJSONObject: object).write(to: file)
        XCTAssertThrowsError(try Bindings(shoot: bundle, view: nil)) { error in
            XCTAssertTrue("\(error)".contains("`shoot` is 2"), "\(error)")
            XCTAssertTrue("\(error)".contains(bundle.path), "\(error)")
        }
    }

    /// A bundle whose pictures the recorder's own writer made: the frames are read from its `folder` at their perform
    /// times, and the crops are cut at the pictures' scale, not the window's.
    func testRecorderPicturesAreRead() throws {
        let staging = scratch.appendingPathComponent("staging")
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        for name in ["f0.png", "f1.png", "f2.png"] {
            try Data([0]).write(to: staging.appendingPathComponent(name))
        }
        // Perform began 1 s into the recording; the window was filmed at 3 pixels a point though `window.get` said 2.
        let recording = Recording(filter: .application, rate: 60, origin: 0, length: 3,
                                  frames: [.init(file: "f0.png", time: 0.5), .init(file: "f2.png", time: 2.25), .init(file: "f1.png", time: 1.25)],
                                  scale: 3, window: Rect(x: 4, y: 6, w: 2400, h: 1884))
        let hello = try CoreAnswers.hello(["protocol": 1, "name": "Fake", "bundleId": "dev.liven.fake", "version": "1",
                                           "capabilities": [String](), "verbs": [String]()])
        let window = try CoreAnswers.window(["contentSize": ["width": 800, "height": 600],
                                             "frame": ["x": 0, "y": 0, "width": 800, "height": 628],
                                             "scale": 2, "windowNumbers": [1]])
        let record = ShootRecord(
            id: "0123456789abcdef", started: Date(timeIntervalSince1970: 0), subject: hello, window: window,
            anchors: ["strip": ShootRecord.Anchor(rect: Rect(x: 10, y: 20, w: 100, h: 40), by: "locate")],
            marks: [:], acts: [], notes: [:], length: 2, movie: nil, from: 0,
            pictures: ShootRecord.Pictures(object: ShootPictures.object(recording, offset: 1, movie: nil),
                                           files: [(staging, ShootPictures.folder)]))
        let bundle = scratch.appendingPathComponent("take")
        try record.write(to: bundle)

        let bindings = try Bindings(shoot: bundle, view: nil)
        XCTAssertEqual(bindings.point, 3)
        XCTAssertEqual(bindings.crops["strip"], [34, 66, 300, 120])
        XCTAssertEqual(bindings.frames.map(\.time), [-0.5, 0.25, 1.25])
        let folder = bundle.appendingPathComponent(ShootPictures.folder)
        XCTAssertEqual(bindings.frames.map(\.path), ["f0.png", "f1.png", "f2.png"].map { folder.appendingPathComponent($0).path })
        for frame in bindings.frames { XCTAssertTrue(FileManager.default.fileExists(atPath: frame.path), frame.path) }
    }

    // MARK: the command

    var liven: URL {
        Bundle(for: BundleBindingsTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven")
    }

    func run(_ arguments: [String]) throws -> (status: Int32, out: String, err: String) {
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
        return (process.terminationStatus, String(decoding: outData, as: UTF8.self), String(decoding: errData, as: UTF8.self))
    }

    func needs(_ out: String) throws -> [String] {
        let line = try XCTUnwrap(out.split(separator: "\n").last(where: { $0.hasPrefix("{") }), out)
        let summary = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])
        return try XCTUnwrap(summary["needs"] as? [String], "\(summary)")
    }

    func testMovieBindsToABundle() throws {
        let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures")
        let movie = scratch.appendingPathComponent("overture.liven")
        try FileManager.default.copyItem(at: fixtures.appendingPathComponent("overture.liven"), to: movie)
        let bundle = try writeBundle(frame: [100, 80, 1280, 828], scale: 2, anchors: ["strip": [12, 40, 300, 24]])
        let bind = ["--bind", bundle.path, "--shoot-view", "0,0,1280,828"]

        let unbound = try run(["check", movie.path])
        XCTAssertTrue(try needs(unbound.out).contains("strip"), unbound.out + unbound.err)
        let bound = try run(["check", movie.path] + bind)
        XCTAssertEqual(bound.status, 0, bound.err)
        XCTAssertEqual(try needs(bound.out), [], bound.out)

        let png = scratch.appendingPathComponent("still.png").path
        let strictUnbound = try run(["still", movie.path, "--at", "2", "--out", png])
        XCTAssertEqual(strictUnbound.status, 1, strictUnbound.err)
        XCTAssertTrue(strictUnbound.err.contains("strip"), strictUnbound.err)
        let strictBound = try run(["still", movie.path, "--at", "2", "--out", png] + bind)
        XCTAssertEqual(strictBound.status, 0, strictBound.err)

        let alone = try run(["check", movie.path, "--shoot-view", "0,0,1280,828"])
        XCTAssertEqual(alone.status, 2, alone.err)
    }
}
