// What the app knows without a window: how a scene file is opened. The app target is AppKit on top of this; the
// tests import this library and need no window to run.

import Foundation
import LivenKit

/// A scene opened: the file as it is written, beside the drawing made from it.
public struct LoadedScene {
    /// The file as written, for the later stages that edit it. A `.json` scene has none: `SceneFile` reads TOML.
    public let file: SceneFile?
    public let drawing: Drawing

    public init(file: SceneFile?, drawing: Drawing) {
        self.file = file
        self.drawing = drawing
    }
}

/// A scene that did not open, with the engine's own words for why (`TOML, line N: …`, or the key it refused).
public struct LoadFailure: Error, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}

public enum SceneLoad {
    /// The scene at `url`, read and drawn as `liven` would with the same arguments. A style or prop file opened as a
    /// scene is refused here, by the engine, with the key it does not know.
    public static func load(_ url: URL, styles: URL? = nil, props: URL? = nil, bindings: Bindings = Bindings(), lenient: Bool = false) -> Result<LoadedScene, LoadFailure> {
        do {
            let file = url.pathExtension.lowercased() == "json" ? nil : try SceneFile(contentsOf: url)
            let drawing = try loadDrawing(scene: url, styles: styles, props: props, bindings: bindings, lenient: lenient)
            return .success(LoadedScene(file: file, drawing: drawing))
        } catch {
            return .failure(LoadFailure("\(error)"))
        }
    }

    /// The scene at `url` as the app opens it: leniently, as `liven check` does, so a cell the bindings do not name
    /// draws as a stand-in rect; with the styles folder and the bindings file `with` names. A bindings file that does
    /// not read refuses the open, in its own words.
    public static func open(_ url: URL, with options: OpenOptions) -> Result<LoadedScene, LoadFailure> {
        do { return load(url, styles: options.styles, bindings: try bindings(options), lenient: true) }
        catch { return .failure(LoadFailure("\(error)")) }
    }

    /// A scene file in hand, edited and perhaps not yet saved, drawn as `open` would draw it from its own place.
    public static func draw(_ file: SceneFile, with options: OpenOptions) -> Result<LoadedScene, LoadFailure> {
        guard let url = file.url else { return .failure(LoadFailure("the scene has no file to be drawn from")) }
        do {
            let drawing = try loadDrawing(text: file.text, at: url, styles: options.styles, bindings: try bindings(options), lenient: true)
            return .success(LoadedScene(file: file, drawing: drawing))
        } catch {
            return .failure(LoadFailure("\(error)"))
        }
    }

    /// The bindings `options` names, read; none when it names none.
    static func bindings(_ options: OpenOptions) throws -> Bindings {
        guard let file = options.bindings else { return Bindings() }
        return try Bindings(json: file)
    }
}

/// What a scene is opened with beside itself: the styles folder a style is looked up in (none gives the built-in
/// look, and any other style is refused by name), and the `.bind.json` its cells and capture come from. Props are
/// always `props/` beside the scene, the engine's default: a prop taken from the library is copied there.
public struct OpenOptions: Equatable {
    public var styles: URL?
    public var bindings: URL?

    public init(styles: URL? = nil, bindings: URL? = nil) {
        self.styles = styles
        self.bindings = bindings
    }

    /// The files besides the scene's own that a change to should reload it.
    public var watched: [URL] { bindings.map { [$0] } ?? [] }
}

/// The app's settings, in its defaults: one library folder for every window, whose `styles/` is where styles are
/// looked up (`Library.swift`), and a bindings file per scene path.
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

    public func bindings(for scene: URL) -> URL? {
        (defaults.dictionary(forKey: Self.bindingsKey)?[scene.standardizedFileURL.path] as? String).map { URL(fileURLWithPath: $0) }
    }

    public func setBindings(_ file: URL?, for scene: URL) {
        var all = defaults.dictionary(forKey: Self.bindingsKey) ?? [:]
        all[scene.standardizedFileURL.path] = file?.standardizedFileURL.path
        defaults.set(all, forKey: Self.bindingsKey)
    }

    /// What the scene at `url` opens with now.
    public func options(for url: URL) -> OpenOptions {
        OpenOptions(styles: stylesFolder, bindings: bindings(for: url))
    }
}
