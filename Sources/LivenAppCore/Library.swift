// The library: one folder the user chooses, holding `styles/`, `props/`, `pictures/`, `fonts/`, `templates/`, `moves/`,
// `behaviors/` and `bingo/` (the shared `<name>.bingo` programs every scene's formulas may call), and what the app does
// with it that needs no window. What each section lists is what the folders hold; nothing is made until something
// is saved into it. A style is named from the library, so one change restyles every scene: a flat
// `styles/<name>.toml`, or a style folder kept whole, `styles/<name>/` with its `style.toml`, its `style-night.toml`
// and its cast in `props/`, which a scene in that style draws its Built In from. A cast member is content: a
// scene that takes one gets its own copy in `props/` beside it, with the pictures the cast member names, so the scene
// draws anywhere and a later change to the library's original does not move it. The two copies change only when
// asked: Add to Shared copies a scene's cast member out, Update from Shared copies the library's in, and either says
// first which files it would replace that differ.

import Foundation
import LivenKit

/// The library folder and its sections.
public struct Library: Equatable {
    public let folder: URL

    public init(_ folder: URL) {
        self.folder = folder
    }

    public enum Section: String, CaseIterable {
        case props, pictures, styles, templates, moves, fonts, behaviors, bingo

        /// The section's name as the panel heads it.
        public var title: String {
            switch self {
            case .props: return "Cast Members"
            case .pictures: return "Pictures"
            case .styles: return "Styles"
            case .templates: return "Templates"
            case .moves: return "Moves"
            case .fonts: return "Fonts"
            case .behaviors: return "Behaviors"
            case .bingo: return "Bingo"
            }
        }
    }

    /// A file a section lists, by the name it is used under.
    public struct Item: Equatable {
        public let name: String
        public let file: URL

        public init(name: String, file: URL) {
            self.name = name
            self.file = file
        }
    }

    /// A section's folder, which is there only once something has been saved into it.
    public func folder(_ section: Section) -> URL {
        folder.appendingPathComponent(section.rawValue, isDirectory: true)
    }

    /// A section's folder, made where it is not there: for saving into it.
    public func make(_ section: Section) throws -> URL {
        let url = folder(section)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// The library's cast members: every `<name>.toml` of `props/` that reads as a cast member, by name.
    public var castMembers: [Item] { Library.castMembers(in: folder(.props)) }

    /// The library's styles, as the Style pop-up lists them: every `<name>.toml` of `styles/` that reads as a style,
    /// each look of a style folder there, and each look built into the engine where neither has its name.
    public var styles: [StyleChoice] { Styling.choices(in: folder(.styles)) }

    /// The library's templates: every `.liven`, `.toml` and `.json` of `templates/` that reads as a scene, by name.
    public var templates: [Item] {
        Library.files(in: folder(.templates), extensions: Set(SceneFiles.extensions)).compactMap { file in
            FolderExport.notAScene(file) == nil ? Item(name: file.deletingPathExtension().lastPathComponent, file: file) : nil
        }
    }

    /// The folders a panel watches for this library and a scene: the sections, there or not, and the scene's own
    /// `props/`, `pictures/`, `moves/`, `fonts/`, `behaviors/` and `bingo/`.
    public func watched(scene: URL?) -> [URL] {
        Section.allCases.map(folder) + (scene.map { [Library.propsFolder(of: $0), Cast.picturesFolder(of: $0), Library.movesFolder(of: $0), Cast.fontsFolder(of: $0), Library.behaviorsFolder(of: $0), Library.bingoFolder(of: $0)] } ?? [])
    }

    /// `props/` beside a scene, where the engine looks for the cast members it uses.
    public static func propsFolder(of scene: URL) -> URL {
        scene.deletingLastPathComponent().appendingPathComponent("props", isDirectory: true)
    }

    /// `moves/` beside a scene, where the engine looks first for the moves it names.
    public static func movesFolder(of scene: URL) -> URL {
        scene.deletingLastPathComponent().appendingPathComponent("moves", isDirectory: true)
    }

    /// `behaviors/` beside a scene, where the engine looks first for the behaviors it names.
    public static func behaviorsFolder(of scene: URL) -> URL {
        scene.deletingLastPathComponent().appendingPathComponent("behaviors", isDirectory: true)
    }

    /// `bingo/` beside a scene, whose programs the engine reads before the library's.
    public static func bingoFolder(of scene: URL) -> URL {
        scene.deletingLastPathComponent().appendingPathComponent("bingo", isDirectory: true)
    }

    /// A scene's own cast members, the panel's "This Scene": every cast member of `props/` beside it, by name.
    public static func castMembers(of scene: URL) -> [Item] { castMembers(in: propsFolder(of: scene)) }

    /// The cast members of a folder; none for a folder that is not there.
    public static func castMembers(in folder: URL) -> [Item] {
        files(in: folder, extensions: ["toml"]).compactMap { file in
            (try? CastMemberFile(contentsOf: file)).map { Item(name: $0.name, file: file) }
        }
    }

    /// The files directly in a folder with one of the extensions, or any extension where `extensions` is nil, by
    /// name, each under the folder as the caller spelled it; none for a folder that is not there. Hidden files are
    /// not listed.
    static func files(in folder: URL, extensions: Set<String>?) -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names
            .filter { !$0.hasPrefix(".") }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { folder.appendingPathComponent($0) }
            .filter { file in
                var isFolder: ObjCBool = false
                return (extensions?.contains(file.pathExtension) ?? true) && FileManager.default.fileExists(atPath: file.path, isDirectory: &isFolder) && !isFolder.boolValue
            }
    }
}

/// A cast member copied from one `props` folder to another, with the pictures it names, each to the same place beside it.
/// Making one reads and writes nothing but what it needs to say what it would do; `perform` does it.
public struct CastMemberCopy: Equatable {
    /// One file of the copy.
    public struct File: Equatable {
        public let from: URL
        public let to: URL
    }

    public let name: String
    /// The cast member file first, then each picture it names that is there to copy.
    public let files: [File]
    /// The files it would replace whose bytes differ from what would be written: what a caller asks about first.
    public let differing: [URL]
    /// The pictures the cast member names that are not carried, each with why: an absolute path, which is the same file
    /// wherever the cast member is; a path that leaves the cast member's folder; a file that is not there.
    public let left: [String]

    /// Where the cast member file is written.
    public var destination: URL { files[0].to }

    /// True when every file is already there with the same bytes, so there is nothing to do.
    public var isCurrent: Bool {
        files.allSatisfy { FileManager.default.contentsEqual(atPath: $0.from.path, andPath: $0.to.path) }
    }

    /// The copy of the cast member at `cast-member` into `folder`. It throws where `cast-member` does not read as one.
    public init(of castMember: URL, into folder: URL) throws {
        let read = try CastMemberFile(contentsOf: castMember)
        let carried = CastMemberCopy.carry(read.pictures, from: castMember.deletingLastPathComponent(), to: folder, whose: "the cast member's")
        let files = [File(from: castMember, to: folder.appendingPathComponent(castMember.lastPathComponent))] + carried.files
        self.name = read.name
        self.files = files
        self.left = carried.left
        self.differing = CastMemberCopy.differing(files)
    }

    /// The pictures at `paths`, as a file writes them, carried from one folder to the same place under another:
    /// the copies to make, and the ones left with why.
    static func carry(_ paths: [String], from: URL, to: URL, whose: String) -> (files: [File], left: [String]) {
        var files: [File] = [], left: [String] = []
        for path in paths {
            if path.hasPrefix("/") {
                left.append("\(path) is named whole, and is the same file from anywhere")
            } else if path.split(separator: "/").contains("..") {
                left.append("\(path) is outside \(whose) folder")
            } else if !FileManager.default.fileExists(atPath: from.appendingPathComponent(path).path) {
                left.append("\(path) is not there")
            } else {
                files.append(File(from: from.appendingPathComponent(path), to: to.appendingPathComponent(path)))
            }
        }
        return (files, left)
    }

    /// The files a copy would replace whose bytes differ from what would be written.
    static func differing(_ files: [File]) -> [URL] {
        files.filter { FileManager.default.fileExists(atPath: $0.to.path) && !FileManager.default.contentsEqual(atPath: $0.from.path, andPath: $0.to.path) }.map(\.to)
    }

    /// Copies each file, replacing what is there, and makes the folders it needs.
    static func write(_ files: [File]) throws {
        let fm = FileManager.default
        for file in files {
            if fm.contentsEqual(atPath: file.from.path, andPath: file.to.path) { continue }
            try fm.createDirectory(at: file.to.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(contentsOf: file.from).write(to: file.to, options: .atomic)
        }
    }

    /// Copies every file, replacing what is there, and makes the folders it needs.
    public func perform() throws { try CastMemberCopy.write(files) }
}

/// A library's move a scene is about to use, copied into `moves/` beside the scene, so the scene draws the same
/// wherever it goes, as a cast member is copied into `props/`. Undone with the edit that uses it: the copy taken away again
/// while it still holds what was copied.
public struct MoveCopy: Equatable {
    public let from: URL
    public let to: URL

    /// The copy the use of `move` in `scene` needs: nil for a built-in, and for a move the scene's own `moves/` gives,
    /// which is the one the engine finds first.
    public static func taking(_ move: Move, into scene: URL) -> MoveCopy? {
        guard let source = move.source else { return nil }
        let folder = Library.movesFolder(of: scene)
        if source.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL { return nil }
        return MoveCopy(from: source, to: folder.appendingPathComponent(source.lastPathComponent))
    }

    /// The copy the use of `behavior` in `scene` needs, as a move's is: nil for a built-in, and for a behavior the
    /// scene's own `behaviors/` gives.
    public static func taking(behavior: Behavior, into scene: URL) -> MoveCopy? {
        guard let source = behavior.source else { return nil }
        let folder = Library.behaviorsFolder(of: scene)
        if source.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL { return nil }
        return MoveCopy(from: source, to: folder.appendingPathComponent(source.lastPathComponent))
    }

    /// The file copied, with the folder made where it is not there; nothing where it is there already.
    public func perform() throws {
        guard !FileManager.default.fileExists(atPath: to.path) else { return }
        try FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: from, to: to)
    }

    /// The copy taken away, where it still holds what was copied.
    public func undo() {
        guard FileManager.default.contentsEqual(atPath: from.path, andPath: to.path) else { return }
        try? FileManager.default.removeItem(at: to)
    }
}

public extension Library {
    /// How a scene comes by a cast member it is about to use.
    enum Taking: Equatable {
        /// The scene's folder already has a cast member of that name: it is the one used, and `notice` says so.
        case own(castMember: URL, notice: String)
        /// The cast member is to be copied beside the scene. Its cast member file replaces nothing; a picture it carries may.
        case copy(CastMemberCopy)
        /// A cast member Liven carries, used by name with nothing copied.
        case builtIn(String)

        /// The cast member's name, which the use writes.
        public var name: String {
            switch self {
            case .own(let castMember, _): return castMember.deletingPathExtension().lastPathComponent
            case .copy(let copy): return copy.name
            case .builtIn(let name): return name
            }
        }
    }

    /// What using the cast member at `cast-member` in `scene` takes: nothing where it is already the scene's own file, the
    /// scene's own where it has one of that name, and otherwise a copy into `props/` beside the scene, or for a
    /// member of a style's cast, Built In, nothing: the use names it.
    static func take(_ castMember: URL, into scene: URL) throws -> Taking {
        if let name = Cast.builtInName(of: castMember) {
            let own = propsFolder(of: scene).appendingPathComponent(castMember.lastPathComponent)
            guard FileManager.default.fileExists(atPath: own.path) else { return .builtIn(name) }
            return .own(castMember: own, notice: "The movie has its own `\(name)`, which is the one used in place of the built-in one.")
        }
        let read = try CastMemberFile(contentsOf: castMember)
        let own = propsFolder(of: scene).appendingPathComponent(castMember.lastPathComponent)
        if own.standardizedFileURL == castMember.standardizedFileURL { return .own(castMember: own, notice: "") }
        if FileManager.default.fileExists(atPath: own.path) {
            let same = FileManager.default.contentsEqual(atPath: castMember.path, andPath: own.path)
            return .own(castMember: own, notice: same ? "" : "The movie has its own `\(read.name)`, which is the one used. Update from Shared replaces it.")
        }
        return .copy(try CastMemberCopy(of: castMember, into: propsFolder(of: scene)))
    }

    /// Add to Shared: the scene's cast member at `cast-member` copied into the library's `props/`.
    func add(_ castMember: URL) throws -> CastMemberCopy {
        try CastMemberCopy(of: castMember, into: folder(.props))
    }

    /// The library's cast member named `name`, where it has one.
    func castMember(named name: String) -> URL? {
        let file = folder(.props).appendingPathComponent("\(name).toml")
        return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }

    /// Update from Shared: the library's cast member of the same name as the scene's at `cast-member`, copied over it. Nil
    /// where the library has none of that name, or where the two are already the same, so there is nothing to offer.
    func update(_ castMember: URL) throws -> CastMemberCopy? {
        guard let original = self.castMember(named: castMember.deletingPathExtension().lastPathComponent) else { return nil }
        let copy = try CastMemberCopy(of: original, into: castMember.deletingLastPathComponent())
        return copy.isCurrent ? nil : copy
    }
}

public extension Settings {
    private static var libraryKey: String { "LibraryFolder" }

    /// The library folder, one for every window; none until one is chosen.
    var libraryFolder: URL? {
        get { defaults.string(forKey: Self.libraryKey).map { URL(fileURLWithPath: $0, isDirectory: true) } }
        nonmutating set { defaults.set(newValue?.path, forKey: Self.libraryKey) }
    }

    /// The library, where one is chosen.
    var library: Library? { libraryFolder.map(Library.init) }

    /// Close Current Library: no library folder, and no styles folder from before there was one either, so every scene
    /// is back to the built-in look.
    func clearLibrary() {
        libraryFolder = nil
        stylesFolder = nil
    }
}
