// A shoot run by Liven's agent: the command hands the agent a checked shoot file, the agent conducts it and films its
// perform phase, and writes the bundle with its pictures.
//
// The agent serves one request at a time, so a shoot is never one long call: `shoot` starts it on a thread of its own
// and answers at once, `shoot.wait` answers within a short wait whether it has ended and how, and `shoot.cancel` asks it
// to stop, which a command interrupted between waits sends. The verbs:
//
//     shoot         {file, beats?, out} -> {id}    conducts the shoot file at `file` (absolute), its movie's beats
//                                                  resolved by the command, into the bundle `out` (absolute); refused
//                                                  while another runs, for a shoot that films without the grant, and
//                                                  where `out` is a folder that is not a shoot bundle
//     shoot.wait    {timeoutMs} -> {done, summary?, failed?, spawn?}
//                                                  `done: false` while it runs; once ended, the line the command prints
//                                                  as `summary`, or `failed: {phase, reason}`, told once; `spawn`, the
//                                                  processes the shoot asks the command to start, each told once
//     shoot.spawned {token, pid?, error?}          a process asked for was started, with its pid, or could not be
//     shoot.exited  {token, signalled, status}     a process the command started has ended, and how
//     shoot.cancel  {}                             the running shoot stops within a slice, quitting its subject
//
// The agent never starts a process of the shoot's own: the setup program and a `command` subject would run as the
// agent's, holding its grants. It asks the command that sent `shoot` to start them, through `spawn` (`Spawn.swift`), and
// the command reports each one's pid and its end. An app the shoot opens through LaunchServices is its own responsible
// process, so the agent opens it itself.
//
// A shoot belongs to the connection that started it. When that connection closes, the shoot is cancelled, which quits
// its subject and releases anything held, and its outcome is not kept, since no one is left to be told it; an outcome
// that was never asked for is dropped when the next shoot starts. Neither keeps the agent busy.
//
// The pictures are filmed by `RecorderFilming` into `<out>.recording/` beside the bundle, and carried into it as
// `frames/` (and the movie, where the shoot asks for one) when the bundle is written whole.

import Darwin
import Foundation

/// The bundle's `pictures` object, made from a recording.
public enum ShootPictures {
    /// The frames' folder in a bundle.
    public static let folder = "frames"
    /// The staging folder a shoot's pictures are filmed into, beside its bundle.
    public static func staging(for bundle: URL) -> URL {
        bundle.deletingLastPathComponent().appendingPathComponent(bundle.lastPathComponent + ".recording")
    }

    /// `pictures` for `recording`, whose perform started `offset` seconds after the recording did: every time in
    /// perform seconds, the window's top-left in captured pixels as `origin`, and `movie` the movie's file or null.
    public static func object(_ recording: Recording, offset: Double, movie: String?) -> [String: Any] {
        var raw = recording.raw
        raw["frames"] = recording.frames.map { ["file": $0.file, "time": $0.time - offset] as [String: Any] }
        raw["events"] = (raw["events"] as? [[String: Any]] ?? []).map { event -> [String: Any] in
            var e = event
            if let time = e["time"] as? Double { e["time"] = time - offset }
            return e
        }
        raw.removeValue(forKey: "origin")
        raw["start"] = -offset
        raw["folder"] = folder
        // The window as read from the picture; a recording without it says where its content stands, which is the
        // window only where the window was filmed without its shadow.
        if let window = recording.window {
            raw["origin"] = [window.x, window.y]
        } else {
            let content = recording.content ?? Rect(x: 0, y: 0, w: 0, h: 0)
            raw["origin"] = [content.x * recording.scale, content.y * recording.scale]
        }
        raw["movie"] = movie ?? NSNull()
        return raw
    }

    /// The frames a perform-aligned movie is made of: each frame at or after perform's start at its perform time, the
    /// last one before it standing at 0, so the movie's first frame shows what the window showed as perform began.
    public static func movieFrames(_ frames: [Recording.Frame], offset: Double) -> [Recording.Frame] {
        let timed = frames.map { Recording.Frame(file: $0.file, time: $0.time - offset) }.sorted { $0.time < $1.time }
        var out = timed.filter { $0.time >= 0 }
        if let before = timed.last(where: { $0.time < 0 }), out.first?.time ?? 1 > 0 {
            out.insert(Recording.Frame(file: before.file, time: 0), at: 0)
        }
        return out
    }
}

/// Films a shoot with the recorder: one stream of the subject as `window.get` gave it, started before perform and
/// stopped after it, its frames in `staging/frames`, and a movie of them written by `writeMovie` where one is asked for.
@available(macOS 14.0, *)
public final class RecorderFilming: ShootFilming, @unchecked Sendable {
    /// Writes `frames` (PNG files and their perform times) as a movie in `format` at `fps` into `folder`, answering
    /// the file's name. The agent hands in the engine's writer, which this module does not link.
    public typealias MovieWriter = (_ frames: [(url: URL, time: Double)], _ fps: Double, _ format: String,
                                    _ folder: URL) throws -> String

    /// Why a shoot stops when a person stops its recording from the menu bar.
    public static let stoppedByUser = Recording.stoppedByUserReason

    public let pictures: ShootSpec.Pictures
    public let staging: URL
    private let writeMovie: MovieWriter?
    private var recorder: Recorder?
    private var performHost: Double?

    public init(pictures: ShootSpec.Pictures, staging: URL, writeMovie: MovieWriter?) {
        self.pictures = pictures
        self.staging = staging
        self.writeMovie = writeMovie
    }

    var frames: URL { staging.appendingPathComponent(ShootPictures.folder) }

    public func start(subject: Hello, window: WindowState, pid: Int32?, stop: @escaping (String) -> Void) throws {
        try? FileManager.default.removeItem(at: staging)
        let settings = RecorderSettings(bundleID: subject.bundleID, pid: pid, windows: window.windows,
                                        filter: pictures.filter, cursor: pictures.cursor, shadow: pictures.shadow)
        let made = Recorder(settings: settings, folder: frames)
        let told = UncheckedBox(stop)
        made.onUserStop = { told.value(RecorderFilming.stoppedByUser) }
        do {
            try blocking { try await made.start() }
        } catch {
            _ = try? blocking { await made.stop() }
            try? FileManager.default.removeItem(at: staging)
            throw error
        }
        recorder = made
    }

    public func performStarted(at host: Double) { performHost = host }

    public func stop() throws -> ShootRecord.Pictures {
        guard let recorder else { throw RecorderError("the recorder was never started") }
        self.recorder = nil
        let recording = try blocking { await recorder.stop() }
        if recording.stoppedByUser { throw RecorderError(Self.stoppedByUser) }
        let offset = (performHost ?? recording.origin) - recording.origin
        var files: [(from: URL, name: String)] = [(frames, ShootPictures.folder)]
        var movie: String?
        if let format = pictures.movie, let writeMovie {
            let chosen = ShootPictures.movieFrames(recording.frames, offset: offset)
            let name = try writeMovie(chosen.map { (frames.appendingPathComponent($0.file), $0.time) }, pictures.fps,
                                      format, staging)
            files.append((staging.appendingPathComponent(name), name))
            movie = name
        }
        return ShootRecord.Pictures(object: ShootPictures.object(recording, offset: offset, movie: movie), files: files)
    }

    public func abandon() {
        if let recorder { _ = try? blocking { await recorder.stop() } }
        recorder = nil
        try? FileManager.default.removeItem(at: staging)
    }
}

/// A value carried across a `@Sendable` boundary that the caller keeps safe.
final class UncheckedBox<T>: @unchecked Sendable {
    let value: T
    init(_ value: T) { self.value = value }
}

/// Runs `work` to its end from a thread that may block, as the conductor's is.
func blocking<T>(_ work: @escaping @Sendable () async throws -> T) throws -> T {
    let box = BlockingBox<T>()
    let done = DispatchSemaphore(value: 0)
    Task {
        do { box.result = .success(try await work()) } catch { box.result = .failure(error) }
        done.signal()
    }
    done.wait()
    return try box.result!.get()
}

private final class BlockingBox<T>: @unchecked Sendable {
    var result: Result<T, Error>?
}

/// The agent's shoot verbs, over one shoot at a time.
public final class AgentShoots: @unchecked Sendable {
    /// Reads and checks the shoot file at `file` with its movie's beats; a problem is thrown in the words the command's
    /// check prints.
    public typealias Reader = (_ file: URL, _ beats: [String: Double]?) throws -> ShootSpec
    /// What films a shoot whose pictures are `pictures`, into `staging`.
    public typealias Filmer = (_ pictures: ShootSpec.Pictures, _ staging: URL) -> ShootFilming
    /// The conductor for a spec.
    public typealias Maker = (ShootSpec) -> Conductor

    /// How long the command is given to start a process the shoot asks of it.
    public static let spawnTimeout: Double = 10
    /// Why a shoot stops when the connection that started it closes.
    public static let clientGone = "the command that started the shoot went away"

    private let read: Reader
    private let grants: () -> AgentGrants
    private let film: Filmer
    private let make: Maker
    /// Guards everything below, and is signalled whenever any of it changes.
    private let state = NSCondition()
    private var running: Conductor?
    private var outcome: [String: Any]?
    /// The connection that started the running shoot has closed.
    private var abandoned = false
    private var nextToken = 1
    /// Processes asked for and not yet handed to the command.
    private var pending: [(token: Int, request: SpawnRequest)] = []
    /// What the command said of each process asked for: its pid, or why it could not start it.
    private var started: [Int: Result<Int32, WireError>] = [:]
    /// How each process the command started ended, as it reported.
    fileprivate var exits: [Int: SpawnExit] = [:]

    public init(read: @escaping Reader, grants: @escaping () -> AgentGrants, film: @escaping Filmer,
                make: @escaping Maker = { Conductor(spec: $0) }) {
        self.read = read
        self.grants = grants
        self.film = film
        self.make = make
    }

    /// Whether a shoot is running: the agent is not idle while one is.
    public var isBusy: Bool { state.withLock { running != nil } }

    /// The answer to `method`, or nil for a verb that is not a shoot's.
    public func answer(_ method: String, _ fields: [String: Any]) -> Result<Any, WireError>? {
        switch method {
        case "shoot": return start(fields)
        case "shoot.wait": return wait(fields)
        case "shoot.spawned": return spawned(fields)
        case "shoot.exited": return exited(fields)
        case "shoot.cancel":
            state.withLock { running }?.cancel()
            return .success([String: Any]())
        default: return nil
        }
    }

    /// The connection the agent was serving has closed: a shoot it started is cancelled, and its outcome, which no one
    /// is left to be told, is not kept.
    public func clientClosed() {
        let conductor: Conductor? = state.withLock {
            outcome = nil
            guard let running else { return nil }
            abandoned = true
            state.broadcast()
            return running
        }
        conductor?.cancel(reason: Self.clientGone)
    }

    /// Stops the running shoot, as the agent does before it ends, and waits up to `within` seconds for it to have
    /// quit its subject, released what it held and removed its staging; whether it did.
    @discardableResult
    public func shutdown(within: Double) -> Bool {
        let deadline = Date().addingTimeInterval(within)
        state.lock()
        defer { state.unlock() }
        running?.cancel(reason: "Liven's agent is quitting")
        while running != nil {
            if !state.wait(until: deadline) { return false }
        }
        return true
    }

    private func start(_ fields: [String: Any]) -> Result<Any, WireError> {
        guard let path = fields["file"] as? String, path.hasPrefix("/"),
              let out = fields["out"] as? String, out.hasPrefix("/") else {
            return .failure(.failed("shoot", "shoot gives `file` and `out`, each an absolute path"))
        }
        let bundle = URL(fileURLWithPath: out)
        if FileManager.default.fileExists(atPath: bundle.path), !ShootRecord.isBundle(bundle) {
            return .failure(.failed("shoot", "\(bundle.path) is there and is not a shoot bundle: a shoot replaces only "
                + "a bundle of its own", name: "ShootError"))
        }
        let beats = (fields["beats"] as? [String: Any])?.compactMapValues { ShootSpec.number($0) }
        let spec: ShootSpec
        do {
            spec = try read(URL(fileURLWithPath: path), beats)
        } catch {
            return .failure(.failed("shoot", "\(error)", name: "ShootError"))
        }
        if spec.pictures != nil, !grants().screenRecording {
            return .failure(.failed("shoot", AgentShoots.noGrant, name: "NoGrant"))
        }
        if spec.subject.adapter == .system, !grants().accessibility {
            return .failure(.failed("shoot", AgentShoots.noAccessibility, name: "NoGrant"))
        }
        let conductor = make(spec)
        conductor.spawner = CommandSpawner(shoots: self)
        if let pictures = spec.pictures {
            conductor.filming = film(pictures, ShootPictures.staging(for: bundle))
        }
        let taken: Bool = state.withLock {
            guard running == nil else { return false }
            // An outcome from before that no one asked for is dropped: this connection did not start that shoot.
            outcome = nil
            abandoned = false
            pending = []
            started = [:]
            exits = [:]
            running = conductor
            return true
        }
        guard taken else { return .failure(.failed("shoot", "the agent is already running a shoot", name: "Busy")) }
        let thread = Thread { [self] in
            let told = AgentShoots.conduct(conductor, bundle: bundle)
            state.withLock {
                running = nil
                outcome = abandoned ? nil : told
                state.broadcast()
            }
        }
        thread.name = "liven.agent.shoot"
        thread.start()
        return .success(["id": conductor.id])
    }

    /// The words a shoot that films without the Screen Recording grant is refused with, before anything is launched.
    public static let noGrant = "Liven's agent has no Screen Recording grant, which filming a shoot takes: run "
        + "`liven grants --request`, or write `pictures = false` in the shoot file to keep no pictures"

    /// The words a system shoot is refused with when the agent lacks Accessibility, before anything is launched.
    public static let noAccessibility = "Liven's agent has no Accessibility grant, which driving an app that knows "
        + "nothing of Liven takes: run `liven grants --request`"

    /// Runs the shoot to its end and writes its bundle, answering what `shoot.wait` tells of it.
    static func conduct(_ conductor: Conductor, bundle: URL) -> [String: Any] {
        // Whatever the shoot came to, nothing of its pictures is left outside the bundle.
        defer { try? FileManager.default.removeItem(at: ShootPictures.staging(for: bundle)) }
        do {
            let record = try conductor.run()
            do {
                try record.write(to: bundle)
            } catch {
                return ["failed": ["phase": "write", "reason": "\(bundle.path): \(error)"]]
            }
            return ["summary": record.summary(bundle: bundle)]
        } catch let failure as ShootFailure {
            return ["failed": ["phase": failure.phase, "reason": failure.reason]]
        } catch {
            return ["failed": ["phase": "shoot", "reason": "\(error)"]]
        }
    }

    private func wait(_ fields: [String: Any]) -> Result<Any, WireError> {
        let ms = ShootSpec.number(fields["timeoutMs"]) ?? 250
        let deadline = Date().addingTimeInterval(min(max(ms, 0), 5000) / 1000)
        state.lock()
        defer { state.unlock() }
        while true {
            if let told = outcome {
                outcome = nil
                return .success(told.merging(["done": true]) { a, _ in a })
            }
            if !pending.isEmpty {
                let handed = pending.map { entry -> [String: Any] in
                    var raw = entry.request.raw
                    raw["token"] = entry.token
                    return raw
                }
                pending = []
                return .success(["done": false, "spawn": handed])
            }
            guard running != nil else { return .failure(.failed("shoot.wait", "no shoot is running", name: "NoShoot")) }
            if !state.wait(until: deadline) { return .success(["done": false]) }
        }
    }

    private func spawned(_ fields: [String: Any]) -> Result<Any, WireError> {
        guard let token = ShootSpec.number(fields["token"]).map({ Int($0) }) else {
            return .failure(.failed("shoot.spawned", "shoot.spawned gives the `token` it was handed"))
        }
        let told: Result<Int32, WireError>
        if let pid = ShootSpec.number(fields["pid"]), pid > 0 {
            told = .success(Int32(pid))
        } else {
            told = .failure(.failed("spawn", fields["error"] as? String ?? "the command started nothing"))
        }
        state.withLock {
            started[token] = told
            state.broadcast()
        }
        return .success([String: Any]())
    }

    private func exited(_ fields: [String: Any]) -> Result<Any, WireError> {
        guard let token = ShootSpec.number(fields["token"]).map({ Int($0) }),
              let status = ShootSpec.number(fields["status"]) else {
            return .failure(.failed("shoot.exited", "shoot.exited gives the `token` and the `status`"))
        }
        state.withLock {
            exits[token] = SpawnExit(signalled: fields["signalled"] as? Bool ?? false, status: Int32(status))
            state.broadcast()
        }
        return .success([String: Any]())
    }

    /// Asks the command for `request` and waits, within `spawnTimeout`, for its pid.
    fileprivate func spawn(_ request: SpawnRequest) throws -> ShootProcess {
        let deadline = Date().addingTimeInterval(Self.spawnTimeout)
        state.lock()
        defer { state.unlock() }
        let token = nextToken
        nextToken += 1
        pending.append((token, request))
        state.broadcast()
        while started[token] == nil {
            if abandoned { throw LaunchError("the command that started the shoot is gone, so nothing can be started") }
            if !state.wait(until: deadline) {
                pending.removeAll { $0.token == token }
                throw LaunchError("the command did not start \(request.program) within \(Int(Self.spawnTimeout)) s")
            }
        }
        switch started[token]! {
        case .success(let pid): return CommandProcess(shoots: self, token: token, pid: pid)
        case .failure(let error): throw LaunchError(error.message)
        }
    }

    fileprivate func exit(of token: Int) -> SpawnExit? { state.withLock { exits[token] } }

    /// Whether the command that started the running shoot has gone, so no report of a process's end will come.
    fileprivate var commandGone: Bool { state.withLock { abandoned } }
}

/// The agent's spawner: each process is started by the command that sent `shoot`, never by the agent.
private final class CommandSpawner: ShootSpawner, @unchecked Sendable {
    weak var shoots: AgentShoots?

    init(shoots: AgentShoots) { self.shoots = shoots }

    func spawn(_ request: SpawnRequest) throws -> ShootProcess {
        guard let shoots else { throw LaunchError("the agent's shoot is gone") }
        return try shoots.spawn(request)
    }
}

/// A process the command started for the agent. Its end is as the command reported it; a process whose command has
/// gone is asked of the kernel, since no report will come. A signal is sent by the agent itself, which runs as the same
/// user, so a process is ended even when the command that started it is gone.
private final class CommandProcess: ShootProcess, @unchecked Sendable {
    weak var shoots: AgentShoots?
    let token: Int
    let pid: Int32

    init(shoots: AgentShoots, token: Int, pid: Int32) {
        self.shoots = shoots
        self.token = token
        self.pid = pid
    }

    var exit: SpawnExit? {
        guard let shoots else { return SpawnExit(signalled: false, status: -1) }
        if let told = shoots.exit(of: token) { return told }
        // The command reaps its child before it reports the end, so a pid gone is an end still to be told, unless the
        // command itself is gone: then no report will come, and the end is the kernel's word alone.
        if shoots.commandGone, kill(pid, 0) != 0, errno == ESRCH { return SpawnExit(signalled: false, status: -1) }
        return nil
    }

    func signal(_ number: Int32) {
        if shoots?.exit(of: token) == nil { kill(pid, number) }
    }
}

extension AgentClient {
    /// How long a `shoot.wait` waits in the agent before answering that the shoot still runs.
    public static let shootWaitMs = 250

    /// Has the agent conduct the shoot file at `file` into `out`, waiting for its end; `cancelled` is asked between
    /// waits, and once it says so the agent is told to stop. Answers the summary line; a failed shoot throws its
    /// `ShootFailure`.
    public func shoot(file: URL, beats: [String: Double]?, out: URL, cancelled: () -> Bool) throws -> [String: Any] {
        try AgentClient.conduct(on: client, file: file, beats: beats, out: out, cancelled: cancelled)
    }

    /// The same over any client of an agent's shoot verbs. Each process the shoot asks for is started here by
    /// `spawner`, with this process's environment and its output on this process's stderr, and its pid and its end
    /// told to the agent; any still running when the shoot ends is ended.
    public static func conduct(on client: WireClient, file: URL, beats: [String: Double]?, out: URL,
                               spawner: ShootSpawner = LocalSpawner(), cancelled: () -> Bool) throws -> [String: Any] {
        var fields: [String: Any] = ["file": file.path, "out": out.path]
        if let beats { fields["beats"] = beats }
        do {
            _ = try client.call("shoot", fields, timeout: callTimeout)
        } catch {
            throw ShootFailure(phase: "launch", reason: AgentClient.message(error))
        }
        var children: [Int: ShootProcess] = [:]
        var reported: Set<Int> = []
        defer { for child in children.values where child.isRunning { child.end(within: 0) } }
        var told = false
        while true {
            if !told, cancelled() {
                told = true
                _ = try? client.call("shoot.cancel", timeout: callTimeout)
            }
            for (token, child) in children where !reported.contains(token) {
                guard let exit = child.exit else { continue }
                reported.insert(token)
                _ = try client.call("shoot.exited", ["token": token, "signalled": exit.signalled, "status": exit.status],
                                    timeout: callTimeout)
            }
            let answer = try client.call("shoot.wait", ["timeoutMs": shootWaitMs], timeout: callTimeout)
            guard let o = answer as? [String: Any] else { continue }
            for raw in o["spawn"] as? [[String: Any]] ?? [] {
                guard let token = ShootSpec.number(raw["token"]).map({ Int($0) }) else { continue }
                var said: [String: Any] = ["token": token]
                if let request = SpawnRequest(raw) {
                    do {
                        let child = try spawner.spawn(request)
                        children[token] = child
                        said["pid"] = child.pid
                    } catch {
                        said["error"] = "\(error)"
                    }
                } else {
                    said["error"] = "the agent asked for a process the command cannot read"
                }
                _ = try client.call("shoot.spawned", said, timeout: callTimeout)
            }
            guard o["done"] as? Bool == true else { continue }
            if let failed = o["failed"] as? [String: Any] {
                throw ShootFailure(phase: failed["phase"] as? String ?? "shoot", reason: failed["reason"] as? String ?? "")
            }
            return o["summary"] as? [String: Any] ?? [:]
        }
    }

    /// A wire error's own message, without the method it came back from.
    static func message(_ error: Error) -> String {
        if let wire = error as? WireError, case .failed(_, let message, _) = wire { return message }
        return "\(error)"
    }
}
