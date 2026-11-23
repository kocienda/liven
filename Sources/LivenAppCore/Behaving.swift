// The Arrange pane's behaviors: the named behaviors a thing's `behave` puts on it, in the order they apply, each with
// its params as fields, and the edits that add one, take one away, move one up or down, change which behavior a use
// is and set a param. One use is written as an inline table, `behave = { use = "orbit", around = "sun" }`, and more
// as a list of them; a use written as a bare name, `behave = "wiggle"`, becomes a table the first time it is edited.
// The kinds a param's value is read as are the catalog's to say, as the engine reads them.

import Foundation
import LivenKit

public enum Behaving {
    /// One use of a behavior on a thing: its place among the thing's uses, the behavior's name, and the params the
    /// file writes for it.
    public struct Use {
        public let index: Int
        public let name: String
        public let params: [String: Any]
    }

    /// One param of a use as the pane shows it: its kind, its text, the default as its placeholder, and for a choice
    /// the options to pick from.
    public struct Field: Equatable {
        public let param: String
        public let kind: Behavior.Kind
        public let label: String
        public let text: String
        public let placeholder: String
        public let options: [String]
    }

    static func behave(_ thing: SceneFile.Address) -> SceneFile.Address { thing + "behave" }

    /// The thing's uses, in the order they apply: none, one written as a name or a table, or each of a list.
    public static func uses(of thing: SceneFile.Address, file: SceneFile) -> [Use] {
        func use(_ any: Any, _ i: Int) -> Use? {
            if let name = any as? String { return Use(index: i, name: name, params: [:]) }
            guard var table = any as? [String: Any], let name = table["use"] as? String else { return nil }
            table["use"] = nil
            return Use(index: i, name: name, params: table)
        }
        let value = file.value(at: behave(thing))
        if let list = value as? [Any] { return list.enumerated().compactMap { use($1, $0) } }
        return value.flatMap { use($0, 0) }.map { [$0] } ?? []
    }

    /// The use's params as fields, in their names' order: the text its value is written as, and the default as the
    /// placeholder, empty where every use must give one. None for a behavior the catalog does not have.
    public static func fields(of use: Use, catalog: BehaviorCatalog) -> [Field] {
        guard let behavior = try? catalog.behavior(named: use.name) else { return [] }
        return behavior.params.keys.sorted().map { name in
            let p = behavior.params[name]!
            return Field(param: name, kind: p.kind, label: name, text: use.params[name].map(text) ?? "",
                         placeholder: p.default.map(text) ?? "", options: behavior.choices[name]?.keys.sorted() ?? [])
        }
    }

    /// A param's value as its field shows it: a number to three places, a point as `x, y`, a name or a formula as
    /// written.
    public static func text(_ value: Any) -> String {
        if let a = value as? [Any], a.count == 2, let x = FieldValue.number(a[0]), let y = FieldValue.number(a[1]) {
            return FieldValue.number(x, places: 3) + ", " + FieldValue.number(y, places: 3)
        }
        if !(value is String), let x = FieldValue.number(value) { return FieldValue.number(x, places: 3) }
        return value as? String ?? "\(value)"
    }

    /// The things a `thing` param may name, sorted: every name the scene's things answer to.
    public static func things(in file: SceneFile) -> [String] {
        Renaming.names(in: file).sorted()
    }

    /// A use as an ordered table: `use` first, then its params by name.
    static func table(_ name: String, _ params: [String: Any]) -> [(String, Any)] {
        [("use", name)] + params.keys.sorted().map { ($0, params[$0]!) }
    }

    /// The use's address: `behave` for a thing with one, `behave[i]` in a list.
    static func address(_ index: Int, of thing: SceneFile.Address, in file: SceneFile) -> SceneFile.Address {
        file.value(at: behave(thing)) is [Any] ? SceneFile.Address(behave(thing).steps + [.index(index)]) : behave(thing)
    }

    static func checked(_ index: Int, of thing: SceneFile.Address, in file: SceneFile) throws -> Use {
        let all = uses(of: thing, file: file)
        guard all.indices.contains(index) else { throw Placing.Refusal(message: "`\(thing)` has no behavior \(index + 1)") }
        return all[index]
    }

    /// The params a new use of `behavior` on `thing` is written with: each one it requires, which has no default,
    /// with a value of its kind, so the scene still reads once it is added. A thing or a place names another thing
    /// of the scene, the first by name; a place with none stands at the frame's center; a number or a time is 0, a
    /// point `[0, 0]` and a choice its first option. A thing with no other thing to name is left out, and the
    /// scene's refusal says what it needs.
    public static func required(by behavior: Behavior, on thing: SceneFile.Address, in file: SceneFile) -> [String: Any] {
        let own = Renaming.name(of: thing, in: file)
        let other = things(in: file).first { $0 != own }
        var given: [String: Any] = [:]
        for (name, p) in behavior.params where p.default == nil {
            switch p.kind {
            case .number, .time: given[name] = 0
            case .point: given[name] = [0, 0]
            case .thing: given[name] = other
            case .place:
                let size = (file.values["size"] as? [Any])?.compactMap(FieldValue.number) ?? []
                given[name] = other ?? (size.count == 2 ? [size[0] / 2, size[1] / 2] : [0, 0])
            case .choice: given[name] = behavior.choices[name]?.keys.sorted().first
            }
        }
        return given
    }

    /// The edit that adds a use of `name`, named "Add Orbit": one inline table, or after the thing's others, with
    /// the params the behavior requires where `catalog` has it.
    public static func add(_ name: String, to thing: SceneFile.Address, catalog: BehaviorCatalog? = nil) -> Edit {
        Edit("Add \(Acting.title(name))", needs: [thing]) { file in
            let at = behave(thing)
            let behavior = (try? catalog?.behavior(named: name)) ?? nil
            let new = table(name, behavior.map { required(by: $0, on: thing, in: file) } ?? [:])
            switch file.value(at: at) {
            case nil:
                try file.set(new, at: at)
            case let lone as String:
                try file.set([table(lone, [:]), new] as [Any], at: at)
            case let list as [Any]:
                try file.insert(new, at: list.count, in: at)
            default:
                try file.wrap(at: at)
                try file.insert(new, at: 1, in: at)
            }
        }
    }

    /// The edit that takes use `index` away, named "Remove Behavior": a list left with one goes back to a lone table,
    /// and the last takes `behave` with it.
    public static func remove(_ index: Int, of thing: SceneFile.Address) -> Edit {
        Edit("Remove Behavior", needs: [thing]) { file in
            let all = uses(of: thing, file: file)
            _ = try checked(index, of: thing, in: file)
            let at = behave(thing)
            if all.count == 1 { return try file.remove(at: at) }
            let left = all.filter { $0.index != index }
            if left.count == 1 {
                try file.set(table(left[0].name, left[0].params), at: at)
            } else {
                try file.remove(at: SceneFile.Address(at.steps + [.index(index)]))
            }
        }
    }

    /// The edit that moves use `index` by `delta` places, named "Move Behavior": the list written in its new order.
    /// Refused where it would leave the list.
    public static func move(_ index: Int, by delta: Int, of thing: SceneFile.Address) -> Edit {
        Edit("Move Behavior", needs: [thing]) { file in
            var all = uses(of: thing, file: file)
            let to = index + delta
            guard all.indices.contains(index), all.indices.contains(to) else {
                throw Placing.Refusal(message: "There is no place \(to + 1) to move behavior \(index + 1) to")
            }
            all.insert(all.remove(at: index), at: to)
            try file.set(all.map { table($0.name, $0.params) } as [Any], at: behave(thing))
        }
    }

    /// The edit that makes use `index` a use of `name` instead, named "Change Behavior": the params the new
    /// behavior also has are kept, the rest go, and each one it requires that the use does not give is written as
    /// Add Behavior writes it, so the scene still reads.
    public static func setBehavior(_ index: Int, to name: String, of thing: SceneFile.Address, catalog: BehaviorCatalog) -> Edit {
        Edit("Change Behavior", needs: [thing]) { file in
            let use = try checked(index, of: thing, in: file)
            if use.name == name { return }
            let behavior = (try? catalog.behavior(named: name)) ?? nil
            let params = behavior?.params ?? [:]
            var kept = use.params.filter { params[$0.key] != nil }
            if let behavior {
                for (k, v) in required(by: behavior, on: thing, in: file) where kept[k] == nil { kept[k] = v }
            }
            try file.set(table(name, kept), at: address(index, of: thing, in: file))
        }
    }

    /// What typed text writes in a param of `kind`, or nil for empty text, which takes the param away: a formula,
    /// starting with `=`, as written, and otherwise the value the kind reads. Refused, saying why, for text the kind
    /// cannot read.
    public static func value(_ typed: String, kind: Behavior.Kind, param: String, options: [String] = []) throws -> Any? {
        let s = typed.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return nil }
        if s.hasPrefix("=") { return try FieldValue.typedExpression(s).get() }
        func number(_ t: Substring) -> Any? {
            guard let x = Double(t.trimmingCharacters(in: .whitespaces)), x.isFinite else { return nil }
            return x == x.rounded() && abs(x) < 1e15 ? Int(x) as Any : x as Any
        }
        func point() -> [Any]? {
            var t = Substring(s)
            if t.hasPrefix("["), t.hasSuffix("]") { t = t.dropFirst().dropLast() }
            let parts = t.split(whereSeparator: { $0 == "," || $0 == " " }).map(number)
            return parts.count == 2 && !parts.contains { $0 == nil } ? parts.map { $0! } : nil
        }
        func refuse(_ what: String) -> Placing.Refusal { Placing.Refusal(message: "`\(param)` is \(what)") }
        switch kind {
        case .number:
            guard let x = number(Substring(s)) else { throw refuse("a number") }
            return x
        case .point:
            guard let p = point() else { throw refuse("a point, two numbers: x, y") }
            return p
        case .time:
            return number(Substring(s)) ?? s
        case .thing:
            return s
        case .place:
            if let p = point() { return p }
            guard !s.contains(",") else { throw refuse("a point, two numbers: x, y, or a thing's name") }
            return s
        case .choice:
            guard options.contains(s) else { throw refuse("one of " + options.joined(separator: ", ")) }
            return s
        }
    }

    /// The edit typed text in `param` of use `index` makes, named "Set Radius", or why it cannot: the value the
    /// param's kind reads written in the use, and empty text taking the param away.
    public static func set(_ param: String, typed: String, in index: Int, of thing: SceneFile.Address, file: SceneFile,
                           catalog: BehaviorCatalog) -> Result<Edit, Placing.Refusal> {
        guard let use = try? checked(index, of: thing, in: file),
              let behavior = try? catalog.behavior(named: use.name), let p = behavior.params[param] else {
            return .failure(Placing.Refusal(message: "There is no `\(param)` to set"))
        }
        let value: Any?
        do {
            value = try self.value(typed, kind: p.kind, param: param, options: behavior.choices[param]?.keys.sorted() ?? [])
        } catch let refusal as Placing.Refusal {
            return .failure(refusal)
        } catch {
            return .failure(Placing.Refusal(message: "\(error)"))
        }
        return .success(Edit("Set \(Acting.title(param))", needs: [thing]) { file in
            let use = try checked(index, of: thing, in: file)
            let at = address(index, of: thing, in: file)
            if file.value(at: at) is String {
                guard let value else { return }
                return try file.set(table(use.name, [param: value]), at: at)
            }
            let key = SceneFile.Address(at.steps + [.key(param)])
            if let value {
                try file.set(value, at: key)
            } else if file.value(at: key) != nil {
                try file.remove(at: key)
            }
        })
    }

    /// The copy a use of `name` in `scene` needs, as a move's is: a library's behavior copied beside the scene, and
    /// nothing for a built-in or one beside it already.
    public static func copy(for name: String, scene: URL, catalog: BehaviorCatalog) -> MoveCopy? {
        guard let behavior = try? catalog.behavior(named: name) else { return nil }
        return MoveCopy.taking(behavior: behavior, into: scene)
    }
}
