// A shoot's record: what happened, written as a bundle's `shoot.json`.
//
// Every time in it is in perform seconds, from the moment perform began, the time the movie's `from` stands at. A bundle
// is written whole or not at all: into `<folder>.partial/` first, then moved into `<folder>`, so a movie never binds to
// half a record. A folder already at `<folder>` is replaced only when it is itself a shoot bundle, and it is moved aside
// before the new one goes in and deleted after, so a failure at any step leaves the old bundle or the new one.
// Its pictures, where a shoot films them, are carried into the same folder before it moves.

import Foundation

public struct ShootRecord {
    /// How an anchor's rect was found: `locate`d by the conductor, or sent by the setup program.
    public struct Anchor {
        public var rect: Rect
        public var by: String
        /// The anchor string a `locate` was sent, nil for one the setup program sent.
        public var anchor: String?

        public init(rect: Rect, by: String, anchor: String? = nil) {
            self.rect = rect
            self.by = by
            self.anchor = anchor
        }
    }

    /// An act that was sent, with when it was sent and answered and what it answered.
    public struct SentAct {
        public var at: Double
        public var time: String
        public var verb: String
        public var fields: [String: Any]
        public var sent: Double
        public var answered: Double
        public var value: Any
        /// The mark this act records, by name, so a reader finds an act by its mark rather than by its time.
        public var mark: String? = nil
    }

    /// The pictures perform was filmed as: `shoot.json`'s `pictures` object, and the files it names, each moved into
    /// the bundle under its name when the bundle is written.
    public struct Pictures {
        public var object: [String: Any]
        public var files: [(from: URL, name: String)]

        public init(object: [String: Any], files: [(from: URL, name: String)]) {
            self.object = object
            self.files = files
        }
    }

    /// The record's version.
    public static let version = 1
    /// The record's name in a bundle.
    public static let fileName = "shoot.json"

    public var id: String
    public var started: Date
    public var subject: Hello
    public var window: WindowState
    public var anchors: [String: Anchor]
    public var marks: [String: Double]
    public var acts: [SentAct]
    public var notes: [String: Any]
    /// Perform's length.
    public var length: Double
    /// The movie as the shoot file named it, nil where it named none.
    public var movie: String?
    /// The movie time perform started at.
    public var from: Double
    /// The pictures, nil for a shoot that kept none.
    public var pictures: Pictures? = nil

    /// The latest any act was sent past its time.
    public var late: Double { acts.map { $0.sent - $0.at }.max() ?? 0 }

    /// The record as `shoot.json`'s object.
    public var json: [String: Any] {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        var anchorTable: [String: Any] = [:]
        for (name, anchor) in anchors {
            var entry: [String: Any] = ["rect": anchor.rect.array, "by": anchor.by]
            if let string = anchor.anchor { entry["anchor"] = string }
            anchorTable[name] = entry
        }
        return [
            "shoot": Self.version,
            "id": id,
            "started": formatter.string(from: started),
            "subject": ["protocol": subject.protocol, "name": subject.name, "bundle_id": subject.bundleID,
                        "version": subject.version, "capabilities": subject.capabilities, "verbs": subject.verbs] as [String: Any],
            "window": ["content": window.content, "frame": window.frame, "scale": window.scale,
                       "windows": window.windows] as [String: Any],
            "anchors": anchorTable,
            "marks": marks,
            "acts": acts.map { act -> [String: Any] in
                var entry: [String: Any] = ["at": act.at, "time": act.time, "verb": act.verb, "fields": act.fields,
                                            "sent": act.sent, "answered": act.answered, "value": act.value]
                if let mark = act.mark { entry["mark"] = mark }
                return entry
            },
            "notes": notes,
            "length": length,
            "movie": movie.map { ["file": $0, "from": from] as [String: Any] } ?? NSNull(),
            "pictures": pictures?.object ?? NSNull(),
        ]
    }

    /// The one line `liven shoot run` prints of a shoot written to `bundle`.
    public func summary(bundle: URL) -> [String: Any] {
        var out: [String: Any] = [
            "bundle": bundle.path,
            "anchors": anchors.count,
            "acts": acts.count,
            "marks": marks.count,
            "notes": notes.count,
            "length": length,
            "late": late,
        ]
        if let pictures {
            out["frames"] = (pictures.object["frames"] as? [Any])?.count ?? 0
            if let movie = pictures.object["movie"] as? String { out["movie"] = movie }
        }
        return out
    }

    /// `shoot.json`'s bytes, keys sorted.
    public func data() throws -> Data {
        let object = json
        guard JSONSerialization.isValidJSONObject(object) else {
            throw WireError.invalid("the shoot's record holds a value JSON cannot write")
        }
        return try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
    }

    /// Writes the bundle `folder` whole: `shoot.json` into `<folder>.partial/`, which then takes `folder`'s place. A
    /// `folder` already there is refused unless it is a shoot bundle, a folder holding `shoot.json`: `--out` may name a
    /// folder by mistake, and nothing but a bundle is Liven's to replace. The old bundle is renamed to
    /// `<folder>.replaced` while the new one moves in, and deleted only once it has, or put back where the move fails.
    public func write(to folder: URL) throws {
        let files = FileManager.default
        let beside = folder.deletingLastPathComponent()
        let partial = beside.appendingPathComponent(folder.lastPathComponent + ".partial")
        let replaced = beside.appendingPathComponent(folder.lastPathComponent + ".replaced")
        if files.fileExists(atPath: folder.path), !Self.isBundle(folder) {
            throw WireError.invalid("\(folder.path) is there and is not a shoot bundle (it holds no \(Self.fileName)): "
                + "a shoot replaces only a bundle of its own")
        }
        try? files.removeItem(at: partial)
        try files.createDirectory(at: partial, withIntermediateDirectories: true)
        do {
            for file in pictures?.files ?? [] {
                try files.moveItem(at: file.from, to: partial.appendingPathComponent(file.name))
            }
            try data().write(to: partial.appendingPathComponent(Self.fileName), options: .atomic)
        } catch {
            try? files.removeItem(at: partial)
            throw error
        }
        var setAside = false
        if files.fileExists(atPath: folder.path) {
            try? files.removeItem(at: replaced)
            do {
                try files.moveItem(at: folder, to: replaced)
            } catch {
                try? files.removeItem(at: partial)
                throw error
            }
            setAside = true
        }
        do {
            try files.moveItem(at: partial, to: folder)
        } catch {
            if setAside { try? files.moveItem(at: replaced, to: folder) }
            try? files.removeItem(at: partial)
            throw error
        }
        if setAside { try? files.removeItem(at: replaced) }
    }

    /// Whether `url` is a shoot bundle: a folder holding `shoot.json`.
    public static func isBundle(_ url: URL) -> Bool {
        var folder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &folder), folder.boolValue else { return false }
        return FileManager.default.fileExists(atPath: url.appendingPathComponent(fileName).path)
    }
}
