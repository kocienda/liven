import AppKit
import Foundation

/// A launch that could not be made.
public struct LaunchError: Error, Equatable, CustomStringConvertible {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var description: String { message }
}

/// How a shoot starts its own instance of the subject: an app through LaunchServices, or a command as a process.
///
/// Liven never attaches to an app already in use. Every value of `env` has `{socket}` replaced by the subject
/// socket's path, `{id}` by the shoot's id and `{home}` by the user's home folder, which is how the subject learns where
/// to listen and where its own data lives.
public struct SubjectLaunch {
    public enum Kind: Equatable {
        /// A bundle id, or a path to a `.app` (relative to `baseFolder` or absolute).
        case app(String)
        /// An argument list whose first element is the program, relative to `baseFolder` or absolute.
        case command([String])
    }

    public var kind: Kind
    public var args: [String]
    public var env: [String: String]
    /// For a system subject, the documents LaunchServices opens in the app as it launches it.
    public var documents: [URL]
    /// The folder a relative path is resolved against: the shoot file's.
    public var baseFolder: URL

    public init(kind: Kind, args: [String] = [], env: [String: String] = [:], documents: [URL] = [], baseFolder: URL) {
        self.kind = kind
        self.args = args
        self.env = env
        self.documents = documents
        self.baseFolder = baseFolder
    }

    /// `env` with `{socket}`, `{id}` and `{home}` filled in.
    public func environment(socket: String, id: String) -> [String: String] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return env.mapValues {
            $0.replacingOccurrences(of: "{socket}", with: socket).replacingOccurrences(of: "{id}", with: id)
                .replacingOccurrences(of: "{home}", with: home)
        }
    }

    /// Whether some value of `env` tells the subject its socket.
    public var namesSocket: Bool { env.values.contains { $0.contains("{socket}") } }

    /// A path written in the shoot file, made whole against `baseFolder`.
    public func resolve(_ path: String) -> URL {
        path.hasPrefix("/") ? URL(fileURLWithPath: path) : baseFolder.appendingPathComponent(path).standardizedFileURL
    }

    /// The program a `command` runs, or nil for an app.
    public var program: URL? {
        guard case .command(let words) = kind, let first = words.first else { return nil }
        return resolve(first)
    }

    /// Launches a new instance of the subject, told its socket and the shoot's id through its environment.
    public func launch(socket: String, id: String) throws -> LaunchedSubject {
        var environment = ProcessInfo.processInfo.environment
        environment.merge(self.environment(socket: socket, id: id)) { _, given in given }
        switch kind {
        case .app(let named):
            return try launchApp(named, environment: environment)
        case .command(let words):
            guard let program, !words.isEmpty else { throw LaunchError("the subject's command is empty") }
            guard FileManager.default.isExecutableFile(atPath: program.path) else {
                throw LaunchError("the subject's command \(program.path) is not a program")
            }
            let process = Process()
            process.executableURL = program
            process.arguments = Array(words.dropFirst()) + args
            process.environment = environment
            process.currentDirectoryURL = baseFolder
            // The command's own stdout is the shoot's record line; the subject's output goes to stderr.
            process.standardOutput = FileHandle.standardError
            process.standardError = FileHandle.standardError
            do {
                try process.run()
            } catch {
                throw LaunchError("cannot run \(program.path): \(error.localizedDescription)")
            }
            return LaunchedSubject(process: process)
        }
    }

    /// Launches a new instance of a system subject's app through LaunchServices, with its documents opened in it. It is
    /// told nothing of Liven: `env` is laid over this process's environment with `{id}` and `{home}` filled in.
    public func launchSystem(id: String) throws -> LaunchedSubject {
        guard case .app(let named) = kind else { throw LaunchError("a system subject is an app, named by `app`") }
        var environment = ProcessInfo.processInfo.environment
        environment.merge(self.environment(socket: "", id: id)) { _, given in given }
        return try launchApp(named, environment: environment, documents: documents)
    }

    /// The app a bundle id or a path names, as LaunchServices finds it.
    public func appURL(_ named: String) throws -> URL {
        let url: URL
        if named.contains("/") || named.hasSuffix(".app") {
            url = resolve(named)
            guard FileManager.default.fileExists(atPath: url.path) else { throw LaunchError("no app at \(url.path)") }
        } else {
            guard let found = NSWorkspace.shared.urlForApplication(withBundleIdentifier: named) else {
                throw LaunchError("no app has the bundle id \(named)")
            }
            url = found
        }
        return url
    }

    private func launchApp(_ named: String, environment: [String: String], documents: [URL] = []) throws -> LaunchedSubject {
        let url = try appURL(named)
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = false
        configuration.arguments = args
        configuration.environment = environment
        let done = DispatchSemaphore(value: 0)
        final class Outcome: @unchecked Sendable {
            var app: NSRunningApplication?
            var error: Error?
        }
        let outcome = Outcome()
        if documents.isEmpty {
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { app, error in
                outcome.app = app
                outcome.error = error
                done.signal()
            }
        } else {
            NSWorkspace.shared.open(documents, withApplicationAt: url, configuration: configuration) { app, error in
                outcome.app = app
                outcome.error = error
                done.signal()
            }
        }
        done.wait()
        guard let launched = outcome.app else {
            throw LaunchError("cannot open \(url.path): \(outcome.error?.localizedDescription ?? "no app came up")")
        }
        return LaunchedSubject(app: launched)
    }
}

/// A subject Liven launched: an app or a process, which a shoot always ends.
public final class LaunchedSubject {
    private let app: NSRunningApplication?
    private let process: Process?

    public init(app: NSRunningApplication) {
        self.app = app
        self.process = nil
    }

    init(process: Process) {
        self.app = nil
        self.process = process
    }

    /// Whether it is still running. An app is asked of the kernel by its pid rather than through `isTerminated`, which
    /// AppKit updates only from the main run loop: the conductor holds the main thread while it runs, so
    /// `isTerminated` would read false after the app had quit and every stop would wait out its whole limit.
    public var isRunning: Bool {
        if let app {
            let pid = app.processIdentifier
            guard pid > 0 else { return !app.isTerminated }
            return kill(pid, 0) == 0 || errno == EPERM
        }
        return process?.isRunning ?? false
    }

    /// The process id, for a message.
    public var pid: Int32 { app?.processIdentifier ?? process?.processIdentifier ?? 0 }

    /// The app, for one LaunchServices opened.
    public var application: NSRunningApplication? { app }

    /// Waits up to `within` seconds for it to exit by itself, then ends it.
    public func stop(within: Double) {
        let deadline = Posix.now() + within
        while isRunning, Posix.now() < deadline { usleep(50_000) }
        guard isRunning else { return }
        if let app {
            app.forceTerminate()
        } else if let process {
            process.terminate()
            let hard = Posix.now() + 2
            while process.isRunning, Posix.now() < hard { usleep(20_000) }
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            process.waitUntilExit()
        }
    }
}
