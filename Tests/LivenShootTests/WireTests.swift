import Darwin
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

    // MARK: the wire's edges

    /// A unix stream socket connected to `path`, which writing to a closed peer does not signal.
    private func rawConnect(_ path: String) throws -> Int32 {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { raw in
            let bytes = Array(path.utf8)
            raw.copyBytes(from: bytes)
            raw[bytes.count] = 0
        }
        let connected = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard connected == 0 else {
            close(fd)
            throw WireError.socket("cannot connect to \(path)")
        }
        return fd
    }

    private func rawWrite(_ fd: Int32, _ text: String) {
        let bytes = Array(text.utf8)
        _ = bytes.withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
    }

    /// The lines read from `fd` until `count` have come or the peer closed.
    private func rawLines(_ fd: Int32, count: Int) -> [[String: Any]] {
        var data = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while data.filter({ $0 == 0x0A }).count < count {
            let n = chunk.withUnsafeMutableBytes { read(fd, $0.baseAddress, $0.count) }
            if n <= 0 { break }
            data.append(contentsOf: chunk[0..<n])
        }
        return data.split(separator: 0x0A).compactMap { try? JSONSerialization.jsonObject(with: Data($0)) as? [String: Any] }
    }

    func testACallPastItsTimeoutLeavesTheNextCallItsOwnAnswer() throws {
        let server = try WireServer(path: sockets.shoot) { method, fields in
            if method == "slow" { usleep(400_000) }
            return .success(["method": method])
        }
        defer { server.stop() }
        let client = try WireClient.connect(path: sockets.shoot, timeout: 2)
        XCTAssertThrowsError(try client.call("slow", timeout: 0.1)) { error in
            XCTAssertEqual(error as? WireError, .timedOut("slow"))
        }
        // The slow call's answer comes first, under an id no call is waiting on, and is passed over.
        let value = try XCTUnwrap(client.call("ping", timeout: 2) as? [String: Any])
        XCTAssertEqual(value["method"] as? String, "ping")
    }

    func testALineSplitAcrossWritesIsOneRequest() throws {
        let server = try pingServer()
        defer { server.stop() }
        let fd = try rawConnect(sockets.shoot)
        defer { close(fd) }
        rawWrite(fd, #"{"id": 7, "meth"#)
        usleep(100_000)
        rawWrite(fd, #"od": "ping", "n": 4}"# + "\n")
        let lines = rawLines(fd, count: 1)
        XCTAssertEqual(lines.first?["id"] as? Int, 7)
        XCTAssertEqual((lines.first?["value"] as? [String: Any])?["pong"] as? Int, 4)
    }

    func testAGarbageLineIsAnsweredAndTheConnectionStillServes() throws {
        let server = try pingServer()
        defer { server.stop() }
        let fd = try rawConnect(sockets.shoot)
        defer { close(fd) }
        rawWrite(fd, "this is not json\n" + #"{"id": 2, "method": "ping", "n": 1}"# + "\n")
        let lines = rawLines(fd, count: 2)
        XCTAssertEqual(lines.count, 2)
        XCTAssertEqual(lines.first?["ok"] as? Bool, false)
        XCTAssertEqual((lines.first?["error"] as? [String: Any])?["name"] as? String, "ProtocolError")
        XCTAssertEqual(lines.last?["id"] as? Int, 2)
        XCTAssertEqual(lines.last?["ok"] as? Bool, true)
    }

    func testAPeerThatEndsMidAnswerClosesTheCall() throws {
        // A server of the test's own that answers half a line and hangs up.
        let listener = socket(AF_UNIX, SOCK_STREAM, 0)
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { raw in
            let bytes = Array(sockets.shoot.utf8)
            raw.copyBytes(from: bytes)
            raw[bytes.count] = 0
        }
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.bind(listener, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        XCTAssertEqual(bound, 0)
        XCTAssertEqual(listen(listener, 1), 0)
        defer { close(listener); unlink(sockets.shoot) }
        let served = expectation(description: "the half answer was sent")
        Thread.detachNewThread {
            let peer = accept(listener, nil, nil)
            var chunk = [UInt8](repeating: 0, count: 4096)
            _ = chunk.withUnsafeMutableBytes { read(peer, $0.baseAddress, $0.count) }
            let half = Array(#"{"id": 1, "ok": tr"#.utf8)
            _ = half.withUnsafeBytes { write(peer, $0.baseAddress, $0.count) }
            close(peer)
            served.fulfill()
        }
        let client = try WireClient.connect(path: sockets.shoot, timeout: 2)
        XCTAssertThrowsError(try client.call("ping", timeout: 2)) { error in
            XCTAssertEqual(error as? WireError, .closed)
        }
        wait(for: [served], timeout: 5)
    }

    func testFieldsNamedIdOrMethodAreRefused() throws {
        let server = try pingServer()
        defer { server.stop() }
        let client = try WireClient.connect(path: sockets.shoot, timeout: 2)
        for name in ["id", "method"] {
            XCTAssertThrowsError(try client.call("ping", [name: 1], timeout: 2)) { error in
                guard case .invalid(let message)? = error as? WireError else { return XCTFail("\(error)") }
                XCTAssertTrue(message.contains("`\(name)`"), message)
            }
        }
        XCTAssertNotNil(try client.call("ping", timeout: 2))
    }

    func testALineLongerThanTheLimitIsRefusedAndTheClientClosed() throws {
        let closed = expectation(description: "the server let the client go")
        let server = try WireServer(path: sockets.shoot, onClose: { closed.fulfill() }) { _, _ in .success(NSNull()) }
        defer { server.stop() }
        let fd = try rawConnect(sockets.shoot)
        defer { close(fd) }
        let chunk = [UInt8](repeating: 0x61, count: 1 << 20)
        var total = 0
        while total <= 17 << 20 {
            let wrote = chunk.withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
            if wrote < 0 { break }
            total += wrote
        }
        wait(for: [closed], timeout: 10)
        let lines = rawLines(fd, count: 1)
        XCTAssertEqual(lines.first?["id"] as? NSNull, NSNull())
        XCTAssertEqual((lines.first?["error"] as? [String: Any])?["name"] as? String, "ProtocolError")
    }
}
