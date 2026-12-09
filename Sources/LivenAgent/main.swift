// LivenAgent: the windowless app inside Liven.app that holds Liven's grants and, for a shoot, records.
//
// It is opened through LaunchServices by the command (`LivenShoot`'s `AgentClient`), so macOS takes it for its own
// responsible process and charges its requests to `com.kocienda.liven.agent` rather than to whatever started the
// command. It serves `LivenAgent.socket` until it is told to quit or has had nothing to do for `LivenAgent.idleSeconds`.
// A second agent that finds one already answering ends at once. `LivenShoot`'s `Agent.swift` states the verbs.
// A shoot is run by the three verbs of `LivenShoot`'s `AgentShoot.swift`: `shoot`, `shoot.wait` and `shoot.cancel`.
// The agent never starts a process of a shoot's own: the command that asked starts each one, so nothing runs under the
// agent's grants but the agent (`LivenShoot`'s `Spawn.swift`). Whichever way the agent ends, by `quit`, by its idle
// timer or by a signal, a shoot it is running is stopped first, which quits its subject, releases any key or button held
// and removes its staging folder.

import AppKit
import ApplicationServices
import Foundation
import LivenKit
import LivenShoot

/// What macOS sees of this process's grants now.
func grantsNow() -> AgentGrants {
    let trusted = AXIsProcessTrusted()
    return AgentGrants(screenRecording: CGPreflightScreenCaptureAccess(), accessibility: trusted,
                       accessibilityAnswers: trusted ? accessibilityAnswers() : nil)
}

/// Whether an Accessibility read of another app answers: the role of the Dock's application element, the one app every
/// session runs. macOS refuses the read with `apiDisabled` where it does not honor this process's grant.
func accessibilityAnswers() -> Bool {
    guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
        return false
    }
    var role: CFTypeRef?
    let error = AXUIElementCopyAttributeValue(AXUIElementCreateApplication(dock.processIdentifier),
                                              kAXRoleAttribute as CFString, &role)
    return error == .success
}

/// The bundle id, or else the path, of the process macOS charges this one's requests to. The call is private, so it is
/// looked up by name and only reported; a Mac without it answers with this process.
func responsible() -> String {
    typealias Responsible = @convention(c) (pid_t) -> pid_t
    var pid = getpid()
    if let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid") {
        pid = unsafeBitCast(symbol, to: Responsible.self)(getpid())
    }
    let app = NSRunningApplication(processIdentifier: pid)
    return app?.bundleIdentifier ?? app?.executableURL?.path ?? "pid \(pid)"
}

final class Agent: @unchecked Sendable {
    private let lock = NSLock()
    private var lastHeard = Date()
    private var busy = 0
    private var server: WireServer?
    private let shoots = AgentShoots(
        read: { file, beats in
            let values = try SceneFile(contentsOf: file).values
            let (spec, problems) = ShootSpec.read(values, file: file, beats: beats)
            guard let spec, problems.isEmpty else {
                throw RecorderError(problems.map { "\(file.path): \($0)" }.joined(separator: "\n"))
            }
            return spec
        },
        grants: grantsNow,
        film: { pictures, staging in
            guard #available(macOS 14.0, *) else { return Unfilmed() }
            return RecorderFilming(pictures: pictures, staging: staging) { frames, fps, name, folder in
                guard let format = MovieFormat(rawValue: name) else { throw RecorderError("no movie format \(name)") }
                let file = "pictures.\(format.fileExtension)"
                try RecordedMovie.write(frames: frames, fps: fps, to: folder.appendingPathComponent(file), format: format)
                return file
            }
        })

    func start() throws {
        try LivenAgent.makeFolder()
        server = try WireServer(path: LivenAgent.socket, admit: { AgentPeer.refusal($0) },
                                onClose: { [unowned self] in self.shoots.clientClosed() }) { [unowned self] method, fields in
            self.heard()
            return self.answer(method, fields)
        }
        Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [unowned self] _ in
            if self.idle() > LivenAgent.idleSeconds { self.end() }
        }
    }

    private func heard() {
        lock.lock()
        lastHeard = Date()
        lock.unlock()
    }

    private func idle() -> Double {
        lock.lock()
        defer { lock.unlock() }
        return busy > 0 || shoots.isBusy ? 0 : Date().timeIntervalSince(lastHeard)
    }

    private func answer(_ method: String, _ fields: [String: Any]) -> Result<Any, WireError> {
        if let told = shoots.answer(method, fields) { return told }
        switch method {
        case "hello":
            let hello = AgentHello(agent: Bundle.main.bundleIdentifier ?? "none", path: Bundle.main.bundlePath,
                                   pid: Int(getpid()), responsible: responsible(), busy: shoots.isBusy)
            return .success(hello.raw)
        case "grants":
            return .success(grantsNow().raw)
        case "request":
            guard let name = fields["grant"] as? String, let grant = AgentGrants.Grant(rawValue: name) else {
                let names = AgentGrants.Grant.allCases.map(\.rawValue).joined(separator: " or ")
                return .failure(.failed(method, "request names a grant, \(names)"))
            }
            // The system's request asks from the main thread, as an app's would.
            DispatchQueue.main.sync {
                switch grant {
                case .screenRecording:
                    _ = CGRequestScreenCaptureAccess()
                case .accessibility:
                    let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
                    _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
                }
            }
            return .success(grantsNow().raw)
        case "quit":
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.end() }
            return .success([String: Any]())
        case "record":
            return record(fields)
        default:
            return .failure(.failed(method, "the agent has no verb \(method)"))
        }
    }

    /// `record`: films a subject for a time into a folder, as `AgentRecord` states, and answers the recording.
    private func record(_ fields: [String: Any]) -> Result<Any, WireError> {
        let asked: AgentRecord
        do { asked = try AgentRecord(fields) } catch { return .failure(.failed("record", "\(error)")) }
        let folder = URL(fileURLWithPath: asked.out)
        let framesFolder = folder.appendingPathComponent(AgentRecord.framesFolder)
        // A recording is never idle time, however long it runs.
        lock.withLock { busy += 1 }
        defer {
            lock.withLock { busy -= 1 }
            heard()
        }
        var result: Result<Recording, Error> = .failure(RecorderError("the recording did not end"))
        let done = DispatchSemaphore(value: 0)
        Task {
            do {
                guard #available(macOS 14.0, *) else { throw RecorderError("recording needs macOS 14") }
                result = .success(try await Recorder.record(asked.settings, into: framesFolder, seconds: asked.seconds))
            } catch {
                result = .failure(error)
            }
            done.signal()
        }
        done.wait()
        do {
            let recording = try result.get()
            if recording.stoppedByUser { throw RecorderError(Recording.stoppedByUserReason) }
            var raw = recording.raw
            if let name = asked.movie, let format = MovieFormat(rawValue: name) {
                let movie = folder.appendingPathComponent("recording.\(format.fileExtension)")
                try RecordedMovie.write(frames: recording.frames.map { (framesFolder.appendingPathComponent($0.file), $0.time) },
                                        fps: asked.fps, to: movie, format: format)
                raw["movie"] = movie.lastPathComponent
            }
            raw["frameFolder"] = AgentRecord.framesFolder
            let data = try JSONSerialization.data(withJSONObject: raw, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: folder.appendingPathComponent(AgentRecord.fileName))
            return .success(raw)
        } catch {
            return .failure(.failed("record", "\(error)"))
        }
    }

    /// How long a shoot running when the agent ends is given to stop: its subject's `quit` and exit, and its staging.
    static let shutdownWait: Double = 20

    /// Stops a running shoot, stops serving, off the server's own thread, and ends.
    func end() {
        DispatchQueue.global().async {
            self.shoots.shutdown(within: Agent.shutdownWait)
            self.server?.stop()
            exit(0)
        }
    }
}

/// The filming of a Mac too old to record, which refuses to start.
final class Unfilmed: ShootFilming {
    func start(subject: Hello, window: WindowState, pid: Int32?, stop: @escaping (String) -> Void) throws {
        throw RecorderError("recording needs macOS 14")
    }
    func performStarted(at: Double) {}
    func stop() throws -> ShootRecord.Pictures { throw RecorderError("recording needs macOS 14") }
    func abandon() {}
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
if let running = try? AgentClient.connect(timeout: 0.5) {
    running.close()
    exit(0)
}
let agent = Agent()
do {
    try agent.start()
} catch {
    FileHandle.standardError.write(Data("LivenAgent: \(error)\n".utf8))
    exit(1)
}
// A signal ends the agent the way `quit` does, stopping a shoot it is running first.
var signalSources: [DispatchSourceSignal] = []
for number in [SIGINT, SIGTERM, SIGHUP] {
    signal(number, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: number, queue: .global())
    source.setEventHandler { agent.end() }
    source.resume()
    signalSources.append(source)
}
app.run()
