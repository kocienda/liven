// The eye and the lock in the timeline's names column. Each writes a key in the scene: `hide = true`, which the
// engine draws nothing of, in the canvas, the app's exports and `liven`'s alike; `lock = true`, which the engine draws
// as if it were not there and the app reads as "this cannot be selected or dragged". A thing in a hidden or locked
// group is hidden or locked with it, and is shown or unlocked by its group's eye or lock, not its own. A click writes
// the key or takes it away, one undo step each.

import LivenKit

public enum Hiding {
    /// The two keys.
    public enum Key: String {
        case hide, lock

        /// The undo step a click names, by what it does.
        func name(on: Bool) -> String {
            switch self {
            case .hide: return on ? "Hide" : "Show"
            case .lock: return on ? "Lock" : "Unlock"
            }
        }
    }

    /// What a click on the row's eye (`.hide`) or lock (`.lock`) writes: the key taken away where the thing says it,
    /// `false` where its template says `true`, else `true`. Refused for a thing hidden or locked by a group it is in.
    public static func toggle(_ key: Key, of address: SceneFile.Address, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard file.value(at: address) != nil else { return .failure(Placing.Refusal(message: "`\(address)` is not in the scene file")) }
        let at = SceneFile.Address(address.steps + [.key(key.rawValue)])
        let own = file.value(at: at) as? Bool
        if own != true, let group = group(saying: key, above: address, in: file) {
            let what = key == .hide ? "hidden" : "locked"
            return .failure(Placing.Refusal(message: "`\(address)` is \(what) with `\(group)`: \(key == .hide ? "show" : "unlock") the group"))
        }
        let name = key.name(on: !says(key, address, in: file))
        let fromTemplate = template(of: address, in: file).map { file.value(at: SceneFile.Address($0.steps + [.key(key.rawValue)])) as? Bool == true } ?? false
        // The thing's own key taken away where that leaves what the click asks; else written: a template's `true` is
        // answered by the thing's own `false`.
        switch own {
        case true?:
            return .success(Edit(name, needs: [address]) { try $0.remove(at: at) })
        case false? where fromTemplate:
            return .success(Edit(name, needs: [address]) { try $0.remove(at: at) })
        case false?:
            return .success(Edit(name, needs: [address]) { try $0.set(true, at: at) })
        case nil:
            return .success(Edit(name, needs: [address]) { try $0.set(!fromTemplate, at: at) })
        }
    }

    /// Whether the thing says the key itself, by its own table or else its template's.
    public static func says(_ key: Key, _ address: SceneFile.Address, in file: SceneFile) -> Bool {
        given(key.rawValue, address, in: file) as? Bool ?? false
    }

    /// A key as the engine reads it: the thing's own, else its template's.
    static func given(_ key: String, _ address: SceneFile.Address, in file: SceneFile) -> Any? {
        if let own = file.value(at: SceneFile.Address(address.steps + [.key(key)])) { return own }
        return template(of: address, in: file).flatMap { file.value(at: SceneFile.Address($0.steps + [.key(key)])) }
    }

    /// Whether the thing is locked, by its own key, its template's, or a group's it is in at any depth.
    public static func locked(_ address: SceneFile.Address, in file: SceneFile) -> Bool {
        says(.lock, address, in: file) || group(saying: .lock, above: address, in: file) != nil
    }

    /// Why Delete or Arrange refuses the things at `addresses`: the first that is locked, by its own key, its
    /// template's or a group's. A thing selected before it was locked stays selected, and is not taken away or moved
    /// in the draw order, as a row's drag does not move it.
    public static func refusal(changing addresses: [SceneFile.Address], in file: SceneFile) -> Placing.Refusal? {
        guard let a = addresses.first(where: { locked($0, in: file) }) else { return nil }
        return Placing.Refusal(message: "`\(a)` is locked: unlock it in the Score to change it")
    }

    /// The nearest group the thing is in that says the key; a shape's `in` may be its template's.
    public static func group(saying key: Key, above address: SceneFile.Address, in file: SceneFile) -> SceneFile.Address? {
        var seen: Set<String> = []
        var at = address
        while let name = given("in", at, in: file) as? String, seen.insert(name).inserted {
            // A thing's `in` names a group of its own list: the scene's, or its shot's.
            let group = (ShapeList.list(of: at) ?? .root).group(name)
            if file.value(at: SceneFile.Address(group.steps + [.key(key.rawValue)])) as? Bool == true { return group }
            at = group
        }
        return nil
    }

    /// A shape's template, which its `like` names.
    static func template(of address: SceneFile.Address, in file: SceneFile) -> SceneFile.Address? {
        guard ShapeList.of(address) != nil, let like = file.value(at: SceneFile.Address(address.steps + [.key("like")])) as? String else { return nil }
        return SceneFile.Address([.key("template"), .key(like)])
    }

    /// The line an export says of what it leaves out (`SceneSchedule.hiddenCount`), or none when nothing is hidden;
    /// for a folder, the counts of its scenes, saying in how many.
    public static func exportNote(hidden counts: [Int]) -> String? {
        let total = counts.reduce(0, +), scenes = counts.filter { $0 > 0 }.count
        guard total > 0 else { return nil }
        let things = total == 1 ? "1 hidden thing is" : "\(total) hidden things are"
        guard counts.count > 1 else { return "\(things) left out." }
        return "\(things) left out, in \(scenes == 1 ? "1 scene" : "\(scenes) scenes")."
    }
}
