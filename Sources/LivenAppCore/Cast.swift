// The Cast: the named things a scene can put on screen, each a member, in three parts. "This Scene" is what stands
// beside the scene file: the cast members of `props/`, the pictures of `pictures/`, with any picture its shapes already
// name from elsewhere in its folder, so an existing scene's pictures are members without being moved, and the font
// files of `fonts/`. "Shared" is the library's `props/`, `pictures/` and `fonts/`, which every scene sees. A
// member's name is its file's name without the extension. "Built In" is the cast of the scene's style (`StyleCast`):
// the members of its style folder's `props/`, then those of the fallback styles Liven carries, which a scene uses by
// name with nothing copied, less any a cast member of This Scene's of that name stands in for, as it does in the engine.
// Each is a real file, in the engine's bundle or in a library's `styles/<style>/props/`. A picture is any image file
// ImageIO reads, kept as it is;
// the engine draws it with a `picture` shape whose `path` names it, as ever. A font is a font file, kept as it is;
// a `text` shape's `font` names one of the faces it holds, by the face's own name.
//
// A member may carry a note, one line saying what it is. A cast member keeps it as its file's top-level `about`; a picture
// or a font keeps it in `<name>.toml` beside the file, holding `about` alone, and has no such file where it has no note.
// Every copy of a member carries its note, a rename takes it along, and a removal takes it away.

import Foundation
import LivenKit
import UniformTypeIdentifiers

/// One member of the cast: a cast member, a picture or a font, by name, and the file that is it.
public struct CastMember: Equatable {
    public enum Kind: String, Equatable, Sendable {
        case castMember, picture, font

        /// The kind as the app and the assistant say it: "cast member".
        public var word: String { self == .castMember ? "cast member" : rawValue }
    }

    public let name: String
    public let kind: Kind
    public let file: URL

    public init(name: String, kind: Kind, file: URL) {
        self.name = name
        self.kind = kind
        self.file = file
    }

    /// Whether it is a member of a style's cast, Built In: a file of a style folder's `props/`.
    public var builtIn: Bool { Cast.builtInName(of: file) != nil }

    /// The file the note is kept in: the cast member file itself, or `<name>.toml` beside a picture or a font.
    public var noteFile: URL {
        switch kind {
        case .castMember: return file
        case .picture, .font: return Cast.noteFile(of: file)
        }
    }

    /// The member's note; nil where it has none.
    public var note: String? { Cast.note(of: self) }
}

public enum Cast {
    // MARK: Its parts' names

    /// The three parts as the app names them, after Director's casts: what stands beside the scene, the library's
    /// linked cast every scene sees, and the cast Liven carries.
    public static let internalPart = "Internal Cast"
    public static let externalPart = "External Cast"
    public static let builtInPart = "Built-In Cast"

    // MARK: Who is in it

    /// Whether a file is an image, by its extension: what ImageIO reads, and so what a `picture` shape draws.
    public static func isImage(_ url: URL) -> Bool {
        guard !url.pathExtension.isEmpty, let type = UTType(filenameExtension: url.pathExtension.lowercased()) else { return false }
        return type.conforms(to: .image)
    }

    /// `pictures/` beside a scene, where its picture members are kept.
    public static func picturesFolder(of scene: URL) -> URL {
        scene.deletingLastPathComponent().appendingPathComponent("pictures", isDirectory: true)
    }

    /// The picture members of a folder: each image file directly in it, by name. Where two images share a name
    /// (`logo.png` and `logo.jpg`) the first by name is the member. None for a folder that is not there.
    public static func pictures(in folder: URL) -> [CastMember] {
        var seen = Set<String>()
        return Library.files(in: folder, extensions: nil).compactMap { file in
            let name = file.deletingPathExtension().lastPathComponent
            guard isImage(file), !name.isEmpty, seen.insert(name).inserted else { return nil }
            return CastMember(name: name, kind: .picture, file: file)
        }
    }

    /// A scene's picture members: those of `pictures/` beside it, then each image its shapes name from elsewhere in
    /// its folder that is there, in the order named, where no member already has its name.
    public static func pictures(of scene: URL) -> [CastMember] {
        var members = pictures(in: picturesFolder(of: scene))
        let folder = scene.deletingLastPathComponent().standardizedFileURL
        for use in uses(in: scene) {
            let file = use.file
            guard file.path.hasPrefix(folder.path + "/"), isImage(file), FileManager.default.fileExists(atPath: file.path) else { continue }
            let name = file.deletingPathExtension().lastPathComponent
            guard !members.contains(where: { $0.file.standardizedFileURL == file || $0.name == name }) else { continue }
            members.append(CastMember(name: name, kind: .picture, file: file))
        }
        return members
    }

    /// A scene's own cast members: those of `props/` beside it.
    public static func castMembers(of scene: URL) -> [CastMember] { Library.castMembers(of: scene).map(\.member) }

    /// Whether a file is a font file, by its extension: what a `fonts/` folder gives the engine.
    public static func isFont(_ url: URL) -> Bool { FontCatalog.extensions.contains(url.pathExtension.lowercased()) }

    /// `fonts/` beside a scene, where the engine looks first for the fonts it names.
    public static func fontsFolder(of scene: URL) -> URL {
        scene.deletingLastPathComponent().appendingPathComponent("fonts", isDirectory: true)
    }

    /// The font members of a folder: each font file directly in it, by name, the first by name where two share
    /// one. None for a folder that is not there.
    public static func fonts(in folder: URL) -> [CastMember] {
        var seen = Set<String>()
        return Library.files(in: folder, extensions: nil).compactMap { file in
            let name = file.deletingPathExtension().lastPathComponent
            guard isFont(file), !name.isEmpty, seen.insert(name).inserted else { return nil }
            return CastMember(name: name, kind: .font, file: file)
        }
    }

    /// A scene's font members: the font files of `fonts/` beside it.
    public static func fonts(of scene: URL) -> [CastMember] { fonts(in: fontsFolder(of: scene)) }

    /// The faces a font member's file holds, each by the name a `font` takes.
    public static func faces(of font: URL) -> [FontCatalog.Face] { FontCatalog.faces(in: font) }

    /// "This Scene": the scene's cast members, then its pictures, then its fonts.
    public static func members(of scene: URL) -> [CastMember] { castMembers(of: scene) + pictures(of: scene) + fonts(of: scene) }

    // MARK: Built In

    /// The style cast a scene's uses draw from: its style's, read with `styles` the styles folder, then the fallback
    /// chain's; with no scene, the fallback chain's alone.
    public static func styleCast(of scene: URL?, styles: URL?) -> StyleCast {
        scene.map { StyleCast.of(scene: $0, styles: styles) } ?? StyleCast.fallback
    }

    /// The file of the Built In member named `name` in the cast of `scene`'s style; for a name it has none of, where
    /// the fallback's would stand, a file that is not there.
    public static func builtInFile(named name: String, scene: URL? = nil, styles: URL? = nil) -> URL {
        styleCast(of: scene, styles: styles).file(named: name) ?? BuiltInCastMembers.file(named: name)
    }

    /// The Built In member a file is, by name: a file of a style folder's `props/`; nil for any other file.
    public static func builtInName(of file: URL) -> String? { BuiltInCastMembers.name(of: file) }

    /// A Built In member's text, read from its file; nil for any other file.
    public static func builtInText(of file: URL) -> String? { BuiltInCastMembers.text(of: file) }

    /// "Built In": the cast of `scene`'s style by name, each its file, less those `scene` has a cast member of its own of the
    /// same name for, which is the one its uses draw.
    public static func builtIns(besides scene: URL?, styles: URL? = nil) -> [CastMember] {
        let own = Set(scene.map { castMembers(of: $0).map(\.name) } ?? [])
        let cast = styleCast(of: scene, styles: styles)
        return cast.names.filter { !own.contains($0) }.compactMap { name in
            cast.file(named: name).map { CastMember(name: name, kind: .castMember, file: $0) }
        }
    }

    // MARK: Uses

    /// A `path` the scene file writes for a picture: where it is written, as written, and the file it names.
    public struct Use: Equatable {
        public let address: SceneFile.Address
        public let written: String
        public let file: URL
    }

    /// Every picture path the scene file writes, in its shapes and in its templates: each `path` of a shape or
    /// template whose kind, its own or its template's, is `picture`, relative paths read from the scene's folder.
    /// None for a scene that does not read as TOML.
    public static func uses(in scene: URL) -> [Use] {
        guard let file = try? SceneFile(contentsOf: scene) else { return [] }
        return uses(in: file, folder: scene.deletingLastPathComponent())
    }

    static func uses(in file: SceneFile, folder: URL) -> [Use] {
        let values = file.values
        let templates = values["template"] as? [String: Any] ?? [:]
        func resolve(_ path: String) -> URL {
            (path.hasPrefix("/") ? URL(fileURLWithPath: path) : folder.appendingPathComponent(path)).standardizedFileURL
        }
        var found: [Use] = []
        for name in templates.keys.sorted() {
            guard let t = templates[name] as? [String: Any], t["kind"] as? String == "picture", let path = t["path"] as? String else { continue }
            found.append(Use(address: SceneFile.Address([.key("template"), .key(name), .key("path")]), written: path, file: resolve(path)))
        }
        // Every list of shapes: the scene's own, and each shot's.
        for (list, shapes) in ShapeList.all(in: values) {
            for (i, shape) in shapes.enumerated() {
                guard let path = shape["path"] as? String else { continue }
                let like = (shape["like"] as? String).flatMap { templates[$0] as? [String: Any] }
                guard (shape["kind"] as? String ?? like?["kind"] as? String) == "picture" else { continue }
                found.append(Use(address: list.entry(i) + "path", written: path, file: resolve(path)))
            }
        }
        return found
    }

    /// The paths in the scene file that name the picture at `image`.
    public static func uses(of image: URL, in scene: URL) -> [Use] {
        let target = image.standardizedFileURL
        return uses(in: scene).filter { $0.file == target }
    }

    // MARK: Names

    /// A member's name as typed, made ready: trimmed, and refused where it is empty, starts with a dot, or holds a
    /// slash or a colon, none of which a file's name can carry here.
    public static func name(_ typed: String) throws -> String {
        let name = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw LivenError("a member needs a name") }
        guard !name.hasPrefix("."), !name.contains("/"), !name.contains(":") else {
            throw LivenError("`\(name)` cannot be a member's name: it cannot start with a dot or hold a slash or a colon")
        }
        return name
    }

    // MARK: Notes

    /// The note file beside the image at `image`: `<name>.toml`.
    public static func noteFile(of image: URL) -> URL {
        image.deletingPathExtension().appendingPathExtension("toml")
    }

    /// A member's note: a cast member's `about`, a picture's or a font's note file's `about`; nil where there is none or
    /// it is empty.
    public static func note(of member: CastMember) -> String? {
        let about: String?
        switch member.kind {
        case .castMember:
            about = (try? CastMemberFile(contentsOf: member.file))?.about
        case .picture, .font: about = (try? SceneFile(contentsOf: member.noteFile))?.value(at: "about") as? String
        }
        return about.flatMap(tidy)
    }

    /// A note as kept: one line, trimmed; nil where nothing is left.
    static func tidy(_ note: String) -> String? {
        let line = note.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ")
        return line.isEmpty ? nil : line
    }

    /// The change that sets a member's note to `note`, or clears it where `note` is nil or blank, made in memory:
    /// a cast member's `about` set or removed in its file, a picture's note file written or removed. It throws where a
    /// cast member file does not read.
    public static func noteChange(_ note: String?, of member: CastMember) throws -> FileWrite {
        let note = note.flatMap(tidy)
        let file = member.noteFile
        let before = try? String(contentsOf: file, encoding: .utf8)
        switch member.kind {
        case .castMember:
            guard let before else { throw LivenError("\(file.lastPathComponent) cannot be read") }
            var edited = try SceneFile(text: before)
            if let note { try edited.set(note, at: "about") } else if edited.value(at: "about") != nil { try edited.remove(at: "about") }
            return FileWrite(file: file, before: before, after: edited.text)
        case .picture, .font:
            var after: String?
            if let note {
                var edited = try SceneFile(text: "")
                try edited.set(note, at: "about")
                after = edited.text
            }
            return FileWrite(file: file, before: before, after: after)
        }
    }
}

/// One file's text before and after a change, where either may be no file at all: a note file written, rewritten
/// or removed. Making one writes nothing; `apply` does, and its `reversed` undoes it.
public struct FileWrite: Equatable {
    public let file: URL
    /// The file's text before; nil where there was no file.
    public let before: String?
    /// Its text after; nil where the change removes it.
    public let after: String?

    public init(file: URL, before: String?, after: String?) {
        self.file = file
        self.before = before
        self.after = after
    }

    public var reversed: FileWrite { FileWrite(file: file, before: after, after: before) }

    /// True where the change changes nothing.
    public var isEmpty: Bool { before == after }

    /// Writes `after`, or removes the file where it is nil; refused, with nothing written, where the file no longer
    /// holds `before`.
    public func apply() throws {
        let now = try? String(contentsOf: file, encoding: .utf8)
        guard now == before else { throw LivenError("\(file.lastPathComponent) changed since it was read; nothing was changed") }
        if let after {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try after.write(to: file, atomically: true, encoding: .utf8)
        } else if before != nil {
            try FileManager.default.removeItem(at: file)
        }
    }
}

/// A picture or a font member copied from one folder to another, with its note file where it has one, each to the
/// same name beside it. Making one writes nothing; `perform` does it.
public struct PictureCopy: Equatable {
    public let name: String
    /// The image first, then its note file where there is one to carry, then a built-in font's license.
    public let files: [CastMemberCopy.File]
    /// The files it would replace whose bytes differ from what would be written: what a caller asks about first.
    public let differing: [URL]

    /// Where the image is written.
    public var destination: URL { files[0].to }

    /// True when every file is already there with the same bytes, so there is nothing to do.
    public var isCurrent: Bool {
        files.allSatisfy { FileManager.default.contentsEqual(atPath: $0.from.path, andPath: $0.to.path) }
    }

    /// The copy of the image at `image` into `folder`. It throws where `image` is not an image that is there.
    public init(of image: URL, into folder: URL) throws {
        guard Cast.isImage(image), FileManager.default.fileExists(atPath: image.path) else {
            throw LivenError("\(image.lastPathComponent) is not a picture: a picture is an image file that is there")
        }
        self.init(file: image, into: folder)
    }

    /// The copy of the font file at `font` into `folder`. A built-in IBM Plex file carries IBM's license with it, as
    /// `IBM-Plex-LICENSE.txt` beside it, as the SIL Open Font License asks of every copy. It throws where `font` is
    /// not a font file that is there.
    public init(font: URL, into folder: URL) throws {
        guard Cast.isFont(font), FileManager.default.fileExists(atPath: font.path), !Cast.faces(of: font).isEmpty else {
            throw LivenError("\(font.lastPathComponent) is not a font: a font is a font file that is there and reads")
        }
        var license: URL?
        if FontCatalog.isBuiltIn(file: font), let own = FontCatalog.builtInLicense, FileManager.default.fileExists(atPath: own.path) { license = own }
        self.init(file: font, into: folder, license: license)
    }

    private init(file image: URL, into folder: URL, license: URL? = nil) {
        var files = [CastMemberCopy.File(from: image, to: folder.appendingPathComponent(image.lastPathComponent))]
        let note = Cast.noteFile(of: image)
        if FileManager.default.fileExists(atPath: note.path) {
            files.append(CastMemberCopy.File(from: note, to: folder.appendingPathComponent(note.lastPathComponent)))
        }
        if let license { files.append(CastMemberCopy.File(from: license, to: folder.appendingPathComponent(FontCatalog.builtInLicenseName))) }
        self.name = image.deletingPathExtension().lastPathComponent
        self.files = files
        self.differing = CastMemberCopy.differing(files)
    }

    /// Copies every file, replacing what is there, and makes the folders it needs.
    public func perform() throws { try CastMemberCopy.write(files) }
}

/// A picture member renamed: its image and its note file moved to the new name in the same folder, and every
/// `path` in the scene that names it rewritten to match, as one change, undone as one.
public struct PictureRename: Equatable {
    public struct Move: Equatable {
        public let from: URL
        public let to: URL
    }

    public let old: String
    public let new: String
    /// The image's move first, then its note file's where it has one.
    public let moves: [Move]
    /// The scene file's change; nil where no path in it names the picture.
    public let scene: FileChange?
    /// How many paths the scene's change rewrites.
    public let uses: Int

    public var name: String { "Rename Picture" }

    /// The rename of `member` to `typed`, its paths in `scene` carried where there is a scene. Refused for a name
    /// that cannot be one, the name it has, a name another image or note file in its folder already has, and a
    /// scene that names it but does not read.
    public init(_ member: CastMember, to typed: String, in scene: URL?) throws {
        guard member.kind == .picture else { throw LivenError("only a picture is renamed this way") }
        let new = try Cast.name(typed)
        guard new != member.name else { throw LivenError("`\(new)` is already its name") }
        let folder = member.file.deletingLastPathComponent()
        let image = folder.appendingPathComponent(new).appendingPathExtension(member.file.pathExtension)
        let fm = FileManager.default
        let taken = Library.files(in: folder, extensions: nil).contains {
            $0.deletingPathExtension().lastPathComponent == new && (Cast.isImage($0) || $0.pathExtension == "toml")
        }
        guard !taken, !fm.fileExists(atPath: image.path) else {
            throw LivenError("there is already a picture or a note named `\(new)` in \(folder.lastPathComponent)")
        }
        var moves = [Move(from: member.file, to: image)]
        let note = member.noteFile
        if fm.fileExists(atPath: note.path) { moves.append(Move(from: note, to: Cast.noteFile(of: image))) }

        let uses = scene.map { Cast.uses(of: member.file, in: $0) } ?? []
        var change: FileChange?
        if let scene, !uses.isEmpty {
            var file = try SceneFile(contentsOf: scene)
            let before = file.text
            for use in uses {
                let written = (use.written as NSString).deletingLastPathComponent
                let path = written.isEmpty ? image.lastPathComponent : written + "/" + image.lastPathComponent
                try file.set(path, at: use.address)
            }
            change = FileChange(file: scene, before: before, after: file.text)
        }
        self.old = member.name
        self.new = new
        self.moves = moves
        self.scene = change
        self.uses = uses.count
    }

    /// The renamed member.
    public var renamed: CastMember { CastMember(name: new, kind: .picture, file: moves[0].to) }

    /// Moves the files and rewrites the scene; where the scene cannot be written, the files go back and nothing is
    /// changed.
    public func perform() throws {
        try scene?.check()
        try moveFiles()
        do { try scene?.write() } catch {
            try? moveBack()
            throw error
        }
    }

    /// Puts the files and the scene back.
    public func undo() throws {
        try scene?.reversed.check()
        try moveBack()
        try scene?.reversed.write()
    }

    /// The files moved to the new name, and nothing else: for a caller that writes the scene through its own edit
    /// path, as an open document does.
    public func moveFiles() throws { try PictureRename.move(moves) }

    /// The files moved back to the old name, and nothing else.
    public func moveBack() throws { try PictureRename.move(moves.reversed().map { Move(from: $0.to, to: $0.from) }) }

    static func move(_ moves: [Move]) throws {
        for move in moves { try FileManager.default.moveItem(at: move.from, to: move.to) }
    }
}

/// A picture or a font member removed: its file and its note file to the Trash, and for a picture how many paths
/// in the scene still name it, which a caller says before it removes one in use.
public struct PictureRemoval: Equatable {
    public let member: CastMember
    /// The image, then its note file where it has one.
    public let files: [URL]
    /// How many paths in the scene name the picture.
    public let uses: Int

    public init(_ member: CastMember, in scene: URL?) {
        var files = [member.file]
        if member.kind != .castMember, FileManager.default.fileExists(atPath: member.noteFile.path) { files.append(member.noteFile) }
        self.member = member
        self.files = files
        self.uses = scene.map { Cast.uses(of: member.file, in: $0).count } ?? 0
    }

    /// Moves every file to the Trash.
    public func perform() throws {
        for file in files { try FileManager.default.trashItem(at: file, resultingItemURL: nil) }
    }
}

extension Library.Item {
    /// The cast member the item is, as a member.
    var member: CastMember { CastMember(name: name, kind: .castMember, file: file) }
}

public extension Library {
    /// Shared's pictures: the picture members of `pictures/`.
    var pictures: [CastMember] { Cast.pictures(in: folder(.pictures)) }

    /// Shared's fonts: the font members of `fonts/`.
    var fonts: [CastMember] { Cast.fonts(in: folder(.fonts)) }

    /// "Shared": the library's cast members, then its pictures, then its fonts.
    var members: [CastMember] { castMembers.map(\.member) + pictures + fonts }

    /// The library's picture named `name`, where it has one.
    func picture(named name: String) -> URL? {
        pictures.first { $0.name == name }?.file
    }

    /// Add to Shared, for a picture: the scene's picture at `image` copied into the library's `pictures/`, with its note.
    func add(picture image: URL) throws -> PictureCopy {
        try PictureCopy(of: image, into: folder(.pictures))
    }

    /// Update from Shared, for a picture: the library's picture of the same name as the scene's at `image`, with its
    /// note, copied over it. Nil where the library has none of that name, or the two are already the same.
    func update(picture image: URL) throws -> PictureCopy? {
        guard let original = picture(named: image.deletingPathExtension().lastPathComponent) else { return nil }
        let copy = try PictureCopy(of: original, into: image.deletingLastPathComponent())
        return copy.isCurrent ? nil : copy
    }

    /// The library's font file named `name`, where it has one.
    func font(named name: String) -> URL? {
        fonts.first { $0.name == name }?.file
    }

    /// Add to Shared, for a font: the scene's font file at `font` copied into the library's `fonts/`, with its note.
    func add(font: URL) throws -> PictureCopy {
        try PictureCopy(font: font, into: folder(.fonts))
    }

    /// Update from Shared, for a font: the library's font file of the same name as the scene's at `font`, with its
    /// note, copied over it. Nil where the library has none of that name, or the two are already the same.
    func update(font: URL) throws -> PictureCopy? {
        guard let original = self.font(named: font.deletingPathExtension().lastPathComponent) else { return nil }
        let copy = try PictureCopy(font: original, into: font.deletingLastPathComponent())
        return copy.isCurrent ? nil : copy
    }
}

// MARK: Taking a member of Shared

public extension Cast {
    /// The assistant takes the member of Shared named `typed` beside the scene at `scene`, as `liven take` and the API
    /// connection's `take_member` both do, and is answered with what was done and how to use it. Where This Scene
    /// already has a member of that name, that one is used and nothing is copied, which is the rule a drop follows.
    /// Otherwise a cast member is copied into `props/` with the pictures it names, a picture into `pictures/` with its note,
    /// a font into `fonts/` with its note.
    /// A name Shared has none of but Liven carries as a built-in cast member is answered with how to use it by name, with
    /// nothing copied. Refused, with nothing written, where neither has a member of that name, or where a file the
    /// copy carries would replace a different one beside the scene.
    static func take(_ typed: String, into scene: URL, library: Library?, styles: URL? = nil) throws -> String {
        let name = try Cast.name(typed)
        func shown(_ file: URL) -> String { FieldValue.path(to: file, fromSceneAt: scene) }
        func use(_ member: CastMember) -> String {
            switch member.kind {
            case .castMember: return "Use it with a `[[shape]]` entry whose `cast-member` is `\(member.name)`."
            case .picture: return "Use it with a `picture` shape whose `path` is `\(shown(member.file))`."
            case .font: return Cast.fontUse(member.file)
            }
        }
        let shared = library?.members.first { $0.name == name }
        if let own = members(of: scene).first(where: { $0.name == name }) {
            var answer = "The Internal Cast already has `\(name)`, a \(own.kind.word) at `\(shown(own.file))`, which is the one used; nothing was copied."
            if let shared, shared.kind == own.kind, !FileManager.default.contentsEqual(atPath: shared.file.path, andPath: own.file.path) {
                answer += " The External Cast's `\(name)` differs from it and was left in the library."
            } else if let shared, shared.kind != own.kind {
                answer += " The External Cast's `\(name)` is a \(shared.kind.word), and was left in the library."
            }
            return answer + " " + use(own)
        }
        if shared == nil, let file = styleCast(of: scene, styles: styles ?? library?.folder(.styles)).file(named: name) {
            return "`\(name)` is a built-in cast member, which Liven carries: there is nothing to take, and nothing was copied. " + use(CastMember(name: name, kind: .castMember, file: file))
        }
        guard let shared else {
            throw LivenError(library == nil ? "there is no library, so the External Cast has no `\(name)`" : "The External Cast has no member named `\(name)`")
        }
        let files: [CastMemberCopy.File], differing: [URL], left: [String], member: CastMember
        switch shared.kind {
        case .castMember:
            let copy = try CastMemberCopy(of: shared.file, into: Library.propsFolder(of: scene))
            (files, differing, left) = (copy.files, copy.differing, copy.left)
            member = CastMember(name: name, kind: .castMember, file: copy.destination)
        case .picture:
            let copy = try PictureCopy(of: shared.file, into: picturesFolder(of: scene))
            (files, differing, left) = (copy.files, copy.differing, [])
            member = CastMember(name: name, kind: .picture, file: copy.destination)
        case .font:
            let copy = try PictureCopy(font: shared.file, into: fontsFolder(of: scene))
            (files, differing, left) = (copy.files, copy.differing, [])
            member = CastMember(name: name, kind: .font, file: copy.destination)
        }
        guard differing.isEmpty else {
            let names = differing.map { "`\(shown($0))`" }.joined(separator: ", ")
            throw LivenError("`\(name)` was not taken: it would replace \(names) beside the scene, which \(differing.count == 1 ? "differs" : "differ") from the External Cast's; nothing was written")
        }
        try CastMemberCopy.write(files)
        var answer = "Took the \(shared.kind.word) `\(name)` from the External Cast: " + files.map { "`\(shown($0.to))`" }.joined(separator: ", ") + " beside the scene."
        if !left.isEmpty { answer += " Not carried: " + left.joined(separator: "; ") + "." }
        return answer + " " + use(member)
    }

    /// How the font file at `font` is used: the name a `text` shape's `font` takes for each face it holds.
    static func fontUse(_ font: URL) -> String {
        let names = faces(of: font).map { "`\($0.name)`" }
        switch names.count {
        case 0: return "It holds no face that reads."
        case 1: return "Use it with a `text` shape whose `font` is \(names[0])."
        default: return "Use one of its faces with a `text` shape whose `font` is its name: " + names.joined(separator: ", ") + "."
        }
    }
}
