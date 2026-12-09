import Foundation
import os

/// What one load of a movie worked out that the next load of it may take: its cast members' entry work, kept under
/// the load's context. Made and owned by the caller and handed to `loadDrawing`; a load takes it if its context is the
/// load's, reads through to it where its own work has not been made, and when the load succeeds the memory holds what
/// that load used and nothing else, so it never grows past one load's work.
public final class LoadMemory: @unchecked Sendable {
    /// One load's work: its context, its memos and the ids of the member texts it read.
    struct Held {
        let context: LoadContext
        let memos: CastMembers.ExpandMemos
        let textIDs: TextIDs
    }

    private let held = OSAllocatedUnfairLock<Held?>(initialState: nil)

    public init() {}

    /// What a load in `context` may take: the last load's work where its context is the same, else nothing.
    func take(_ context: LoadContext) -> Held? {
        held.withLockUnchecked { held in held?.context == context ? held : nil }
    }

    /// The work of a load that succeeded, which replaces whatever is held; the last load to finish wins.
    func keep(_ work: Held) {
        work.memos.leaveBehind()
        held.withLockUnchecked { $0 = work }
    }

    /// How many entries it holds; for tests and `liven timing`.
    public var count: Int { held.withLockUnchecked { $0?.memos.count ?? 0 } }

    /// How many entries the load it holds took from the load before it.
    public var carried: Int { held.withLockUnchecked { $0?.memos.carried ?? 0 } }

    /// The memos of the load it holds; for tests.
    var memos: CastMembers.ExpandMemos? { held.withLockUnchecked { $0?.memos } }
}

/// A load's work waiting to be handed to its memory once the whole load succeeds.
struct PendingMemory {
    let memory: LoadMemory
    let work: LoadMemory.Held
}
/// Every read of the movie's context that a cast member entry's kept work makes, written as one text: the style, the
/// frame, the shots' lengths, the shared Bingo and the behaviors a `behave` may name. Two loads whose contexts are equal
/// may share what `CastMembers.expand` keeps; any other read an entry's kept work makes of the movie beyond its own use
/// belongs here, or that entry is not kept. The member's own text is not here: each key that names a member carries its
/// text's id (`TextIDs`).
struct LoadContext: Equatable {
    let text: String

    init(env: Env) {
        var parts: [String] = []
        func part(_ label: String, _ value: String) {
            // Each part labeled and its length given, so no part's text can run into the next.
            parts.append("\(label) \(value.utf8.count)\n\(value)")
        }
        part("style", env.style.name)
        part("style.toml", env.style.toml)
        part("carriage", Move.written(carriage: env.standing))
        part("frame", "\(env.width.bitPattern) \(env.height.bitPattern)")
        let lengths = env.shots?.lengths ?? [:]
        part("shots", lengths.keys.sorted().map { "\($0)=\(lengths[$0]!.bitPattern)" }.joined(separator: "\n"))
        for block in env.shared.blocks { part("bingo.block \(block.source)", block.text) }
        for folder in env.shared.folders {
            for file in LoadContext.files(in: folder, extension: "bingo") { part("bingo.file \(file.path)", LoadContext.read(file)) }
        }
        for folder in env.behaviorCatalog.folders {
            for file in LoadContext.files(in: folder, extension: "toml") { part("behavior \(file.path)", LoadContext.read(file)) }
        }
        text = parts.joined(separator: "\n")
    }

    /// The files of one extension in a folder, sorted by name; none for a folder that is not there.
    private static func files(in folder: URL, extension ext: String) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == ext }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// A file's text, or a mark that it did not read, so a file that stops reading changes the context too.
    private static func read(_ file: URL) -> String {
        (try? String(contentsOf: file, encoding: .utf8)) ?? "\u{0}unread"
    }
}

/// A serial number for each cast member text a load reads, equal texts compared in full: every key that names a member
/// is built from `<name>@<id>`, so across loads a name keys the same work only while its file's text is the same.
struct TextIDs {
    private(set) var ids: [String: Int] = [:]
    private var next = 0

    init() {}

    /// The ids `kept` gave, so a text kept keeps its number and a new text takes one above every number it gave.
    init(continuing kept: TextIDs) {
        ids = kept.ids
        next = kept.next
    }

    /// These ids with only the texts in `read`, the numbering carried on where it was.
    func pruned(to read: Set<String>) -> TextIDs {
        var out = self
        out.ids = ids.filter { read.contains($0.key) }
        return out
    }

    /// The text's id, given the next number the first time the text is seen.
    mutating func id(_ text: String) -> Int {
        if let known = ids[text] { return known }
        next += 1
        ids[text] = next
        return next
    }
}
