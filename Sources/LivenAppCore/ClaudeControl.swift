// Claude Code's control channel, the part of it Liven answers: a `can_use_tool` request asking whether a tool call may
// run, the answer Liven gives it, the requests still waiting for one, and the running `claude` whose standard input
// carries those answers. The request, the answer and the ledger of what waits are plain logic, tested over recorded
// exchanges; the channel is a `Process` with its standard input held open.

import Underling
import Foundation

/// Claude Code asking whether a tool call may run: the request's id, which the answer names, the tool and what it was
/// given, and what Claude Code says about it.
public struct PermissionRequest: Equatable, Sendable {
    public var id: String
    public var tool: String
    /// The tool's input as JSON text, its keys sorted.
    public var input: String
    /// The tool call the request is about, as the transcript knows it.
    public var toolUseID: String?
    /// What the call is for, in the model's words.
    public var description: String?
    /// The path outside what is allowed that the call would touch, when one is why it asks.
    public var blockedPath: String?

    public init(id: String, tool: String, input: String, toolUseID: String? = nil, description: String? = nil, blockedPath: String? = nil) {
        self.id = id
        self.tool = tool
        self.input = input
        self.toolUseID = toolUseID
        self.description = description
        self.blockedPath = blockedPath
    }

    /// A `control_request` line read as the request it is; nil for any other subtype.
    init?(_ line: [String: Any]) {
        guard let id = line["request_id"] as? String, let request = line["request"] as? [String: Any],
              request["subtype"] as? String == "can_use_tool" else { return nil }
        self.id = id
        tool = request["tool_name"] as? String ?? ""
        input = ClaudeCode.json(request["input"] as? [String: Any] ?? [:])
        toolUseID = request["tool_use_id"] as? String
        description = request["description"] as? String
        blockedPath = request["blocked_path"] as? String
    }

    /// The input as an object, which an allow hands back as the input to run.
    public var inputObject: [String: Any] {
        (try? JSONSerialization.jsonObject(with: Data(input.utf8))) as? [String: Any] ?? [:]
    }
}

/// Liven's answer to a request: run the call, or not, with the words the model is told; or, for the question tool,
/// run it with each question answered, by the question's text.
public enum PermissionAnswer: Equatable, Sendable {
    case allow
    case deny(String)
    case answered([String: String])
}

/// How a request is put to the user: as an ask on its tool call in the reply, the call in full and three answers,
/// Allow, Deny and Always Allow for This Movie, the last only where the call has an exact rule to keep.
public enum PermissionAsking {
    public static let word = "needs your approval"
    public static let allow = ToolChoice(id: "allow", title: "Allow", role: .default)
    public static let deny = ToolChoice(id: "deny", title: "Deny", role: .cancel)
    public static let always = ToolChoice(id: "always", title: "Always Allow for This Movie")

    /// The tools whose rule names a file, by the input key naming it.
    static let fileTools = ["Read", "Edit", "Write", "MultiEdit", "NotebookEdit"]

    /// The file a request is about: the path it is blocked on, else the one its input names.
    static func path(_ request: PermissionRequest) -> String? {
        if let blocked = request.blockedPath, !blocked.isEmpty { return blocked }
        let input = request.inputObject
        return (input["file_path"] ?? input["notebook_path"] ?? input["path"]) as? String
    }

    /// What the call would do, in full: the command it runs, the file it touches, else its input.
    public static func detail(_ request: PermissionRequest) -> String {
        if request.tool == "Bash", let command = request.inputObject["command"] as? String { return command }
        if let path = path(request) { return path }
        return request.input == "{}" ? request.tool : request.input
    }

    /// The rules that allow exactly this call again: the command for a shell call, the file for one that reads or
    /// changes a file; none for a call no rule names exactly, which is offered no Always Allow. A shell command asked
    /// about because it reaches a file outside the scene's folder is asked about again whatever its own rule says,
    /// so that one file is kept too, to read and to change, as Claude Code 2.1.325 needs for a `grep` and a `touch`.
    /// Claude Code reads a rule's path from the root when it begins with two slashes.
    public static func rules(_ request: PermissionRequest) -> [String] {
        if request.tool == "Bash" {
            guard let command = request.inputObject["command"] as? String, !command.isEmpty, !command.contains("\n") else { return [] }
            var rules = ["Bash(\(command))"]
            if let blocked = request.blockedPath, blocked.hasPrefix("/") { rules += ["Read(/\(blocked))", "Edit(/\(blocked))"] }
            return rules
        }
        if fileTools.contains(request.tool), let path = path(request), path.hasPrefix("/") {
            return ["\(request.tool)(/\(path))"]
        }
        return []
    }

    /// The ask a request is put to the user as.
    public static func ask(_ request: PermissionRequest) -> ToolAsk {
        var choices = [allow, deny]
        if !rules(request).isEmpty { choices.append(always) }
        return ToolAsk(word: word, detail: detail(request), choices: choices)
    }

    /// What a choice answers the request with, and the rules it keeps for the scene.
    public static func answer(_ request: PermissionRequest, choice: String) -> (PermissionAnswer, rules: [String]) {
        switch choice {
        case allow.id: return (.allow, [])
        case always.id: return (.allow, rules(request))
        default: return (.deny(ToolPresenting.Refusal.deniedMessage), [])
        }
    }
}

/// The requests Claude Code is waiting on an answer to, in the order they were asked. A request leaves when it is
/// answered or Claude Code withdraws it; whatever still waits when the turn stops is denied.
public struct PendingRequests: Equatable, Sendable {
    public private(set) var waiting: [PermissionRequest] = []

    public init() {}

    public mutating func ask(_ request: PermissionRequest) {
        if !waiting.contains(where: { $0.id == request.id }) { waiting.append(request) }
    }

    /// Takes the request with this id out, and says whether it was still waiting: an answer is sent only then.
    @discardableResult
    public mutating func settle(_ id: String) -> Bool {
        guard let index = waiting.firstIndex(where: { $0.id == id }) else { return false }
        waiting.remove(at: index)
        return true
    }

    /// The frames that deny every request still waiting, which then waits no more.
    public mutating func denyAll(_ message: String) -> [String] {
        defer { waiting = [] }
        return waiting.map { ClaudeCode.answer($0, .deny(message)) }
    }
}

/// `claude` running on the control channel: the frames it starts with written to its standard input, which stays open
/// for the answers to its requests until `finish` closes it; its standard output as lines, and its standard error kept
/// for when it ends without a result. Stopping it denies what still waits, then ends it.
final class ControlChannel: @unchecked Sendable {
    private let process: LineProcess
    private let lock = NSLock()
    private var pending = PendingRequests()

    init(_ executable: URL, _ arguments: [String], directory: URL, first: [String]) throws {
        process = try LineProcess(executable, arguments, directory: directory)
        for frame in first { process.send(frame) }
    }

    var lines: AsyncLineSequence<FileHandle.AsyncBytes> { process.lines }

    /// Notes a request as waiting.
    func ask(_ request: PermissionRequest) {
        lock.lock()
        pending.ask(request)
        lock.unlock()
    }

    /// Sends the answer to a request, if it still waits.
    func answer(_ request: PermissionRequest, _ answer: PermissionAnswer) {
        lock.lock()
        let waits = pending.settle(request.id)
        lock.unlock()
        if waits { process.send(ClaudeCode.answer(request, answer)) }
    }

    /// Claude Code no longer waits on this request.
    func withdraw(_ id: String) {
        lock.lock()
        pending.settle(id)
        lock.unlock()
    }

    /// Closes standard input: the result has come, so `claude` ends.
    func finish() { process.closeInput() }

    /// The turn is stopped: what still waits is denied, and `claude` is ended.
    func stop() {
        lock.lock()
        let denials = pending.denyAll(ClaudeCode.stopped)
        lock.unlock()
        for frame in denials { process.send(frame) }
        process.closeInput()
        process.stop()
    }

    func wait() -> Int32 {
        let status = process.wait()
        process.closeInput()
        return status
    }

    func ended(_ status: Int32) -> String { process.ended(status) }
}
