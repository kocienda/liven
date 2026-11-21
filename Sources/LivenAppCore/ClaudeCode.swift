// The Claude Code connection: the `claude` command on this machine, signed in as the user, run once per prompt in the
// scene's folder. It edits the scene file itself and the app's watcher redraws each change as it lands; what it says
// as it goes arrives as stream-json lines, read here into progress, a closing message or a failure. Finding `claude`,
// the environment it runs in, its arguments, its login state and its stream are plain logic, tested over recorded
// output; running it is a `Process`.

import Foundation

public enum ClaudeCode {
    /// The Anthropic auth variables taken out of `claude`'s environment, so it uses the user's own login rather than a
    /// key some other tool left in the app's environment.
    public static let authVariables = ["ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "CLAUDE_CODE_OAUTH_TOKEN"]

    /// Where to get Claude Code, for the pane's "Not installed".
    public static let homepage = URL(string: "https://claude.com/claude-code")!

    /// The `claude` to run: the one the AI pane names, when it names one that runs; else the first on the `PATH`;
    /// else `~/.local/bin/claude`, where its installer puts it, since an app opened from the Finder may not have the
    /// user's shell `PATH`. None when there is no `claude` at any of them.
    public static func find(named: String?, path: String?, home: URL, isExecutable: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }) -> URL? {
        var candidates: [String] = []
        if let named { candidates.append((named as NSString).expandingTildeInPath) }
        for directory in (path ?? "").split(separator: ":") where !directory.isEmpty {
            candidates.append(String(directory) + "/claude")
        }
        candidates.append(home.appendingPathComponent(".local/bin/claude").path)
        return candidates.first(where: isExecutable).map { URL(fileURLWithPath: $0) }
    }

    /// The `claude` this app would run now, with its settings and this process's environment.
    public static func find(_ settings: Settings) -> URL? {
        find(named: settings.claudePath, path: ProcessInfo.processInfo.environment["PATH"], home: FileManager.default.homeDirectoryForCurrentUser)
    }

    /// `environment` without the Anthropic auth variables.
    public static func environment(_ environment: [String: String]) -> [String: String] {
        environment.filter { !authVariables.contains($0.key) }
    }

    /// The arguments of one prompt: print mode with stream-json progress, edits accepted without asking, anything
    /// else that would ask denied, and the tools limited to reading and editing files and, when the checker is given,
    /// running it to check the scene and to draw a still of it. The first prompt of a document starts its session;
    /// every later one resumes it, so a document is one conversation. The prompt itself goes on standard input.
    /// `pictures` is the session's folder for frames, the ones sent with its prompts and the stills it draws, outside
    /// the scene's folder; reading in it is allowed by name. `still` is allowed with any arguments, as `check` is:
    /// an allow rule cannot hold `--out` to a folder, the command writes only a PNG, and the instructions name where.
    public static func arguments(session: UUID, resuming: Bool, systemPrompt: String, model: String?, checker: URL?, pictures: URL? = nil) -> [String] {
        var tools = ["Read", "Edit", "Write"]
        var allowed = tools
        if let pictures { allowed.append("Read(/\(pictures.path)/**)") }
        if let checker {
            tools.append("Bash")
            allowed.append("Bash(\(checker.path) check *)")
            allowed.append("Bash(\(checker.path) still *)")
        }
        var arguments = [
            "-p",
            "--output-format", "stream-json", "--verbose", "--include-partial-messages",
            "--permission-mode", "acceptEdits", "--permission-prompts", "none",
            "--strict-mcp-config",
            "--tools", tools.joined(separator: ","),
            "--allowedTools", allowed.joined(separator: ","),
            "--append-system-prompt", systemPrompt,
        ]
        arguments += resuming ? ["--resume", session.uuidString.lowercased()] : ["--session-id", session.uuidString.lowercased()]
        if let model { arguments += ["--model", model] }
        return arguments
    }

    /// What Claude Code is told beside its own system prompt: what Liven is, which file is the scene, how to name what
    /// it makes, and, once the app carries them, where the reference and the checker are and how to draw a still into
    /// the session's pictures folder and look at it.
    public static func systemPrompt(scene: URL, reference: URL?, checker: URL?, pictures: URL? = nil) -> String {
        var lines = [
            "You are working inside Liven, a macOS app that draws full-frame graphics, moving or still, from a scene file written in TOML.",
            "The user is looking at the scene `\(scene.path)` in the app, which redraws it each time the file changes. Change that file to do what the user asks; it may be empty, and then you write the scene. Keep its comments, keep it a scene the engine reads, and do not edit other files unless the user asks.",
            naming,
        ]
        if let reference { lines.append("The reference for a scene and a style is `\(reference.path)`. Read it before you write or change the scene.") }
        if let checker { lines.append("Before you finish, run `\(checker.path) check \(scene.path)` and fix whatever it reports.") }
        if let checker, let pictures {
            lines.append("To see a moment of the scene, draw it with `\(checker.path) still \(scene.path) --at <seconds> --out \(pictures.path)/<name>.png` and read the PNG. Draw stills only into `\(pictures.path)`, never beside the scene. Whenever your change is something to be seen, such as a pose, a direction or a colour, draw a still of it and read it before you finish.")
        }
        lines.append("Finish with one or two sentences saying what you changed.")
        return lines.joined(separator: "\n\n")
    }

    /// How the AI is told to name what it makes, the same through either connection.
    public static let naming = "Give every shape and group you make an `id` that says what the thing is in the scene, such as `ivory-die`, `crimson-die` or `total`: lowercase words joined by hyphens, never a letter or a number alone. A thing you find unnamed or badly named in a scene you are editing may be left as it is unless the user asks."

    /// The folder a session's frames are written to: in the temporary folder, under the session's id, so it is never
    /// beside the scene and never mistaken for part of it.
    public static func pictures(session: UUID, in temporary: URL = FileManager.default.temporaryDirectory) -> URL {
        temporary.appendingPathComponent("Liven", isDirectory: true).appendingPathComponent(session.uuidString.lowercased(), isDirectory: true)
    }

    /// Removes every session's frames: the app does so when it quits.
    public static func discardAllPictures(in temporary: URL = FileManager.default.temporaryDirectory) {
        try? FileManager.default.removeItem(at: temporary.appendingPathComponent("Liven", isDirectory: true))
    }
}

/// What `Liven.app` carries for the AI in its `Contents/Resources`: the reference for a scene and a style, and the
/// `liven` command that checks one. Neither is there when the app runs unbundled, from `swift run`.
public enum Carried {
    public static func reference(in bundle: Bundle = .main) -> URL? {
        guard let url = bundle.resourceURL?.appendingPathComponent("liven.md"), FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    public static func checker(in bundle: Bundle = .main) -> URL? {
        guard let url = bundle.resourceURL?.appendingPathComponent("liven"), FileManager.default.isExecutableFile(atPath: url.path) else { return nil }
        return url
    }
}

// MARK: - Login state

/// Where Claude Code stands on this machine: the four answers `claude auth status --json` can lead to.
public enum ClaudeCodeState: Equatable {
    case notInstalled
    case signedOut
    case signedIn(email: String?, plan: String?)
    /// `claude` is there but did not answer in time, which says nothing about whether it is signed in.
    case noAnswer

    /// Whether a prompt can be sent through it.
    public var isReady: Bool {
        if case .signedIn = self { return true }
        return false
    }

    /// The pane's one line.
    public var line: String {
        switch self {
        case .notInstalled: return "Not installed"
        case .signedOut: return "Signed out"
        case .noAnswer: return "No answer"
        case .signedIn(let email, let plan):
            var line = "Signed in"
            if let email { line += " as \(email)" }
            if let plan { line += " · \(plan.prefix(1).uppercased() + plan.dropFirst())" }
            return line
        }
    }

    /// `claude auth status --json`'s output read: signed in with the account it names, or, for `loggedIn: false` and
    /// for anything that does not read, signed out, so the pane offers Sign In rather than nothing.
    public init(status: Data) {
        guard let object = try? JSONSerialization.jsonObject(with: status) as? [String: Any], object["loggedIn"] as? Bool == true else {
            self = .signedOut
            return
        }
        self = .signedIn(email: object["email"] as? String, plan: object["subscriptionType"] as? String)
    }
}

// MARK: - The stream

/// One thing a line of Claude Code's stream-json said.
public enum ClaudeStreamEvent: Equatable {
    /// The session began: its id, and the model answering.
    case started(session: String, model: String?)
    case progress(ConnectionProgress)
    /// The request ended with this closing message.
    case finished(String)
    /// The request ended in failure, in Claude Code's words.
    case failed(String)
}

/// Reads Claude Code's stream-json output one line at a time. What it says is kept whole across the run, so each
/// `saying` is the reply so far; a tool it calls is described in a few words; the last line is the result.
public struct ClaudeStreamReader {
    private var said: [String] = []
    /// Whether text has arrived as partial messages, which the whole messages then repeat.
    private var streamed = false

    public init() {}

    public mutating func read(_ line: String) -> [ClaudeStreamEvent] {
        guard let data = line.data(using: .utf8), let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        switch object["type"] as? String {
        case "system":
            guard object["subtype"] as? String == "init", let session = object["session_id"] as? String else { return [] }
            return [.started(session: session, model: object["model"] as? String)]
        case "stream_event":
            return event(object["event"] as? [String: Any] ?? [:])
        case "assistant":
            let content = (object["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
            var events: [ClaudeStreamEvent] = []
            for item in content { events += block(item) }
            return events
        case "result":
            let text = (object["result"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if object["is_error"] as? Bool == true || object["subtype"] as? String != "success" {
                return [.failed(text.isEmpty ? Self.failure(object) : text)]
            }
            return [.finished(text.isEmpty ? said.joined(separator: "\n\n") : text)]
        default:
            return []
        }
    }

    private mutating func event(_ event: [String: Any]) -> [ClaudeStreamEvent] {
        switch event["type"] as? String {
        case "content_block_start":
            switch (event["content_block"] as? [String: Any])?["type"] as? String {
            case "thinking": return [.progress(.thinking)]
            case "text":
                streamed = true
                said.append("")
                return []
            default: return []
            }
        case "content_block_delta":
            guard let delta = event["delta"] as? [String: Any], delta["type"] as? String == "text_delta", let text = delta["text"] as? String else { return [] }
            if said.isEmpty { said.append("") }
            said[said.count - 1] += text
            return [.progress(.saying(saidSoFar))]
        default:
            return []
        }
    }

    private mutating func block(_ block: [String: Any]) -> [ClaudeStreamEvent] {
        switch block["type"] as? String {
        case "tool_use":
            return [.progress(.working(Self.describe(block["name"] as? String ?? "", block["input"] as? [String: Any] ?? [:])))]
        case "text" where !streamed:
            guard let text = block["text"] as? String, !text.isEmpty else { return [] }
            said.append(text)
            return [.progress(.saying(saidSoFar))]
        default:
            return []
        }
    }

    private var saidSoFar: String {
        said.filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    /// A tool call in a few words, naming the file by its name alone.
    static func describe(_ tool: String, _ input: [String: Any]) -> String {
        let file = (input["file_path"] as? String).map { ($0 as NSString).lastPathComponent }
        switch tool {
        case "Read": return "Reading \(file ?? "a file")"
        case "Edit": return "Editing \(file ?? "the scene")"
        case "Write": return "Writing \(file ?? "the scene")"
        case "Bash":
            let command = input["command"] as? String ?? ""
            return command.contains(" check ") ? "Checking the scene" : "Running \(command)"
        default: return "Using \(tool)"
        }
    }

    private static func failure(_ result: [String: Any]) -> String {
        switch result["subtype"] as? String {
        case "error_max_turns": return "Claude Code stopped after its limit of turns."
        case let subtype?: return "Claude Code stopped: \(subtype)."
        case nil: return "Claude Code stopped without saying why."
        }
    }
}

// MARK: - The connection

/// Claude Code as a connection. A document keeps one, and so one session: its first prompt starts it and every later
/// prompt resumes it.
@MainActor
public final class ClaudeCodeConnection: Connection {
    public let kind = AIConnectionKind.claudeCode
    public let session = UUID()
    /// The reference and the checker the app carries, named in the system prompt.
    public var reference: URL?
    public var checker: URL?
    private let settings: Settings
    /// Whether the session exists yet, so the next prompt resumes it rather than starting it again.
    private var begun = false
    /// The frames written so far, so each prompt's has its own name.
    private var frames = 0
    private var pictures: URL { ClaudeCode.pictures(session: session) }

    public init(settings: Settings = Settings(), reference: URL? = Carried.reference(), checker: URL? = Carried.checker()) {
        self.settings = settings
        self.reference = reference
        self.checker = checker
    }

    deinit {
        try? FileManager.default.removeItem(at: ClaudeCode.pictures(session: session))
    }

    /// Removes the frames this session's prompts were sent with; the document calls it when it closes, since an app
    /// that quits never runs `deinit`.
    public func discardPictures() {
        try? FileManager.default.removeItem(at: pictures)
    }

    /// Writes a prompt's frame into the session's folder and returns where; nil if it cannot be written, and the
    /// prompt then goes without it.
    private func write(_ frame: Data) -> URL? {
        frames += 1
        let url = pictures.appendingPathComponent("canvas-\(frames).png")
        do {
            try FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
            try frame.write(to: url)
            return url
        } catch {
            return nil
        }
    }

    public func send(_ request: PromptRequest, progress: @escaping @Sendable (ConnectionProgress) -> Void) async throws -> String {
        guard let claude = ClaudeCode.find(settings) else { throw ClaudeCodeConnection.notInstalled }
        let picture = request.context.frame.flatMap(write)
        // The folder is there before the session runs, so a still it draws has somewhere to land.
        try? FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
        let arguments = ClaudeCode.arguments(
            session: session, resuming: begun,
            systemPrompt: ClaudeCode.systemPrompt(scene: request.scene, reference: reference, checker: checker, pictures: pictures),
            model: settings.claudeModel, checker: checker, pictures: pictures)
        let prompt = request.context.text(before: request.prompt, picture: picture.map { .file($0) })
        var reader = ClaudeStreamReader()
        var ending: ClaudeStreamEvent?
        let run = try LineProcess(claude, arguments, directory: request.scene.deletingLastPathComponent(), input: prompt)
        try await withTaskCancellationHandler {
            for try await line in run.lines {
                for event in reader.read(line) {
                    switch event {
                    case .started(let id, _): if id == session.uuidString.lowercased() { begun = true }
                    case .progress(let step): progress(step)
                    case .finished, .failed: ending = event
                    }
                }
            }
        } onCancel: {
            run.stop()
        }
        let status = run.wait()
        try Task.checkCancellation()
        switch ending {
        case .finished(let message): return message
        case .failed(let message): throw ConnectionFailure(message)
        default: throw ConnectionFailure(run.ended(status))
        }
    }

    /// The Test button: one small request with no tools and no session kept, answered with what came back.
    public func test() async throws -> String {
        guard let claude = ClaudeCode.find(settings) else { throw ClaudeCodeConnection.notInstalled }
        var arguments = ["-p", "--output-format", "stream-json", "--verbose", "--tools", "", "--strict-mcp-config", "--no-session-persistence"]
        if let model = settings.claudeModel { arguments += ["--model", model] }
        let run = try LineProcess(claude, arguments, directory: FileManager.default.temporaryDirectory, input: "Reply with the single word: ready")
        var reader = ClaudeStreamReader()
        var model: String?
        var ending: ClaudeStreamEvent?
        try await withTaskCancellationHandler {
            for try await line in run.lines {
                for event in reader.read(line) {
                    switch event {
                    case .started(_, let name): model = name
                    case .finished, .failed: ending = event
                    case .progress: break
                    }
                }
            }
        } onCancel: {
            run.stop()
        }
        let status = run.wait()
        switch ending {
        case .finished(let message): return model.map { "\($0) answered “\(message)”" } ?? "Answered “\(message)”"
        case .failed(let message): throw ConnectionFailure(message)
        default: throw ConnectionFailure(run.ended(status))
        }
    }

    /// Where Claude Code stands now: not installed, or what `claude auth status --json` says within five seconds.
    public static func state(_ settings: Settings = Settings()) async -> ClaudeCodeState {
        guard let claude = ClaudeCode.find(settings) else { return .notInstalled }
        guard let output = await LineProcess.capture(claude, ["auth", "status", "--json"], timeout: 5) else { return .noAnswer }
        return ClaudeCodeState(status: output)
    }

    /// Sign In: `claude auth login`, which opens the browser and returns when the user is done, then the state again.
    public static func signIn(_ settings: Settings = Settings()) async -> ClaudeCodeState {
        guard let claude = ClaudeCode.find(settings) else { return .notInstalled }
        _ = await LineProcess.capture(claude, ["auth", "login"], timeout: nil)
        return await state(settings)
    }

    static let notInstalled = ConnectionFailure("Claude Code is not installed. Get it at claude.com/claude-code, or name where it is in Settings ▸ AI.")
}

/// `claude` running: its standard output as lines, its standard error kept for when it ends without a result.
final class LineProcess: @unchecked Sendable {
    private let process = Process()
    private let output = Pipe()
    private let errors = Pipe()
    private let lock = NSLock()
    private var errorText = Data()

    init(_ executable: URL, _ arguments: [String], directory: URL, input: String) throws {
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = directory
        process.environment = ClaudeCode.environment(ProcessInfo.processInfo.environment)
        let stdin = Pipe()
        process.standardInput = stdin
        process.standardOutput = output
        process.standardError = errors
        errors.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard let self else { return }
            self.lock.lock()
            self.errorText.append(data)
            self.lock.unlock()
        }
        do { try process.run() } catch { throw ConnectionFailure("Claude Code did not start: \(error.localizedDescription)") }
        stdin.fileHandleForWriting.write(Data(input.utf8))
        try? stdin.fileHandleForWriting.close()
    }

    var lines: AsyncLineSequence<FileHandle.AsyncBytes> { output.fileHandleForReading.bytes.lines }

    func stop() {
        if process.isRunning { process.terminate() }
    }

    /// Waits for it to end, once its output has, and gives its status.
    func wait() -> Int32 {
        process.waitUntilExit()
        errors.fileHandleForReading.readabilityHandler = nil
        return process.terminationStatus
    }

    /// The failure of a run that ended with no result line: the last of what it wrote to standard error.
    func ended(_ status: Int32) -> String {
        lock.lock()
        let text = String(decoding: errorText, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        lock.unlock()
        let last = text.split(separator: "\n").suffix(3).joined(separator: "\n")
        return last.isEmpty ? "Claude Code stopped without answering (exit \(status))." : last
    }

    /// A short command's standard output, or none when it does not end within `timeout` seconds, or does not start.
    static func capture(_ executable: URL, _ arguments: [String], timeout: TimeInterval?) async -> Data? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                let process = Process()
                process.executableURL = executable
                process.arguments = arguments
                process.environment = ClaudeCode.environment(ProcessInfo.processInfo.environment)
                process.standardInput = FileHandle.nullDevice
                process.standardError = FileHandle.nullDevice
                let output = Pipe()
                process.standardOutput = output
                let timedOut = Flag()
                do { try process.run() } catch {
                    continuation.resume(returning: nil)
                    return
                }
                if let timeout {
                    DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                        if process.isRunning {
                            timedOut.set()
                            process.terminate()
                        }
                    }
                }
                let data = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                continuation.resume(returning: timedOut.isSet ? nil : data)
            }
        }
    }
}

/// A flag one thread sets and another reads.
private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    func set() { lock.lock(); value = true; lock.unlock() }
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return value }
}
