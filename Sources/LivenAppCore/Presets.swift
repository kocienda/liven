// A preset: a named bundle in a folder the user adds in Settings, laid out as the library is (`styles/`, `props/`,
// `moves/`, `behaviors/` and `bingo/`, a style either a flat `styles/<name>.toml` or a style folder
// `styles/<name>/`, which installs and is removed whole), with a manifest, `preset.toml`, naming it and the shape kinds and choreographies it brings. The app
// carries none; it remembers the folders added. Kinds and choreographies are Swift and cannot travel in a folder, so
// a preset carries their names alone: the engine draws every one of them whether a preset is installed or not, and
// what the app offers follows the presets that are. Install copies the preset's files into the library, saying first
// which it would replace that differ; Remove takes away the ones still byte for byte what the preset holds and
// leaves, by name, any the user changed.

import Foundation
import LivenKit

/// A preset, read from its folder.
public struct Preset: Equatable {
    /// The folder's name: what the installed list keeps.
    public let id: String
    public let folder: URL
    /// The name Settings shows.
    public let name: String
    /// One sentence on what it brings.
    public let about: String
    /// The shape kinds it brings, which the app offers only while it is installed.
    public let kinds: [String]
    /// The choreographies it brings.
    public let choreographies: [String]

    /// The manifest's name inside a preset's folder.
    public static let manifest = "preset.toml"

    /// The preset in `folder`. It throws where the manifest is missing, does not read, or lacks a name.
    public init(folder: URL) throws {
        let file = try SceneFile(contentsOf: folder.appendingPathComponent(Preset.manifest))
        let values = file.values
        let known: Set<String> = ["name", "about", "kinds", "choreographies"]
        if let extra = values.keys.filter({ !known.contains($0) }).sorted().first {
            throw LivenError("`\(extra)` is not a key of a preset (it has: about, choreographies, kinds, name)")
        }
        guard let name = values["name"] as? String, !name.isEmpty else {
            throw LivenError("a preset names itself: `name = \"…\"` in \(Preset.manifest)")
        }
        func names(_ key: String) throws -> [String] {
            guard let value = values[key] else { return [] }
            guard let list = value as? [Any], let strings = list as? [String] else {
                throw LivenError("`\(key)` of a preset is a list of names")
            }
            return strings
        }
        self.id = folder.lastPathComponent
        self.folder = folder
        self.name = name
        self.about = values["about"] as? String ?? ""
        self.kinds = try names("kinds")
        self.choreographies = try names("choreographies")
    }

    /// Every file the preset brings, by its path under the preset's folder, sorted: the files of each of the library's
    /// sections, `behaviors/` and `bingo/` among them, at any depth, so a cast member's pictures come with it.
    public var files: [String] {
        let fm = FileManager.default
        var paths: [String] = []
        for section in Library.Section.allCases {
            let root = folder.appendingPathComponent(section.rawValue, isDirectory: true)
            guard let walk = fm.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles]) else { continue }
            for case let url as URL in walk where (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true {
                let rel = url.standardizedFileURL.path.dropFirst(root.standardizedFileURL.path.count + 1)
                paths.append("\(section.rawValue)/\(rel)")
            }
        }
        return paths.sorted()
    }

    /// Each file the preset brings, from its folder to the same place in the library.
    func copies(into library: Library) -> [CastMemberCopy.File] {
        files.map { CastMemberCopy.File(from: folder.appendingPathComponent($0), to: library.folder.appendingPathComponent($0)) }
    }

    /// Install: what copying the preset into `library` would do.
    public func install(into library: Library) -> PresetInstall {
        PresetInstall(preset: self, files: copies(into: library))
    }

    /// Remove: what taking the preset out of `library` would do.
    public func removal(from library: Library) -> PresetRemoval {
        let fm = FileManager.default
        var removed: [URL] = [], left: [URL] = []
        for file in copies(into: library) where fm.fileExists(atPath: file.to.path) {
            if fm.contentsEqual(atPath: file.from.path, andPath: file.to.path) { removed.append(file.to) } else { left.append(file.to) }
        }
        return PresetRemoval(preset: self, removed: removed, left: left)
    }
}

/// A preset folder the user added, as it stands: the preset it holds, or the folder, missing, where it is gone or its
/// manifest no longer reads. A missing one brings nothing.
public enum AddedPreset: Equatable {
    case found(Preset)
    case missing(URL)

    public var folder: URL {
        switch self {
        case .found(let preset): return preset.folder
        case .missing(let folder): return folder
        }
    }

    /// What the installed list keeps it by: its folder's name.
    public var id: String { folder.lastPathComponent }
}

/// Install of a preset into a library: the files it copies and those it would replace that differ. Making one
/// writes nothing; `perform` does it.
public struct PresetInstall: Equatable {
    public let preset: Preset
    public let files: [CastMemberCopy.File]
    /// The library's files it would replace whose bytes differ from the preset's: what a caller asks about first.
    public var differing: [URL] { CastMemberCopy.differing(files) }

    /// Copies every file, replacing what is there, making the folders it needs.
    public func perform() throws { try CastMemberCopy.write(files) }
}

/// Remove of a preset from a library: the files still byte for byte what it installed, which go, and those the
/// user changed since, which stay and are named. Making one deletes nothing; `perform` does it.
public struct PresetRemoval: Equatable {
    public let preset: Preset
    public let removed: [URL]
    public let left: [URL]

    /// Deletes the files that are still the preset's.
    public func perform() throws {
        for file in removed { try FileManager.default.removeItem(at: file) }
    }
}

/// What the app offers of the shape kinds and choreographies, given the presets it knows and those installed: every
/// kind the engine draws, but one the engine marks as a preset's (`ShapeKind.preset`, `Choreographies.presets`)
/// only while an installed preset names it. The engine draws every kind whatever this says, so a scene that already
/// uses a withheld kind opens, shows its fields and exports as ever, under its plain title.
public struct Offering: Equatable {
    public let presets: [Preset]
    public let installed: [String]

    public init(presets: [Preset], installed: [String]) {
        self.presets = presets
        self.installed = installed
    }

    /// The known presets that are installed.
    var active: [Preset] { presets.filter { installed.contains($0.id) } }

    /// The installed preset that brings a kind the engine marks as a preset's; none for any other kind, or for a
    /// marked one no installed preset names.
    public func preset(of kind: String) -> Preset? {
        guard ShapeKinds.isPresets(kind) else { return nil }
        return active.first { $0.kinds.contains(kind) }
    }

    /// Whether the app offers the kind: one the engine does not mark, or a marked one an installed preset names.
    public func offers(_ kind: String) -> Bool { !ShapeKinds.isPresets(kind) || preset(of: kind) != nil }

    /// The kinds of a list the app offers, in the list's order.
    public func offered(_ kinds: [String]) -> [String] { kinds.filter { offers($0) } }

    /// The kinds of the engine the app does not offer, in the engine's order: what the assistant is told not to
    /// use unless the scene already has one.
    public var withheld: [String] { ShapeKinds.all.map(\.name).filter { !offers($0) } }

    /// The choreographies of the engine the app does not offer, in the engine's order: what the assistant is told
    /// not to write unless the scene already does. No menu offers a choreography, so this is where the mark tells.
    public var withheldChoreographies: [String] { Choreographies.all.filter { !offers(choreography: $0) } }

    /// Whether the app offers the choreography: one the engine does not mark, or a marked one an installed preset
    /// names.
    public func offers(choreography: String) -> Bool {
        !Choreographies.presets.contains(choreography) || active.contains { $0.choreographies.contains(choreography) }
    }

    /// A kind's title with the name of the installed preset that brings it beside it: "Pill · Tug"; the title
    /// alone for any other kind, a withheld one among them.
    public func title(_ title: String, of kind: String) -> String {
        preset(of: kind).map { "\(title) · \($0.name)" } ?? title
    }
}

public extension Settings {
    private static var presetsKey: String { "InstalledPresets" }
    private static var presetFoldersKey: String { "PresetFolders" }

    /// The ids of the installed presets, sorted; none at first.
    var installedPresets: [String] {
        get { (defaults.stringArray(forKey: Self.presetsKey) ?? []).sorted() }
        nonmutating set { defaults.set(Array(Set(newValue)).sorted(), forKey: Self.presetsKey) }
    }

    /// The preset folders the user added, in the order added; none at first.
    var presetFolders: [URL] {
        get { (defaults.stringArray(forKey: Self.presetFoldersKey) ?? []).map { URL(fileURLWithPath: $0, isDirectory: true) } }
        nonmutating set { defaults.set(newValue.map(\.standardizedFileURL.path), forKey: Self.presetFoldersKey) }
    }

    /// Each folder added, as it stands now: the preset it holds, or missing where it is gone or no longer reads.
    var addedPresets: [AddedPreset] {
        presetFolders.map { folder in (try? Preset(folder: folder)).map(AddedPreset.found) ?? .missing(folder) }
    }

    /// The presets of the folders added that are there, in the order added.
    var presets: [Preset] {
        addedPresets.compactMap { if case .found(let preset) = $0 { return preset } else { return nil } }
    }

    /// Add Preset…: remembers a folder holding a `preset.toml`, in place of one added before with the same id, and
    /// gives the preset. It throws, remembering nothing, where the folder's manifest is missing or does not read.
    @discardableResult
    func addPreset(_ folder: URL) throws -> Preset {
        // One spelling of the folder, the standardized one, both kept and given back, so the two compare equal.
        let folder = folder.standardizedFileURL
        let preset = try Preset(folder: folder)
        presetFolders = presetFolders.filter { $0.lastPathComponent != preset.id } + [folder]
        return preset
    }

    /// Forget: the folder no longer remembered, and its preset no longer kept as installed. The library's files are
    /// left as they are.
    func forget(_ added: AddedPreset) {
        presetFolders = presetFolders.filter { $0.standardizedFileURL.path != added.folder.standardizedFileURL.path }
        installedPresets = installedPresets.filter { $0 != added.id }
    }

    /// Whether the preset is installed.
    func isInstalled(_ preset: Preset) -> Bool { installedPresets.contains(preset.id) }

    /// What the app offers with these presets known, the added ones that are there unless others are given, and the
    /// installed ones as the defaults keep them.
    func offering(_ presets: [Preset]? = nil) -> Offering {
        Offering(presets: presets ?? self.presets, installed: installedPresets)
    }

    /// Installs the preset into the library: its files copied, and it kept as installed.
    func install(_ install: PresetInstall) throws {
        try install.perform()
        installedPresets += [install.preset.id]
    }

    /// Removes the preset from the library: its unchanged files deleted, and it no longer kept as installed.
    func remove(_ removal: PresetRemoval) throws {
        try removal.perform()
        installedPresets = installedPresets.filter { $0 != removal.preset.id }
    }
}
