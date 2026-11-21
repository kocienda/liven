// A preset: a named bundle shipped inside the app, laid out as the library is (`styles/`, `props/`,
// `templates/`), with a manifest, `preset.toml`, naming it and the shape kinds and choreographies it brings. Kinds
// and choreographies are Swift and cannot travel in a folder, so a preset carries their names alone: the engine
// draws every one of them whether a preset is installed or not, and what the app offers follows the presets that
// are. Install copies the preset's files into the library, saying first which it would replace that differ; Remove
// takes away the ones still byte for byte what the preset holds and leaves, by name, any the user changed.

import Foundation
import LivenKit

/// A preset shipped in the app's resources, read from its folder.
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

    /// `Presets/` in the app's resources, where the shipped presets are.
    public static func folder(in resources: URL?) -> URL? {
        resources?.appendingPathComponent("Presets", isDirectory: true)
    }

    /// The presets in a folder of them, by name: each subfolder whose manifest reads. None for a folder that is not
    /// there.
    public static func all(in folder: URL?) -> [Preset] {
        guard let folder else { return [] }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names
            .compactMap { try? Preset(folder: folder.appendingPathComponent($0, isDirectory: true)) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// The presets the app ships: those in `Presets/` of its resources.
    public static func shipped(_ bundle: Bundle = .main) -> [Preset] { all(in: folder(in: bundle.resourceURL)) }

    /// Every file the preset brings, by its path under the preset's folder, sorted: the files of `styles/`,
    /// `props/` and `templates/`, at any depth, so a prop's pictures come with it.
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
    func copies(into library: Library) -> [PropCopy.File] {
        files.map { PropCopy.File(from: folder.appendingPathComponent($0), to: library.folder.appendingPathComponent($0)) }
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

/// Install of a preset into a library: the files it copies and those it would replace that differ. Making one
/// writes nothing; `perform` does it.
public struct PresetInstall: Equatable {
    public let preset: Preset
    public let files: [PropCopy.File]
    /// The library's files it would replace whose bytes differ from the preset's: what a caller asks about first.
    public var differing: [URL] { PropCopy.differing(files) }

    /// Copies every file, replacing what is there, making the folders it needs.
    public func perform() throws { try PropCopy.write(files) }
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

/// What the app offers of the shape kinds, given the presets it ships and those installed: every kind the engine
/// draws, but a kind a shipped preset brings only while that preset is installed. The engine draws every kind
/// whatever this says, so a scene that already uses a withheld kind opens, shows its fields and exports as ever.
public struct Offering: Equatable {
    public let shipped: [Preset]
    public let installed: [String]

    public init(shipped: [Preset], installed: [String]) {
        self.shipped = shipped
        self.installed = installed
    }

    /// The shipped preset that brings a kind; none for a kind of Liven's own.
    public func preset(of kind: String) -> Preset? { shipped.first { $0.kinds.contains(kind) } }

    /// Whether the app offers the kind: one of Liven's own, or one whose preset is installed.
    public func offers(_ kind: String) -> Bool { preset(of: kind).map { installed.contains($0.id) } ?? true }

    /// The kinds of a list the app offers, in the list's order.
    public func offered(_ kinds: [String]) -> [String] { kinds.filter(offers) }

    /// A kind's title with the name of the preset that brings it beside it: "Pill · Tug"; the title alone for a
    /// kind of Liven's own.
    public func title(_ title: String, of kind: String) -> String {
        preset(of: kind).map { "\(title) · \($0.name)" } ?? title
    }
}

public extension Settings {
    private static var presetsKey: String { "InstalledPresets" }

    /// The ids of the installed presets, sorted; none at first.
    var installedPresets: [String] {
        get { (defaults.stringArray(forKey: Self.presetsKey) ?? []).sorted() }
        nonmutating set { defaults.set(Array(Set(newValue)).sorted(), forKey: Self.presetsKey) }
    }

    /// Whether the preset is installed.
    func isInstalled(_ preset: Preset) -> Bool { installedPresets.contains(preset.id) }

    /// What the app offers with these presets shipped and the installed ones as the defaults keep them.
    func offering(_ shipped: [Preset] = Preset.shipped()) -> Offering {
        Offering(shipped: shipped, installed: installedPresets)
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
