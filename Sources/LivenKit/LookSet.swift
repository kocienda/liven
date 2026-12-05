import CoreGraphics
import Foundation

/// The looks check's set of reference pictures, read from a manifest: `Looks/looks.toml` in the tree, each picture a
/// `[[look]]` table.
///
/// A look is a still of a movie at a moment or in a state, drawn as `liven still` draws it at scale 1 with its ground,
/// or a whole-cast sheet of one look, drawn as `liven sheet --style <look>` draws it. A look says:
///
/// - `name`, required and unique, of `a`–`z`, `0`–`9` and `-`: its reference is `<name>.png`;
/// - exactly one of `movie`, a movie file, and `sheet`, the look whose whole cast it draws;
/// - for a movie, optionally `at` (seconds, 0 by default) or `state`, not both, and `style`, `styles` (a styles
///   folder), `bind` (a bindings file) and `cards` (draw the camera's cards), as `liven still` takes them.
///
/// Paths are relative to the manifest's folder unless absolute. A manifest that says anything else is refused with the
/// file, the entry and the key named.
public struct LookSet {
    /// The keys a `[[look]]` may hold.
    public static let keys = ["name", "movie", "sheet", "at", "state", "style", "styles", "bind", "cards"]

    /// The manifest.
    public let url: URL
    /// Its looks, in the order written.
    public let looks: [LookEntry]

    /// The look named `name`.
    public func look(named name: String) -> LookEntry? { looks.first { $0.name == name } }

    public init(contentsOf url: URL) throws {
        self.url = url.standardizedFileURL
        let file = self.url
        let folder = file.deletingLastPathComponent()
        func refuse(_ why: String) -> LivenError { LivenError("\(file.path): \(why)") }
        let values: [String: Any]
        do { values = try SceneFile(contentsOf: file).values } catch { throw refuse("\(error)") }
        if let stray = values.keys.sorted().first(where: { $0 != "look" }) {
            throw refuse("`\(stray)` is not a key of a looks manifest; it holds `[[look]]` tables alone")
        }
        guard let list = values["look"] as? [Any] else {
            throw refuse(values["look"] == nil ? "it has no `[[look]]` tables" : "`look` is a list of `[[look]]` tables")
        }
        var looks: [LookEntry] = []
        var names: Set<String> = []
        for (index, item) in list.enumerated() {
            guard let table = item as? [String: Any] else { throw LivenError("\(file.path): look \(index + 1) is not a table") }
            let named = (table["name"] as? String).map { " (\($0))" } ?? ""
            func refuse(_ key: String, _ why: String) -> LivenError {
                LivenError("\(file.path): look \(index + 1)\(named), `\(key)`: \(why)")
            }
            if let stray = table.keys.sorted().first(where: { !LookSet.keys.contains($0) }) {
                throw refuse(stray, "is not a key of a look; it says \(LookSet.keys.map { "`\($0)`" }.joined(separator: ", "))")
            }
            func text(_ key: String) throws -> String? {
                guard let value = table[key] else { return nil }
                guard let s = value as? String, !s.isEmpty else { throw refuse(key, "is a string that is not empty") }
                return s
            }
            func path(_ key: String) throws -> URL? {
                guard let written = try text(key) else { return nil }
                let resolved = written.hasPrefix("/") ? URL(fileURLWithPath: written) : folder.appendingPathComponent(written)
                guard FileManager.default.fileExists(atPath: resolved.path) else { throw refuse(key, "\(resolved.standardizedFileURL.path) does not exist") }
                return resolved.standardizedFileURL
            }
            guard let name = try text("name") else { throw refuse("name", "is missing") }
            guard name.allSatisfy({ ("a" ... "z").contains($0) || ("0" ... "9").contains($0) || $0 == "-" }) else {
                throw refuse("name", "is written of a–z, 0–9 and -, not \"\(name)\"")
            }
            guard names.insert(name).inserted else { throw refuse("name", "\"\(name)\" is given twice") }

            let movie = try path("movie")
            let sheet = try text("sheet")
            switch (movie, sheet) {
            case (nil, nil): throw refuse("movie", "a look draws a `movie` or a `sheet`, and this says neither")
            case (_?, _?): throw refuse("sheet", "a look draws a `movie` or a `sheet`, not both")
            default: break
            }
            if let sheet {
                if let other = table.keys.sorted().first(where: { $0 != "name" && $0 != "sheet" }) {
                    throw refuse(other, "is for a movie: a sheet look says `name` and `sheet` alone")
                }
                looks.append(LookEntry(name: name, source: .sheet(sheet)))
                continue
            }
            var at = 0.0
            if let value = table["at"] {
                if let n = value as? Int { at = Double(n) } else if let x = value as? Double, x.isFinite { at = x }
                else { throw refuse("at", "is a number of seconds") }
                guard at >= 0 else { throw refuse("at", "is a time from 0, not \(at)") }
            }
            let state = try text("state")
            if state != nil, table["at"] != nil { throw refuse("state", "a state is a picture with no time, so not with `at`") }
            var cards = false
            if let value = table["cards"] {
                guard let flag = value as? Bool else { throw refuse("cards", "is true or false") }
                cards = flag
            }
            looks.append(LookEntry(name: name, source: .movie(LookEntry.Movie(
                file: movie!, at: at, state: state, style: try text("style"), styles: try path("styles"), bind: try path("bind"), cards: cards
            ))))
        }
        self.looks = looks
    }
}

/// One picture of the looks check, and how it is drawn.
public struct LookEntry: Equatable {
    /// A still of a movie, as `liven still` takes it.
    public struct Movie: Equatable {
        public var file: URL
        public var at: Double
        public var state: String?
        public var style: String?
        public var styles: URL?
        public var bind: URL?
        public var cards: Bool
    }

    public enum Source: Equatable {
        case movie(Movie)
        /// A whole-cast sheet of this look.
        case sheet(String)
    }

    public let name: String
    public let source: Source

    /// The picture, drawn as `liven still` (at scale 1, with its ground) or `liven sheet` draws it.
    ///
    /// A simulated movie is worked out only as far as its moment, as `liven still` works it. The carried styles are read
    /// once a process (`StyleFolder.carriedRoot` is kept the first time it is asked), so a caller that wants a tree's
    /// own styles sets `StyleFolder.rootVariable` before the first look is drawn, as `liven looks` does.
    public func draw() throws -> CGImage {
        switch source {
        case let .sheet(look):
            let (image, failures) = try CastSheet(looks: [look], members: .all).image()
            guard failures.isEmpty else {
                throw LivenError("the \(look) cast sheet could not draw " + failures.map { "\($0.member) (\($0.reason))" }.joined(separator: ", "))
            }
            return image
        case let .movie(m):
            let bindings = try m.bind.map { try Bindings(json: $0) } ?? Bindings()
            let drawing = try loadDrawing(scene: m.file, style: m.style, styles: m.styles, bindings: bindings, picture: m.state, bake: .later, cards: m.cards)
            let t = m.state == nil ? m.at : 0
            try drawing.bake(through: t, progress: nil)
            return try drawing.image(at: t, scale: 1, ground: true)
        }
    }
}
