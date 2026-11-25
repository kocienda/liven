// Renaming a shape, a group or a prop's use: its name, and every place in the scene file that names it, as one edit.
//
// A thing's name is its `id` (a group's is the key of its `[group.<name>]` table), and the file refers to it by that
// name in three ways: a shape's or group's `in`, which names the group it is in; an `on = "<name>.<part>"`, which
// places a thing on a part of a shape; and, for a group, the table's own key and every dotted key under it. A rename
// that missed one would leave a scene the engine refuses, so all of them move together, through `SceneFile`, which
// changes only the characters it names. A shape with no `id` is given one; a prop's use with none, which the engine
// names `<prop>#<n>`, is given one too, and whatever named it by that name is carried with it.

import Foundation
import LivenKit

public enum Renaming {
    /// The thing's name as the timeline shows it: its `id`, a group's key, or for a prop's use with no `id` the name
    /// the engine gives it, `<prop>#<n>`. Nil for a shape with no `id`, and for an address that is no thing.
    public static func name(of address: SceneFile.Address, in file: SceneFile) -> String? {
        let steps = address.steps
        if steps.count == 2, case .key("group") = steps[0], case .key(let name) = steps[1] {
            return file.value(at: address) == nil ? nil : name
        }
        guard steps.count == 2, case .key("shape") = steps[0], case .index(let i) = steps[1] else { return nil }
        let shapes = file.values["shape"] as? [[String: Any]] ?? []
        guard shapes.indices.contains(i) else { return nil }
        if let id = shapes[i]["id"] as? String { return id }
        guard let prop = shapes[i]["prop"] as? String else { return nil }
        let count = shapes[...i].filter { $0["prop"] as? String == prop && $0["id"] == nil }.count
        return "\(prop)#\(count)"
    }

    /// Every name the scene's things answer to: the groups' keys, the shapes' `id`s and the names of prop uses with
    /// none. A new name must be none of them.
    public static func names(in file: SceneFile) -> Set<String> {
        var names = Set((file.values["group"] as? [String: Any] ?? [:]).keys)
        let shapes = file.values["shape"] as? [[String: Any]] ?? []
        for i in shapes.indices {
            if let name = name(of: SceneFile.Address([.key("shape"), .index(i)]), in: file) { names.insert(name) }
        }
        return names
    }

    /// The name `typed` as it would be written, or why it cannot be one: empty, with a dot, or already taken.
    public static func check(_ typed: String, for address: SceneFile.Address, in file: SceneFile) throws -> String {
        let new = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !new.isEmpty else { throw Placing.Refusal(message: "A name cannot be empty.") }
        guard !new.contains(".") else { throw Placing.Refusal(message: "A name cannot have a dot, which `on` reads as the start of a part.") }
        let old = name(of: address, in: file)
        if new != old, names(in: file).contains(new) {
            throw Placing.Refusal(message: "`\(new)` is already the name of another thing in the scene.")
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

            // The references first, by the old name, while the thing still answers to it.
            if let old { try carry(old, to: new, in: &file, behaviors: behaviors) }
            // A thing with `each` is known by its copies' names too, `<old>-3` and, nested, `<old>-1-3`: what names
            // a copy names it under the new name, with the same suffix.
            if let old, file.value(at: address + "each") != nil {
                try carry(in: &file, behaviors: behaviors) { name in
                    guard name.hasPrefix(old + "-") else { return nil }
                    let suffix = name.dropFirst(old.count)
                    let parts = suffix.split(separator: "-", omittingEmptySubsequences: false).dropFirst()
                    guard !parts.isEmpty, parts.allSatisfy({ !$0.isEmpty && $0.allSatisfy { $0.isASCII && $0.isNumber } }) else { return nil }
                    return new + suffix
                }
            }
            // A prop's use with no `id` is counted among its prop's: once it has one, each unnamed use after it
            // answers to the number before its own, and what named them by number moves down with them.
            let shapes = file.values["shape"] as? [[String: Any]] ?? []
            if case .index(let i) = address.steps[1], shapes[i]["id"] == nil, let prop = shapes[i]["prop"] as? String {
                let later = shapes.indices.filter { $0 > i && shapes[$0]["prop"] as? String == prop && shapes[$0]["id"] == nil }
                let first = shapes[...i].filter { $0["prop"] as? String == prop && $0["id"] == nil }.count
                for (k, _) in later.enumerated() {
                    try carry("\(prop)#\(first + k + 1)", to: "\(prop)#\(first + k)", in: &file, behaviors: behaviors)
                }
            }
            if case .key("group") = address.steps[0] {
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
            if case .key("group") = address.steps[0] { return .success((edit, [SceneFile.Address([.key("group"), .key(new)])])) }
            return .success((edit, [address]))
        } catch let refusal as Placing.Refusal {
            return .failure(refusal)
        } catch {
            return .failure(Placing.Refusal(message: "\(error)"))
        }
    }

    /// True for a shape of the scene file or a group of its `[group]`.
    static func isThing(_ address: SceneFile.Address, in file: SceneFile) -> Bool {
        let steps = address.steps
        guard steps.count == 2 else { return false }
        switch (steps[0], steps[1]) {
        case (.key("group"), .key):
            return file.value(at: address) is [String: Any]
        case (.key("shape"), .index(let i)):
            return (file.values["shape"] as? [[String: Any]] ?? []).indices.contains(i)
        default:
            return false
        }
    }

    /// Every `in = "<old>"`, `clip = "<old>"`, a move's `along = "<old>"`, and `on = "<old>"` or `"<old>.<part>"`
    /// of the shapes, the groups and the templates, and every key `<old>` of a `[state.<name>]` table, with the
    /// `<old>/<id>` keys that name a prop's shapes by its use, written with the new name; and a reference to
    /// `"<old>/<name>"`, a part or shape of a use's prop (`in = "kid-a/hand"`), and a `[[go]]`'s `use = "<old>"`.
    static func carry(_ old: String, to new: String, in file: inout SceneFile, behaviors: BehaviorCatalog = BehaviorCatalog(folders: [])) throws {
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
        try carry(in: &file, behaviors: behaviors) { $0 == old ? new : $0.hasPrefix(old + "/") ? new + $0.dropFirst(old.count) : nil }
    }

    /// Every reference `renamed` gives a new name for, written with it: `in`, `clip`, an `of` entry, a move's
    /// `along`, `on` with or without its part, a spring's `to`, and a quoted name a `frame` or `physics.step` formula or
    /// the `bingo` block reads, and a `behave` use's param of a kind the catalog says names a thing, `thing` or `place`.
    static func carry(in file: inout SceneFile, behaviors: BehaviorCatalog = BehaviorCatalog(folders: []), _ renamed: (String) -> String?) throws {
        // The scene's `bingo` block, whose definitions a `frame` formula may use, reads names the same way.
        if let block = file.values["bingo"] as? String, let new = Bingo.renamingQuoted(in: block, block: true, renamed) {
            try file.set(new, at: SceneFile.Address([.key("bingo")]))
        }
        var owners: [SceneFile.Address] = []
        let shapes = file.values["shape"] as? [[String: Any]] ?? []
        owners += shapes.indices.map { SceneFile.Address([.key("shape"), .index($0)]) }
        for root in ["group", "template"] {
            let tables = file.values[root] as? [String: Any] ?? [:]
            owners += tables.keys.sorted().map { SceneFile.Address([.key(root), .key($0)]) }
        }
        for owner in owners {
            guard let table = file.value(at: owner) as? [String: Any] else { continue }
            func renaming(_ v: Any?) -> String? { (v as? String).flatMap(renamed) }
            for key in ["in", "clip", "trace"] {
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
                    guard let text = frame[key] as? String, let new = Bingo.renamingQuoted(in: text, renamed) else { continue }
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
                        guard let text = step[key] as? String, let new = Bingo.renamingQuoted(in: text, renamed) else { continue }
                        try file.set(new, at: SceneFile.Address(at.steps + [.key("step"), .key(key)]))
                    }
                }
            }
        }
    }
}
