import Foundation

/// A template that carries a cast use: `[template.<name>]` holding `cast-member`, up its `like` chain or itself, which a
/// scene puts on the Stage with `[[shape]] like = "<name>"`.
public struct Casting {
    /// The template's name.
    public let name: String
    /// The cast member it uses.
    public let castMember: String
    /// The params it sets.
    public let with: [String: Any]
    /// The height it is drawn at, where it says.
    public let size: Double?
    /// The referred file it came from; nil for the scene's own.
    public let file: URL?

    /// The castings among `templates`, a `[template]` table as a scene reads it, by name; `given` says which came
    /// from a referred file.
    public static func all(in templates: [String: Any], given: [String: URL] = [:]) -> [Casting] {
        var castings: [Casting] = []
        for name in templates.keys.sorted() {
            guard let t = try? Templates.resolve(name, in: Table(templates, path: "template"), missing: { LivenError("") }),
                  let castMember = t["cast-member"] as? String else { continue }
            castings.append(Casting(name: name, castMember: castMember, with: t["with"] as? [String: Any] ?? [:], size: Table.double(t["size"]), file: given["template.\(name)"]))
        }
        return castings
    }
}

/// Where a scene's shared values came from, when it names other scene files with `refer`: the files, what each
/// gave, and what a reader of the scene needs of them without reading them again.
public struct Referral {
    /// Every referred file, nearer first and earlier first, each once.
    public let files: [URL]
    /// The scene's own `refer` entries, as written and as found.
    public let direct: [(written: String, url: URL)]
    /// For each value a referred file gave that the scene does not write, the file it came from: `size`, `fps`,
    /// `style.<key>`, `physics.<key>`, `template.<name>`, `data.<name>`, `cells.<name>` and `bingo`.
    public let given: [String: URL]
    /// The `[template]` table as the scene reads it, its own and those given.
    public let templates: [String: Any]
    /// The templates that carry a cast use, by name.
    public let castings: [Casting]
    /// Each referred file's own values with what it refers to laid under them.
    public let resolved: [URL: [String: Any]]
    /// The referred files' folders, each once, the scene's own left out.
    public let folders: [URL]
    /// The referred files' `bingo` blocks, nearer first, each with the name its errors give.
    public let blocks: [(source: String, text: String)]

    /// The line `liven check` prints: the files the scene names and, in groups, what they gave it.
    public var summary: String {
        var gave: [String] = []
        for k in ["size", "fps"] where given[k] != nil { gave.append(k) }
        for k in Refer.settings where given.keys.contains(where: { $0.hasPrefix("\(k).") }) { gave.append(k) }
        for (k, one, many) in [("template", "template", "templates"), ("data", "data list", "data lists"), ("cells", "cell", "cells")] {
            let n = given.keys.filter { $0.hasPrefix("\(k).") }.count
            if n > 0 { gave.append("\(n) \(n == 1 ? one : many)") }
        }
        if !blocks.isEmpty { gave.append("bingo") }
        let names = direct.map(\.written).joined(separator: ", ")
        return "refers to: \(names)" + (gave.isEmpty ? " (gives nothing the movie does not write)" : " (gives \(gave.joined(separator: ", ")))")
    }
}

/// A scene's `refer`: the scene files it shares with, whose frame, rate, look, physics, templates, data, cells and
/// Bingo names are laid under its own. Read once, before anything else reads the scene's values, so every reader
/// after it reads one set of values.
///
/// A file's own values win over what it refers to, and an earlier file in a list over a later one, down every chain.
/// A file reached again on its own chain is a loop and refused; one reached by two branches is read once. A referred
/// file's picture and timing (its shapes, groups, beats, stills, states, gos, narration, `end`, `clear` and
/// `choreography`) are never given.
enum Refer {
    struct Resolved {
        /// The scene's values with what it refers to laid under them, and no `refer`.
        let values: [String: Any]
        /// Nil for a scene with no `refer`.
        let referral: Referral?
        /// The written field order of each inline data list a referred file gave.
        let dataOrder: [String: [String]]
    }

    /// The keys a referred file gives, and the ones of them that are tables of settings, merged table into table.
    static let settings = ["style", "physics", "light", "camera"]
    static let named = ["template", "data", "cells", "expression"]
    /// What a pile reads of what a referred file gives: its frame and its look.
    static let pileReads: Set<String> = ["size", "fps", "style", "cells"]

    static let shape = "`refer` is a movie file's path, or a list of them, each read from the movie's folder"

    /// A file read and resolved: everything it holds with what it refers to laid under, where each given value came
    /// from, and what it passes on.
    private struct Node {
        let url: URL
        var values: [String: Any]
        var provenance: [String: URL]
        var order: [String: [String]]
        var files: [URL]
        var blocks: [(source: String, text: String, file: URL)]
    }

    /// `values` with what its `refer` names laid under them. A scene with no `refer` gets its values back as they
    /// were, the same dictionary.
    static func resolve(_ values: [String: Any], text: String, at url: URL) throws -> Resolved {
        guard let written = values["refer"] else { return Resolved(values: values, referral: nil, dataOrder: [:]) }
        let top = url.standardizedFileURL
        let folder = top.deletingLastPathComponent()
        func shown(_ u: URL) -> String {
            let base = folder.path.hasSuffix("/") ? folder.path : folder.path + "/"
            return u.path.hasPrefix(base) ? String(u.path.dropFirst(base.count)) : u.path
        }
        var memo: [URL: Node] = [:]

        func entries(_ any: Any, of owner: URL) throws -> [(written: String, url: URL)] {
            let list: [Any]
            if let s = any as? String { list = [s] } else if let a = any as? [Any] { list = a } else { throw LivenError(where_(owner) + shape) }
            return try list.map { item in
                guard let s = item as? String, !s.trimmingCharacters(in: .whitespaces).isEmpty else { throw LivenError(where_(owner) + shape) }
                let base = owner.deletingLastPathComponent()
                let found = (s.hasPrefix("/") ? URL(fileURLWithPath: s) : base.appendingPathComponent(s)).standardizedFileURL
                return (s, found)
            }
        }
        func where_(_ owner: URL) -> String { owner == top ? "" : "\(shown(owner)): " }

        func read(_ u: URL, written s: String, from owner: URL, stack: [URL]) throws -> Node {
            if let i = stack.firstIndex(of: u) {
                throw LivenError("`refer` makes a loop: " + (stack[i...] + [u]).map(shown).joined(separator: " → "))
            }
            if let done = memo[u] { return done }
            guard FileManager.default.fileExists(atPath: u.path) else {
                throw LivenError("\(where_(owner))`refer` names `\(s)`: no such file (looked for \(u.path))")
            }
            guard SceneFiles.isScene(u) else {
                throw LivenError("\(where_(owner))`refer` names `\(s)`, which is not a movie file (a movie is .\(SceneFiles.extensions.joined(separator: ", .")))")
            }
            if CastMemberFile.isCastMember(u) { throw LivenError("\(where_(owner))`refer` names `\(s)`, a cast member, not a movie") }
            let text: String
            var own: [String: Any]
            do {
                text = try String(contentsOf: u, encoding: .utf8)
                own = try sceneValues(text, at: u)
            } catch {
                throw LivenError("`refer` `\(shown(u))`: \(error is LivenError ? "\(error)" : error.localizedDescription)")
            }
            rewritePaths(&own, from: u.deletingLastPathComponent())
            var node = Node(url: u, values: own, provenance: [:], order: [:], files: [], blocks: [])
            for key in given(own) { node.provenance[key] = u }
            let ownOrder = dataOrder(own, text: text, at: u)
            node.order = ownOrder
            if let block = own["bingo"] as? String { node.blocks.append(("\(u.lastPathComponent) bingo", block, u)) }
            if let more = own["refer"] {
                node.values["refer"] = nil
                for (w, next) in try entries(more, of: u) {
                    let child = try read(next, written: w, from: u, stack: stack + [u])
                    layUnder(&node, child, all: true)
                }
            }
            memo[u] = node
            return node
        }

        var scene = Node(url: top, values: values, provenance: [:], order: [:], files: [], blocks: [])
        scene.values["refer"] = nil
        let direct = try entries(written, of: top)
        let pile = (values["choreography"] as? String) == "pile"
        for (w, u) in direct {
            let child = try read(u, written: w, from: top, stack: [top])
            layUnder(&scene, child, all: !pile)
        }

        let templates = scene.values["template"] as? [String: Any] ?? [:]
        let castings = Casting.all(in: templates, given: scene.provenance)
        var folders: [URL] = []
        for f in scene.files {
            let d = f.deletingLastPathComponent().standardizedFileURL
            if d != folder, !folders.contains(d) { folders.append(d) }
        }
        var resolved: [URL: [String: Any]] = [:]
        for f in scene.files { resolved[f] = memo[f]?.values }
        let referral = Referral(
            files: scene.files, direct: direct, given: scene.provenance, templates: templates, castings: castings,
            resolved: resolved, folders: folders, blocks: scene.blocks.map { ($0.source, $0.text) })
        return Resolved(values: scene.values, referral: referral, dataOrder: scene.order)
    }

    /// The provenance keys of what `values` would give.
    private static func given(_ values: [String: Any]) -> [String] {
        var out: [String] = []
        for k in ["size", "fps"] where values[k] != nil { out.append(k) }
        for k in settings + named { if let t = values[k] as? [String: Any] { out += t.keys.map { "\(k).\($0)" } } }
        if values["bingo"] is String { out.append("bingo") }
        return out
    }

    /// What `child` gives laid under `node`'s own: nothing `node` writes is replaced. With `all` false, only what a
    /// pile reads.
    private static func layUnder(_ node: inout Node, _ child: Node, all: Bool) {
        let file = child.url
        func from(_ key: String) -> URL { child.provenance[key] ?? file }
        for k in ["size", "fps"] where node.values[k] == nil {
            if let v = child.values[k] { node.values[k] = v; node.provenance[k] = from(k) }
        }
        for k in settings where all || pileReads.contains(k) {
            guard let given = child.values[k] as? [String: Any] else { continue }
            let own = node.values[k] as? [String: Any] ?? [:]
            for key in given.keys where own[key] == nil { node.provenance["\(k).\(key)"] = from("\(k).\(key)") }
            node.values[k] = deepMerge(given, own)
        }
        for k in named where all || pileReads.contains(k) {
            guard let given = child.values[k] as? [String: Any] else { continue }
            var own = node.values[k] as? [String: Any] ?? [:]
            for (name, v) in given where own[name] == nil {
                own[name] = v
                node.provenance["\(k).\(name)"] = from("\(k).\(name)")
                if k == "data", let order = child.order[name] { node.order[name] = order }
            }
            node.values[k] = own
        }
        if all {
            for b in child.blocks where !node.blocks.contains(where: { $0.file == b.file }) {
                node.blocks.append(b)
                if node.provenance["bingo"] == nil, node.url != b.file, node.values["bingo"] == nil { node.provenance["bingo"] = b.file }
            }
        }
        for f in [file] + child.files where !node.files.contains(f) { node.files.append(f) }
    }

    /// The paths a referred file writes in what it gives, made whole from its own folder: a style named by a `.toml`
    /// path, and each data list's `file`.
    private static func rewritePaths(_ values: inout [String: Any], from folder: URL) {
        func whole(_ s: String) -> String { s.hasPrefix("/") ? s : folder.appendingPathComponent(s).standardizedFileURL.path }
        if var style = values["style"] as? [String: Any], let name = style["name"] as? String, name.lowercased().hasSuffix(".toml") {
            style["name"] = whole(name)
            values["style"] = style
        }
        if var data = values["data"] as? [String: Any] {
            for (name, v) in data {
                if var d = v as? [String: Any], let f = d["file"] as? String { d["file"] = whole(f); data[name] = d }
            }
            values["data"] = data
        }
    }

    /// The look the scene at `scene` names in `[style] name`: its own, or with none the one a file it refers to
    /// gives, a `.toml` path among them made whole from the folder of the file that wrote it. Nil where no file names
    /// one or the scene does not read; a scene whose `refer` does not resolve answers with its own.
    static func styleName(ofScene scene: URL) -> String? {
        guard let text = try? String(contentsOf: scene, encoding: .utf8), let own = try? sceneValues(text, at: scene) else { return nil }
        let values = (try? resolve(own, text: text, at: scene))?.values ?? own
        return (values["style"] as? [String: Any])?["name"] as? String
    }
}
