import Darwin
import Foundation

/// What can go wrong on the wire.
public enum WireError: Error, Equatable, CustomStringConvertible {
    /// The peer answered `ok: false` to a method: its message and the error's name, which is the contract a client
    /// branches on (`AnchorError`, `NoSuchMenuItem`), `Error` where the peer named none.
    case failed(String, String, name: String = "Error")
    /// No answer to a method came within its timeout.
    case timedOut(String)
    /// The peer closed the connection.
    case closed
    /// A socket could not be made, bound, or connected to.
    case socket(String)
    /// A request or an answer could not be written as JSON.
    case invalid(String)

    /// The words an answer line carries for this error: the peer's own message for `failed`.
    public var message: String {
        switch self {
        case .failed(_, let message, _): return message
        case .timedOut(let method): return "no answer to \(method) in time"
        case .closed: return "the connection was closed"
        case .socket(let message), .invalid(let message): return message
        }
    }

    public var description: String {
        switch self {
        case .failed(let method, let message, let name):
            return name == "Error" ? "\(method): \(message)" : "\(method): \(name): \(message)"
        default: return message
        }
    }
}

/// The framing of every socket a shoot speaks on: one JSON object a line, UTF-8.
///
/// A request is `{"id": <int>, "method": <string>, …fields}`, its fields beside `method` at the top level as the
/// harness has them; an answer is `{"id": <int>, "ok": true, "value": <any>}` or `{"id": <int>, "ok": false, "error":
/// {"name": <string>, "message": <string>}}`, the shape Tug's subject door answers. A bare string error is still read.
/// Liven is a client of the subject (`WireClient`) and a server to the setup program (`WireServer`), and the fakes the
/// tests run use the same two types.
enum WireFrame {
    /// The line a socket that takes one client writes to a second, before closing it.
    static let oneClient = "this socket takes one client"
    static let notOwner = "this socket answers only the user who owns it"

    static func encode(_ object: [String: Any]) throws -> Data {
        guard JSONSerialization.isValidJSONObject(object) else {
            throw WireError.invalid("a value that is not JSON: \(object)")
        }
        var data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
        data.append(0x0A)
        return data
    }

    static func decode(_ line: Data) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: line, options: [.fragmentsAllowed])) as? [String: Any]
    }

    static func failure(id: Any, _ message: String, name: String = "Error") -> Data {
        // Always encodable: an id the peer sent was JSON, and the name and message are strings.
        (try? encode(["id": id, "ok": false, "error": ["name": name, "message": message]])) ?? Data()
    }

    /// An answer's error as a `WireError`: an object's name and message, or a bare string's text.
    static func error(_ answer: [String: Any], method: String) -> WireError {
        if let object = answer["error"] as? [String: Any] {
            let name = (object["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Error"
            return .failed(method, object["message"] as? String ?? name, name: name)
        }
        return .failed(method, answer["error"] as? String ?? "failed")
    }
}

/// Bytes read from a socket, cut into lines.
struct LineBuffer {
    private var data = Data()

    mutating func append(_ bytes: UnsafeRawBufferPointer) { data.append(contentsOf: bytes) }

    mutating func nextLine() -> Data? {
        guard let end = data.firstIndex(of: 0x0A) else { return nil }
        let line = data[data.startIndex..<end]
        data = Data(data[data.index(after: end)...])
        return Data(line)
    }
}

/// The POSIX calls the wire is made of.
enum Posix {
    /// A monotonic clock in seconds, for timeouts.
    static func now() -> Double { Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9 }

    /// A stream socket on which writing to a closed peer is an error rather than a signal.
    static func socket() throws -> Int32 {
        let fd = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw WireError.socket("cannot make a socket: \(lastError())") }
        noSigPipe(fd)
        return fd
    }

    static func noSigPipe(_ fd: Int32) {
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
    }

    static func lastError() -> String { String(cString: strerror(errno)) }

    static func address(_ path: String) throws -> sockaddr_un {
        let bytes = Array(path.utf8)
        guard bytes.count <= ShootSockets.longestPath else {
            throw WireError.socket("the socket path \(path) is longer than \(ShootSockets.longestPath) bytes")
        }
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        withUnsafeMutableBytes(of: &address.sun_path) { raw in
            raw.copyBytes(from: bytes)
            raw[bytes.count] = 0
        }
        return address
    }

    static func bind(_ fd: Int32, _ address: inout sockaddr_un) -> Int32 {
        withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
    }

    static func connect(_ fd: Int32, _ address: inout sockaddr_un) -> Int32 {
        withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
    }

    /// Writes all of `data`, retrying a write cut short; false when the peer has gone.
    static func writeAll(_ fd: Int32, _ data: Data) -> Bool {
        data.withUnsafeBytes { raw in
            var offset = 0
            while offset < raw.count {
                let wrote = Darwin.write(fd, raw.baseAddress! + offset, raw.count - offset)
                if wrote < 0 {
                    if errno == EINTR { continue }
                    return false
                }
                offset += wrote
            }
            return true
        }
    }

    /// Reads what is waiting into `buffer`: the count read, 0 at the end of the stream, -1 on an error.
    static func read(_ fd: Int32, into buffer: inout LineBuffer) -> Int {
        var chunk = [UInt8](repeating: 0, count: 65_536)
        while true {
            let count = chunk.withUnsafeMutableBytes { Darwin.read(fd, $0.baseAddress, $0.count) }
            if count < 0, errno == EINTR { continue }
            if count > 0 { chunk.withUnsafeBytes { buffer.append(UnsafeRawBufferPointer(rebasing: $0[0..<count])) } }
            return count
        }
    }
}

/// A server on a unix socket that serves one client at a time, a request at a time.
///
/// It binds when made, so a client may connect as soon as `init` returns, and makes the socket file 0600. The client
/// is served line by line on a thread of the server's own, each request handed to `handler` and its answer written
/// back; a client that connects while another is being served is sent one error line and closed. The thread polls its
/// sockets together with a wake pipe, since a blocked `accept` is not reliably woken on Darwin by closing its
/// descriptor from another thread, and `stop()` writes the pipe. A server runs until it is stopped.
public final class WireServer: @unchecked Sendable {
    /// Answers one request: its method and its fields, the request less `id` and `method`.
    public typealias Handler = (_ method: String, _ fields: [String: Any]) -> Result<Any, WireError>

    public let path: String
    private let listener: Int32
    private let wakeRead: Int32
    private let wakeWrite: Int32
    private let handler: Handler
    private let ended = DispatchSemaphore(value: 0)
    private let lock = NSLock()
    private var stopping = false
    private var stopped = false

    public init(path: String, handler: @escaping Handler) throws {
        var address = try Posix.address(path)
        let fd = try Posix.socket()
        unlink(path)
        guard Posix.bind(fd, &address) == 0 else {
            let reason = Posix.lastError()
            Darwin.close(fd)
            throw WireError.socket("cannot bind \(path): \(reason)")
        }
        guard chmod(path, 0o600) == 0, listen(fd, 8) == 0 else {
            let reason = Posix.lastError()
            Darwin.close(fd)
            unlink(path)
            throw WireError.socket("cannot listen on \(path): \(reason)")
        }
        var pipeEnds: [Int32] = [0, 0]
        guard pipe(&pipeEnds) == 0 else {
            Darwin.close(fd)
            unlink(path)
            throw WireError.socket("cannot make a wake pipe: \(Posix.lastError())")
        }
        self.path = path
        self.listener = fd
        self.wakeRead = pipeEnds[0]
        self.wakeWrite = pipeEnds[1]
        self.handler = handler
        let thread = Thread { [self] in
            serve()
            ended.signal()
        }
        thread.name = "liven.wire.server"
        thread.start()
    }

    /// Wakes the server, closes its client and its socket, removes the socket file, and returns once its thread has
    /// ended. Safe to call more than once and from any thread but the server's own (a handler that wants the server
    /// stopped calls this from another queue).
    public func stop() {
        lock.lock()
        if stopped {
            lock.unlock()
            return
        }
        let first = !stopping
        stopping = true
        lock.unlock()
        if first {
            var byte: UInt8 = 1
            _ = Darwin.write(wakeWrite, &byte, 1)
        }
        ended.wait()
        ended.signal()
        lock.lock()
        defer { lock.unlock() }
        guard !stopped else { return }
        stopped = true
        Darwin.close(listener)
        Darwin.close(wakeRead)
        Darwin.close(wakeWrite)
        unlink(path)
    }

    private func serve() {
        var client: Int32 = -1
        var buffer = LineBuffer()
        defer { if client >= 0 { Darwin.close(client) } }
        while true {
            var fds = [pollfd(fd: listener, events: Int16(POLLIN), revents: 0),
                       pollfd(fd: wakeRead, events: Int16(POLLIN), revents: 0)]
            if client >= 0 { fds.append(pollfd(fd: client, events: Int16(POLLIN), revents: 0)) }
            if poll(&fds, nfds_t(fds.count), -1) < 0 {
                if errno == EINTR { continue }
                return
            }
            if fds[1].revents != 0 { return }
            if fds[0].revents & Int16(POLLIN) != 0 {
                let accepted = accept(listener, nil, nil)
                if accepted >= 0 {
                    Posix.noSigPipe(accepted)
                    var uid: uid_t = 0
                    var gid: gid_t = 0
                    if getpeereid(accepted, &uid, &gid) != 0 || uid != getuid() {
                        _ = Posix.writeAll(accepted, WireFrame.failure(id: 0, WireFrame.notOwner, name: "NotOwner"))
                        Darwin.close(accepted)
                    } else if client >= 0 {
                        _ = Posix.writeAll(accepted, WireFrame.failure(id: 0, WireFrame.oneClient, name: "OneClient"))
                        Darwin.close(accepted)
                    } else {
                        client = accepted
                        buffer = LineBuffer()
                    }
                }
            }
            guard client >= 0, fds.count > 2, fds[2].revents != 0 else { continue }
            if Posix.read(client, into: &buffer) <= 0 {
                Darwin.close(client)
                client = -1
                continue
            }
            while let line = buffer.nextLine() {
                if !Posix.writeAll(client, answer(line)) {
                    Darwin.close(client)
                    client = -1
                    break
                }
            }
        }
    }

    private func answer(_ line: Data) -> Data {
        guard var request = WireFrame.decode(line) else {
            return WireFrame.failure(id: 0, "a request is one JSON object on a line", name: "ProtocolError")
        }
        let id = request.removeValue(forKey: "id") ?? 0
        guard let method = request.removeValue(forKey: "method") as? String else {
            return WireFrame.failure(id: id, "a request names its method", name: "ProtocolError")
        }
        switch handler(method, request) {
        case .success(let value):
            if let data = try? WireFrame.encode(["id": id, "ok": true, "value": value]) { return data }
            return WireFrame.failure(id: id, "\(method) answered a value that is not JSON")
        case .failure(let error):
            if case .failed(_, let message, let name) = error { return WireFrame.failure(id: id, message, name: name) }
            return WireFrame.failure(id: id, error.message)
        }
    }
}

/// A client of a `WireServer` or of a subject: one connection, calls made one at a time.
public final class WireClient: @unchecked Sendable {
    private let fd: Int32
    private let lock = NSLock()
    private var buffer = LineBuffer()
    private var nextID = 1
    private var isClosed = false

    private init(fd: Int32) { self.fd = fd }

    deinit { close() }

    /// Connects to the socket at `path`, retrying every 50 ms until it succeeds or `timeout` seconds pass, since the
    /// peer may not have bound it yet.
    public static func connect(path: String, timeout: Double) throws -> WireClient {
        let deadline = Posix.now() + timeout
        var reason = ""
        while true {
            var address = try Posix.address(path)
            let fd = try Posix.socket()
            if Posix.connect(fd, &address) == 0 { return WireClient(fd: fd) }
            reason = Posix.lastError()
            Darwin.close(fd)
            if Posix.now() >= deadline { break }
            usleep(50_000)
        }
        throw WireError.socket("cannot connect to \(path): \(reason)")
    }

    /// Sends `method` with `fields` and waits up to `timeout` seconds for its answer's `value`.
    @discardableResult
    public func call(_ method: String, _ fields: [String: Any] = [:], timeout: Double) throws -> Any {
        lock.lock()
        defer { lock.unlock() }
        guard !isClosed else { throw WireError.closed }
        let id = nextID
        nextID += 1
        var request = fields
        request["id"] = id
        request["method"] = method
        let data = try WireFrame.encode(request)
        let deadline = Posix.now() + timeout
        if !Posix.writeAll(fd, data) {
            // The peer may have refused this connection and closed it: its line is still there to read.
            while Posix.read(fd, into: &buffer) > 0 {}
            if let answer = try answered(id: id, method: method) { return answer }
            throw WireError.closed
        }
        while true {
            if let answer = try answered(id: id, method: method) { return answer }
            let remaining = deadline - Posix.now()
            guard remaining > 0 else { throw WireError.timedOut(method) }
            var ready = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            let polled = poll(&ready, 1, Int32(min(ceil(remaining * 1000), Double(Int32.max))))
            if polled < 0 {
                if errno == EINTR { continue }
                throw WireError.closed
            }
            if polled == 0 { continue }
            if Posix.read(fd, into: &buffer) <= 0 {
                if let answer = try answered(id: id, method: method) { return answer }
                throw WireError.closed
            }
        }
    }

    /// The value answered to `id` among the lines read so far, nil if it has not come; throws its error, or the
    /// error a server sent before closing a connection it would not take.
    private func answered(id: Int, method: String) throws -> Any? {
        while let line = buffer.nextLine() {
            guard let answer = WireFrame.decode(line) else { continue }
            let answerID = (answer["id"] as? NSNumber)?.intValue
            let ok = (answer["ok"] as? Bool) ?? false
            if answerID == 0, !ok {
                throw WireFrame.error(answer, method: method)
            }
            guard answerID == id else { continue }
            if ok { return answer["value"] ?? NSNull() }
            throw WireFrame.error(answer, method: method)
        }
        return nil
    }

    /// Closes the connection; a later call throws `.closed`.
    public func close() {
        lock.lock()
        defer { lock.unlock() }
        guard !isClosed else { return }
        isClosed = true
        Darwin.close(fd)
    }
}
