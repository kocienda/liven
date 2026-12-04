// The Audition's roster: the cast members of one movie put on audition, each a member's file and the part of the cast
// it is in, with Before, the member's bytes as it came on, pinned until Keep or Discard. Who is on audition is window
// state and written in no file of the movie's; the roster with its kept bytes is kept under the app's folder in
// Application Support (`AuditionStore`), one folder a movie, so a quit, a crash or a closed window leaves it, and the
// members are back on the roster when the movie's window next opens.
//
// A member is changed where what it draws now differs from Before. Keep makes Now the new Before. Discard is one
// `FileWrite` that writes back what the file held when the member came on, or removes it where there was no file:
// a member made new on audition, or a built-in's copy. A member of the External Cast is the library's file, edited in
// place, so its change reaches every movie that uses it. A member of the Built-In Cast is never written in the
// bundle: at its first change it is copied to `props/<name>.toml` beside the movie, where it wins by name, its Before
// the built-in's bytes, so Discard removes the copy and the built-in draws again.

import CryptoKit
import Foundation
import LivenKit

extension CastList.Entry.Part: Codable {}

public struct Audition: Equatable, Sendable {
    /// One member on audition.
    public struct Member: Equatable, Sendable, Codable {
        public let name: String
        public let part: CastList.Entry.Part
        /// The file the member is edited in: its own, the library's, or for a built-in the copy beside the movie,
        /// which need not be there yet.
        public let file: URL
        /// For a built-in, the file it is carried in, which is never written.
        public let builtIn: URL?
        /// Before: the text the left half draws, the member's as it came on or as last kept; nil for a member made new
        /// on audition, which drew nothing before.
        public var before: String?
        /// What `file` held as it came on or as last kept, which Discard writes back; nil where there was no file.
        public var restore: String?

        public init(name: String, part: CastList.Entry.Part, file: URL, builtIn: URL? = nil, before: String?, restore: String?) {
            self.name = name
            self.part = part
            self.file = file
            self.builtIn = builtIn
            self.before = before
            self.restore = restore
        }

        /// What `file` holds now; nil where it is not there.
        public var disk: String? { try? String(contentsOf: file, encoding: .utf8) }

        /// Now: the text the right half draws, the file's, or a built-in's own where no copy has been made.
        public var now: String? {
            if let disk { return disk }
            return builtIn.flatMap { Cast.builtInText(of: $0) ?? (try? String(contentsOf: $0, encoding: .utf8)) }
        }

        /// Whether Now differs from Before: what the ask before taking it off or closing the window reads.
        public var changed: Bool { now != before }

        /// The write Discard makes: `file` back to what it held, or removed where it held nothing.
        public var discarding: FileWrite { FileWrite(file: file, before: disk, after: restore) }

        /// The line a row carries for a member whose change reaches beyond the movie; nil for any other.
        public var reach: String? {
            part == .shared ? "In the \(Cast.externalPart): a change here changes every movie that uses it." : nil
        }
    }

    /// The movie the roster is for.
    public let scene: URL
    public private(set) var members: [Member]

    public init(scene: URL, members: [Member] = []) {
        self.scene = scene
        self.members = members
    }

    /// The member on the roster edited in `file`.
    public func member(at file: URL) -> Member? {
        let key = file.standardizedFileURL
        return members.first { $0.file.standardizedFileURL == key }
    }

    /// The changed members, in roster order.
    public var changed: [Member] { members.filter(\.changed) }

    /// The member `member` of the part `part` put on audition, its Before what it holds now; a built-in's file the copy
    /// beside the movie it is to be edited in. False where it is already on, which leaves its Before as it was.
    @discardableResult
    public mutating func pin(_ member: CastMember, part: CastList.Entry.Part) -> Bool {
        let entry: Member
        if part == .builtIn {
            let copy = editedFile(of: member, part: part)
            let text = Cast.builtInText(of: member.file) ?? (try? String(contentsOf: member.file, encoding: .utf8))
            entry = Member(name: member.name, part: part, file: copy, builtIn: member.file, before: text,
                           restore: try? String(contentsOf: copy, encoding: .utf8))
        } else {
            let text = try? String(contentsOf: member.file, encoding: .utf8)
            entry = Member(name: member.name, part: part, file: member.file, before: text, restore: text)
        }
        guard self.member(at: entry.file) == nil else { return false }
        members.append(entry)
        return true
    }

    /// A member made new on audition, edited in `file` beside the movie: Before draws nothing, and Discard removes it.
    @discardableResult
    public mutating func pinNew(name: String, file: URL) -> Bool {
        guard member(at: file) == nil else { return false }
        members.append(Member(name: name, part: .scene, file: file, before: nil, restore: nil))
        return true
    }

    /// The member edited in `file` taken off the roster. The caller asks Keep or Discard first of a changed one.
    public mutating func remove(_ file: URL) {
        let key = file.standardizedFileURL
        members.removeAll { $0.file.standardizedFileURL == key }
    }

    /// The member edited in `file` taken off unchanged: what its file held as it came on put back first, which for a
    /// built-in is the copy a prompt made beside the movie removed, so a member taken off with no change leaves no
    /// file behind and the built-in draws again. For any other unchanged member it writes nothing. Refused, with the
    /// member left on, where the file changed between reading and writing.
    public mutating func takeOff(_ file: URL) throws {
        if let member = member(at: file), !member.changed {
            let write = member.discarding
            if !write.isEmpty { try write.apply() }
        }
        remove(file)
    }

    /// Keep: the member's Now made its Before, and what its file holds now what Discard writes back.
    public mutating func keep(_ file: URL) {
        guard let index = index(of: file) else { return }
        members[index].before = members[index].now
        members[index].restore = members[index].disk
    }

    /// Discard: the member's file put back as Before was pinned, as one write, applied. Refused, with nothing
    /// written, where the file changed between reading and writing.
    @discardableResult
    public mutating func discard(_ file: URL) throws -> FileWrite? {
        guard let member = member(at: file) else { return nil }
        let write = member.discarding
        if !write.isEmpty { try write.apply() }
        return write
    }

    /// Each built-in on the roster whose copy beside the movie is not there yet copied, with its built-in's bytes,
    /// before a change reaches it; the writes made, one a copy.
    @discardableResult
    public func copyBuiltIns() throws -> [FileWrite] {
        var writes: [FileWrite] = []
        for member in members where member.builtIn != nil && member.disk == nil {
            guard let text = member.now else { continue }
            let write = FileWrite(file: member.file, before: nil, after: text)
            try write.apply()
            writes.append(write)
        }
        return writes
    }

    private func index(of file: URL) -> Int? {
        let key = file.standardizedFileURL
        return members.firstIndex { $0.file.standardizedFileURL == key }
    }
}

/// A member on audition as a request names it to the assistant: its name, the file it is edited in, the part of the
/// cast it is in and, for a built-in, the file it is carried in, whose text it draws until the copy beside the movie is
/// made. What the request needs and nothing of Before.
public struct Auditioned: Equatable, Sendable {
    public let name: String
    public let file: URL
    public let part: CastList.Entry.Part
    public let builtIn: URL?

    public init(name: String, file: URL, part: CastList.Entry.Part, builtIn: URL? = nil) {
        self.name = name
        self.file = file
        self.part = part
        self.builtIn = builtIn
    }

    /// The member's text as it stands: its file's, or a built-in's own where no copy has been made.
    public var text: String? {
        if let text = try? String(contentsOf: file, encoding: .utf8) { return text }
        return builtIn.flatMap { Cast.builtInText(of: $0) ?? (try? String(contentsOf: $0, encoding: .utf8)) }
    }

    /// How the assistant is told where the member is: its path and its part, and for the External Cast and the
    /// Built-In Cast what a change there does.
    public var line: String {
        switch part {
        case .scene: return "`\(name)`, in the \(part.title), its file `\(file.path)`"
        case .shared: return "`\(name)`, in the \(part.title), its file `\(file.path)` in the library: a change to it changes every movie that uses it"
        case .builtIn: return "`\(name)`, in the \(part.title), edited as its copy `\(file.path)` beside the movie, which stands in for the built-in"
        }
    }
}

extension Audition {
    /// The roster as a request names it.
    public var auditioned: [Auditioned] { members.map { Auditioned(name: $0.name, file: $0.file, part: $0.part, builtIn: $0.builtIn) } }

    /// One cast member a drop on the Audition brings on, with the part of the cast it is in.
    public struct Arrival: Equatable {
        public let member: CastMember
        public let part: CastList.Entry.Part

        public init(member: CastMember, part: CastList.Entry.Part) {
            self.member = member
            self.part = part
        }
    }

    /// What files dropped on the Audition are: `members`, each a cast member's file found in one of the cast's three
    /// parts (`scene`, the movie's own; `shared`, the library's; `builtIn`, those the movie draws by name), found by its
    /// file; `strays`, a cast member's file in none of them, which is not put on, since the Audition edits a member
    /// where the movie finds it; and `others`, every other file, which goes where a drop on the window sends it.
    public static func arrivals(_ files: [URL], scene: [CastMember], shared: [CastMember], builtIn: [CastMember],
                                isCastMember: (URL) -> Bool) -> (members: [Arrival], strays: [URL], others: [URL]) {
        let parts: [(CastList.Entry.Part, [CastMember])] = [(.scene, scene), (.shared, shared), (.builtIn, builtIn)]
        var members: [Arrival] = [], strays: [URL] = [], others: [URL] = []
        for file in files {
            let key = file.standardizedFileURL.resolvingSymlinksInPath().path
            let found = parts.lazy.compactMap { part, cast in
                cast.first { $0.kind == .castMember && $0.file.standardizedFileURL.resolvingSymlinksInPath().path == key }
                    .map { Arrival(member: $0, part: part) }
            }.first
            if let found {
                if !members.contains(found) { members.append(found) }
            } else if isCastMember(file) {
                strays.append(file)
            } else {
                others.append(file)
            }
        }
        return (members, strays, others)
    }

    /// `arrivals` with the cast of `scene` read now: its own, `library`'s, and the built-ins it draws by name, read with
    /// `styles` (the library's `styles/` where none is given).
    public static func arrivals(_ files: [URL], scene: URL, library: Library?, styles: URL?) -> (members: [Arrival], strays: [URL], others: [URL]) {
        arrivals(files, scene: Cast.members(of: scene), shared: library?.members ?? [],
                 builtIn: Cast.builtIns(besides: scene, styles: styles ?? library?.folder(.styles)),
                 isCastMember: CastMemberFile.isCastMember)
    }

    /// The file a member is edited in once on audition: a built-in's copy beside the movie, any other member's own.
    public func editedFile(of member: CastMember, part: CastList.Entry.Part) -> URL {
        part == .builtIn ? Library.propsFolder(of: scene).appendingPathComponent("\(member.name).toml") : member.file
    }
}

/// Where each movie's roster and its kept bytes are kept: under the app's folder in Application Support, one folder a
/// movie named by a hash of its path, holding the roster as JSON and a file naming the movie for a person looking in.
public struct AuditionStore {
    public let root: URL

    public init(root: URL? = nil) {
        self.root = root ?? AuditionStore.standardRoot()
    }

    /// `~/Library/Application Support/<product>/Auditions`.
    public static func standardRoot(product: String = Product.name) -> URL {
        Product.support(product: product).appendingPathComponent("Auditions", isDirectory: true)
    }

    static let rosterName = "roster.json"
    static let sceneName = "scene.txt"

    public func folder(for scene: URL) -> URL {
        let digest = SHA256.hash(data: Data(scene.standardizedFileURL.path.utf8))
        return root.appendingPathComponent(digest.prefix(16).map { String(format: "%02x", $0) }.joined(), isDirectory: true)
    }

    /// The roster kept for `scene`, empty where none is.
    public func load(_ scene: URL) -> Audition {
        let file = folder(for: scene).appendingPathComponent(Self.rosterName)
        guard let data = try? Data(contentsOf: file),
              let members = try? JSONDecoder().decode([Audition.Member].self, from: data) else { return Audition(scene: scene) }
        return Audition(scene: scene, members: members)
    }

    /// `audition` kept; its folder removed where the roster is empty.
    public func save(_ audition: Audition) throws {
        let folder = folder(for: audition.scene)
        guard !audition.members.isEmpty else {
            try? FileManager.default.removeItem(at: folder)
            return
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(audition.members).write(to: folder.appendingPathComponent(Self.rosterName), options: .atomic)
        try audition.scene.standardizedFileURL.path.write(to: folder.appendingPathComponent(Self.sceneName), atomically: true, encoding: .utf8)
    }
}
