// A shoot's record: what happened, written as a bundle's `shoot.json`.
//
// Every time in it is in perform seconds, from the moment perform began, the time the movie's `from` stands at. A bundle
// is written whole or not at all: into `<folder>.partial/` first, then moved over `<folder>`, so a movie never binds to
// half a record.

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
                ["at": act.at, "time": act.time, "verb": act.verb, "fields": act.fields, "sent": act.sent,
                 "answered": act.answered, "value": act.value]
            },
            "notes": notes,
            "length": length,
            "movie": movie.map { ["file": $0, "from": from] as [String: Any] } ?? NSNull(),
            "pictures": NSNull(),
        ]
    }

    /// `shoot.json`'s bytes, keys sorted.
    public func data() throws -> Data {
        let object = json
        guard JSONSerialization.isValidJSONObject(object) else {
            throw WireError.invalid("the shoot's record holds a value JSON cannot write")
        }
        return try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
    }

    /// Writes the bundle `folder` whole: `shoot.json` into `<folder>.partial/`, which then replaces `folder`.
    public func write(to folder: URL) throws {
        let files = FileManager.default
        let partial = folder.deletingLastPathComponent().appendingPathComponent(folder.lastPathComponent + ".partial")
        try? files.removeItem(at: partial)
        try files.createDirectory(at: partial, withIntermediateDirectories: true)
        do {
            try data().write(to: partial.appendingPathComponent(Self.fileName), options: .atomic)
            if files.fileExists(atPath: folder.path) { try files.removeItem(at: folder) }
            try files.moveItem(at: partial, to: folder)
        } catch {
            try? files.removeItem(at: partial)
            throw error
        }
    }
}
