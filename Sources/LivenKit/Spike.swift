import Foundation

/// A spike: a question about how something should look, answered by drawing it and looking, kept as a folder
/// `spikes/<name>/` of one shape.
///
/// The folder holds `spike.toml`, which states the spike, and beside it `notes.md`, its movies, `props/` and
/// `styles/` where it needs its own, `reference/` (other people's pictures, never tracked) and `out/` (each round's
/// sheets, in `out/r<n>/`). Only `spike.toml` is read here; a folder without one is no spike.
///
/// `spike.toml` says five things, and nothing else:
///
/// - `question`, the one question the spike asks, in a sentence;
/// - `opened`, the day it opened, written `"YYYY-MM-DD"` (the package's TOML reader has no dates);
/// - `state`, `"open"` or `"closed"`;
/// - `round`, the round being drawn, a whole number from 1;
/// - `findings`, where its findings went, which a closed spike must say and an open one may.
///
/// A file missing a key, holding a key it does not say, or giving a key a value of the wrong kind is refused with the
/// file and the key named. Nothing in the tree reads a spike folder but this and the command that prints it.
public struct Spike {
    /// Whether the spike is still being drawn.
    public enum State: String, CaseIterable {
        case open
        case closed
    }

    /// The name of the file that makes a folder a spike.
    public static let file = "spike.toml"

    /// The keys `spike.toml` may hold, in the order they are written.
    public static let keys = ["question", "opened", "state", "round", "findings"]

    /// The spike's folder.
    public let folder: URL
    /// The question it asks.
    public let question: String
    /// The day it opened, as written: `YYYY-MM-DD`.
    public let opened: String
    public let state: State
    /// The round being drawn, from 1.
    public let round: Int
    /// Where its findings went; required once closed.
    public let findings: String?

    /// The spike's name: its folder's.
    public var name: String { folder.lastPathComponent }

    /// Its `spike.toml`.
    public var url: URL { folder.appendingPathComponent(Spike.file) }

    /// Whether `folder` is a spike: whether it holds a `spike.toml`.
    public static func isSpike(_ folder: URL) -> Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent(file).path)
    }

    /// The spike in `folder`, read from its `spike.toml`, refused where the file is missing, does not parse, or
    /// says something a spike does not.
    public init(folder: URL) throws {
        self.folder = folder.standardizedFileURL
        let url = self.folder.appendingPathComponent(Spike.file)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw LivenError("\(self.folder.path) is not a spike: it has no \(Spike.file)")
        }
        func refuse(_ why: String) -> LivenError { LivenError("\(url.path): \(why)") }
        let values: [String: Any]
        do { values = try SceneFile(contentsOf: url).values } catch { throw refuse("\(error)") }
        if let stray = values.keys.sorted().first(where: { !Spike.keys.contains($0) }) {
            throw refuse("`\(stray)` is not a key of a spike; it says \(Spike.keys.map { "`\($0)`" }.joined(separator: ", "))")
        }
        func text(_ key: String, required: Bool = true) throws -> String? {
            guard let value = values[key] else {
                if required { throw refuse("`\(key)` is missing") }
                return nil
            }
            guard let s = value as? String else { throw refuse("`\(key)` is a string") }
            guard !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw refuse("`\(key)` is empty") }
            return s
        }
        question = try text("question")!
        opened = try text("opened")!
        guard Spike.isDay(opened) else { throw refuse("`opened` is a day written \"YYYY-MM-DD\", not \"\(opened)\"") }
        let stateText = try text("state")!
        guard let state = State(rawValue: stateText) else {
            throw refuse("`state` is \"open\" or \"closed\", not \"\(stateText)\"")
        }
        self.state = state
        guard let roundValue = values["round"] else { throw refuse("`round` is missing") }
        guard let round = roundValue as? Int, round >= 1 else {
            throw refuse("`round` is a whole number from 1, not \(roundValue)")
        }
        self.round = round
        findings = try text("findings", required: false)
        if state == .closed, findings == nil {
            throw refuse("`findings` is missing: a closed spike says where its findings went")
        }
    }

    /// Whether `text` names a real day as `YYYY-MM-DD`.
    static func isDay(_ text: String) -> Bool {
        let parts = text.split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0].count == 4, parts[1].count == 2, parts[2].count == 2,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return false }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let components = DateComponents(year: y, month: m, day: d)
        return components.isValidDate(in: calendar)
    }

    /// The spike's movies: the movie files at the folder's top level, by name. Folders are not entered, so nothing
    /// under `props/`, `styles/`, `reference/` or `out/` is one, and neither is `spike.toml` nor a cast member's file.
    public var movies: [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.sorted().compactMap { name -> URL? in
            guard !name.hasPrefix("."), name != Spike.file else { return nil }
            let url = folder.appendingPathComponent(name)
            var isFolder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), !isFolder.boolValue else { return nil }
            guard SceneFiles.isScene(url), !CastMemberFile.isCastMember(url) else { return nil }
            return url
        }
    }

    /// The folder a round's pictures go to: `out/r<n>/`.
    public func roundFolder(_ round: Int? = nil) -> URL {
        folder.appendingPathComponent("out").appendingPathComponent("r\(round ?? self.round)")
    }

    /// Starts the next round: writes `round` one higher into `spike.toml`, touching nothing else in the file, and
    /// gives the spike as it now reads. A closed spike is refused.
    public func nextRound() throws -> Spike {
        guard state == .open else { throw LivenError("\(name) is closed; a closed spike draws no more rounds") }
        var file = try SceneFile(contentsOf: url)
        try file.set(round + 1, at: "round")
        try file.save()
        return try Spike(folder: folder)
    }
}

/// Every spike under a `spikes/` folder, and the one line each that `liven spike --list` prints.
public enum Spikes {
    /// One folder of the spikes folder that holds a `spike.toml`: the spike, or why its file was refused.
    public enum Entry {
        case spike(Spike)
        case refused(name: String, why: String)

        /// The folder's name.
        public var name: String {
            switch self {
            case .spike(let s): return s.name
            case .refused(let name, _): return name
            }
        }
    }

    /// The spikes under `folder`, by name: each folder in it holding a `spike.toml`, read, or refused with why. A
    /// folder with no `spike.toml` is no spike and is left out.
    public static func list(in folder: URL) throws -> [Entry] {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isFolder), isFolder.boolValue else {
            throw LivenError("\(folder.path) is not a folder of spikes")
        }
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        return names.compactMap { name -> Entry? in
            guard !name.hasPrefix(".") else { return nil }
            let sub = folder.appendingPathComponent(name)
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: sub.path, isDirectory: &isDir), isDir.boolValue, Spike.isSpike(sub) else { return nil }
            do { return .spike(try Spike(folder: sub)) } catch { return .refused(name: name, why: "\(error)") }
        }
    }

    /// One line an entry: the name, padded to the longest, then the state and round and the question, or `refused`
    /// and why. `drawing-manner  closed  r2  How should …`.
    public static func listing(_ entries: [Entry]) -> [String] {
        let width = entries.map { $0.name.count }.max() ?? 0
        return entries.map { entry in
            let name = entry.name.padding(toLength: width, withPad: " ", startingAt: 0)
            switch entry {
            case .spike(let s):
                return "\(name)  \(s.state.rawValue.padding(toLength: 6, withPad: " ", startingAt: 0))  r\(s.round)  \(s.question)"
            case .refused(_, let why):
                return "\(name)  refused  \(why)"
            }
        }
    }
}
