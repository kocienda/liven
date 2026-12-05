// Rename… on a cast member's param: the cast member and every use that sets the param, rewritten as one change across files.
//
// A use hands a param in by its `with` key, so a rename that changed only the cast member would leave each scene setting a
// name the cast member no longer declares, which the engine refuses. The rename reaches the files that hold uses of this
// cast member file: the scenes of the folder whose `props/` holds it (`CastMemberDocument.scenes(using:)`). A scene
// elsewhere has its own copy of the cast member, copied there by a drop, and is not changed; the sheet says so.
//
// Every file's new text is made and checked to read before any is written, and one that would not (a `with` written
// as a dotted key, a `.json` scene that sets the param) stops the whole rename with nothing changed. Each file is
// then written by the guarded save an undo step uses, over the text it was read with; and the whole is undone by
// writing each file's text back the same way, which is void where any of them has changed since.

import Foundation
import LivenKit

/// One file's text before and after a change that spans several files.
public struct FileChange: Equatable {
    public let file: URL
    public let before: String
    public let after: String

    public init(file: URL, before: String, after: String) {
        self.file = file
        self.before = before
        self.after = after
    }

    public var reversed: FileChange { FileChange(file: file, before: after, after: before) }

    /// Refused unless the file on disk still holds `before`.
    public func check() throws {
        let now = try? String(contentsOf: file, encoding: .utf8)
        guard now == before else { throw LivenError("\(file.lastPathComponent) changed since it was read; nothing was changed") }
    }

    /// `after` written over `before` by the guarded save: refused, with nothing written, where the file holds
    /// anything else.
    public func write() throws {
        var held = try SceneFile(contentsOf: file)
        guard held.text == before else { throw LivenError("\(file.lastPathComponent) changed since it was read; nothing was changed") }
        try held.setText(after)
        try held.save()
    }

    /// Every change written, once every file is checked to hold its `before`: one that does not stops them all
    /// before any is written. This is how an undo puts every file back.
    public static func apply(_ changes: [FileChange]) throws {
        for change in changes { try change.check() }
        for change in changes { try change.write() }
    }
}

public struct ParamRename: Equatable {
    public let old: String
    public let new: String
    public let castMember: URL
    /// The cast member's change first, then each scene's, in the order they are found.
    public let changes: [FileChange]
    /// How many of `changes` are scenes.
    public let scenes: Int

    public var name: String { "Rename Param" }

    /// The sheet's words, asked before anything is written.
    public var question: (message: String, detail: String) {
        func count(_ n: Int, _ one: String) -> String? { n == 0 ? nil : n == 1 ? "1 \(one)" : "\(n) \(one)s" }
        let uses = count(scenes, "movie") ?? ""
        let message = "Rename `\(old)` to `\(new)` in \(castMember.lastPathComponent)" + (uses.isEmpty ? "?" : " and \(uses) that set it?")
        let listed = changes.dropFirst().map { "  " + $0.file.lastPathComponent }
        var detail = listed.isEmpty ? "No movie of this cast member's folder sets `\(old)`." : (["Each sprite's `with` is renamed in:"] + listed).joined(separator: "\n")
        detail += "\n\nMovies in other folders hold their own copy of the cast member and are not changed."
        return (message, detail)
    }
}

public extension CastMemberDocument {
    /// The rename of `old` to the name `typed` across the cast member at `cast-member` and the files that set it, made in memory.
    /// Refused for a name that is none, one the cast member already declares, a param it does not have, or a file that
    /// would not read after it.
    static func rename(_ old: String, to typed: String, in castMember: URL) throws -> ParamRename {
        guard let new = paramName(typed) else { throw Placing.Refusal(message: "A param's name is a letter or `_`, then letters, digits and `_`.") }
        var file = try SceneFile(contentsOf: castMember)
        let declared = names(in: file)
        guard declared.contains(old) else { throw Placing.Refusal(message: "The cast member has no param `\(old)`.") }
        if new == old { throw Placing.Refusal(message: "The param is called `\(old)` already.") }
        if declared.contains(new) { throw Placing.Refusal(message: "The cast member already has a param `\(new)`.") }
        let before = file.text
        let now = declared.filter { $0 != old } + [new]

        // The cast member: its `[params]` key, then every string of its templates, shapes and poses that uses `$old`,
        // and its `bingo` block, which reads the use's params as they do, then each pose's `params.old`.
        try file.rename(at: SceneFile.Address([.key("params"), .key(old)]), to: new)
        for root in ["template", "shape", "pose", "bingo"] {
            for (address, s) in strings(in: file.value(at: SceneFile.Address([.key(root)])), at: [.key(root)]) {
                let named = params(in: s, declared: declared)
                guard named.contains(old) else { continue }
                let written = renamed(s, old, new, declared: declared)
                guard params(in: written, declared: now) == named.map({ $0 == old ? new : $0 }) else {
                    throw Placing.Refusal(message: "`\(address)` would read `$\(new)` as another param: \(written)")
                }
                try file.set(written, at: address)
            }
        }
        for pose in file.keys(at: "pose") ?? [] {
            let place = SceneFile.Address([.key("pose"), .key(pose), .key("params"), .key(old)])
            guard file.value(at: place) != nil else { continue }
            try file.rename(at: place, to: new)
        }
        try reads(file.text, castMember)
        var changes = [FileChange(file: castMember, before: before, after: file.text)]

        // The uses: the scenes of the cast member's folder.
        let name = castMember.deletingPathExtension().lastPathComponent
        var scenes = 0
        for url in CastMemberDocument.scenes(using: castMember) {
            guard let change = try renamedUses(of: name, old, new, in: url) else { continue }
            changes.append(change)
            scenes += 1
        }
        return ParamRename(old: old, new: new, castMember: castMember, changes: changes, scenes: scenes)
    }

    /// A scene's change for the rename: `with.old` renamed in each use of the cast member `name`, and `params.old` in
    /// each go whose `use` names one of them; nil where nothing sets it.
    internal static func renamedUses(of name: String, _ old: String, _ new: String, in url: URL) throws -> FileChange? {
        if url.pathExtension.lowercased() == "json" {
            let values = Upgrading.values((try? JSONSerialization.jsonObject(with: Data(contentsOf: url))) as? [String: Any] ?? [:])
            let shapes = ShapeList.all(in: values).flatMap(\.shapes)
            if shapes.contains(where: { $0["cast-member"] as? String == name && ($0["with"] as? [String: Any])?[old] != nil }) {
                throw Placing.Refusal(message: "\(url.lastPathComponent) sets `\(old)`, and a `.json` movie cannot be edited here. Rename it there by hand first.")
            }
            return nil
        }
        var file = try SceneFile(contentsOf: url)
        let before = file.text
        var places: [SceneFile.Address] = []
        // The uses are found in today's names; the file is edited as it is written, so a scene in old names keeps
        // them. A rename in place moves no address but the renamed key's own.
        let values = Upgrading.values(of: file)
        var useNames: Set<String> = []
        for (list, shapes) in ShapeList.all(in: values) {
            for (i, shape) in shapes.enumerated() {
                if (shape["cast-member"] as? String ?? Params.castMember(of: list.entry(i), in: file)) == name,
                   let use = Params.useName(of: list.entry(i), in: file) { useNames.insert(use) }
                guard shape["cast-member"] as? String == name, (shape["with"] as? [String: Any])?[old] != nil else { continue }
                places.append(SceneFile.Address(list.entry(i).steps + [.key("with"), .key(old)]))
            }
        }
        // A go eases the param by name under its `params`.
        let goes: [Any] = (values["go"] as? [Any]) ?? (values["go"].map { [$0] } ?? [])
        for (k, go) in goes.enumerated() {
            guard let go = go as? [String: Any], let use = go["use"] as? String, useNames.contains(use),
                  (go["params"] as? [String: Any])?[old] != nil else { continue }
            places.append(SceneFile.Address([.key("go"), .index(k), .key("params"), .key(old)]))
        }
        for place in places {
            do { try file.rename(at: place, to: new) }
            catch { throw Placing.Refusal(message: "\(url.lastPathComponent): \(error)") }
        }
        guard file.text != before else { return nil }
        try reads(file.text, url)
        return FileChange(file: url, before: before, after: file.text)
    }

    /// Refused where `text` would not read as a file.
    private static func reads(_ text: String, _ url: URL) throws {
        do { _ = try SceneFile(text: text) }
        catch { throw Placing.Refusal(message: "\(url.lastPathComponent) would not read after the rename (\(error)); nothing was changed.") }
    }

    /// Every string under `value`, each with its address under `steps`.
    internal static func strings(in value: Any?, at steps: [SceneFile.Address.Step]) -> [(SceneFile.Address, String)] {
        if let s = value as? String { return [(SceneFile.Address(steps), s)] }
        if let a = value as? [Any] { return a.enumerated().flatMap { strings(in: $0.element, at: steps + [.index($0.offset)]) } }
        if let d = value as? [String: Any] { return d.keys.sorted().flatMap { strings(in: d[$0], at: steps + [.key($0)]) } }
        return []
    }

    /// `s` with each `$old` the engine would read as the param `old` written `$new`: after a `$`, the longest
    /// declared name the run of name characters starts with, as `params(in:declared:)` reads it.
    internal static func renamed(_ s: String, _ old: String, _ new: String, declared: [String]) -> String {
        func starts(_ c: Character) -> Bool { c == "_" || (c.isASCII && c.isLetter) }
        func runs(_ c: Character) -> Bool { starts(c) || (c.isASCII && c.isNumber) }
        var out = ""
        var i = s.startIndex
        while i < s.endIndex {
            let next = s.index(after: i)
            guard s[i] == "$", next < s.endIndex, starts(s[next]) else {
                out.append(s[i])
                i = next
                continue
            }
            var end = next
            while end < s.endIndex, runs(s[end]) { end = s.index(after: end) }
            let run = String(s[next..<end])
            if let name = declared.filter({ run.hasPrefix($0) }).max(by: { $0.count < $1.count }) {
                out += "$" + (name == old ? new : name)
                i = s.index(next, offsetBy: name.count)
            } else {
                out += "$" + run
                i = end
            }
        }
        return out
    }
}
