import Foundation

/// A style as one folder of assets: `style.toml`, its look, named after the folder; optionally `style-night.toml`,
/// its look named `<folder>-night`; and, as later readers take them, the manner the assistant draws by, the starter
/// New Cast member writes and `props/`, the style's cast. A folder is a style folder exactly when it holds `style.toml`,
/// which also tells it from a scene's folder, whose `props/` is the scene's own. The carried styles are such folders
/// in the engine's resource bundle (`Styles/`); a library's `styles/` may hold more, read by the same path.
public struct StyleFolder: Equatable {
    /// The folder.
    public let url: URL

    /// The style's name: the folder's.
    public var name: String { url.lastPathComponent }

    /// The folder at `url`, when it holds `style.toml`.
    public init?(url: URL) {
        guard FileManager.default.fileExists(atPath: url.appendingPathComponent(Self.dayFile).path) else { return nil }
        self.url = url.standardizedFileURL
    }

    /// The file of the folder's own look.
    static let dayFile = "style.toml"
    /// The file of the folder's second look, `<folder>-night`.
    static let nightFile = "style-night.toml"
    /// The file of the folder's materials, every `[material.<name>]` its looks share.
    static let materialsFile = "materials.toml"

    /// The `[material.<name>]` tables of the folder's `materials.toml`, by name, as written; empty where it has
    /// none. A file that does not read is refused, naming it.
    func materialTables() throws -> [String: Any] {
        let file = url.appendingPathComponent(Self.materialsFile)
        guard FileManager.default.fileExists(atPath: file.path) else { return [:] }
        let values: [String: Any]
        do { values = try TOML.parse(try String(contentsOf: file, encoding: .utf8)) } catch { throw LivenError("\(file.path): \(error)") }
        guard Set(values.keys).isSubset(of: ["material"]) else {
            throw LivenError("\(file.path) holds `[material.<name>]` tables alone, not `\(values.keys.filter { $0 != "material" }.sorted().joined(separator: "`, `"))`")
        }
        return values["material"] as? [String: Any] ?? [:]
    }

    /// The names of the folder's looks, its own first: `<folder>`, then `<folder>-night` where it has that file.
    public var looks: [String] {
        [name] + (FileManager.default.fileExists(atPath: url.appendingPathComponent(Self.nightFile).path) ? ["\(name)-night"] : [])
    }

    /// The file the look named `look` is read from; nil for a look the folder does not hold.
    public func file(ofLook look: String) -> URL? {
        let file: URL
        if look == name { file = url.appendingPathComponent(Self.dayFile) }
        else if look == "\(name)-night" { file = url.appendingPathComponent(Self.nightFile) }
        else { return nil }
        return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }

    /// The look a file of this folder is, by its name: `style.toml` is `<folder>` and `style-night.toml` is
    /// `<folder>-night`; nil for any other file.
    public func look(ofFile file: URL) -> String? {
        guard file.deletingLastPathComponent().standardizedFileURL.path == url.path else { return nil }
        switch file.lastPathComponent {
        case Self.dayFile: return name
        case Self.nightFile where looks.count > 1: return "\(name)-night"
        default: return nil
        }
    }

    /// The folder of the style's cast, `props/`; nil where it has none.
    public var props: URL? {
        let props = url.appendingPathComponent("props", isDirectory: true)
        var dir: ObjCBool = false
        return FileManager.default.fileExists(atPath: props.path, isDirectory: &dir) && dir.boolValue ? props : nil
    }

    /// The folder's looks by how light their grounds are, the lightest first: the day look and the night look a
    /// thing of this style is drawn alone on. A folder with one look has it for both.
    public var day: String { byLightness.first ?? name }
    public var night: String { byLightness.last ?? name }

    private var byLightness: [String] {
        looks.map { look in (look, Style.lightness(ground(of: look))) }.sorted { $0.1 > $1.1 }.map(\.0)
    }

    /// The `[ground] color` the file of `look` writes, `tug`'s where it writes none.
    private func ground(of look: String) -> String {
        guard let file = file(ofLook: look), let values = try? TOML.parse(String(contentsOf: file, encoding: .utf8)) else { return Style.Ground().color }
        return (values["ground"] as? [String: Any])?["color"] as? String ?? Style.Ground().color
    }

    /// The `[palette]` the file of `look` writes, as roles; empty where it writes none or does not read.
    func palette(of look: String) -> [String: String] {
        guard let file = file(ofLook: look), let values = try? TOML.parse(String(contentsOf: file, encoding: .utf8)) else { return [:] }
        return ((values["palette"] as? [String: Any]) ?? [:]).compactMapValues { $0 as? String }
    }

    /// The environment variable that names another folder for the carried styles than the bundle's: `liven sheet`
    /// sets it to the `Sources/LivenKit/Styles/` of the tree it was built from, so a sheet is never of a stale cast,
    /// unless it is set already; a test sets it to a copy of the carried styles with a folder taken out. Read once,
    /// with `carriedRoot`, so it is set before anything reads a style.
    public static let rootVariable = "LIVEN_CARRIED_STYLES"

    /// The carried styles' folder: the one `rootVariable` names where it is set, else `Styles` in the engine's
    /// resource bundle; nil where neither is found.
    public static let carriedRoot: URL? = {
        let named = ProcessInfo.processInfo.environment[rootVariable].flatMap { $0.isEmpty ? nil : URL(fileURLWithPath: $0, isDirectory: true) }
        guard let root = named ?? EngineBundle.resources?.appendingPathComponent("Styles", isDirectory: true) else { return nil }
        var dir: ObjCBool = false
        return FileManager.default.fileExists(atPath: root.path, isDirectory: &dir) && dir.boolValue ? root : nil
    }()

    /// The carried style folders, read once, `neomod` first and then the others by name.
    public static let carried: [StyleFolder] = folders(in: carriedRoot)

    /// The style folders standing in `dir`, `neomod` first and then the others by name; none for no folder.
    public static func folders(in dir: URL?) -> [StyleFolder] {
        guard let dir, let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { return [] }
        return names.compactMap { StyleFolder(url: dir.appendingPathComponent($0, isDirectory: true)) }
            .sorted { ($0.name == "neomod" ? 0 : 1, $0.name) < ($1.name == "neomod" ? 0 : 1, $1.name) }
    }

    /// The folder in `dir` that holds the look named `look`, and that look's file: `<look>/style.toml`, or, for a
    /// name ending in `-night`, the folder of the rest's `style-night.toml`. Nil where `dir` holds neither.
    public static func find(look: String, in dir: URL?) -> (folder: StyleFolder, file: URL)? {
        guard let dir else { return nil }
        if let folder = StyleFolder(url: dir.appendingPathComponent(look, isDirectory: true)), let file = folder.file(ofLook: look) {
            return (folder, file)
        }
        if look.hasSuffix("-night"), let folder = StyleFolder(url: dir.appendingPathComponent(String(look.dropLast(6)), isDirectory: true)),
           let file = folder.file(ofLook: look) {
            return (folder, file)
        }
        return nil
    }

    /// The folder a style file stands in, when it is that folder's `style.toml` or `style-night.toml`.
    public static func holding(look file: URL) -> StyleFolder? {
        guard let folder = StyleFolder(url: file.deletingLastPathComponent()), folder.look(ofFile: file) != nil else { return nil }
        return folder
    }

    /// Whether `file` is one of the carried styles' files, in the engine's bundle.
    public static func isCarried(_ file: URL) -> Bool {
        guard let root = carriedRoot?.standardizedFileURL.path else { return false }
        return file.standardizedFileURL.path.hasPrefix(root + "/")
    }

    /// The names of the style's cast, the files of `props/`, sorted; none for a folder with no cast.
    public var members: [String] {
        guard let props, let files = try? FileManager.default.contentsOfDirectory(atPath: props.path) else { return [] }
        return files.filter { $0.hasSuffix(".toml") }.map { String($0.dropLast(5)) }.filter { !$0.isEmpty && !$0.contains(".") }.sorted()
    }

    /// The file of the member named `name`; nil where the cast has none of that name.
    public func member(_ name: String) -> URL? {
        guard let file = props?.appendingPathComponent("\(name).toml"), FileManager.default.fileExists(atPath: file.path) else { return nil }
        return file
    }

    /// The style folder whose cast holds `file`: a file of a `props/` whose folder holds `style.toml` and stands in a
    /// folder named `Styles` (the engine's bundle) or `styles` (a library's). The last keeps a scene's folder that
    /// happens to hold a `style.toml` from making its own `props/` a style's cast. Nil for any other file.
    public static func holding(member file: URL) -> StyleFolder? {
        let file = file.standardizedFileURL
        let props = file.deletingLastPathComponent()
        guard file.pathExtension == "toml", props.lastPathComponent == "props", FileManager.default.fileExists(atPath: file.path),
              let folder = StyleFolder(url: props.deletingLastPathComponent()),
              ["Styles", "styles"].contains(folder.url.deletingLastPathComponent().lastPathComponent) else { return nil }
        return folder
    }
}

/// The cast a scene's uses draw from: its style's folder, then the folders of the fallback chain, each that has a
/// `props/`. A member is found in the first folder that holds it, so a style that lacks a member draws the
/// fallback's, and switching a scene's style switches the cast it draws from. A member's name is the contract
/// across styles: `document` in one and `document` in another are one member drawn two ways.
public struct StyleCast {
    /// The folders looked in, in order.
    public let folders: [StyleFolder]

    /// The cast of the folders given, those with a `props/`, in the order given.
    public init(folders: [StyleFolder]) {
        var kept: [StyleFolder] = []
        for folder in folders where folder.props != nil && !kept.contains(folder) { kept.append(folder) }
        self.folders = kept
    }

    /// The cast a scene in `style` draws from: the look's own folder, then the fallback chain.
    public init(style: Style) {
        self.init(folders: [style.folder].compactMap { $0 } + Self.chain)
    }

    /// The carried styles a style lacking a member falls back to, in order. Neomod is the one carried manner, and
    /// the fallback look, cast and manner, the look New writes. A style folder a library holds, such as the Tooled
    /// preset's, adds its own cast before this chain; it is never in it.
    public static let fallbacks = ["neomod"]

    /// The carried folders whose palettes are laid under every style (`Style.underlay`), in order: the first whole,
    /// then each later one's roles that are neither laid already nor one of `tug`'s shared ones. Under them all lie
    /// `Style.formerRoles`, the roles of retired manners a member may still be painted in.
    public static let underlayOrder = ["neomod"]

    /// The carried folders `underlayOrder` names, in its order, those not found skipped.
    public static var underlayFolders: [StyleFolder] {
        underlayOrder.compactMap { name in StyleFolder.carried.first { $0.name == name } }
    }

    /// The carried folders of the fallback chain, in its order.
    static var chain: [StyleFolder] { fallbacks.compactMap { name in StyleFolder.carried.first { $0.name == name } } }

    /// The fallback chain's cast alone: what a style with no cast of its own draws from.
    public static let fallback = StyleCast(folders: chain)

    /// The carried folder of the fallback chain that holds a cast: the first of `fallbacks` with a `props/`. Its
    /// manner is the fallback manner (`Manner.fallback`). The colors laid under every style do not follow it; they
    /// are read in `underlayOrder`'s fixed order.
    public static var fallbackFolder: StyleFolder? { fallback.folders.first }

    /// The file of the member named `name`: the first folder's that holds it; nil where none does.
    public func file(named name: String) -> URL? { folders.lazy.compactMap { $0.member(name) }.first }

    /// Every member's name the cast holds, from every folder, sorted.
    public var names: [String] { Array(Set(folders.flatMap(\.members))).sorted() }

    /// The cast of the look named `look`, read as a scene would name it with `styles` its styles folder; the
    /// fallback's where the look does not load.
    public static func of(look: String, styles: URL?, folder: URL? = nil) -> StyleCast {
        (try? Style.load(name: look, dir: styles, overrides: [:], folder: folder)).map(StyleCast.init(style:)) ?? fallback
    }

    /// The cast the scene at `scene` draws from: the look its `[style] name` names, its own or one a file it refers
    /// to gives (`tug` where none names one), read with the scene's folder for a path, as the scene is drawn.
    public static func of(scene: URL, styles: URL?) -> StyleCast {
        let named = Refer.styleName(ofScene: scene)
        return of(look: named ?? "tug", styles: styles, folder: scene.deletingLastPathComponent())
    }
}

/// The manner a style draws in, read from its folder: `manner.toml`'s `name`, `rules` and `shape` (the rules and the
/// shape a member drawn in it takes, each as a clause), `manner.md`, the whole of its text, and the folder they are
/// in, whose looks are the grounds a member is drawn on alone and whose `starter.toml` is the starter New Cast Member…
/// writes. A scene's assistant draws by its style folder's manner, or, for a style with none, by the first of the
/// fallback chain's (`of(style:styles:)`).
public struct Manner: Equatable {
    public let name: String
    public let rules: String
    public let shape: String
    /// The whole of `manner.md`.
    public let text: String
    public let folder: StyleFolder

    /// The look a member is drawn on alone by day, and by night: the folder's lightest and darkest.
    public var day: String { folder.day }
    public var night: String { folder.night }
    /// Whether a member is drawn alone on two grounds: where the folder holds two looks. A manner with one look,
    /// as Neomod's, draws a member on its one ground, which is both `day` and `night`.
    public var twoGrounds: Bool { folder.looks.count > 1 }

    /// The starter New Cast Member… writes for a member of this manner, `starter.toml` with `{{name}}` where the name goes;
    /// nil where the folder has none.
    public var starter: String? { try? String(contentsOf: folder.url.appendingPathComponent("starter.toml"), encoding: .utf8) }

    /// A manner of the parts given, as a folder's files would make it.
    public init(name: String, rules: String, shape: String, text: String, folder: StyleFolder) {
        self.name = name
        self.rules = rules
        self.shape = shape
        self.text = text
        self.folder = folder
    }

    /// The manner of `folder`: nil unless `manner.toml` and `manner.md` both read and the first holds exactly `name`,
    /// `rules` and `shape`, each a string that is not empty.
    public init?(folder: StyleFolder) {
        guard let toml = try? String(contentsOf: folder.url.appendingPathComponent("manner.toml"), encoding: .utf8),
              let text = try? String(contentsOf: folder.url.appendingPathComponent("manner.md"), encoding: .utf8),
              let values = try? TOML.parse(toml), Set(values.keys) == ["name", "rules", "shape"],
              let name = values["name"] as? String, let rules = values["rules"] as? String, let shape = values["shape"] as? String,
              !name.isEmpty, !rules.isEmpty, !shape.isEmpty else { return nil }
        self.name = name
        self.rules = rules
        self.shape = shape
        self.text = text
        self.folder = folder
    }

    /// The manner of the look named `style`, read with `styles` the styles folder (and `folder` the scene's, for a
    /// style named by a path), and whether it is the look's own folder's: its folder's manner where it has one, and
    /// otherwise the fallback manner (`fallback`), the manner of the folder the fallback cast is drawn from. Nil
    /// where none has.
    public static func resolve(style: String, styles: URL?, folder: URL? = nil) -> (manner: Manner, own: Bool)? {
        let own = (try? Style.load(name: style, dir: styles, overrides: [:], folder: folder))?.folder
        if let own, let manner = Manner(folder: own) { return (manner, true) }
        return fallback.map { ($0, false) }
    }

    /// The manner of the scene at `scene`, by the look its `[style] name` names, its own or one a file it refers to
    /// gives (`tug` where none names one), read with the scene's folder for a path; with no scene, the fallback's,
    /// which is no scene's own.
    public static func resolve(scene: URL?, styles: URL?) -> (manner: Manner, own: Bool)? {
        guard let scene else { return fallback.map { ($0, false) } }
        let named = Refer.styleName(ofScene: scene)
        return resolve(style: named ?? "tug", styles: styles, folder: scene.deletingLastPathComponent())
    }

    /// The manner of the look named `style`, its own or the fallback's.
    public static func of(style: String, styles: URL?, folder: URL? = nil) -> Manner? {
        resolve(style: style, styles: styles, folder: folder)?.manner
    }

    /// The manner of the fallback chain: that of the folder the fallback cast is drawn from
    /// (`StyleCast.fallbackFolder`), else the first of the chain's folders that has one. The manner and the cast
    /// fall back together, so a style with no manner of its own is told the manner of the members its uses draw.
    public static var fallback: Manner? {
        StyleCast.fallbackFolder.flatMap(Manner.init(folder:)) ?? StyleCast.chain.lazy.compactMap { Manner(folder: $0) }.first
    }
}
