import Foundation

/// What one source gave and, if it gave nothing, why.
public struct SourceReport: Sendable, Codable, Equatable {
    public var name: String
    public var candidates: Int
    public var note: String

    public init(name: String, candidates: Int, note: String) {
        self.name = name
        self.candidates = candidates
        self.note = note
    }
}

public struct ManifestEntry: Sendable, Codable, Equatable {
    public var file: String
    public var image: String
    public var page: String?
    public var domain: String
    public var width: Int
    public var height: Int
    public var source: String
}

/// The record of a run: one line an image, then the sources and the tally.
public struct Manifest: Sendable, Codable, Equatable {
    public var query: String?
    public var pages: [String]
    public var date: String
    public var userAgent: String
    public var images: [ManifestEntry]
    public var sources: [SourceReport]
    public var tally: [String: Int]
    public var droppedHosts: [String: String]

    public var domains: Int { Set(images.map(\.domain)).count }

    public static func fileName(_ number: Int, of count: Int, ext: String) -> String {
        let width = max(2, String(count).count)
        let digits = String(number)
        return String(repeating: "0", count: max(0, width - digits.count)) + digits + "." + ext
    }

    public init(query: String?, pages: [URL], userAgent: String, kept: [Kept], files: [String], sources: [SourceReport],
                tally: [String: Int], droppedHosts: [String: String], date: Date = Date()) {
        self.query = query
        self.pages = pages.map(\.absoluteString)
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withFullDate]
        self.date = f.string(from: date)
        self.userAgent = userAgent
        images = zip(kept, files).map { k, file in
            ManifestEntry(file: file, image: k.candidate.image.absoluteString, page: k.candidate.page?.absoluteString,
                          domain: k.site, width: k.info.width, height: k.info.height, source: k.candidate.source)
        }
        self.sources = sources
        self.tally = tally
        self.droppedHosts = droppedHosts
    }

    public func markdown() -> String {
        var s = "# imagefind\n\n"
        if let query { s += "Query: \(query)\n" }
        if !pages.isEmpty { s += "Pages: \(pages.joined(separator: " "))\n" }
        s += "Fetched: \(date), as `\(userAgent)`. For looking and measuring only; delete when done.\n\n"
        s += "## Images (\(images.count) from \(domains) domains)\n\n"
        for e in images {
            s += "- `\(e.file)` — \(e.image) — page: \(e.page ?? "none") — \(e.domain) — \(e.width)×\(e.height)\n"
        }
        s += "\n## Sources\n\n"
        for r in sources { s += "- \(r.name): \(r.candidates) candidates — \(r.note)\n" }
        if !tally.isEmpty {
            s += "\n## Tally\n\n"
            for (k, v) in tally.sorted(by: { $0.key < $1.key }) { s += "- \(k): \(v)\n" }
        }
        if !droppedHosts.isEmpty {
            s += "\n## Hosts dropped\n\n"
            for (h, why) in droppedHosts.sorted(by: { $0.key < $1.key }) { s += "- \(h): \(why)\n" }
        }
        return s
    }

    public func json() throws -> Data {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try e.encode(self)
    }
}
