
// Save As…: a movie copied to another place it names, with what it draws from carried so the copy draws as the movie
// did: the cast members it uses and their pictures into `props/` beside the copy, its own pictures, bindings, data and
// narration (the words file, the take and the script) beside it, and a style named by a path named from the new
// place. A `.toml` movie saved as `.liven` is the same text under the new name.
//
// A movie's `refer` is named from the new place, so the copy refers to the same files the movie did; a referred
// file is never copied, since it is shared, and one named by a whole path is left as written.
//
// The copy says first which files it would replace that differ, and which things it could not carry.

import Foundation
import LivenKit
import Underling

public struct SaveAsCopy {
    /// The scene file to be written.
    public let scene: URL
    /// The scene it is copied from.
    public let source: URL
    /// The text written as `scene`, where it is not `source`'s as it stands: the style is named another way.
    public let text: String?
    /// Every other file of the copy: the cast members, their pictures, the scene's own pictures, its bindings, a style.
    public let files: [CastMemberCopy.File]
    /// The files it would replace whose bytes differ from what would be written, `scene` among them where it is
    /// there and differs. A caller whose save panel already asked about `scene` leaves that one out.
    public let differing: [URL]
    /// What is not carried, each with why: a cast member that is not there, a picture named whole or from outside the
    /// folder, a style that could not be moved.
    public let left: [String]

    /// Writes every file, replacing what is there, and makes the folders it needs.
    public func perform() throws {
        try CastMemberCopy.write(files)
        try FileManager.default.createDirectory(at: scene.deletingLastPathComponent(), withIntermediateDirectories: true)
        let data = try text.map { Data($0.utf8) } ?? Data(contentsOf: source)
        try data.write(to: scene, options: .atomic)
    }

    /// The copy of the scene at `source` to `scene`, its cast members from one folder to another. `style` says what the
    /// copy's `style.name` is to be, given the style the source names and the file that is; it answers the name to
    /// write (nil to leave it) and a file to copy, or throws nothing and lists why it cannot in `left`.
    init(of source: URL, to scene: URL, propsFrom: URL, propsTo: URL,
         styles: URL? = nil,
         style: (_ named: String, _ file: URL?) -> (name: String?, copy: CastMemberCopy.File?, left: String?)) throws {
        if let why = FolderExport.notAScene(source) { throw LivenError("\(source.lastPathComponent): \(why)") }
        let toml = SceneFiles.isTOML(source)
        let values: [String: Any]
        var file: SceneFile?
        if toml {
            file = try SceneFile(contentsOf: source)
            // What the scene uses is read in today's names; the copy's text stays as the source wrote it.
            values = Upgrading.values(of: file!)
        } else {
            values = Upgrading.values(try JSONSerialization.jsonObject(with: Data(contentsOf: source)) as? [String: Any] ?? [:])
        }
        var files: [CastMemberCopy.File] = [], left: [String] = []
        let shapes = ShapeList.all(in: values).flatMap(\.shapes)

        // The cast members it uses, each once, with the pictures they name. A use copied by `each` names its cast member from the
        // list's items, `cast-member = "$item"`, so it uses every name its copies fill in.
        var members: [String] = []
        let filled = SaveAsCopy.filledNames(values, source: source)
        for shape in shapes {
            guard let name = shape["cast-member"] as? String else { continue }
            for one in filled(name, shape) where !members.contains(one) { members.append(one) }
        }
        // And the member each casting names: a `[template.<name>]` holding `cast-member`, itself or up its `like` chain.
        let castings = values["template"] as? [String: Any] ?? [:]
        for name in castings.keys.sorted() {
            var at = castings[name] as? [String: Any], seen: Set<String> = [name]
            while let t = at {
                if let castMember = t["cast-member"] as? String {
                    if !castMember.contains("$"), !members.contains(castMember) { members.append(castMember) }
                    break
                }
                guard let up = t["like"] as? String, seen.insert(up).inserted else { break }
                at = castings[up] as? [String: Any]
            }
        }
        let cast = StyleCast.of(scene: source, styles: styles)
        for name in members {
            let castMember = propsFrom.appendingPathComponent("\(name).toml")
            guard FileManager.default.fileExists(atPath: castMember.path) else {
                // A member of the style's cast, or of the fallback's, is used by name wherever the copy goes: there
                // is nothing to carry.
                if cast.file(named: name) != nil || StyleCast.fallback.file(named: name) != nil { continue }
                left.append("the cast member `\(name)` is not there (looked for \(castMember.path))")
                continue
            }
            let copy = try CastMemberCopy(of: castMember, into: propsTo)
            files += copy.files
            left += copy.left
        }

        // The pictures the scene itself names, which it reads from its own folder.
        let templates = values["template"] as? [String: Any] ?? [:]
        var pictures: [String] = []
        for shape in shapes {
            let base = (shape["like"] as? String).flatMap { templates[$0] as? [String: Any] } ?? [:]
            guard (shape["kind"] ?? base["kind"]) as? String == "picture", let path = (shape["path"] ?? base["path"]) as? String else { continue }
            if !pictures.contains(path) { pictures.append(path) }
        }
        let carried = CastMemberCopy.carry(pictures, from: source.deletingLastPathComponent(), to: scene.deletingLastPathComponent(), whose: "the movie's")
        files += carried.files
        left += carried.left

        // The files `[data]` names, read from the scene's own folder, which the copy reads from its own; one named by
        // a whole path is read from where it is, whichever scene names it.
        var named: [String] = []
        for case let entry as [String: Any] in (values["data"] as? [String: Any] ?? [:]).values {
            if let path = entry["file"] as? String, !path.hasPrefix("/"), !named.contains(path) { named.append(path) }
        }
        let data = CastMemberCopy.carry(named.sorted(), from: source.deletingLastPathComponent(), to: scene.deletingLastPathComponent(), whose: "the movie's data")
        files += data.files
        left += data.left

        // The bindings beside the scene, under the copy's name beside it.
        let bindings = FolderExport.bindingsFile(for: source)
        if FileManager.default.fileExists(atPath: bindings.path) {
            files.append(CastMemberCopy.File(from: bindings, to: FolderExport.bindingsFile(for: scene)))
        }
        // And its data beside it, `<scene>.data.json`, the same way.
        let beside = FolderExport.dataFile(for: source)
        if FileManager.default.fileExists(atPath: beside.path) {
            files.append(CastMemberCopy.File(from: beside, to: FolderExport.dataFile(for: scene)))
        }
        // And its words, `<scene>.words.json`, which a beat that quotes the narration is timed from.
        let words = FolderExport.wordsFile(for: source)
        if FileManager.default.fileExists(atPath: words.path) {
            files.append(CastMemberCopy.File(from: words, to: FolderExport.wordsFile(for: scene)))
        }
        // And the take and the script `[narration]` names, read from the scene's own folder as `[data]`'s files are.
        // The words file's `source` is its record of where its times came from, never a path to carry.
        var narrated: [String] = []
        if let narration = values["narration"] as? [String: Any] {
            for key in ["audio", "script"] { if let path = narration[key] as? String { narrated.append(path) } }
        }
        let narration = CastMemberCopy.carry(narrated.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } },
                                       from: source.deletingLastPathComponent(), to: scene.deletingLastPathComponent(), whose: "the movie's narration")
        files += narration.files
        left += narration.left

        // The style, where the copy has to name it another way or take its file along.
        var text: String?
        if let named = (values["style"] as? [String: Any])?["name"] as? String {
            let from: URL? = named.hasSuffix(".toml") ? URL(fileURLWithPath: named, relativeTo: source.deletingLastPathComponent()).standardizedFileURL : nil
            let moved = style(named, from)
            if let name = moved.name, name != named {
                if var file {
                    try file.set(name, at: "style.name")
                    text = file.text
                    if let copy = moved.copy { files.append(copy) }
                } else {
                    left.append("the style `\(named)` is left as it is named: a `.json` movie is copied as written")
                }
            } else if let copy = moved.copy {
                files.append(copy)
            }
            if let why = moved.left { left.append(why) }
        }

        // The files `refer` names, each named from the copy's place; whole paths, and a copy beside the scene, are
        // left as written.
        let referred: Any? = file?.value(at: "refer") ?? values["refer"]
        let written: [String] = (referred as? String).map { [$0] } ?? (referred as? [Any] ?? []).compactMap { $0 as? String }
        let renamed = written.map { path -> String in
            guard !path.hasPrefix("/") else { return path }
            return FilePaths.path(to: source.deletingLastPathComponent().appendingPathComponent(path), from: scene)
        }
        if renamed != written {
            let value: Any = referred is String ? renamed[0] : renamed
            if var edited = file {
                if let text { edited = try SceneFile(text: text) }
                try edited.set(value, at: "refer")
                text = edited.text
            } else {
                var object = values
                object["refer"] = value
                text = String(decoding: try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]), as: UTF8.self) + "\n"
            }
        }

        var differing = CastMemberCopy.differing(files)
        if FileManager.default.fileExists(atPath: scene.path) {
            let there = try? Data(contentsOf: scene)
            let written = try text.map { Data($0.utf8) } ?? Data(contentsOf: source)
            if there != written { differing.insert(scene, at: 0) }
        }
        self.scene = scene
        self.source = source
        self.text = text
        self.files = files
        self.differing = differing
        self.left = left
    }
}

extension SaveAsCopy {
    /// What a use's `cast-member` names as its copies fill it in: the name itself where it holds no `$`, and otherwise
    /// one name for each item of the lists the `each` of the use and of the groups it is in run over, filled from
    /// that item's fields. A name a list cannot fill (an `each` that is a count or a formula, data the scene cannot
    /// read, a field none of the lists has) names nothing a copy can carry, and the scene says so when it is drawn.
    static func filledNames(_ values: [String: Any], source: URL) -> (_ name: String, _ shape: [String: Any]) -> [String] {
        var lists: [String: DataList]?
        func data() -> [String: DataList] {
            if let lists { return lists }
            var sources: [URL] = []
            let read = (try? SceneData.read(values["data"], folder: source.deletingLastPathComponent(),
                                            beside: FolderExport.dataFile(for: source), sources: &sources))?.lists ?? [:]
            lists = read
            return read
        }
        let groups = values["group"] as? [String: Any] ?? [:]
        return { name, shape in
            guard name.contains("$") else { return [name] }
            // The lists over the use and every group it is in, innermost first.
            var each: [DataList] = []
            var at: [String: Any]? = shape, seen: Set<String> = []
            while let table = at {
                if let list = (table["each"] as? String).flatMap({ data()[$0] }) { each.append(list) }
                guard let parent = table["in"] as? String, seen.insert(parent).inserted else { break }
                at = groups[parent] as? [String: Any]
            }
            // Every combination of one item from each list, each a set of fields, the innermost winning a name.
            var combos: [[String: Any]] = [[:]]
            for list in each.reversed() {
                var next: [[String: Any]] = []
                for combo in combos {
                    for k in 0..<list.count {
                        next.append(combo.merging(list.fields(at: k)) { _, inner in inner })
                        if next.count > 10_000 { return [] }
                    }
                }
                combos = next
            }
            var names: [String] = []
            for fields in combos {
                var out = name
                for key in fields.keys.sorted(by: { $0.count > $1.count }) {
                    guard let value = fields[key] as? String else { continue }
                    out = out.replacingOccurrences(of: "$\(key)", with: value)
                }
                if !out.contains("$"), !names.contains(out) { names.append(out) }
            }
            return names
        }
    }
}

public extension SaveAsCopy {
    /// Save As…: the scene at `source` copied to `scene`, with what it draws from carried beside the copy. A style
    /// named by a path that is not whole is named from the new place: by its bare name where it is in `styles`, the
    /// folder the scene is drawn with, and otherwise by a path from the copy's folder.
    static func saveAs(_ source: URL, to scene: URL, styles: URL?) throws -> SaveAsCopy {
        try SaveAsCopy(of: source, to: scene, propsFrom: Library.propsFolder(of: source), propsTo: Library.propsFolder(of: scene), styles: styles) { named, file in
            guard let file, !named.hasPrefix("/") else { return (nil, nil, nil) }
            return (Styling.reference(to: file, from: scene, styles: styles), nil, nil)
        }
    }

    /// The extensions Save As… offers, the first its default: a `.json` scene is saved as `.json`, since its text
    /// is JSON; any other as `.liven` or `.toml`.
    static func saveAsExtensions(of source: URL) -> [String] {
        source.pathExtension.lowercased() == "json" ? ["json"] : SceneFiles.tomlText
    }

    /// Where Save As… writes for the name typed: as typed where its extension is one offered, and otherwise with the
    /// first of them.
    static func saveAsTarget(_ typed: URL, from source: URL) -> URL {
        let allowed = saveAsExtensions(of: source)
        if allowed.contains(typed.pathExtension.lowercased()) { return typed }
        return typed.deletingPathExtension().appendingPathExtension(allowed[0])
    }
}
