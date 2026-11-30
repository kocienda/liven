// Which files are scenes, by extension, said in one place for the engine, the command and the app.
//
// A scene's own extension is `.liven`, and its text is TOML exactly as a `.toml` scene's is: the extension gives the
// Finder a type it can open in Liven, and room to change later without changing what a scene is called. A `.toml`
// scene reads as it always has, and a `.json` scene is the engine's other reader. Styles, cast members and bindings keep
// their extensions (`.toml`, `.toml`, `.bind.json`), since each is found by its bare name beside the scene, and a
// scene's data and words beside it are `.data.json` and `.words.json`, which are no scenes.

import Foundation

public enum SceneFiles {
    /// The extension a new scene is written with.
    public static let own = "liven"

    /// The extensions a scene may have, in the order a folder's scenes are offered under one name.
    public static let extensions = [own, "toml", "json"]

    /// The extensions whose text is TOML.
    public static let tomlText = [own, "toml"]

    /// Whether the file at `url` is named as a scene may be. A `.bind.json` is a scene's bindings, a `.data.json` its
    /// data and a `.words.json` its narration, not a scene.
    public static func isScene(_ url: URL) -> Bool {
        let name = url.lastPathComponent.lowercased()
        return extensions.contains(url.pathExtension.lowercased()) && ![".bind.json", ".data.json", ".words.json"].contains(where: name.hasSuffix)
    }

    /// Whether the file at `url` is TOML text: a `.liven` or a `.toml`.
    public static func isTOML(_ url: URL) -> Bool { tomlText.contains(url.pathExtension.lowercased()) }

    /// The extension a copy of a scene is written with: `.json` stays `.json`, since its text is JSON, and any other
    /// scene's is `.liven`.
    public static func copyExtension(of scene: URL) -> String {
        scene.pathExtension.lowercased() == "json" ? "json" : own
    }
}
