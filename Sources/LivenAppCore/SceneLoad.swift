// What the app knows without a window: how a scene file is opened. The app target is AppKit on top of this; the
// tests import this library and need no window to run.

import Foundation
import LivenKit

/// A scene opened: the file as it is written, beside the drawing made from it.
public struct LoadedScene {
    /// The file as written, for the later stages that edit it. A `.json` scene has none: `SceneFile` reads TOML.
    public let file: SceneFile?
    public let drawing: Drawing
    /// What the upgrade step renamed as the file was read (`Upgrade`); empty for a file in today's names, and for a
    /// `.json` scene, which is drawn upgraded and never written.
    public let upgrade: Upgrade.Report
    /// The file's text as it was read, before the step; nil where the step renamed nothing.
    public let asRead: String?

    public init(file: SceneFile?, drawing: Drawing, upgrade: Upgrade.Report = Upgrade.Report(), asRead: String? = nil) {
        self.file = file
        self.drawing = drawing
        self.upgrade = upgrade
        self.asRead = asRead
    }

    /// This scene as one the step renamed `report` in, its text `asRead` before; unchanged for an empty report.
    public func upgraded(_ report: Upgrade.Report, asRead: String) -> LoadedScene {
        report.isEmpty ? self : LoadedScene(file: file, drawing: drawing, upgrade: report, asRead: asRead)
    }
}

/// A scene that did not open, with the engine's own words for why (`TOML, line N: …`, or the key it refused).
public struct LoadFailure: Error, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}

public enum SceneLoad {
    /// The scene at `url`, read and drawn as `liven` would with the same arguments. A style or cast member file opened as a
    /// scene is refused here, by the engine, with the key it does not know; a cast member is drawn by `draw`, which knows
    /// one from its place or its `params` (`CastMemberFile.isCastMember`).
    /// `bake` says how far its simulation is worked out as it is read; `.later` leaves it all for `Drawing.bake`.
    /// `cards` draws a breakdown's camera shots as cards, as the Stage shows them and an export does not.
    public static func load(_ url: URL, styles: URL? = nil, props: URL? = nil, moves: URL? = nil, fonts: URL? = nil, behaviors: URL? = nil, bingo: URL? = nil, bindings: Bindings = Bindings(), lenient: Bool = false, bake: BakeExtent = .whole, cards: Bool = false) -> Result<LoadedScene, LoadFailure> {
        do {
            // The file is held in today's names (`Upgrade`), with what was renamed and its text as read; the disk
            // is untouched until the user says so (`Upgrading`).
            var file: SceneFile?, asRead = "", report = Upgrade.Report()
            if url.pathExtension.lowercased() != "json" {
                var read = try SceneFile(contentsOf: url)
                asRead = read.text
                report = try Upgrade.apply(&read)
                file = read
            }
            let drawing = try loadDrawing(scene: url, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, bindings: bindings, lenient: lenient, bake: bake, cards: cards)
            return .success(LoadedScene(file: file, drawing: drawing).upgraded(report, asRead: asRead))
        } catch {
            return .failure(LoadFailure("\(error)"))
        }
    }

    /// The scene at `url` as the app opens it: leniently, as `liven check` does, so a cell the bindings do not name
    /// draws as a stand-in rect; with the styles folder and the bindings file `with` names. A bindings file that does
    /// not read refuses the open, in its own words.
    public static func open(_ url: URL, with options: OpenOptions, bake: BakeExtent = .whole, cards: Bool = false) -> Result<LoadedScene, LoadFailure> {
        do { return load(url, styles: options.styles, moves: options.moves, fonts: options.fonts, behaviors: options.behaviors, bingo: options.bingo, bindings: try bindings(options), lenient: true, bake: bake, cards: cards) }
        catch { return .failure(LoadFailure("\(error)")) }
    }

    /// A scene file in hand, edited and perhaps not yet saved, drawn as `open` would draw it from its own place.
    /// With a `picture`, the scene as it stands in that state, with no timing. A cast member file is drawn standing alone,
    /// as `liven check` draws one, in the built-in look or the style it is given; it has no states for a `picture`.
    public static func draw(_ file: SceneFile, with options: OpenOptions, picture: String? = nil, bake: BakeExtent = .whole, cards: Bool = false) -> Result<LoadedScene, LoadFailure> {
        guard let url = file.url else { return .failure(LoadFailure("the movie has no file to be drawn from")) }
        do {
            if CastMemberFile.isCastMember(url) {
                if picture != nil { return .failure(LoadFailure("a cast member has no states")) }
                let drawing = try loadDrawing(castMember: url, text: file.text, styles: options.styles, moves: options.moves, fonts: options.fonts, behaviors: options.behaviors, bingo: options.bingo, bake: bake)
                return .success(LoadedScene(file: file, drawing: drawing))
            }
            let drawing = try loadDrawing(text: file.text, at: url, styles: options.styles, moves: options.moves, fonts: options.fonts, behaviors: options.behaviors, bingo: options.bingo, bindings: try bindings(options), lenient: true, picture: picture, bake: bake, cards: cards)
            return .success(LoadedScene(file: file, drawing: drawing))
        } catch {
            return .failure(LoadFailure("\(error)"))
        }
    }

    /// `drawing` as an export may write it, or the refusal of its first broken shot. The Stage draws a breakdown
    /// leniently, so a shot whose cue lands on no word is carried with why and holds no time; every output refuses
    /// such a drawing with that shot's reason, as `liven render` refuses its scene, so no video is written with a shot
    /// silently missing. Export Video, Frames, Frame and Stills and Export Shots all ask here.
    public static func exportable(_ drawing: Drawing) throws -> Drawing {
        if let broken = drawing.breakdown?.shots.lazy.compactMap(\.broken).first { throw LivenError(broken) }
        return drawing
    }

    /// The bindings `options` names, read; none when it names none or there is no file there yet.
    static func bindings(_ options: OpenOptions) throws -> Bindings {
        guard let file = options.bindings, FileManager.default.fileExists(atPath: file.path) else { return Bindings() }
        return try Bindings(json: file)
    }
}

/// What a scene is opened with beside itself: the styles folder a style is looked up in (none gives the built-in
/// look, and any other style is refused by name), and the `.bind.json` its cells and capture come from, which need
/// not be there yet. Cast members are always `props/` beside the scene, the engine's default: a cast member taken from the library
/// is copied there.
public struct OpenOptions: Equatable {
    public var styles: URL?
    public var bindings: URL?
    /// The library's `moves/`, looked in after `moves/` beside the scene and before the built-ins.
    public var moves: URL?
    /// The library's `fonts/`, looked in after `fonts/` beside the scene and before the Mac's faces.
    public var fonts: URL?
    /// The library's `behaviors/`, looked in after `behaviors/` beside the scene and before the built-ins.
    public var behaviors: URL?
    /// The library's `bingo/`, whose programs are read after `bingo/` beside the scene.
    public var bingo: URL?
    /// The scene's `<scene>.data.json`, whose lists stand in for the scene's own of the same names. The engine reads
    /// it beside the scene whatever this says; it is here so the file is watched.
    public var data: URL?

    /// The scene's `<scene>.words.json`, its narration's words. The engine reads it beside the scene whatever this
    /// says; it is here so the file is watched, and a correction or a take sent with a prompt draws the scene again.
    public var words: URL?

    /// The script the scene's `[narration]` names, which the Script writes: watched so a change made elsewhere is
    /// taken into the Script and its words made again.
    public var script: URL?

    public init(styles: URL? = nil, bindings: URL? = nil, moves: URL? = nil, fonts: URL? = nil, behaviors: URL? = nil, bingo: URL? = nil,
                data: URL? = nil, words: URL? = nil, script: URL? = nil) {
        self.styles = styles
        self.bindings = bindings
        self.moves = moves
        self.fonts = fonts
        self.behaviors = behaviors
        self.bingo = bingo
        self.data = data
        self.words = words
        self.script = script
    }

    /// The files besides the scene's own that a change to should reload it, the bindings, the data and the words
    /// beside it among them whether or not they are there, so their appearing and their going away are both seen, and
    /// the script its narration names.
    public var watched: [URL] { [bindings, data, words, script].compactMap { $0 } }
}

/// The app's settings, in its defaults: one library folder for every window, whose `styles/` is where styles are
/// looked up (`Library.swift`). A scene's bindings are not among them: they are `<scene>.bind.json` beside it.
public struct Settings {
    static let stylesKey = "StylesFolder"
    static let bindingsKey = "Bindings"
    static let inspectorKey = "InspectorHidden"

    public let defaults: UserDefaults

    public init(_ defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Where every window looks styles up: `styles/` of the library folder where one is chosen. With no library,
    /// it is the styles folder that was chosen before there was one, which keeps working until a library is. Setting
    /// it sets that older folder, and changes nothing while a library is chosen.
    public var stylesFolder: URL? {
        get {
            if let library { return library.folder(.styles) }
            return defaults.string(forKey: Self.stylesKey).map { URL(fileURLWithPath: $0, isDirectory: true) }
        }
        nonmutating set { defaults.set(newValue?.path, forKey: Self.stylesKey) }
    }

    /// Whether windows show the inspector: shown until View ▸ Hide Inspector says otherwise, for every window.
    public var inspectorShown: Bool {
        get { !defaults.bool(forKey: Self.inspectorKey) }
        nonmutating set { defaults.set(!newValue, forKey: Self.inspectorKey) }
    }

    /// The bindings file an older Liven remembered for `scene` in its defaults, to be offered once for copying beside
    /// the scene: there is such a file and nothing is beside the scene yet. The entry is dropped as it is taken,
    /// whatever is answered, and dropped too where there is nothing to offer.
    public func takeRememberedBindings(for scene: URL) -> URL? {
        guard var all = defaults.dictionary(forKey: Self.bindingsKey) else { return nil }
        let key = scene.standardizedFileURL.path
        guard let path = all.removeValue(forKey: key) as? String else { return nil }
        if all.isEmpty { defaults.removeObject(forKey: Self.bindingsKey) } else { defaults.set(all, forKey: Self.bindingsKey) }
        let file = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: file.path), !SceneBindings.present(for: scene) else { return nil }
        return file
    }

    /// What the scene at `url` opens with now: the styles every window looks up, the bindings beside it, and the
    /// library's moves, fonts, behaviors and shared programs, and the script its narration names.
    public func options(for url: URL) -> OpenOptions {
        OpenOptions(styles: stylesFolder, bindings: SceneBindings.file(for: url), moves: library?.folder(.moves), fonts: library?.folder(.fonts),
                    behaviors: library?.folder(.behaviors), bingo: library?.folder(.bingo), data: FolderExport.dataFile(for: url),
                    words: FolderExport.wordsFile(for: url), script: ScriptEditing.scriptFile(for: url))
    }
}

/// A scene's bindings, which are the file `<scene>.bind.json` beside it wherever the scene is drawn: in a window, by
/// Export Folder… and by `liven export`, all by `FolderExport`'s one rule. Choose Bindings… copies a file chosen
/// elsewhere into that place, and Remove Bindings deletes it.
public enum SceneBindings {
    /// Where `scene`'s bindings are, whether or not there is a file there.
    public static func file(for scene: URL) -> URL { FolderExport.bindingsFile(for: scene) }

    /// Whether `scene` has bindings beside it.
    public static func present(for scene: URL) -> Bool { FileManager.default.fileExists(atPath: file(for: scene).path) }

    /// What choosing `chosen` for `scene` would do.
    public enum Choosing: Equatable {
        /// Nothing: it is the file beside the scene, or one the same as it.
        case same
        /// Copy it into place, where nothing is.
        case place
        /// Copy it over the bindings beside the scene, which differ: asked first.
        case replace
    }

    public static func choosing(_ chosen: URL, for scene: URL) -> Choosing {
        let beside = file(for: scene)
        if chosen.standardizedFileURL == beside.standardizedFileURL { return .same }
        guard let there = FileManager.default.contents(atPath: beside.path) else { return .place }
        return FileManager.default.contents(atPath: chosen.path) == there ? .same : .replace
    }

    /// Copies `chosen` beside `scene` as its bindings, over any there. Nothing is copied when it is that file.
    public static func place(_ chosen: URL, for scene: URL) throws {
        let beside = file(for: scene)
        guard chosen.standardizedFileURL != beside.standardizedFileURL else { return }
        let bytes = try Data(contentsOf: chosen)
        try bytes.write(to: beside, options: .atomic)
    }

    /// Deletes the bindings beside `scene`, where there are any.
    public static func remove(for scene: URL) throws {
        guard present(for: scene) else { return }
        try FileManager.default.removeItem(at: file(for: scene))
    }
}
