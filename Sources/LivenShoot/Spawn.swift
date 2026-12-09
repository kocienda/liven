// The processes a shoot starts, and the environment each is given.
//
// A shoot starts two kinds of process of its own: the setup program, and a cooperating subject named by `command`.
// Neither is started by Liven's agent. A process the agent started would have the agent as its responsible process, and
// macOS would let it record the screen and drive other apps under the agent's Screen Recording and Accessibility grants;
// its output would go nowhere a person sees, too. So the conductor asks a `ShootSpawner` for each, and the spawner is
// always the command's: run here when the command conducts the shoot, and asked of the command over the agent's socket
// when the agent does (`AgentShoot.swift`). Either way the process runs with the command's environment and writes to
// the command's stderr. An app opened through LaunchServices is its own responsible process and borrows nothing, so the
// agent opens those itself.
//
// Neither inherits the caller's environment whole. A subject app is given only what an app needs: `PATH`, `HOME`, `USER`,
// `LOGNAME`, `SHELL`, `TMPDIR`, `LANG` and `LC_*`, with the shoot's `env` over them. The setup program is given the
// caller's environment less every `TUG…` variable (`TUG_*`, `TUGAPP_*`, `TUGCAST_*`, `TUGBANK_*`), which would otherwise
// point the tools it runs at the caller's own Tug instance, its ledgers and its session, with the names its `[setup]`
// `pass` lists put back and `LIVEN_SHOOT_SOCKET` over them.

import Darwin
import Foundation

/// The environment a shoot's processes start from.
public enum ShootEnvironment {
    /// The variables a subject app keeps of the caller's, beside `LC_*`.
    public static let appKeys: Set<String> = ["PATH", "HOME", "USER", "LOGNAME", "SHELL", "TMPDIR", "LANG"]

    /// Whether `key` is one of Tug's own, which a shoot never passes on unasked.
    public static func isTug(_ key: String) -> Bool { key.hasPrefix("TUG") }

    /// What a subject app keeps of `environment`.
    public static func app(from environment: [String: String]) -> [String: String] {
        environment.filter { appKeys.contains($0.key) || $0.key.hasPrefix("LC_") }
    }

    /// What the setup program keeps of `environment`: all of it but Tug's own, and of Tug's own the names in `pass`.
    public static func setup(from environment: [String: String], pass: [String]) -> [String: String] {
        environment.filter { !isTug($0.key) || pass.contains($0.key) }
    }
}

/// A process a shoot asks to have started.
public struct SpawnRequest: Equatable {
    public enum Kind: String, Sendable {
        /// The setup program.
        case setup
        /// A cooperating subject named by `command`.
        case subject
    }

    public var kind: Kind
    /// The program, an absolute path.
    public var program: String
    public var arguments: [String]
    /// The folder it runs in, absolute.
    public var folder: String
    /// The variables laid over the base environment the spawner makes for `kind`.
    public var environment: [String: String]
    /// For the setup program, the caller's `TUG…` variables it is given all the same.
    public var pass: [String]

    public init(kind: Kind, program: String, arguments: [String], folder: String, environment: [String: String],
                pass: [String] = []) {
        self.kind = kind
        self.program = program
        self.arguments = arguments
        self.folder = folder
        self.environment = environment
        self.pass = pass
    }

    /// The whole environment for this request, made from the spawner's own `base`.
    public func environment(over base: [String: String]) -> [String: String] {
        var whole = kind == .setup ? ShootEnvironment.setup(from: base, pass: pass) : ShootEnvironment.app(from: base)
        whole.merge(environment) { _, given in given }
        return whole
    }

    /// The request as the agent's `shoot.wait` hands it to the command.
    public var raw: [String: Any] {
        ["kind": kind.rawValue, "program": program, "arguments": arguments, "folder": folder,
         "environment": environment, "pass": pass]
    }

    /// A request read back from `raw`, nil where it is not one.
    public init?(_ raw: Any) {
        guard let o = raw as? [String: Any], let kind = (o["kind"] as? String).flatMap(Kind.init(rawValue:)),
              let program = o["program"] as? String, program.hasPrefix("/"),
              let arguments = o["arguments"] as? [String], let folder = o["folder"] as? String,
              let environment = o["environment"] as? [String: String] else { return nil }
        self.init(kind: kind, program: program, arguments: arguments, folder: folder, environment: environment,
                  pass: o["pass"] as? [String] ?? [])
    }
}

/// How a process ended: by exiting with a status, or by a signal.
public struct SpawnExit: Equatable, Sendable {
    public var signalled: Bool
    public var status: Int32

    public init(signalled: Bool, status: Int32) {
        self.signalled = signalled
        self.status = status
    }

    public var succeeded: Bool { !signalled && status == 0 }

    public var description: String { signalled ? "was ended by signal \(status)" : "exited \(status)" }
}

/// A process a spawner started.
public protocol ShootProcess: AnyObject {
    var pid: Int32 { get }
    /// How it ended, nil while it runs.
    var exit: SpawnExit? { get }
    /// Sends it a signal.
    func signal(_ number: Int32)
}

extension ShootProcess {
    public var isRunning: Bool { exit == nil }

    /// Waits up to `within` seconds for it to exit by itself, then sends SIGTERM, and SIGKILL 2 s after that.
    public func end(within: Double) {
        let deadline = Posix.now() + within
        while isRunning, Posix.now() < deadline { usleep(20_000) }
        guard isRunning else { return }
        signal(SIGTERM)
        let hard = Posix.now() + 2
        while isRunning, Posix.now() < hard { usleep(20_000) }
        if isRunning { signal(SIGKILL) }
        let gone = Posix.now() + 2
        while isRunning, Posix.now() < gone { usleep(20_000) }
    }
}

/// Starts a shoot's processes.
public protocol ShootSpawner: AnyObject {
    func spawn(_ request: SpawnRequest) throws -> ShootProcess
}

/// The spawner of the process it runs in: each process started here, from this process's environment, its output on
/// this process's stderr.
public final class LocalSpawner: ShootSpawner, @unchecked Sendable {
    /// The environment requests are made over: this process's.
    public let base: [String: String]

    public init(base: [String: String] = ProcessInfo.processInfo.environment) {
        self.base = base
    }

    public func spawn(_ request: SpawnRequest) throws -> ShootProcess {
        guard FileManager.default.isExecutableFile(atPath: request.program) else {
            throw LaunchError("\(request.program) is not a program")
        }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: request.program)
        process.arguments = request.arguments
        process.currentDirectoryURL = URL(fileURLWithPath: request.folder)
        process.environment = request.environment(over: base)
        // The command's stdout is the shoot's one record line; everything the process says goes to stderr.
        process.standardOutput = FileHandle.standardError
        process.standardError = FileHandle.standardError
        do {
            try process.run()
        } catch {
            throw LaunchError("cannot run \(request.program): \(error.localizedDescription)")
        }
        return LocalProcess(process)
    }
}

/// A process `LocalSpawner` started.
final class LocalProcess: ShootProcess, @unchecked Sendable {
    private let process: Process

    init(_ process: Process) { self.process = process }

    var pid: Int32 { process.processIdentifier }

    var exit: SpawnExit? {
        guard !process.isRunning else { return nil }
        return SpawnExit(signalled: process.terminationReason == .uncaughtSignal, status: process.terminationStatus)
    }

    func signal(_ number: Int32) {
        if process.isRunning { kill(process.processIdentifier, number) }
    }
}
