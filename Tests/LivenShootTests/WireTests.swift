import Foundation
import LivenShoot
import LivenShootFakes
import XCTest

final class WireTests: XCTestCase {
    private var sockets: ShootSockets!

    override func setUpWithError() throws {
        sockets = try ShootSockets.make(id: UUID().uuidString.lowercased())
    }

    override func tearDown() {
        sockets.remove()
    }

    private func pingServer() throws -> WireServer {
        try WireServer(path: sockets.shoot) { method, fields in
            switch method {
            case "ping": return .success(["pong": fields["n"] ?? NSNull()])
            default: return .failure(.failed(method, "boom went \(method)"))
            }
        }
    }

    func testCallAnswersAndFails() throws {
        let server = try pingServer()
        defer { server.stop() }
        let client = try WireClient.connect(path: sockets.shoot, timeout: 2)
        let value = try XCTUnwrap(client.call("ping", ["n": 3], timeout: 2) as? [String: Any])
        XCTAssertEqual(value["pong"] as? Int, 3)
        XCTAssertThrowsError(try client.call("boom", timeout: 2)) { error in
            XCTAssertEqual(error as? WireError, .failed("boom", "boom went boom"))
        }
        // The connection still answers after a failure.
        XCTAssertNotNil(try client.call("ping", timeout: 2))
    }

    func testSecondClientRefused() throws {
        let server = try pingServer()
        defer { server.stop() }
        let first = try WireClient.connect(path: sockets.shoot, timeout: 2)
        XCTAssertNotNil(try first.call("ping", timeout: 2))
        let second = try WireClient.connect(path: sockets.shoot, timeout: 2)
        XCTAssertThrowsError(try second.call("ping", timeout: 2)) { error in
            XCTAssertEqual((error as? WireError)?.message, "this socket takes one client")
        }
        XCTAssertNotNil(try first.call("ping", timeout: 2))
    }

    func testStopEndsAnIdleServer() throws {
        let alone = try pingServer()
        alone.stop()
        XCTAssertFalse(FileManager.default.fileExists(atPath: sockets.shoot))
        XCTAssertThrowsError(try WireClient.connect(path: sockets.shoot, timeout: 0.2))

        let served = try pingServer()
        let client = try WireClient.connect(path: sockets.shoot, timeout: 2)
        XCTAssertNotNil(try client.call("ping", timeout: 2))
        served.stop()
        XCTAssertFalse(FileManager.default.fileExists(atPath: sockets.shoot))
        XCTAssertThrowsError(try WireClient.connect(path: sockets.shoot, timeout: 0.2))
        XCTAssertThrowsError(try client.call("ping", timeout: 2))
    }

    func testSocketModes() throws {
        let folder = try FileManager.default.attributesOfItem(atPath: sockets.folder)
        XCTAssertEqual((folder[.posixPermissions] as? NSNumber)?.intValue, 0o700)
        let server = try pingServer()
        defer { server.stop() }
        let socket = try FileManager.default.attributesOfItem(atPath: sockets.shoot)
        XCTAssertEqual((socket[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        XCTAssertLessThanOrEqual(sockets.subject.utf8.count, ShootSockets.longestPath)
    }

    func testFakeSubjectSpeaksTheCoreVerbs() throws {
        let subject = try FakeSubject(path: sockets.subject, anchors: ["css:.strip": [12, 40, 300, 24]])
        defer { subject.stop() }
        let client = try WireClient.connect(path: sockets.subject, timeout: 2)

        let hello = try XCTUnwrap(client.call("hello", timeout: 2) as? [String: Any])
        XCTAssertEqual(hello["protocol"] as? Int, 1)
        XCTAssertEqual(hello["name"] as? String, FakeSubject.name)
        XCTAssertEqual(hello["bundleId"] as? String, FakeSubject.bundleID)
        XCTAssertEqual(hello["verbs"] as? [String], FakeSubject.coreVerbs + ["fake.echo"])

        let granted = try XCTUnwrap(client.call("window.setContentSize", ["width": 1280, "height": 800], timeout: 2)
                                    as? [String: Any])
        XCTAssertEqual(granted as? [String: Double], ["width": 1280, "height": 800])
        let window = try XCTUnwrap(client.call("window.get", timeout: 2) as? [String: Any])
        XCTAssertEqual(window["contentSize"] as? [String: Double], ["width": 1280, "height": 800])
        XCTAssertEqual(window["frame"] as? [String: Double], ["x": 0, "y": 0, "width": 1280, "height": 828])
        XCTAssertEqual(window["scale"] as? Double, 2)

        let located = try XCTUnwrap(client.call("locate", ["anchor": "css:.strip"], timeout: 2) as? [String: Any])
        XCTAssertEqual(located as? [String: Double], ["x": 12, "y": 40, "width": 300, "height": 24])
        XCTAssertThrowsError(try client.call("locate", ["anchor": "css:.nowhere"], timeout: 2)) { error in
            guard case .failed(_, let message, let name)? = error as? WireError else { return XCTFail("\(error)") }
            XCTAssertEqual(name, "AnchorError", "a failure keeps its name across the wire")
            XCTAssertTrue(message.contains("css:.nowhere"), message)
        }

        let held = try XCTUnwrap(client.call("wait", ["condition": "settled", "timeoutMs": 1000], timeout: 3) as? [String: Any])
        XCTAssertEqual(held["held"] as? Bool, true)

        XCTAssertNotNil(try client.call("quit", timeout: 2))
        subject.waitUntilQuit()
        XCTAssertFalse(FileManager.default.fileExists(atPath: sockets.subject))
        XCTAssertEqual(subject.log.map(\.method),
                       ["hello", "window.setContentSize", "window.get", "locate", "locate", "wait", "quit"])
    }
}
