// A scene's references in the app: the files its `refer` names, listed in the Document pane with Add…, Remove and
// Open, and where a value the scene does not write was taken from, which the panes show under the value as
// "From show.liven". Every control still writes the scene's own file: a taken value is changed by writing the
// scene's own over it, or by opening the file it came from.

import Foundation
import LivenKit

/// How one file names another by path: relative from the naming file's folder where the two share a folder above
/// the disk's root, whole where they do not.
public enum FilePaths {
    public static func path(to file: URL, from scene: URL) -> String {
        let file = file.standardizedFileURL
        let to = file.pathComponents, from = scene.standardizedFileURL.deletingLastPathComponent().pathComponents
        var shared = 0
        while shared < min(to.count - 1, from.count), to[shared] == from[shared] { shared += 1 }
        guard shared > 1 else { return file.path }
        return (Array(repeating: "..", count: from.count - shared) + to[shared...]).joined(separator: "/")
    }
}

public enum Referring {
    /// One entry of the scene's own `refer`: as written, the file it names, and whether that file is there.
    public struct Row: Equatable {
        public let written: String
        public let url: URL
        public let missing: Bool

        /// What the row shows: the file's own name, whole, never the path it is written as.
        public var name: String { url.lastPathComponent }

        /// The row's tooltip: the path as the scene writes it, and for a file that is not there, that it was not found.
        public var help: String { missing ? "\(written)\nNot found" : written }
    }

    /// The paths the scene's own `refer` writes, in order; none where it writes none.
    public static func written(in file: SceneFile?) -> [String] {
        let value = file?.value(at: "refer")
        if let one = value as? String { return [one] }
        return (value as? [Any] ?? []).compactMap { $0 as? String }
    }

    /// The scene's own references, each with the file it names from the scene's folder.
    public static func rows(file: SceneFile?, scene: URL) -> [Row] {
        let folder = scene.deletingLastPathComponent()
        return written(in: file).map { w in
            let url = (w.hasPrefix("/") ? URL(fileURLWithPath: w) : folder.appendingPathComponent(w)).standardizedFileURL
            return Row(written: w, url: url, missing: !FileManager.default.fileExists(atPath: url.path))
        }
    }

    /// The files the scene at `scene` names in its own `refer`, read from the file as it stands, whether or not each
    /// is there. A scene that does not open has no drawing to say what it was made from, and one of these missing or
    /// broken may be why: watching them brings the scene up when the file it refers to is mended.
    public static func named(by scene: URL) -> [URL] {
        rows(file: try? SceneFile(contentsOf: scene), scene: scene).map(\.url)
    }

    /// The file `url` named in the scene at `scene`'s `refer`: the only one as a string, more as a list. Refused,
    /// writing nothing, for the scene itself, a file that is not a scene, a cast member, and one already named.
    public static func add(_ url: URL, to scene: URL) -> Edit {
        Edit("Add Reference") { file in
            let url = url.standardizedFileURL
            if url == scene.standardizedFileURL { throw LivenError("A scene cannot refer to itself.") }
            guard SceneFiles.isScene(url), !CastMemberFile.isCastMember(url) else {
                throw LivenError("`\(url.lastPathComponent)` is not a scene file, so a scene cannot refer to it.")
            }
            let have = rows(file: file, scene: scene)
            if have.contains(where: { $0.url == url }) { throw LivenError("The scene already refers to `\(url.lastPathComponent)`.") }
            let path = FilePaths.path(to: url, from: scene)
            if have.isEmpty {
                try file.set(path, at: "refer")
            } else {
                try file.set(have.map(\.written) + [path], at: "refer")
            }
        }
    }

    /// The reference written `written` taken out, and `refer` with it when it was the last; the only one left is
    /// written as a string.
    public static func remove(_ written: String) -> Edit {
        Edit("Remove Reference") { file in
            let rest = Self.written(in: file).filter { $0 != written }
            if rest.isEmpty {
                if file.value(at: "refer") != nil { try file.remove(at: "refer") }
            } else if rest.count == 1 {
                try file.set(rest[0], at: "refer")
            } else {
                try file.set(rest, at: "refer")
            }
        }
    }

    /// The referred file `key` was taken from, where the scene file does not write it: `size`, `fps`,
    /// `style.name`, `data.<name>` and the others a referred file gives.
    public static func taken(_ key: String, file: SceneFile?, drawing: Drawing?) -> URL? {
        guard let url = drawing?.env.referral?.given[key] else { return nil }
        if let file, file.value(at: SceneFile.Address(key.split(separator: ".").map { .key(String($0)) })) != nil { return nil }
        return url
    }

    /// How a caption names a referred file: its name beside the scene, its path from the scene elsewhere.
    public static func name(of url: URL, scene: URL?) -> String {
        guard let scene, url.deletingLastPathComponent().standardizedFileURL != scene.deletingLastPathComponent().standardizedFileURL else {
            return url.lastPathComponent
        }
        return FilePaths.path(to: url, from: scene)
    }

    /// The caption under a taken value: "From show.liven"; nil for a value the scene writes.
    public static func caption(_ key: String, file: SceneFile?, drawing: Drawing?, scene: URL?) -> String? {
        taken(key, file: file, drawing: drawing).map { "From \(name(of: $0, scene: scene))" }
    }

    /// The casting a use names with `like`, its own or one given; nil for a use that names none.
    public static func casting(of use: SceneFile.Address, in file: SceneFile, drawing: Drawing?) -> Casting? {
        guard let like = file.value(at: use + "like") as? String else { return nil }
        let castings = drawing?.env.referral?.castings ?? Casting.all(in: (try? Upgrade.values(of: file))?["template"] as? [String: Any] ?? [:])
        return castings.first { $0.name == like }
    }
}

/// What a prompt carries of the files a scene refers to: the files, read only, and each casting the scene may place,
/// with the member, its params and where it was written. Nil for a scene that refers to nothing.
public struct ReferredList: Equatable, Sendable {
    /// Every referred file, nearer first, which a run is refused every edit of.
    public let files: [URL]
    /// The lines the prompt carries.
    public let lines: [String]

    public init(files: [URL], lines: [String]) {
        self.files = files
        self.lines = lines
    }

    public static func read(drawing: Drawing?, scene: URL) -> ReferredList? {
        guard let referral = drawing?.env.referral, !referral.files.isEmpty else { return nil }
        let one = referral.files.count == 1
        let names = referral.files.map { "`\($0.path)`" }.joined(separator: ", ")
        var lines = ["The scene refers to \(names), which \(one ? "gives" : "give") it the values it does not write itself. Read \(one ? "it" : "them") as you need, and never change \(one ? "it" : "them"): to change what one gives, write the scene's own value over it."]
        let castings = referral.castings
        if !castings.isEmpty {
            lines.append("The castings the scene may place with `like`:")
            for c in castings { lines.append(line(c, scene: scene)) }
        }
        return ReferredList(files: referral.files, lines: lines)
    }

    /// One casting: "- `maya`: the cast member `neighbor-woman`, with skin = "skin-gray", size 480 (from show.liven)".
    static func line(_ c: Casting, scene: URL) -> String {
        var line = "- `\(c.name)`: the cast member `\(c.castMember)`"
        var parts = c.with.keys.sorted().map { k -> String in
            let v = c.with[k]!
            return v is String ? "\(k) = \"\(v)\"" : "\(k) = \(v)"
        }
        if let size = c.size { parts.append("size \(PromptContext.seconds(size))") }
        if !parts.isEmpty { line += ", with " + parts.joined(separator: ", ") }
        line += c.file.map { " (from \(Referring.name(of: $0, scene: scene)))" } ?? " (the scene's own)"
        return line
    }

    /// The list as the prompt carries it.
    public var text: String { lines.joined(separator: "\n") }
}
