// A shoot run by Liven's agent: the command hands the agent a checked shoot file, the agent conducts it and films its
// perform phase, and writes the bundle with its pictures.
//
// The agent serves one request at a time, so a shoot is never one long call: `shoot` starts it on a thread of its own
// and answers at once, `shoot.wait` answers within a short wait whether it has ended and how, and `shoot.cancel` asks it
// to stop, which a command interrupted between waits sends. The verbs:
//
//     shoot        {file, beats?, out} -> {id}     conducts the shoot file at `file` (absolute), its movie's beats
//                                                  resolved by the command, into the bundle `out` (absolute); refused
//                                                  while another runs, and for a shoot that films without the grant
//     shoot.wait   {timeoutMs} -> {done, summary?, failed?}
//                                                  `done: false` while it runs; once ended, the line the command prints
//                                                  as `summary`, or `failed: {phase, reason}`, told once
//     shoot.cancel {}                              the running shoot stops within a slice, quitting its subject
//
// The pictures are filmed by `RecorderFilming` into `<out>.recording/` beside the bundle, and carried into it as
// `frames/` (and the movie, where the shoot asks for one) when the bundle is written whole.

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

    public func start(subject: Hello, window: WindowState) throws {
        try? FileManager.default.removeItem(at: staging)
        let settings = RecorderSettings(bundleID: subject.bundleID, windows: window.windows, filter: pictures.filter,
                                        cursor: pictures.cursor, shadow: pictures.shadow)
        let made = Recorder(settings: settings, folder: frames)
        do {
            try blocking { try await made.start() }
        } catch {
            _ = try? blocking { await made.stop() }
            try? FileManager.default.removeItem(at: staging)
            throw error
        }
        recorder = made
    }

    public func performStarted() { performHost = Recorder.hostNow }

    public func stop() throws -> ShootRecord.Pictures {
        guard let recorder else { throw RecorderError("the recorder was never started") }
        self.recorder = nil
        let recording = try blocking { await recorder.stop() }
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

/// The agent's three shoot verbs, over one shoot at a time.
public final class AgentShoots: @unchecked Sendable {
    /// Reads and checks the shoot file at `file` with its movie's beats; a problem is thrown in the words the command's
    /// check prints.
    public typealias Reader = (_ file: URL, _ beats: [String: Double]?) throws -> ShootSpec
    /// What films a shoot whose pictures are `pictures`, into `staging`.
    public typealias Filmer = (_ pictures: ShootSpec.Pictures, _ staging: URL) -> ShootFilming
    /// The conductor for a spec.
    public typealias Maker = (ShootSpec) -> Conductor

    private let read: Reader
    private let grants: () -> AgentGrants
    private let film: Filmer
    private let make: Maker
    private let lock = NSLock()
    private let ended = NSCondition()
    private var running: Conductor?
    private var outcome: [String: Any]?

    public init(read: @escaping Reader, grants: @escaping () -> AgentGrants, film: @escaping Filmer,
                make: @escaping Maker = { Conductor(spec: $0) }) {
        self.read = read
        self.grants = grants
        self.film = film
        self.make = make
    }

    /// Whether a shoot is running or has an outcome not yet told: the agent is not idle while one is.
    public var isBusy: Bool { lock.withLock { running != nil || outcome != nil } }

    /// The answer to `method`, or nil for a verb that is not a shoot's.
    public func answer(_ method: String, _ fields: [String: Any]) -> Result<Any, WireError>? {
        switch method {
        case "shoot": return start(fields)
        case "shoot.wait": return wait(fields)
        case "shoot.cancel":
            lock.withLock { running }?.cancel()
            return .success([String: Any]())
        default: return nil
        }
    }

    private func start(_ fields: [String: Any]) -> Result<Any, WireError> {
        guard let path = fields["file"] as? String, path.hasPrefix("/"),
              let out = fields["out"] as? String, out.hasPrefix("/") else {
            return .failure(.failed("shoot", "shoot gives `file` and `out`, each an absolute path"))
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
        let bundle = URL(fileURLWithPath: out)
        if let pictures = spec.pictures {
            conductor.filming = film(pictures, ShootPictures.staging(for: bundle))
        }
        let taken: Bool = lock.withLock {
            guard running == nil, outcome == nil else { return false }
            running = conductor
            return true
        }
        guard taken else { return .failure(.failed("shoot", "the agent is already running a shoot", name: "Busy")) }
        let thread = Thread { [self] in
            let told = AgentShoots.conduct(conductor, bundle: bundle)
            ended.lock()
            lock.withLock {
                running = nil
                outcome = told
            }
            ended.broadcast()
            ended.unlock()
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
        ended.lock()
        defer { ended.unlock() }
        while true {
            let state: (Bool, [String: Any]?) = lock.withLock {
                if let told = outcome {
                    outcome = nil
                    return (true, told)
                }
                return (running != nil, nil)
            }
            if let told = state.1 { return .success(told.merging(["done": true]) { a, _ in a }) }
            guard state.0 else { return .failure(.failed("shoot.wait", "no shoot is running", name: "NoShoot")) }
            if !ended.wait(until: deadline) { return .success(["done": false]) }
        }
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

    /// The same over any client of an agent's shoot verbs.
    public static func conduct(on client: WireClient, file: URL, beats: [String: Double]?, out: URL,
                               cancelled: () -> Bool) throws -> [String: Any] {
        var fields: [String: Any] = ["file": file.path, "out": out.path]
        if let beats { fields["beats"] = beats }
        do {
            _ = try client.call("shoot", fields, timeout: callTimeout)
        } catch {
            throw ShootFailure(phase: "launch", reason: AgentClient.message(error))
        }
        var told = false
        while true {
            if !told, cancelled() {
                told = true
                _ = try? client.call("shoot.cancel", timeout: callTimeout)
            }
            let answer = try client.call("shoot.wait", ["timeoutMs": shootWaitMs], timeout: callTimeout)
            guard let o = answer as? [String: Any], o["done"] as? Bool == true else { continue }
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
