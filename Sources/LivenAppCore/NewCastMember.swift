// New Cast Member…: a member of the cast begun from a name. It writes a short starter cast member in the scene's manner, its style
// folder's `starter.toml` or the fallback manner's, into a part's `props/` and nothing else; the window opens it as a
// document, as Edit Cast Member does, and the drawing is
// made there, by hand or through the cast member's own assistant. The starter is written as the built-in members are, so
// what the user and the assistant draw over is already the shape a finished member takes.

import Foundation
import LivenKit

/// New Cast Member…'s logic that needs no window: where the file goes, the name's check and the starter's text.
public enum NewCastMember {
    public typealias Refusal = CastMemberSaving.Refusal

    /// The `props/` New Cast Member… writes into from the File menu: the scene's own where it has a file, and otherwise
    /// Shared's. Nil, which disables the item, where there is neither a saved scene nor a library.
    public static func folder(scene: URL?, library: Library?) -> URL? {
        if let scene { return Library.propsFolder(of: scene) }
        return library?.folder(.props)
    }

    /// The file a new cast member named `typed` is written to in `props`, or the reason there is none: a name that is no
    /// file's name, or one a cast member there already has.
    public static func file(named typed: String, in props: URL) throws -> URL {
        let name = try CastMemberSaving.name(typed)
        let file = props.appendingPathComponent(name).appendingPathExtension("toml")
        if FileManager.default.fileExists(atPath: file.path) {
            throw Refusal(message: "There is a cast member named `\(name)` there already. Choose another name, or open that one with Edit Cast Member.")
        }
        return file
    }

    /// Writes the starter named `typed` into `props` from `starter`, a manner's `starter.toml`, making the folder
    /// where it is not there, and gives its file.
    @discardableResult
    public static func write(named typed: String, in props: URL, starter text: String) throws -> URL {
        let file = try file(named: typed, in: props)
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        try Data(starter(named: file.deletingPathExtension().lastPathComponent, from: text).utf8).write(to: file, options: .withoutOverwriting)
        return file
    }

    /// The starter cast member's text for a member named `name`, from `starter`, a manner's `starter.toml`: each `{{name}}`
    /// in it replaced by the name, escaped for a TOML string. The starter is a cast member in its manner's shape, one small
    /// thing drawn every way the manner draws, each way said in a comment beside it.
    public static func starter(named name: String, from starter: String) -> String {
        let label = name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return starter.replacingOccurrences(of: "{{name}}", with: label)
    }

    /// The starter of the manner a scene at `scene` draws in (the fallback's with no scene), read with `styles`; nil
    /// where that manner's folder has none.
    public static func starter(scene: URL?, styles: URL?) -> String? {
        Manner.resolve(scene: scene, styles: styles)?.manner.starter
    }
}
