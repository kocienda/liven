// An edit made while a state is chosen writes into the state. Every gesture and field writes a thing's own keys, and
// in a state they are given the scene as it stands there: the file with the state's values laid onto its things'
// own keys (`shown`), which the canvas measures and the inspector reads. The edit is then made on that file, and
// what it changed of a thing's keys that a state holds (`at`, `size`, `scale`, `tilt`, `skew`, `opacity`, `color`,
// `stroke`, `stroke_width`, a path's `d`) is written under `[state.<name>]` at the thing's `id` or its group's name,
// the thing's own keys left as written. One edit, one undo step, at another address.
//
// A shape placed by its `corner` is placed in the shown file by the `at` it stands at (`places`), which is the key a
// state gives it, so a move or a resize of it writes the state's `at`.
//
// A state is complete, so a key it does not give is the written value: an override set back to the written value is
// taken out, and a thing's table with its last key. A shape with no `id` is given one in the same edit, a name no
// thing in the scene answers to (`Renaming.names`). An edit that changes anything but those keys is refused: a
// state holds where a thing is and how it is painted, and the rest is changed at Rest.

import Foundation
import LivenKit

public enum StateEditing {
    /// The keys a state gives a thing that land on its own keys in the shown file. A shape's `scale` in a state is
    /// its true scale, which no key of its own holds, so it stays the state's.
    static let shapeKeys = ["at", "size", "tilt", "skew", "opacity", "color", "stroke", "stroke_width", "d"]
    static let groupKeys = ["at", "scale", "tilt", "skew", "opacity"]
    /// What a thing that does not write a key stands at, which an override equal to is no override.
    static let defaults: [String: Any] = ["tilt": 0, "opacity": 1, "skew": [0, 0], "scale": 1]

    /// Why an edit in a state is refused when it changes what a state does not hold.
    public static let refusal = "A state holds where a thing is and how it is painted: its text, its radius and everything else are changed at Rest."

    static func stateAddress(_ state: String) -> SceneFile.Address { SceneFile.Address([.key("state"), .key(state)]) }

    /// The things of the file a state may name: each shape, by its `id` (nil for one with none), and each group, by
    /// its name.
    static func things(in file: SceneFile) -> [(address: SceneFile.Address, name: String?, group: Bool)] {
        var out: [(SceneFile.Address, String?, Bool)] = []
        for name in file.keys(at: SceneFile.Address([.key("group")])) ?? [] {
            out.append((SceneFile.Address([.key("group"), .key(name)]), name, true))
        }
        let shapes = file.values["shape"] as? [[String: Any]] ?? []
        for i in shapes.indices {
            out.append((SceneFile.Address([.key("shape"), .index(i)]), shapes[i]["id"] as? String, false))
        }
        return out
    }

    /// The file as it stands in `state`: each thing the state names given the state's values on its own keys. A
    /// shape placed by its `corner` is placed by the `at` it stands at (`places`), or the state's. A value the file
    /// cannot take is left out.
    public static func shown(_ file: SceneFile, in state: String, places: [SceneFile.Address: [Double]] = [:]) -> SceneFile {
        var out = file
        let table = stateAddress(state)
        for (address, at) in places where out.value(at: address + "corner") != nil {
            try? out.remove(at: address + "corner")
            try? out.set(at.map(Placing.hundredths), at: address + "at")
        }
        for thing in things(in: file) {
            guard let name = thing.name, let keys = file.keys(at: table + name) else { continue }
            for key in keys where (thing.group ? groupKeys : shapeKeys).contains(key) {
                guard let value = file.value(at: table + name + key) else { continue }
                if key == "at", !thing.group, out.value(at: thing.address + "corner") != nil { try? out.remove(at: thing.address + "corner") }
                try? out.set(value, at: thing.address + key)
            }
        }
        return out
    }

    /// The `at` each shape of `file` placed by its `corner` stands at, as `scene` reads it: where its pivot stands,
    /// in the space it is written in, which a state's `at` places. `scene` is the file drawn.
    public static func places(of scene: Scene, in file: SceneFile) -> [SceneFile.Address: [Double]] {
        var out: [SceneFile.Address: [Double]] = [:]
        for thing in things(in: file) where !thing.group && file.value(at: thing.address + "corner") != nil {
            guard let o = scene.rest(at: thing.address) else { continue }
            out[thing.address] = [o.pivotInFrame.x, o.pivotInFrame.y]
        }
        return out
    }

    /// The addresses of the things `state` gives a value, for the marks on their handles and their rows.
    public static func overridden(in file: SceneFile, state: String) -> Set<SceneFile.Address> {
        let table = stateAddress(state)
        return Set(things(in: file).compactMap { t in
            guard let name = t.name, let keys = file.keys(at: table + name), !keys.isEmpty else { return nil }
            return t.address
        })
    }

    /// `edit`, made in `state`: made on the file as it stands there, and what it changed of the things' state keys
    /// written into the state instead. `places` are the file's shapes placed by `corner`, as `places(of:in:)` gives.
    public static func redirect(_ edit: Edit, into state: String, places: [SceneFile.Address: [Double]] = [:]) -> Edit {
        Edit(edit.name, needs: edit.needs) { file in
            let shown = shown(file, in: state, places: places)
            var after = shown
            try edit.make(&after)
            // What changed, key by key; nothing else may have.
            var writes: [(thing: (address: SceneFile.Address, name: String?, group: Bool), key: String, value: Any?)] = []
            var rest = shown
            for thing in things(in: shown) {
                for key in thing.group ? groupKeys : shapeKeys {
                    let at = thing.address + key
                    let was = shown.value(at: at), now = after.value(at: at)
                    guard !same(was, now) else { continue }
                    writes.append((thing, key, now))
                    if let now { try rest.set(now, at: at) } else { try rest.remove(at: at) }
                }
            }
            guard same(rest.values, after.values) else { throw Placing.Refusal(message: refusal) }

            let table = stateAddress(state)
            var named: [SceneFile.Address: String] = [:]
            for w in writes {
                let name: String
                if let known = w.thing.name ?? named[w.thing.address] {
                    name = known
                } else {
                    name = freeName(for: w.thing.address, in: file)
                    try file.set(name, at: w.thing.address + "id")
                    named[w.thing.address] = name
                }
                let at = table + name + w.key
                let written = Placing.current(w.thing.address + w.key, file)
                    ?? (w.key == "at" ? places[w.thing.address].map { $0.map(Placing.hundredths) } : nil) ?? defaults[w.key]
                // A key the edit took away stands at its default, which is an override where the thing writes another.
                if let value = w.value ?? defaults[w.key], !same(value, written) {
                    // A thing the state does not name yet gets an entry of its own, written inline.
                    if file.value(at: table + name) == nil { try file.set([w.key: value], at: table + name) } else { try file.set(value, at: at) }
                } else if file.value(at: at) != nil {
                    try file.remove(at: at)
                    if let left = file.keys(at: table + name), left.isEmpty { try file.remove(at: table + name) }
                }
            }
        }
    }

    /// Reset to Rest: every value `state` gives the things at `addresses` taken out, and their tables with them.
    public static func reset(_ addresses: [SceneFile.Address], in state: String) -> Edit {
        Edit("Reset to Rest", needs: [stateAddress(state)]) { file in
            let table = stateAddress(state)
            for thing in things(in: file) where addresses.contains(thing.address) {
                guard let name = thing.name, file.value(at: table + name) != nil else { continue }
                try file.remove(at: table + name)
            }
        }
    }

    /// A name for a shape that has none, which no thing in the scene answers to: its kind and a number.
    static func freeName(for address: SceneFile.Address, in file: SceneFile) -> String {
        let kind = (file.value(at: address + "kind") as? String) ?? (file.value(at: address + "cast-member") as? String) ?? "shape"
        let taken = Renaming.names(in: file)
        var n = 1
        while taken.contains("\(kind)-\(n)") { n += 1 }
        return "\(kind)-\(n)"
    }

    /// Whether two values the file holds are the same value: numbers by value, whatever their type, and lists and
    /// tables element by element.
    static func same(_ a: Any?, _ b: Any?) -> Bool {
        switch (a, b) {
        case (nil, nil): return true
        case (nil, _), (_, nil): return false
        default: break
        }
        if let x = Placing.number(a), let y = Placing.number(b) { return x == y }
        if let x = a as? String, let y = b as? String { return x == y }
        if let x = a as? Bool, let y = b as? Bool { return x == y }
        if let x = a as? [Any], let y = b as? [Any] { return x.count == y.count && zip(x, y).allSatisfy { same($0, $1) } }
        if let x = a as? [String: Any], let y = b as? [String: Any] {
            return Set(x.keys) == Set(y.keys) && x.keys.allSatisfy { same(x[$0], y[$0]) }
        }
        return false
    }
}

