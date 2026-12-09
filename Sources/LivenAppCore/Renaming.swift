// Renaming a shape, a group or a cast member's use: its name, and every place in the scene file that names it, as one edit.
//
// A thing's name is its `id` (a group's is the key of its `[group.<name>]` table), and the file refers to it by that
// name in three ways: a shape's or group's `in`, which names the group it is in; an `on = "<name>.<part>"`, which
// places a thing on a part of a shape; and, for a group, the table's own key and every dotted key under it. A rename
// that missed one would leave a scene the engine refuses, so all of them move together, through `SceneFile`, which
// changes only the characters it names. A shape with no `id` is given one; a cast member's use with none, which the engine
// names `<member>#<n>`, is given one too, and whatever named it by that name is carried with it.
//
// In a movie with shots a name is its shot's own: a thing's siblings are that shot's things, the shot's things name one
// another bare, and everything outside the shot knows the thing as `<shot>/<name>`. So a rename inside a shot carries
// the bare name through the shot's things and the scoped one everywhere else.

import Foundation
import LivenKit

public enum Renaming {
    /// The thing's name as the timeline shows it: its `id`, a group's key, or for a cast member's use with no `id` the name
    /// the engine gives it, `<member>#<n>`. Nil for a shape with no `id`, and for an address that is no thing.
    public static func name(of address: SceneFile.Address, in file: SceneFile) -> String? {
        if let (_, name) = ShapeList.groupName(address) { return file.value(at: address) == nil ? nil : name }
        guard let (list, i) = ShapeList.of(address) else { return nil }
        let shapes = list.shapes(in: file)
        guard shapes.indices.contains(i) else { return nil }
        if let id = shapes[i]["id"] as? String { return id }
        guard let castMember = shapes[i]["cast-member"] as? String else { return nil }
        let count = shapes[...i].filter { $0["cast-member"] as? String == castMember && $0["id"] == nil }.count
        return "\(castMember)#\(count)"
    }

    /// Every name the things of one list answer to, the scene's own or a shot's: the groups' keys, the shapes' `id`s
    /// and the names of cast member uses with none. A new name must be none of them.
    public static func names(in file: SceneFile, list: ShapeList = .root) -> Set<String> {
        var names = Set(list.groups(in: file))
        for entry in list.entries(in: file) {
            if let name = name(of: entry, in: file) { names.insert(name) }
        }
        return names
    }

    /// The name `typed` as it would be written, or why it cannot be one: empty, with a dot, in a shot with a slash,
    /// or already taken by another thing of its list.
    public static func check(_ typed: String, for address: SceneFile.Address, in file: SceneFile) throws -> String {
        let new = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !new.isEmpty else { throw Placing.Refusal(message: "A name cannot be empty.") }
        guard !new.contains(".") else { throw Placing.Refusal(message: "A name cannot have a dot, which `on` reads as the start of a part.") }
        let list = ShapeList.list(of: address) ?? .root
        if let shot = list.shot, new.contains("/") {
            throw Placing.Refusal(message: "A name in a shot cannot have a slash: the shot's things are known as `\(shot)/<name>`.")
        }
        let old = name(of: address, in: file)
        if new != old, names(in: file, list: list).contains(new) {
            throw Placing.Refusal(message: "`\(new)` is already the name of another thing in the \(list.shot == nil ? "movie" : "shot").")
        }
        return new
    }

    /// The edit that renames the thing at `address` (`shape[3]` or `group.cable`) to `typed`, with every `in` and
    /// `on` that names it: refused, saying why, for a name that cannot be one, and for an address that is no thing.
    public static func rename(_ address: SceneFile.Address, to typed: String, in file: SceneFile, behaviors: BehaviorCatalog = BehaviorCatalog(folders: [])) throws -> Edit {
        guard isThing(address, in: file) else { throw Placing.Refusal(message: "There is nothing there to rename.") }
        let new = try check(typed, for: address, in: file)
        return Edit("Rename", needs: [address]) { file in
            guard isThing(address, in: file) else { throw Placing.Refusal(message: "There is nothing there to rename.") }
            let new = try check(new, for: address, in: file)
            let old = name(of: address, in: file)
            if old == new { return }
            let list = ShapeList.list(of: address) ?? .root

            // The references first, by the old name, while the thing still answers to it.
            if let old { try carry(old, to: new, in: &file, behaviors: behaviors, list: list) }
            // A thing with `each` is known by its copies' names too, `<old>-3` and, nested, `<old>-1-3`: what names
            // a copy names it under the new name, with the same suffix.
            if let old, file.value(at: address + "each") != nil {
                try carry(in: &file, behaviors: behaviors, owners: list.shot == nil ? nil : list.things(in: file), block: list.shot == nil) { name in
                    guard name.hasPrefix(old + "-") else { return nil }
                    let suffix = name.dropFirst(old.count)
                    let parts = suffix.split(separator: "-", omittingEmptySubsequences: false).dropFirst()
                    guard !parts.isEmpty, parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }) else { return nil }
                    return new + suffix
                }
            }
            // A cast member's use with no `id` is counted among its cast member's: once it has one, each unnamed use after it
            // answers to the number before its own, and what named them by number moves down with them.
            let shapes = list.shapes(in: file)
            if let (_, i) = ShapeList.of(address), shapes[i]["id"] == nil, let castMember = shapes[i]["cast-member"] as? String {
                let later = shapes.indices.filter { $0 > i && shapes[$0]["cast-member"] as? String == castMember && shapes[$0]["id"] == nil }
                let first = shapes[...i].filter { $0["cast-member"] as? String == castMember && $0["id"] == nil }.count
                for (k, _) in later.enumerated() {
                    try carry("\(castMember)#\(first + k + 1)", to: "\(castMember)#\(first + k)", in: &file, behaviors: behaviors, list: list)
                }
            }
            if ShapeList.groupName(address) != nil {
                try file.renameEverywhere(at: address, to: new)
            } else {
                try file.set(new, at: SceneFile.Address(address.steps + [.key("id")]))
            }
        }
    }

    /// A rename as a command takes it: the edit and where the thing is once it is made (a group's address is its
    /// name, so it moves with it; a shape's does not), or why there is none.
    public static func command(_ address: SceneFile.Address, to typed: String, in file: SceneFile, behaviors: BehaviorCatalog = BehaviorCatalog(folders: [])) -> Result<(Edit, [SceneFile.Address]), Placing.Refusal> {
        do {
            let edit = try rename(address, to: typed, in: file, behaviors: behaviors)
            let new = try check(typed, for: address, in: file)
            if let (list, _) = ShapeList.groupName(address) { return .success((edit, [list.group(new)])) }
            return .success((edit, [address]))
        } catch let refusal as Placing.Refusal {
            return .failure(refusal)
        } catch {
            return .failure(Placing.Refusal(message: "\(error)"))
        }
    }

    /// True for a shape of the scene file or a group of its `[group]`, or a shot's shape or group.
    static func isThing(_ address: SceneFile.Address, in file: SceneFile) -> Bool {
        if ShapeList.groupName(address) != nil { return file.value(at: address) is [String: Any] }
        guard let (list, i) = ShapeList.of(address) else { return false }
        return i >= 0 && i < list.count(in: file)
    }

    /// Every `in = "<old>"`, `clip = "<old>"`, a move's `along = "<old>"`, and `on = "<old>"` or `"<old>.<part>"`
    /// of the shapes, the groups and the templates, and every key `<old>` of a `[state.<name>]` table, with the
    /// `<old>/<id>` keys that name a cast member's shapes by its use, written with the new name; and a reference to
    /// `"<old>/<name>"`, a part or shape of a use's cast member (`in = "kid-a/hand"`), and a `[[go]]`'s `use = "<old>"`.
    /// For a thing of a shot's `list` the name is carried bare through that shot's things and as `<shot>/<old>`
    /// through everything else, the `bingo` block among it.
    static func carry(_ old: String, to new: String, in file: inout SceneFile, behaviors: BehaviorCatalog = BehaviorCatalog(folders: []), shots: Bool = false,
                      list: ShapeList = .root) throws {
        func renaming(_ old: String, _ new: String) -> (String) -> String? {
            { $0 == old ? new : $0.hasPrefix(old + "/") ? new + $0.dropFirst(old.count) : nil }
        }
        if let shot = list.shot {
            let bare = renaming(old, new), scoped = renaming("\(shot)/\(old)", "\(shot)/\(new)")
            let inside = list.things(in: file)
            try carry(in: &file, behaviors: behaviors, owners: inside, block: false) { bare($0) ?? scoped($0) }
            try carry(in: &file, behaviors: behaviors, owners: owners(in: file).filter { !inside.contains($0) }, block: true, scoped)
            return
        }
        // A state names its things by key: a key renamed in place, or one written under its own header everywhere.
        let states = file.values["state"] as? [String: Any] ?? [:]
        for name in states.keys.sorted() {
            let keys = ((states[name] as? [String: Any]) ?? [:]).keys.sorted()
            for key in keys where key == old || key.hasPrefix(old + "/") {
                let at = SceneFile.Address([.key("state"), .key(name), .key(key)])
                let renamed = new + key.dropFirst(old.count)
                do { try file.rename(at: at, to: renamed) } catch { try file.renameEverywhere(at: at, to: renamed) }
            }
        }
        // A go to one of a use's poses names the use.
        if let gos = file.values["go"] as? [Any] {
            for (k, g) in gos.enumerated() where (g as? [String: Any])?["use"] as? String == old {
                try file.set(new, at: SceneFile.Address([.key("go"), .index(k), .key("use")]))
            }
        } else if (file.values["go"] as? [String: Any])?["use"] as? String == old {
            try file.set(new, at: SceneFile.Address([.key("go"), .key("use")]))
        }
        guard shots else { return try carry(in: &file, behaviors: behaviors, renaming(old, new)) }
        // A shot's name. Inside a shot a bare name is that shot's own thing before it is any shot, so a shot whose
        // group or shape has the name keeps what it says: only the `bingo` block, the templates and the things with
        // no thing of their own by the name are carried. A formula there that reads the renamed shot's length by
        // that name is left, and the scene then says where it is.
        let renamed = renaming(old, new)
        try carry(in: &file, behaviors: behaviors, shots: true, owners: [], block: true, renamed)
        try carry(in: &file, behaviors: behaviors, shots: true, owners: owners(in: file).filter { ShapeList.list(of: $0) == nil }, block: false, renamed)
        for list in ShapeList.all(in: file) {
            let own = list.shot == nil ? [] : names(in: file, list: list)
            try carry(in: &file, behaviors: behaviors, shots: true, owners: list.things(in: file), block: false) { name in
                let head = name.firstIndex(of: "/").map { String(name[..<$0]) } ?? name
                return own.contains(head) ? nil : renamed(name)
            }
        }
    }

    /// Everything that may name a thing: each list's shapes and groups, the scene's own and every shot's, and the
    /// templates.
    static func owners(in file: SceneFile) -> [SceneFile.Address] {
        let templates = (file.values["template"] as? [String: Any] ?? [:]).keys.sorted().map { SceneFile.Address([.key("template"), .key($0)]) }
        return ShapeList.all(in: file).flatMap { $0.things(in: file) } + templates
    }

    /// Every reference `renamed` gives a new name for, written with it: `in`, `clip`, an `of` entry, a move's
    /// `along`, `on` with or without its part, a spring's `to`, and a quoted name a `frame` or `physics.step` formula or
    /// the `bingo` block reads, and a `behave` use's param of a kind the catalog says names a thing, `thing` or `place`.
    /// With `shots` the name is a shot's, so the one `shot_length` reads is carried too.
    /// `owners` are the things whose keys are read, every one of the file by default, and `block` whether the `bingo`
    /// block is.
    static func carry(in file: inout SceneFile, behaviors: BehaviorCatalog = BehaviorCatalog(folders: []), shots: Bool = false,
                      owners given: [SceneFile.Address]? = nil, block: Bool = true, _ renamed: (String) -> String?) throws {
        // The scene's `bingo` block, whose definitions a `frame` formula may use, reads names the same way.
        if block, let text = file.values["bingo"] as? String, let new = Bingo.renamingQuoted(in: text, block: true, shots: shots, renamed) {
            try file.set(new, at: SceneFile.Address([.key("bingo")]))
        }
        for owner in given ?? owners(in: file) {
            guard let table = file.value(at: owner) as? [String: Any] else { continue }
            func renaming(_ v: Any?) -> String? { (v as? String).flatMap(renamed) }
            // A shell's or a relief's region whose `of` names one piece of art as a word is renamed as these are.
            for key in ["in", "clip", "trace", "cast", "onto", "floor", "of"] {
                if let new = renaming(table[key]) { try file.set(new, at: SceneFile.Address(owner.steps + [.key(key)])) }
            }
            // A boolean path built from the shape: each place in its `of` that names it.
            if let of = table["of"] as? [Any], of.contains(where: { renaming($0) != nil }) {
                try file.set(of.map { renaming($0) ?? $0 }, at: SceneFile.Address(owner.steps + [.key("of")]))
            }
            // A move that travels along the shape by its `id`: one move, or each of a list.
            if let move = table["move"] as? [String: Any], let new = renaming(move["along"]) {
                try file.set(new, at: SceneFile.Address(owner.steps + [.key("move"), .key("along")]))
            } else if let moves = table["move"] as? [Any] {
                for (i, m) in moves.enumerated() {
                    if let new = renaming((m as? [String: Any])?["along"]) {
                        try file.set(new, at: SceneFile.Address(owner.steps + [.key("move"), .index(i), .key("along")]))
                    }
                }
            }
            if let on = table["on"] as? String {
                if let new = renamed(on) {
                    try file.set(new, at: SceneFile.Address(owner.steps + [.key("on")]))
                } else if let dot = on.lastIndex(of: "."), let new = renamed(String(on[..<dot])) {
                    try file.set(new + on[dot...], at: SceneFile.Address(owner.steps + [.key("on")]))
                }
            }
            // A formula worked out in each frame reads things by their quoted names: `at('flash')`.
            if let frame = table["frame"] as? [String: Any] {
                for key in frame.keys.sorted() {
                    guard let text = frame[key] as? String, let new = Bingo.renamingQuoted(in: text, shots: shots, renamed) else { continue }
                    try file.set(new, at: SceneFile.Address(owner.steps + [.key("frame"), .key(key)]))
                }
            }
            // A behavior's use names things by its params: only those whose kind the catalog says is a thing or a
            // place, so a choice's option or a beat that shares the name is left as it is.
            let behave = SceneFile.Address(owner.steps + [.key("behave")])
            for use in Behaving.uses(of: owner, file: file) {
                guard let behavior = try? behaviors.behavior(named: use.name) else { continue }
                for (param, value) in use.params.sorted(by: { $0.key < $1.key }) {
                    guard let kind = behavior.params[param]?.kind, kind == .thing || kind == .place, let new = renaming(value) else { continue }
                    let at = table["behave"] is [Any] ? SceneFile.Address(behave.steps + [.index(use.index)]) : behave
                    try file.set(new, at: SceneFile.Address(at.steps + [.key(param)]))
                }
            }
            if let physics = table["physics"] as? [String: Any] {
                let at = SceneFile.Address(owner.steps + [.key("physics")])
                // A spring pulls toward a thing by its name: one spring, or each of a list.
                if let spring = physics["spring"] as? [String: Any], let new = renaming(spring["to"]) {
                    try file.set(new, at: SceneFile.Address(at.steps + [.key("spring"), .key("to")]))
                } else if let springs = physics["spring"] as? [Any] {
                    for (i, s) in springs.enumerated() {
                        if let new = renaming((s as? [String: Any])?["to"]) {
                            try file.set(new, at: SceneFile.Address(at.steps + [.key("spring"), .index(i), .key("to")]))
                        }
                    }
                }
                // A step formula reads things by their quoted names, as a `frame` formula does.
                if let step = physics["step"] as? [String: Any] {
                    for key in step.keys.sorted() {
                        guard let text = step[key] as? String, let new = Bingo.renamingQuoted(in: text, shots: shots, renamed) else { continue }
                        try file.set(new, at: SceneFile.Address(at.steps + [.key("step"), .key(key)]))
                    }
                }
            }
        }
    }
}
