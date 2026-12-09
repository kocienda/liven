// Liven's agent: the windowless app inside Liven.app that holds the grants macOS asks of a recorder, and records.
//
// macOS charges a Screen Recording grant to the process responsible for the one asking, which for a command run from a
// terminal or a Tug session is that terminal or Tug, never Liven. So the command never records: it opens the agent
// through LaunchServices, which makes the agent its own responsible process, and asks it over a socket. The agent has
// one bundle id whichever build carries it, so the grant is one grant for the debug app, the release app and every
// worktree's build signed by the same identity.
//
// It ships inside Liven.app, at `Contents/Helpers/LivenAgent.app`, but never runs from there: macOS charges a Screen
// Recording request from an app nested in another to the outer app, whose id differs between the debug and release
// builds. So the copy that runs is installed at one place outside any app, `~/Library/Application Support/Liven/Agent/`,
// and registered with LaunchServices there; `LivenAgent.install(from:)` puts it there whenever the bundled one differs.
//
// The socket follows the subject protocol's contract: an owner-only folder, `/tmp/liven-<uid>-agent/`, mode 0700,
// with `agent.sock`, mode 0600, which answers only a client of the user who owns it, and of those only one signed by
// the agent's own team, read from the client's audit token (`AgentPeer`); an agent signed ad hoc, with no team, takes
// any client of its user. Its verbs:
//
//     hello     {agent, path, pid, responsible, busy}
//                                                  who answered: the agent's bundle id, where it runs from, its pid,
//                                                  the bundle id or path of the process macOS charges its requests to,
//                                                  and whether a shoot is running
//     grants    {screenRecording, accessibility}  what the agent holds now
//     request   {grant} -> grants                 asks macOS for one grant, "screen-recording" or "accessibility"
//     quit      {}                                 the agent ends after answering

import AppKit
import Foundation
import Security

public enum LivenAgent {
    /// The agent's bundle id, the same for every build: a grant is keyed to it.
    public static let bundleID = "com.kocienda.liven.agent"
    /// The agent's bundle's name, and where it sits inside Liven.app.
    public static let bundleName = "LivenAgent.app"
    public static let place = "Contents/Helpers/" + bundleName
    /// Where the agent that runs is installed: one place for every build, outside any app.
    public static var installed: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Liven/Agent/" + bundleName)
    }
    /// How long an agent with nothing to do waits before it ends.
    public static let idleSeconds: Double = 300

    /// The agent's socket folder for this user, and its socket.
    public static var folder: String { "/tmp/liven-\(getuid())-agent" }
    public static var socket: String { folder + "/agent.sock" }

    /// Makes the socket folder owner-only, keeping one that is already a folder, since another agent may be serving in
    /// it; anything else in the way is refused.
    public static func makeFolder() throws {
        let files = FileManager.default
        if let kind = try? files.attributesOfItem(atPath: folder)[.type] as? FileAttributeType {
            guard kind == .typeDirectory else { throw WireError.socket("\(folder) is in the way and is not a folder") }
            var info = stat()
            guard stat(folder, &info) == 0, info.st_uid == getuid() else {
                throw WireError.socket("\(folder) belongs to another user")
            }
        } else {
            do {
                try files.createDirectory(atPath: folder, withIntermediateDirectories: false,
                                          attributes: [.posixPermissions: 0o700])
            } catch {
                throw WireError.socket("cannot make \(folder): \(error.localizedDescription)")
            }
        }
        guard chmod(folder, 0o700) == 0 else { throw WireError.socket("cannot make \(folder) owner-only") }
    }

    /// The agent inside the Liven.app whose executable is at `executable`: the app's own `Contents/MacOS/<name>` or its
    /// bundled command, `Contents/Resources/liven`. Nil for an executable in no app.
    public static func bundled(beside executable: URL) -> URL? {
        let contents = executable.resolvingSymlinksInPath().deletingLastPathComponent().deletingLastPathComponent()
        guard contents.lastPathComponent == "Contents", contents.deletingLastPathComponent().pathExtension == "app" else {
            return nil
        }
        return contents.deletingLastPathComponent().appendingPathComponent(place)
    }

    /// Whether the agent at `installed` is the one at `bundled`: the same executable and the same Info.plist, signature
    /// and all.
    public static func same(_ bundled: URL, _ installed: URL) -> Bool {
        let files = FileManager.default
        for part in ["Contents/MacOS/LivenAgent", "Contents/Info.plist", "Contents/_CodeSignature/CodeResources"] {
            let a = bundled.appendingPathComponent(part).path
            let b = installed.appendingPathComponent(part).path
            guard files.fileExists(atPath: a) == files.fileExists(atPath: b) else { return false }
            if files.fileExists(atPath: a), !files.contentsEqual(atPath: a, andPath: b) { return false }
        }
        return true
    }

    /// Installs the agent at `bundled` as the one that runs, at `to`, and registers it with LaunchServices, unless the
    /// two are already the same; an agent serving from the old copy is asked to quit first, and one running a shoot, or
    /// serving another command, is left alone and the install refused. Says whether it copied.
    @discardableResult
    public static func install(from bundled: URL, to target: URL = installed) throws -> Bool {
        guard FileManager.default.fileExists(atPath: bundled.appendingPathComponent("Contents/Info.plist").path) else {
            throw WireError.socket("there is no agent at \(bundled.path)")
        }
        if same(bundled, target) { return false }
        if let running = try AgentClient.connectIfServing() {
            guard !running.hello.busy else {
                running.close()
                throw WireError.socket(AgentClient.busy)
            }
            running.quit()
        }
        let files = FileManager.default
        do {
            try files.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            if files.fileExists(atPath: target.path) { try files.removeItem(at: target) }
            try files.copyItem(at: bundled, to: target)
        } catch {
            throw WireError.socket("cannot install the agent at \(target.path): \(error.localizedDescription)")
        }
        let status = LSRegisterURL(target as CFURL, true)
        guard status == noErr else { throw WireError.socket("LaunchServices did not register \(target.path): \(status)") }
        return true
    }
}

/// The two grants the agent reports: Screen Recording, which recording takes, and Accessibility, which driving an app
/// that is not cooperative will.
public struct AgentGrants: Equatable, Sendable {
    public var screenRecording: Bool
    public var accessibility: Bool
    /// Whether an Accessibility read of another app answered when the agent tried one: the proof that the grant macOS
    /// reports is one it honors for this process. Nil where the agent did not try, as an older agent does not.
    public var accessibilityAnswers: Bool?

    public init(screenRecording: Bool, accessibility: Bool, accessibilityAnswers: Bool? = nil) {
        self.screenRecording = screenRecording
        self.accessibility = accessibility
        self.accessibilityAnswers = accessibilityAnswers
    }

    public init?(_ raw: Any) {
        guard let object = raw as? [String: Any], let screen = object["screenRecording"] as? Bool,
              let access = object["accessibility"] as? Bool else { return nil }
        self.init(screenRecording: screen, accessibility: access,
                  accessibilityAnswers: object["accessibilityAnswers"] as? Bool)
    }

    public var raw: [String: Any] {
        var raw: [String: Any] = ["screenRecording": screenRecording, "accessibility": accessibility]
        if let accessibilityAnswers { raw["accessibilityAnswers"] = accessibilityAnswers }
        return raw
    }

    /// A grant by the name `request` takes.
    public enum Grant: String, CaseIterable, Sendable {
        case screenRecording = "screen-recording"
        case accessibility

        public var title: String { self == .screenRecording ? "Screen Recording" : "Accessibility" }

        /// What Liven does with it.
        public var purpose: String {
            self == .screenRecording ? "films a subject's window"
                : "drives an app that knows nothing of Liven: reads its windows and controls, presses and types"
        }

        /// The pane of System Settings that lists the apps holding it.
        public var settings: URL {
            let anchor = self == .screenRecording ? "Privacy_ScreenCapture" : "Privacy_Accessibility"
            return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)")!
        }
    }

    public func holds(_ grant: Grant) -> Bool { grant == .screenRecording ? screenRecording : accessibility }

    public var missing: [Grant] { Grant.allCases.filter { !holds($0) } }
}

/// The agent's answer to `hello`.
public struct AgentHello: Equatable, Sendable {
    public var agent: String
    public var path: String
    public var pid: Int
    /// The bundle id, or the path where it has none, of the process macOS charges the agent's requests to.
    public var responsible: String
    /// Whether the agent is running a shoot.
    public var busy: Bool

    public init(agent: String, path: String, pid: Int, responsible: String, busy: Bool = false) {
        self.agent = agent
        self.path = path
        self.pid = pid
        self.responsible = responsible
        self.busy = busy
    }

    public init?(_ raw: Any) {
        guard let object = raw as? [String: Any], let agent = object["agent"] as? String,
              let path = object["path"] as? String, let pid = CoreAnswers.numeric(object["pid"] as Any)?.intValue,
              let responsible = object["responsible"] as? String else { return nil }
        self.init(agent: agent, path: path, pid: pid, responsible: responsible, busy: object["busy"] as? Bool ?? false)
    }

    public var raw: [String: Any] {
        ["agent": agent, "path": path, "pid": pid, "responsible": responsible, "busy": busy]
    }

    /// Whether macOS charges the agent's requests to the agent itself, which is what makes a grant Liven's.
    public var ownsItsGrants: Bool { responsible == agent }
}

/// What `liven grants` prints.
public enum GrantsReport {
    public static func text(_ grants: AgentGrants, hello: AgentHello, approval: CaptureApproval? = nil, now: Date = Date()) -> String {
        var lines: [String] = []
        for grant in AgentGrants.Grant.allCases {
            let title = grant.title.padding(toLength: 18, withPad: " ", startingAt: 0)
            lines.append(title + (grants.holds(grant) ? "granted" : "not granted"))
        }
        if grants.accessibility, grants.accessibilityAnswers == false {
            lines.append("macOS reports Accessibility as granted but refused the agent's read of another app: turn "
                + "LivenAgent off and on again in System Settings ▸ Privacy & Security ▸ Accessibility.")
        }
        lines.append("")
        lines.append("Held by Liven's agent, \(hello.agent), at \(hello.path).")
        if !hello.ownsItsGrants {
            lines.append("macOS charges the agent's requests to \(hello.responsible), not to the agent: a grant asked "
                + "for now would go there. Open the agent through LaunchServices, as `liven grants` does.")
        }
        lines.append("These permissions belong to Liven's agent, whichever app or terminal starts a shoot. macOS asks "
            + "for Screen Recording again about once a month.")
        for grant in AgentGrants.Grant.allCases {
            lines.append("\(grant.title) \(grant.purpose).")
        }
        if let approval {
            let day = DateFormatter()
            day.dateFormat = "yyyy-MM-dd"
            let last = day.string(from: approval.lastAlerted)
            let next = day.string(from: approval.nextAlert)
            if approval.due(at: now) {
                lines.append("macOS last asked on \(last) and asks again at the agent's next recording: answer it before "
                    + "a shoot that runs unattended, by running one shoot or `liven shoot record` while you are here.")
            } else {
                lines.append("macOS last asked on \(last) and asks again from \(next), at the agent's first recording "
                    + "after it (every \(approval.policyDays) days).")
            }
        }
        if !grants.missing.isEmpty {
            lines.append("`liven grants --request` asks for what is missing and opens its pane of System Settings.")
            for grant in grants.missing {
                lines.append("To grant \(grant.title) by hand, turn on LivenAgent in System Settings ▸ Privacy & "
                    + "Security ▸ \(grant.title), which `liven grants --open \(grant.rawValue)` opens.")
            }
        }
        return lines.joined(separator: "\n")
    }
}

/// A recording the agent is asked for over its `record` verb: a subject filmed for a time into a folder, whose frames go
/// in `frames/` and whose record is `recording.json`, with a movie beside them where one is asked for.
public struct AgentRecord: Equatable {
    public static let framesFolder = "frames"
    public static let fileName = "recording.json"
    /// The movie formats a recording may be written as, by `MovieFormat`'s names.
    public static let movieFormats = ShootSpec.movieFormats

    public var bundleID: String
    public var windows: [Int]
    public var filter: RecorderSettings.Filter
    public var seconds: Double
    /// The folder, absolute.
    public var out: String
    /// The movie's format, nil for frames alone.
    public var movie: String?
    /// The movie's frames a second.
    public var fps: Double
    public var cursor: Bool
    public var shadow: Bool

    public init(bundleID: String, windows: [Int] = [], filter: RecorderSettings.Filter = .application, seconds: Double, out: String, movie: String? = nil, fps: Double = 30, cursor: Bool = false, shadow: Bool = false) {
        self.bundleID = bundleID
        self.windows = windows
        self.filter = filter
        self.seconds = seconds
        self.out = out
        self.movie = movie
        self.fps = fps
        self.cursor = cursor
        self.shadow = shadow
    }

    /// The recorder's settings for it.
    public var settings: RecorderSettings {
        RecorderSettings(bundleID: bundleID, windows: windows, filter: filter, cursor: cursor, shadow: shadow)
    }

    /// The verb's fields.
    public var raw: [String: Any] {
        var o: [String: Any] = ["app": bundleID, "windows": windows, "filter": filter.rawValue, "seconds": seconds,
                                "out": out, "fps": fps, "cursor": cursor, "shadow": shadow]
        if let movie { o["movie"] = movie }
        return o
    }

    /// The verb's fields read back, each problem named.
    public init(_ fields: [String: Any]) throws {
        guard let app = fields["app"] as? String, !app.isEmpty else { throw RecorderError("record names the subject's `app`, a bundle id") }
        guard let seconds = (fields["seconds"] as? NSNumber)?.doubleValue, seconds > 0 else { throw RecorderError("record gives `seconds`, more than 0") }
        guard let out = fields["out"] as? String, out.hasPrefix("/") else { throw RecorderError("record gives `out`, an absolute folder") }
        let filterName = fields["filter"] as? String ?? RecorderSettings.Filter.application.rawValue
        guard let filter = RecorderSettings.Filter(rawValue: filterName) else {
            throw RecorderError("record's `filter` is application or window, not \(filterName)")
        }
        let movie = fields["movie"] as? String
        if let movie, !Self.movieFormats.contains(movie) {
            throw RecorderError("record's `movie` is \(Self.movieFormats.joined(separator: ", ")), not \(movie)")
        }
        let fps = (fields["fps"] as? NSNumber)?.doubleValue ?? 30
        guard fps > 0 else { throw RecorderError("record's `fps` is more than 0") }
        self.init(bundleID: app, windows: fields["windows"] as? [Int] ?? [], filter: filter, seconds: seconds, out: out,
                  movie: movie, fps: fps, cursor: fields["cursor"] as? Bool ?? false, shadow: fields["shadow"] as? Bool ?? false)
    }
}

/// The command's side of the agent: finds or opens it, and calls it.
public final class AgentClient: @unchecked Sendable {
    /// How long the agent is given to come up after it is opened.
    public static let openTimeout: Double = 10
    public static let callTimeout: Double = 5

    let client: WireClient
    public let hello: AgentHello

    private init(client: WireClient, hello: AgentHello) {
        self.client = client
        self.hello = hello
    }

    /// Connects to the agent installed at `bundle`, opening it through LaunchServices when no agent answers; an agent
    /// running from anywhere else is asked to quit first, so the installed one is the one that answers, unless it is
    /// running a shoot or serving another command, which is never interrupted: then this is refused.
    public static func reach(bundle: URL = LivenAgent.installed) throws -> AgentClient {
        let path = bundle.resolvingSymlinksInPath().path
        if let running = try connectIfServing() {
            if URL(fileURLWithPath: running.hello.path).resolvingSymlinksInPath().path == path { return running }
            guard !running.hello.busy else {
                running.close()
                throw WireError.socket(busy)
            }
            running.quit()
        }
        try open(bundle)
        return try connect(timeout: openTimeout)
    }

    /// The words an agent busy with a shoot or another command is left alone with.
    public static let busy = "Liven's agent is running a shoot or serving another command, and is not interrupted: "
        + "try again when it ends"

    /// The agent serving now, nil where none answers; an agent that answers that it is serving another client throws,
    /// since it is there and busy rather than gone.
    static func connectIfServing() throws -> AgentClient? {
        do {
            return try connect(timeout: 0.5)
        } catch let error as WireError {
            if case .failed(_, _, let name) = error, name == "OneClient" { throw WireError.socket(busy) }
            if case .failed(_, let message, let name) = error, name == "NotAdmitted" { throw WireError.socket(message) }
            return nil
        } catch {
            return nil
        }
    }

    /// Asks the agent to quit and waits, within `openTimeout`, for its socket to go.
    public func quit() {
        _ = try? client.call("quit", timeout: Self.callTimeout)
        close()
        let gone = Date().addingTimeInterval(Self.openTimeout)
        while FileManager.default.fileExists(atPath: LivenAgent.socket), Date() < gone { usleep(50_000) }
    }

    /// Connects to the agent already serving, within `timeout`.
    public static func connect(timeout: Double) throws -> AgentClient {
        let client = try WireClient.connect(path: LivenAgent.socket, timeout: timeout)
        do {
            guard let hello = AgentHello(try client.call("hello", timeout: callTimeout)) else {
                throw WireError.socket("the agent's hello is not one Liven reads")
            }
            return AgentClient(client: client, hello: hello)
        } catch {
            client.close()
            throw error
        }
    }

    /// Opens the agent through LaunchServices, without activating it, so macOS takes it for its own responsible process.
    public static func open(_ bundle: URL) throws {
        guard FileManager.default.fileExists(atPath: bundle.appendingPathComponent("Contents/Info.plist").path) else {
            throw WireError.socket("there is no agent at \(bundle.path)")
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.addsToRecentItems = false
        configuration.createsNewApplicationInstance = false
        let done = DispatchSemaphore(value: 0)
        let box = ErrorBox()
        NSWorkspace.shared.openApplication(at: bundle, configuration: configuration) { _, error in
            box.error = error
            done.signal()
        }
        guard done.wait(timeout: .now() + openTimeout) == .success else {
            throw WireError.socket("LaunchServices did not open \(bundle.path) within \(Int(openTimeout)) s")
        }
        if let error = box.error { throw WireError.socket("cannot open \(bundle.path): \(error.localizedDescription)") }
    }

    public func grants() throws -> AgentGrants {
        guard let grants = AgentGrants(try client.call("grants", timeout: Self.callTimeout)) else {
            throw WireError.socket("the agent's grants are not ones Liven reads")
        }
        return grants
    }

    /// Asks macOS for `grant` through the agent. The answer may come before the user has answered macOS.
    public func request(_ grant: AgentGrants.Grant) throws -> AgentGrants {
        let answer = try client.call("request", ["grant": grant.rawValue], timeout: 60)
        guard let grants = AgentGrants(answer) else { throw WireError.socket("the agent's grants are not ones Liven reads") }
        return grants
    }

    /// Has the agent film a subject, waiting out the recording and the writing of its movie.
    public func record(_ asked: AgentRecord) throws -> Recording {
        let answer = try client.call("record", asked.raw, timeout: asked.seconds + 600)
        guard let recording = Recording(answer) else { throw WireError.socket("the agent's recording is not one Liven reads") }
        return recording
    }

    public func close() { client.close() }
}

private final class ErrorBox: @unchecked Sendable {
    var error: Error?
}

/// Who may speak to the agent: a client of the user who owns it, as every socket of a shoot's takes, and signed by the
/// agent's own team. The agent lends its grants to whatever it serves, so a program of the same user but not of Liven's
/// own signing, which could otherwise have the agent record the screen for it, is refused. The client's identity is
/// read from its audit token on the socket, which names the process that connected, not one it claims to be.
public enum AgentPeer {
    /// The team the code running this process is signed by, nil for code signed ad hoc or not at all.
    public static let ownTeam: String? = {
        var me: SecCode?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me else { return nil }
        return team(of: me)
    }()

    static func team(of code: SecCode) -> String? {
        var stat: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &stat) == errSecSuccess, let stat else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(stat, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let dictionary = info as? [String: Any] else { return nil }
        return dictionary[kSecCodeInfoTeamIdentifier as String] as? String
    }

    /// Why the client on `socket` is refused, or nil to admit it: one whose signature is not valid and of `team` when the
    /// agent has a team. An agent with no team, a build signed ad hoc, admits every client its socket's uid check has.
    public static func refusal(_ socket: Int32, team: String? = ownTeam) -> String? {
        guard let team else { return nil }
        var token = audit_token_t()
        var size = socklen_t(MemoryLayout<audit_token_t>.size)
        guard getsockopt(socket, SOL_LOCAL, LOCAL_PEERTOKEN, &token, &size) == 0 else {
            return "Liven's agent could not tell who connected"
        }
        let audit = withUnsafeBytes(of: &token) { Data($0) }
        var code: SecCode?
        guard SecCodeCopyGuestWithAttributes(nil, [kSecGuestAttributeAudit: audit] as CFDictionary, [], &code)
                == errSecSuccess, let code else {
            return "Liven's agent could not read the signature of the program that connected"
        }
        var requirement: SecRequirement?
        let text = "anchor apple generic and certificate leaf[subject.OU] = \"\(team)\""
        guard SecRequirementCreateWithString(text as CFString, [], &requirement) == errSecSuccess, let requirement,
              SecCodeCheckValidity(code, [], requirement) == errSecSuccess else {
            return "Liven's agent answers only programs signed by its own team (\(team)), as Liven's own `liven` is"
        }
        return nil
    }
}
