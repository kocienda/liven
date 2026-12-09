// The conductor: one shoot, run in its four phases.
//
//     launch    make the socket folder, launch the subject, connect, `hello`; refuse another protocol and any app verb
//               the acts name that the subject does not offer
//     stage     set the window's content size, run the setup program, wait until the window has settled
//     measure   `locate` each anchor in name order, then `window.get` once, the window the recorder will see
//     perform   t = 0, each act sent at its time in order, then wait until `end`
//               (a subject that holds the screen is brought to the front and its stop key armed first; a `filming` is
//               started on the measured window before t = 0, told the moment t = 0 is, and stopped
//               after `end`, its answer the bundle's pictures)
//
// Whatever happens after launch, the subject is sent `quit`, its process is ended if it lingers, and the socket folder
// is removed. Every wait is sliced, and the cancel flag is read again before every call to the subject, so `cancel()`
// from any thread is honored within a slice or at the end of the call in hand. The setup program and a `command`
// subject are started by the conductor's `spawner`, which is the command's own (`Spawn.swift`).

import Foundation

/// A shoot that failed: the phase it was in and why.
public struct ShootFailure: Error, Equatable, CustomStringConvertible {
    public let phase: String
    public let reason: String

    public init(phase: String, reason: String) {
        self.phase = phase
        self.reason = reason
    }

    public var description: String { "\(phase): \(reason)" }
}

/// What films a shoot's perform phase. The conductor starts it once measure has the window, at its final size, tells it
/// the moment perform begins, and stops it after perform, its answer the bundle's `pictures`; a shoot that fails after
/// starting it abandons it instead.
public protocol ShootFilming: AnyObject {
    /// Starts filming the subject's window as measured: the windows of the process `pid` where it is known, else of
    /// the subject's bundle id. `stop` is called, with why, if the filming ends by itself in a way the shoot cannot
    /// go on from, as when a person stops the recording from the menu bar.
    func start(subject: Hello, window: WindowState, pid: Int32?, stop: @escaping (String) -> Void) throws
    /// Perform's t = 0 is `at`, on the host clock `Posix.now()` reads.
    func performStarted(at: Double)
    /// Ends filming and answers the bundle's `pictures` object, with the files it is to carry.
    func stop() throws -> ShootRecord.Pictures
    /// Ends filming after a failure, keeping nothing.
    func abandon()
}

/// A subject that needs the front of the screen to perform: the system adapter, which sends keys and clicks. Before
/// perform it is brought to the front and arms its stop key, which calls `stop` with why when a person presses it;
/// after perform, however it ended, it lets go of the screen and releases anything held.
public protocol HoldsTheScreen: AnyObject {
    func performBegins(stop: @escaping (String) -> Void) throws
    func performEnds()
}

public final class Conductor: @unchecked Sendable {
    /// Makes the subject for a shoot: given its sockets and id, a subject to talk to and the process to end, if any.
    public typealias Maker = (ShootSockets, String) throws -> (Subject, LaunchedSubject?)

    /// The longest a wait sleeps between looks at the cancel flag.
    public static let slice: Double = 0.1
    /// How long `quit` is given to answer, and the process to exit after it.
    public static let quitTimeout: Double = 5
    public static let exitTimeout: Double = 10

    public let spec: ShootSpec
    public let id: String
    private let makeSubject: Maker?
    private let lock = NSLock()
    private var cancelled: String?
    private var made: ShootSockets?
    /// What films perform, nil for a shoot that keeps no pictures.
    public var filming: ShootFilming?
    /// What starts the setup program and a `command` subject: this process, unless the agent conducts the shoot, when it
    /// is the command that asked.
    public var spawner: ShootSpawner = LocalSpawner()

    /// A conductor for `spec`; `makeSubject` defaults to launching the spec's subject and connecting to it.
    public init(spec: ShootSpec, id: String = UUID().uuidString.lowercased(), makeSubject: Maker? = nil) {
        self.spec = spec
        self.id = id
        self.makeSubject = makeSubject
    }

    /// The default maker: the subject launched as the spec says, and a cooperative subject over its socket, or for a
    /// system subject the app opened through LaunchServices, or found running, and driven through Accessibility. A
    /// subject that exits before it listens ends the wait for its socket at once.
    public static func launching(_ spec: ShootSpec, spawner: ShootSpawner = LocalSpawner()) -> Maker {
        if spec.subject.adapter == .system { return launchingSystem(spec) }
        return { sockets, id in
            let process = try spec.subject.launch.launch(socket: sockets.subject, id: id, spawner: spawner,
                                                         timeout: spec.subject.launchTimeout)
            do {
                let client = try WireClient.connect(path: sockets.subject, timeout: spec.subject.launchTimeout,
                                                    alive: { process.isRunning })
                return (CooperativeSubject(client: client), process)
            } catch {
                process.stop(within: 0)
                throw error
            }
        }
    }

    /// The maker for a system subject. An app already running is driven where it stands and never ended; an app Liven
    /// launched is waited on until it shows a window.
    public static func launchingSystem(_ spec: ShootSpec) -> Maker {
        { _, id in
            guard case .app(let named) = spec.subject.launch.kind else {
                throw SystemSubjectError("a system subject is an app, named by `app`")
            }
            if spec.subject.running {
                let subject = SystemSubject(app: try SystemSubject.running(named), attached: true)
                try subject.waitForWindow(timeout: spec.subject.launchTimeout)
                return (subject, nil)
            }
            let process = try spec.subject.launch.launchSystem(id: id, timeout: spec.subject.launchTimeout)
            guard let app = process.application else { throw SystemSubjectError("LaunchServices gave no app") }
            let subject = SystemSubject(app: app, attached: false)
            do {
                try subject.waitForWindow(timeout: spec.subject.launchTimeout)
            } catch {
                process.stop(within: 0)
                throw error
            }
            return (subject, process)
        }
    }

    /// The socket folder of the run under way or last run.
    public var sockets: ShootSockets? {
        lock.lock()
        defer { lock.unlock() }
        return made
    }

    /// Asks the run to stop: its current wait ends within a slice and it throws with `reason`, still quitting.
    public func cancel(reason: String = "interrupted") {
        lock.lock()
        if cancelled == nil { cancelled = reason }
        lock.unlock()
    }

    /// Why the run was asked to stop, nil while it runs.
    private var cancelReason: String? {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    /// Throws the cancel's reason in `phase` once the run has been asked to stop.
    func checkCancel(_ phase: String) throws {
        if let reason = cancelReason { throw ShootFailure(phase: phase, reason: reason) }
    }

    /// Sleeps until the monotonic time `deadline`, in slices, throwing `interrupted` in `phase` on a cancel.
    func sleep(until deadline: Double, phase: String) throws {
        while true {
            try checkCancel(phase)
            let left = deadline - Posix.now()
            if left <= 0 { return }
            usleep(useconds_t(min(left, Self.slice) * 1e6))
        }
    }

    /// Runs the shoot and gives its record; a failure is a `ShootFailure` naming its phase.
    public func run() throws -> ShootRecord {
        let started = Date()
        let sockets: ShootSockets
        do {
            sockets = try ShootSockets.make(id: id)
        } catch {
            throw ShootFailure(phase: "launch", reason: "\(error)")
        }
        lock.lock()
        made = sockets
        lock.unlock()

        var subject: Subject?
        var process: LaunchedSubject?
        defer {
            if let subject {
                _ = try? subject.call("quit", [:], timeout: Self.quitTimeout)
                (subject as? CooperativeSubject)?.client.close()
            }
            process?.stop(within: Self.exitTimeout)
            sockets.remove()
        }

        // Launch.
        let hello: Hello
        do {
            let maker = makeSubject ?? Conductor.launching(spec, spawner: spawner)
            (subject, process) = try maker(sockets, id)
            try checkCancel("launch")
            hello = try subject!.hello()
        } catch let failure as ShootFailure {
            throw failure
        } catch {
            throw ShootFailure(phase: "launch", reason: "\(error)")
        }
        guard let subject else { throw ShootFailure(phase: "launch", reason: "no subject was made") }
        guard hello.protocol == 1 else {
            throw ShootFailure(phase: "launch", reason: "the subject speaks protocol \(hello.protocol), not 1")
        }
        for verb in spec.appVerbs where !hello.verbs.contains(verb) {
            throw ShootFailure(phase: "launch", reason: "the subject \(hello.name) does not offer the verb `\(verb)`")
        }
        if spec.background, !hello.capabilities.contains("background") {
            throw ShootFailure(phase: "launch", reason: "the shoot runs in the background, and the subject "
                + "\(hello.name) does not declare `background`")
        }

        // Stage.
        do {
            try checkCancel("stage")
            _ = try subject.setContentSize(width: spec.subject.size[0], height: spec.subject.size[1])
        } catch let failure as ShootFailure {
            throw failure
        } catch {
            throw ShootFailure(phase: "stage", reason: "\(error)")
        }
        var anchors: [String: ShootRecord.Anchor] = [:]
        var notes: [String: Any] = [:]
        try stage(sockets: sockets, subject: subject, hello: hello, anchors: &anchors, notes: &notes)
        do {
            try checkCancel("stage")
            guard try subject.wait("settled", timeout: spec.subject.settleTimeout) else {
                throw ShootFailure(phase: "stage",
                                   reason: "the window did not settle within \(spec.subject.settleTimeout) s")
            }
        } catch let failure as ShootFailure {
            throw failure
        } catch {
            throw ShootFailure(phase: "stage", reason: "\(error)")
        }

        // Measure.
        for anchor in spec.anchors {
            guard anchors[anchor.name] == nil else {
                throw ShootFailure(phase: "measure",
                                   reason: "anchor \(anchor.name) is named both by the setup program and in [anchors]")
            }
            do {
                try checkCancel("measure")
                anchors[anchor.name] = ShootRecord.Anchor(rect: try subject.locate(anchor.anchor), by: "locate",
                                                          anchor: anchor.anchor)
            } catch let failure as ShootFailure {
                throw failure
            } catch {
                throw ShootFailure(phase: "measure", reason: "anchor \(anchor.name) (\(anchor.anchor)): \(error)")
            }
        }
        let window: WindowState
        do {
            try checkCancel("measure")
            window = try subject.window()
        } catch let failure as ShootFailure {
            throw failure
        } catch {
            throw ShootFailure(phase: "measure", reason: "\(error)")
        }

        // Perform, with the screen held where the subject needs it and filmed from just before its start.
        let holder = subject as? HoldsTheScreen
        if let holder {
            do {
                try holder.performBegins { [weak self] reason in self?.cancel(reason: reason) }
            } catch {
                throw ShootFailure(phase: "perform", reason: "\(error)")
            }
        }
        defer { holder?.performEnds() }
        var filmed = false
        if let filming {
            do {
                // The subject's own process: as it says of itself, else as it was launched.
                let pid = (hello.raw["pid"]).flatMap { CoreAnswers.numeric($0)?.int32Value } ?? process.map(\.pid)
                try filming.start(subject: hello, window: window, pid: pid.flatMap { $0 > 0 ? $0 : nil }) {
                    [weak self] reason in self?.cancel(reason: reason)
                }
            } catch {
                throw ShootFailure(phase: "perform", reason: "the recorder: \(error)")
            }
        }
        defer { if !filmed { filming?.abandon() } }
        let t0 = Posix.now()
        filming?.performStarted(at: t0)
        var marks: [String: Double] = [:]
        var sent: [ShootRecord.SentAct] = []
        for (index, act) in spec.acts.enumerated() {
            try sleep(until: t0 + act.at, phase: "perform")
            guard let verb = act.verb else {
                if let mark = act.mark { marks[mark] = act.at }
                continue
            }
            let at = Posix.now() - t0
            let value: Any
            do {
                value = verb == "act" ? try subject.act(act.fields)
                    : try subject.call(verb, act.fields, timeout: CooperativeSubject.timeout(for: verb, act.fields))
            } catch {
                // An act cut short by a stop says the stop, not what the act was doing when it came.
                if let reason = cancelReason { throw ShootFailure(phase: "perform", reason: reason) }
                throw ShootFailure(phase: "perform", reason: "act[\(index)] (\(verb) at \(act.time)): \(error)")
            }
            let answered = Posix.now() - t0
            if let mark = act.mark { marks[mark] = at }
            sent.append(ShootRecord.SentAct(at: act.at, time: act.time, verb: verb, fields: act.fields, sent: at,
                                            answered: answered, value: value, mark: act.mark))
            try checkCancel("perform")
        }
        try sleep(until: t0 + spec.end, phase: "perform")
        let length = Posix.now() - t0
        var pictures: ShootRecord.Pictures?
        if let filming {
            filmed = true
            do {
                pictures = try filming.stop()
            } catch {
                throw ShootFailure(phase: "perform", reason: "the recorder: \(error)")
            }
        }

        return ShootRecord(id: id, started: started, subject: hello, window: window, anchors: anchors, marks: marks,
                           acts: sent, notes: notes, length: length, movie: movieName, from: spec.from, pictures: pictures)
    }

    /// The setup program's part of staging: it is run with the shoot socket to talk through, and what it sends becomes
    /// anchors `by: "setup"` and the record's notes. A non-zero exit, a run past its timeout or a cancel fails stage.
    func stage(sockets: ShootSockets, subject: Subject, hello: Hello, anchors: inout [String: ShootRecord.Anchor],
               notes: inout [String: Any]) throws {
        guard let setup = spec.setup, let program = setup.command.first else { return }
        let socket: ShootSocket
        do {
            socket = try ShootSocket(path: sockets.shoot, subject: subject, hello: hello,
                                     deadline: Posix.now() + setup.timeout)
        } catch {
            throw ShootFailure(phase: "stage", reason: "the shoot socket: \(error)")
        }
        defer { socket.stop() }

        let folder = spec.file.deletingLastPathComponent()
        let request = SpawnRequest(kind: .setup, program: program, arguments: Array(setup.command.dropFirst()),
                                   folder: folder.path, environment: ["LIVEN_SHOOT_SOCKET": sockets.shoot],
                                   pass: setup.pass)
        let process: ShootProcess
        do {
            process = try spawner.spawn(request)
        } catch {
            throw ShootFailure(phase: "stage", reason: "the setup program \(program) could not be run: \(error)")
        }
        let deadline = Posix.now() + setup.timeout
        do {
            while process.isRunning {
                if Posix.now() >= deadline {
                    throw ShootFailure(phase: "stage",
                                       reason: "the setup program ran past its timeout of \(setup.timeout) s")
                }
                try sleep(until: min(deadline, Posix.now() + Self.slice), phase: "stage")
            }
        } catch {
            process.end(within: 0)
            throw error
        }
        if let exit = process.exit, !exit.succeeded {
            throw ShootFailure(phase: "stage", reason: "the setup program \(exit.description)")
        }
        for (name, rect) in socket.anchors { anchors[name] = ShootRecord.Anchor(rect: rect, by: "setup") }
        notes = socket.notes
    }

    /// The movie as the record names it: its path from the shoot file's folder where it lies under it.
    var movieName: String? {
        guard let movie = spec.movie else { return nil }
        let folder = spec.file.deletingLastPathComponent().standardizedFileURL.path + "/"
        let path = movie.standardizedFileURL.path
        return path.hasPrefix(folder) ? String(path.dropFirst(folder.count)) : path
    }
}
