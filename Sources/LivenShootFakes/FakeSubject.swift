import Darwin
import Foundation
import LivenShoot

/// A subject that speaks the subject protocol over a `WireServer` and draws nothing: a window that is only a size,
/// anchors given to it as rects, and a log of every request in the order it came.
///
/// The shoot's tests run it in-process, and `liven-shoot-fakes subject` runs it as a process for the tests that launch
/// a subject. `settleAfter` is how long after its last change of size `wait settled` takes to hold: answered `held:
/// true` once that has passed, or `held: false` when the wait's own timeout would pass first.
public final class FakeSubject: @unchecked Sendable {
    /// One request, as it came.
    public struct Request {
        public let method: String
        public let fields: [String: Any]
    }

    public static let name = "Fake"
    public static let bundleID = "dev.liven.fake"
    /// The core verbs `hello` lists before the app's own, as the protocol's subjects do.
    public static let coreVerbs = ["hello", "window.get", "window.setContentSize", "locate", "act", "wait", "quit"]

    public let path: String
    private let anchors: [String: [Double]]
    private let verbs: [String]
    private let settleAfter: Double
    private let lock = NSLock()
    private var requests: [Request] = []
    private var content: [Double] = [800, 600]
    private var changed = FakeSubject.now()
    private var logHandle: FileHandle?
    private let quitSignal = DispatchSemaphore(value: 0)
    private var server: WireServer!
    private var observer: ((String) -> Void)?

    /// Listens on `path`; `anchors` maps an anchor string to its rect `[x, y, w, h]` in window points, `verbs` are the
    /// app's own verbs it offers beside `fake.echo`, and each request is also appended to `logFile` as a JSON line.
    public init(path: String, anchors: [String: [Double]] = [:], verbs: [String] = [], settleAfter: Double = 0,
                logFile: String? = nil) throws {
        self.path = path
        self.anchors = anchors
        self.verbs = ["fake.echo"] + verbs
        self.settleAfter = settleAfter
        if let logFile {
            FileManager.default.createFile(atPath: logFile, contents: nil)
            logHandle = FileHandle(forWritingAtPath: logFile)
        }
        server = try WireServer(path: path) { [unowned self] method, fields in
            self.handle(method, fields)
        }
    }

    /// Called with each request's method once it is logged, on the server's thread: a test awaits a phase by it,
    /// never by a clock.
    public var onRequest: ((String) -> Void)? {
        get { lock.lock(); defer { lock.unlock() }; return observer }
        set { lock.lock(); observer = newValue; lock.unlock() }
    }

    /// Every request so far, in order.
    public var log: [Request] {
        lock.lock()
        defer { lock.unlock() }
        return requests
    }

    /// Stops listening; a subject sent `quit` stops by itself.
    public func stop() {
        server.stop()
        lock.lock()
        defer { lock.unlock() }
        try? logHandle?.close()
        logHandle = nil
    }

    /// Blocks until the subject has been sent `quit` and has stopped.
    public func waitUntilQuit() {
        quitSignal.wait()
        quitSignal.signal()
        server.stop()
    }

    private static func now() -> Double { Double(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1e9 }

    private func record(_ method: String, _ fields: [String: Any]) {
        lock.lock()
        defer { lock.unlock() }
        requests.append(Request(method: method, fields: fields))
        if let logHandle, var line = try? JSONSerialization.data(withJSONObject: ["method": method, "fields": fields],
                                                                 options: [.sortedKeys]) {
            line.append(0x0A)
            logHandle.write(line)
        }
    }

    private func handle(_ method: String, _ fields: [String: Any]) -> Result<Any, WireError> {
        record(method, fields)
        onRequest?(method)
        switch method {
        case "hello":
            return .success(["protocol": 1, "name": Self.name, "bundleId": Self.bundleID, "version": "1",
                             "pid": Int(getpid()), "capabilities": ["background", "clip"],
                             "verbs": Self.coreVerbs + verbs] as [String: Any])
        case "window.get":
            lock.lock()
            let size = content
            lock.unlock()
            return .success([
                "contentSize": ["width": size[0], "height": size[1]],
                "contentRect": ["x": 0, "y": 28, "width": size[0], "height": size[1]],
                "frame": ["x": 0, "y": 0, "width": size[0], "height": size[1] + 28],
                "scale": 2, "windowNumber": 1, "windowNumbers": [1],
            ] as [String: Any])
        case "window.setContentSize":
            guard let width = (fields["width"] as? NSNumber)?.doubleValue,
                  let height = (fields["height"] as? NSNumber)?.doubleValue else {
                return .failure(.failed(method, "window.setContentSize needs numeric width and height",
                                        name: "ProtocolError"))
            }
            lock.lock()
            content = [width, height]
            changed = Self.now()
            lock.unlock()
            return .success(["width": width, "height": height])
        case "locate":
            guard let anchor = fields["anchor"] as? String else {
                return .failure(.failed(method, "locate needs anchor (a string)", name: "ProtocolError"))
            }
            guard let rect = anchors[anchor] else {
                return .failure(.failed(method, "\(anchor): matched no element", name: "AnchorError"))
            }
            return .success(["x": rect[0], "y": rect[1], "width": rect[2], "height": rect[3]])
        case "act":
            return .success(["deliveredAt": Date().timeIntervalSince1970 * 1000,
                             "uptimeMs": ProcessInfo.processInfo.systemUptime * 1000])
        case "wait":
            guard let condition = fields["condition"] as? String, condition == "settled" else {
                return .failure(.failed(method, "the fake knows no condition \"\(fields["condition"] ?? "")\"",
                                        name: "ConditionError"))
            }
            let timeout = ((fields["timeoutMs"] as? NSNumber)?.doubleValue ?? 5000) / 1000
            lock.lock()
            let still = Self.now() - changed
            lock.unlock()
            let needed = max(0, settleAfter - still)
            if needed > timeout {
                usleep(useconds_t(timeout * 1e6))
                return .success(["held": false])
            }
            usleep(useconds_t(needed * 1e6))
            return .success(["held": true])
        case "quit":
            DispatchQueue.global().async { [self] in
                server.stop()
                quitSignal.signal()
            }
            return .success(NSNull())
        default:
            if verbs.contains(method) { return .success(fields) }
            return .failure(.failed(method, "not a subject-protocol verb: \(method)", name: "NotImplemented"))
        }
    }
}
