// Export Shots…: a breakdown written out for an editor, the shots' movies, the shot list and the animatic, by the
// engine's `ShotsExport`, which `liven export-shots` calls too. What is here is how the app makes one (the scene as
// edited, drawn with the styles and library every window looks up and the bindings beside it), the choices it offers
// and keeps, the one question it asks before replacing files, and the report it ends on, the engine's own words.

import Foundation
import LivenKit

public enum ExportShots {
    public static let title = "Export Shots…"

    /// The folder the panel offers to write into: `<scene> shots`.
    public static func folderName(scene: String) -> String { "\(scene) shots" }

    /// How the app loads the breakdown and its slates: as it draws the scene, leniently, with the styles, library and
    /// bindings `options` names. A slate is the engine's own small scene and takes no bindings. A shot whose cue lands
    /// on no word is refused with why, as `liven export-shots` refuses it: a lenient load carries such a shot so the
    /// scene still draws, and no export is made of it.
    public static func loader(_ options: OpenOptions, scene: URL) -> Animatic.Loader {
        { text, url, cards in
            let bindings = url.standardizedFileURL == scene.standardizedFileURL ? try SceneLoad.bindings(options) : Bindings()
            let drawing = try loadDrawing(text: text, at: url, styles: options.styles, moves: options.moves, fonts: options.fonts, behaviors: options.behaviors, bingo: options.bingo, bindings: bindings, lenient: true, cards: cards)
            if let broken = drawing.breakdown?.shots.lazy.compactMap(\.broken).first { throw LivenError(broken) }
            return drawing
        }
    }

    /// The export of the scene `text`, as edited, from its file at `url`, into `folder`. Nothing is written; the
    /// engine's refusals are thrown here.
    public static func export(text: String, at url: URL, into folder: URL, choices: ShotsExport.Choices, options: OpenOptions) throws -> ShotsExport {
        try ShotsExport(text: text, at: url, into: folder, choices: choices, load: loader(options, scene: url))
    }

    /// The one question asked before a run replaces what is there, or nil with nothing to replace.
    public static func question(_ export: ShotsExport) -> (message: String, detail: String)? {
        let existing = export.existing
        guard !existing.isEmpty else { return nil }
        let one = existing.count == 1
        return ("Replace \(one ? "1 file" : "\(existing.count) files") in “\(export.folder.lastPathComponent)”?",
                "\(one ? "It is" : "They are") there already under the names this export writes:\n" + existing.map(\.lastPathComponent).joined(separator: "\n"))
    }

    /// The sheet's heading while it writes.
    public static func heading(scene: String) -> String { "Exporting the shots of \(scene)" }
}

public extension Settings {
    private static var shotsKeys: (movies: String, list: String, animatic: String, format: String) {
        ("ExportShotsMovies", "ExportShotsList", "ExportShotsAnimatic", "ExportShotsFormat")
    }

    /// What the last Export Shots… wrote, for the next: all three, the movies in ProRes 4444, until one is.
    var shotsChoices: ShotsExport.Choices {
        get {
            let keys = Self.shotsKeys
            func on(_ key: String) -> Bool { defaults.object(forKey: key) == nil ? true : defaults.bool(forKey: key) }
            return ShotsExport.Choices(movies: on(keys.movies), list: on(keys.list), animatic: on(keys.animatic),
                                       format: defaults.string(forKey: keys.format).flatMap(MovieFormat.init(rawValue:)) ?? .prores)
        }
        nonmutating set {
            let keys = Self.shotsKeys
            defaults.set(newValue.movies, forKey: keys.movies)
            defaults.set(newValue.list, forKey: keys.list)
            defaults.set(newValue.animatic, forKey: keys.animatic)
            defaults.set(newValue.format.rawValue, forKey: keys.format)
        }
    }
}
