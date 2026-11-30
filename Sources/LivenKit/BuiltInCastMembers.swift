import Foundation

/// The cast members Liven carries, its built-in cast: the cast of the fallback chain (`StyleCast.fallback`), the `default`
/// style folder's `props/` in the engine's bundle first and then `tooled`'s for the members `default`'s lacks, each
/// member a cast member file as a scene's `props/<name>.toml` would hold it, read by the same reader. A scene's use names
/// one by name; a cast member of that name beside the scene wins over it, and a member of the scene's own style's cast wins
/// over the fallback's (`CastMembers.expand`). Each is
/// drawn in its style's manner and names its style's colors, which every style has under its own
/// (`Style.borrowed`). Each carries its `label`, the word a use with `label = true` draws under it.
public enum BuiltInCastMembers {
    /// The fallback cast's names, in order.
    public static var names: [String] { StyleCast.fallback.names }

    /// The text of the fallback cast's member named `name`; nil for a name no member has.
    public static func text(_ name: String) -> String? {
        StyleCast.fallback.file(named: name).flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }

    /// The folder of the fallback cast's first files: the `props/` of the chain's first folder with a cast, in the
    /// engine's bundle.
    public static var folder: URL {
        StyleCast.fallbackFolder?.url.appendingPathComponent("props", isDirectory: true) ?? URL(fileURLWithPath: "props", isDirectory: true)
    }

    /// The file of the fallback cast's member named `name`; for a name no member has, where it would stand in the
    /// fallback's cast, a file that is not there.
    public static func file(named name: String) -> URL {
        StyleCast.fallback.file(named: name) ?? folder.appendingPathComponent("\(name).toml")
    }

    /// The member a file is, by name, when it is a member of a style's cast (`StyleFolder.holding(member:)`), the
    /// fallback's or any other; nil for any other file.
    public static func name(of file: URL) -> String? {
        StyleFolder.holding(member: file) == nil ? nil : file.deletingPathExtension().lastPathComponent
    }

    /// A member's text, from its file; nil for a file that is no member.
    public static func text(of file: URL) -> String? {
        name(of: file) == nil ? nil : try? String(contentsOf: file, encoding: .utf8)
    }
}
