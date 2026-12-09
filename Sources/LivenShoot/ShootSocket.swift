// The shoot socket: the setup program's one way to the subject, served by Liven while the program runs.
//
// The subject socket takes one client, and that client is Liven; a setup program speaks to the subject through this one
// instead, so the subject hears one serialized conversation. Every core verb but `quit` is forwarded (`hello` answered
// from the conductor's own), every `<app>.<verb>` the subject offered is forwarded, and two verbs are Liven's own:
// `anchor`, a rect the program measured, and `note`, any value it wants kept in the record. A forwarded call waits as
// long as its own `timeoutMs` asks, and never past the setup program's own deadline.

import Foundation

public final class ShootSocket: @unchecked Sendable {
    /// The verbs forwarded to the subject as they are.
    static let forwarded: Set<String> = ["window.get", "window.setContentSize", "locate", "act", "wait"]

    private let subject: Subject
    private let hello: Hello
    /// When the setup program's time runs out, on `Posix.now()`'s clock.
    private let deadline: Double
    private let lock = NSLock()
    private var anchorTable: [String: Rect] = [:]
    private var noteTable: [String: Any] = [:]
    private var server: WireServer!

    /// Serves `path` for a setup program, forwarding to `subject`, whose `hello` was `hello`, until `deadline`.
    public init(path: String, subject: Subject, hello: Hello, deadline: Double = .infinity) throws {
        self.subject = subject
        self.hello = hello
        self.deadline = deadline
        server = try WireServer(path: path) { [unowned self] method, fields in
            self.handle(method, fields)
        }
    }

    /// The anchors the program sent, by name.
    public var anchors: [String: Rect] {
        lock.lock()
        defer { lock.unlock() }
        return anchorTable
    }

    /// The notes the program sent, by name.
    public var notes: [String: Any] {
        lock.lock()
        defer { lock.unlock() }
        return noteTable
    }

    /// Stops serving and removes the socket.
    public func stop() { server.stop() }

    private func handle(_ method: String, _ fields: [String: Any]) -> Result<Any, WireError> {
        switch method {
        case "hello":
            return .success(hello.raw)
        case "quit":
            return .failure(.failed(method, "a setup program may not quit the subject; Liven quits it"))
        case "anchor":
            guard let name = fields["name"] as? String, !name.isEmpty else {
                return .failure(.failed(method, "anchor needs a name that is not empty"))
            }
            guard let list = fields["rect"] as? [Any], list.count == 4,
                  case let numbers = list.compactMap({ CoreAnswers.numeric($0)?.doubleValue }), numbers.count == 4 else {
                return .failure(.failed(method, "anchor \(name) needs a rect of four numbers [x, y, w, h]"))
            }
            lock.lock()
            defer { lock.unlock() }
            guard anchorTable[name] == nil else { return .failure(.failed(method, "the anchor \(name) was already sent")) }
            anchorTable[name] = Rect(x: numbers[0], y: numbers[1], w: numbers[2], h: numbers[3])
            return .success([String: Any]())
        case "note":
            guard let name = fields["name"] as? String, !name.isEmpty else {
                return .failure(.failed(method, "note needs a name that is not empty"))
            }
            guard let value = fields["value"] else { return .failure(.failed(method, "note \(name) needs a value")) }
            lock.lock()
            defer { lock.unlock() }
            guard noteTable[name] == nil else { return .failure(.failed(method, "the note \(name) was already sent")) }
            noteTable[name] = value
            return .success([String: Any]())
        default:
            guard Self.forwarded.contains(method) || hello.verbs.contains(method) else {
                return .failure(.failed(method, "the shoot socket has no verb \(method)"))
            }
            let left = deadline - Posix.now()
            guard left > 0 else {
                return .failure(.failed(method, "the setup program's time has run out"))
            }
            let timeout = min(CooperativeSubject.timeout(for: method, fields), left)
            do {
                return .success(try subject.call(method, fields, timeout: timeout))
            } catch let error as WireError {
                if case .failed = error { return .failure(error) }
                return .failure(.failed(method, error.message))
            } catch {
                return .failure(.failed(method, "\(error)"))
            }
        }
    }
}
