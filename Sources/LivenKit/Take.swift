import Foundation

/// A scene's `[[shape]] take = "<name>"`: a group or a named shape of a file the scene refers to, put on the Stage
/// as a group at the entry's place, holding what that file writes there. What is taken is the referred file's, so
/// it has no address in the scene; the take itself is the entry's, and edited there.
extension CastMembers {
    /// What a take entry may hold: the name it takes, a name for its group, and a group's keys.
    static let takeKeys = ["take", "id"] + Scene.groupKeys
    /// What a taken thing may not say: it is taken as it is written, so nothing worked out, copied or simulated.
    static let untakeable = ["each", "on", "tuck", "frame", "behave", "physics"]

    /// Each entry with `take` replaced by the things it takes, in place, the take's group recorded in `out`.
    /// `indices` is beside the result: a taken thing's place among its file's `[[shape]]` entries, nil for the
    /// scene's own.
    static func unfoldTakes(_ shapes: [Table], copies: [SceneLayout.Copy?], into out: inout Expanded, env: Env) throws
        -> (shapes: [Table], copies: [SceneLayout.Copy?], indices: [Int?]) {
        var result: [Table] = [], resultCopies: [SceneLayout.Copy?] = [], indices: [Int?] = []
        var counts: [String: Int] = [:]
        for (u, entry) in shapes.enumerated() {
            guard entry.has("take") else {
                result.append(entry)
                resultCopies.append(copies[u])
                indices.append(nil)
                continue
            }
            for k in entry.values.keys.sorted() where !takeKeys.contains(k) {
                throw LivenError("`\(entry.path)`: a take holds `take`, `id` and a group's keys; `\(k)` is not one of them")
            }
            guard let name = try entry.string("take"), !name.isEmpty else {
                throw LivenError("\(entry.here("take")) is the name of a group or a shape's `id` in a file the movie refers to")
            }
            if BingoValues.isExpression(name) {
                throw LivenError("\(entry.here("take")) is `\(name)`: `take` names a thing and is written as it stands, never worked out by a formula")
            }
            guard let referral = env.referral else {
                throw LivenError("\(entry.here("take")) needs `refer`: it takes from a referred file")
            }
            // The first referred file that has it: a group of that name, else a shape whose `id` it is.
            var found: (url: URL, values: [String: Any], shape: Int?)?
            for url in referral.files {
                guard let values = referral.resolved[url] else { continue }
                if (values["group"] as? [String: Any])?[name] is [String: Any] { found = (url, values, nil); break }
                if let i = (values["shape"] as? [Any] ?? []).firstIndex(where: { ($0 as? [String: Any])?["id"] as? String == name }) {
                    found = (url, values, i); break
                }
            }
            guard let found else {
                var groups: [String] = [], ids: [String] = []
                for url in referral.files {
                    let values = referral.resolved[url] ?? [:]
                    groups += ((values["group"] as? [String: Any]) ?? [:]).keys
                    ids += (values["shape"] as? [Any] ?? []).compactMap { ($0 as? [String: Any])?["id"] as? String }
                }
                let offers = [groups.isEmpty ? nil : "groups " + Set(groups).sorted().map { "`\($0)`" }.joined(separator: ", "),
                              ids.isEmpty ? nil : "shapes " + Set(ids).sorted().map { "`\($0)`" }.joined(separator: ", ")].compactMap { $0 }
                throw LivenError("\(entry.here("take")) names `\(name)`, which no referred file has (\(offers.isEmpty ? "they have no group and no shape with an `id`" : "they have: " + offers.joined(separator: "; ")))")
            }

            let group: String
            if let id = try entry.string("id") {
                group = id
            } else {
                counts[name, default: 0] += 1
                group = "\(name)#\(counts[name]!)"
            }
            if group.contains(".") { throw LivenError("\(entry.here("id")) cannot have a dot, which `on` reads as the start of a part") }
            if out.groups[group] != nil { throw LivenError("\(entry.here(entry.has("id") ? "id" : "take")): `\(group)` is already a group's name or another shape's `id`") }
            out.groups[group] = Table(entry.values.filter { Scene.groupKeys.contains($0.key) }, path: entry.path, written: entry.written)
            out.takes[group] = name
            if let copy = copies[u] { out.groupCopies[group] = copy }

            let file = found.url.lastPathComponent
            let folder = found.url.deletingLastPathComponent()
            let written = found.values["group"] as? [String: Any] ?? [:]
            let entries = (found.values["shape"] as? [Any] ?? []).map { $0 as? [String: Any] ?? [:] }
            let templates = (found.values["template"] as? [String: Any]).map { Table($0, path: "\(file): template") }
            func place(_ what: String) -> String { "\(entry.path) take \(name): \(file) \(what)" }

            // What is taken: the group and every group and shape whose `in` reaches it, or the one shape.
            func reaches(_ d: [String: Any]) -> Bool {
                var up = d["in"] as? String, seen: Set<String> = []
                while let g = up, seen.insert(g).inserted {
                    if g == name { return true }
                    up = (written[g] as? [String: Any])?["in"] as? String
                }
                return false
            }
            var nested: [String] = []
            var taken: [(index: Int, values: [String: Any])] = []
            if let i = found.shape {
                var d = entries[i]
                d["at"] = [0.0, 0.0]
                d["corner"] = nil
                d["in"] = name
                taken = [(i, d)]
            } else {
                nested = written.keys.filter { $0 != name && reaches(written[$0] as? [String: Any] ?? [:]) }.sorted()
                taken = entries.enumerated().filter { reaches($0.element) }.map { ($0.offset, $0.element) }
            }
            // A shape's template is its file's, merged in before it is carried, so the scene's of that name do not
            // change it.
            taken = try taken.map { t in
                guard let like = t.values["like"] as? String else { return t }
                let base = try Templates.resolve(like, in: templates) {
                    LivenError("`\(place("shape[\(t.index)]")).like` names the template `\(like)`, which its `[template]` does not have")
                }
                var d = deepMerge(base, t.values)
                d["like"] = nil
                return (t.index, d)
            }
            let ids = Set(taken.compactMap { $0.values["id"] as? String })
            let names = ids.union(nested)
            // The names the taken things may name: their own, and the group taken.
            let own = names.union([name])
            func renamed(_ up: String) -> String { up == name ? group : CastMembers.scoped(up, in: group) }

            func check(_ d: [String: Any], at here: String) throws {
                for k in untakeable where d[k] != nil {
                    throw LivenError("`\(here).\(k)`: a taken thing is taken as it is written, so it cannot have `\(k)`")
                }
                func plain(_ v: Any, _ at: String) throws {
                    if let s = v as? String, BingoValues.isExpression(s) {
                        throw LivenError("`\(at)` is `\(s)`: a taken thing is taken as it is written, never worked out by a formula")
                    }
                    if let t = v as? [String: Any] { for (k, w) in t { try plain(w, "\(at).\(k)") } }
                    if let a = v as? [Any] { for (i, w) in a.enumerated() { try plain(w, "\(at)[\(i)]") } }
                }
                for (k, v) in d { try plain(v, "\(here).\(k)") }
                var named: [(String, String)] = [d["clip"], d["trace"]].enumerated().compactMap { i, v in (v as? String).map { (i == 0 ? "clip" : "trace", $0) } }
                named += ["cast", "onto", "floor"].compactMap { k in (d[k] as? String).map { (k, $0) } }
                if let of = d["of"] as? [Any] { named += of.enumerated().compactMap { i, v in (v as? String).map { ("of[\(i)]", $0) } } }
                let moves = d["move"] as? [Any] ?? (d["move"].map { [$0] } ?? [])
                named += moves.enumerated().compactMap { i, m in ((m as? [String: Any])?["along"] as? String).map { (d["move"] is [Any] ? "move[\(i)].along" : "move.along", $0) } }
                for (key, thing) in named where !own.contains(thing) {
                    throw LivenError("`\(here).\(key)` names `\(thing)`, which is not among what `\(name)` takes: a taken thing names only what is taken with it")
                }
            }

            for g in nested {
                let here = place("group.\(g)")
                var d = written[g] as? [String: Any] ?? [:]
                try check(d, at: here)
                if let up = d["in"] as? String { d["in"] = renamed(up) }
                CastMembers.scoping(&d, ids: names, group: group)
                let full = CastMembers.scoped(g, in: group)
                if out.groups[full] != nil { throw LivenError("`\(here)`: `\(full)` is already a group's name or another shape's `id`") }
                out.groups[full] = Table(d, path: here)
                out.taken.insert(full)
            }
            for t in taken {
                let here = place("shape[\(t.index)]")
                var d = t.values
                try check(d, at: here)
                if let up = d["in"] as? String { d["in"] = renamed(up) }
                // A picture names its file from the referred file's folder.
                if d["kind"] as? String == "picture", let path = d["path"] as? String, !path.hasPrefix("/") {
                    d["path"] = folder.appendingPathComponent(path).path
                }
                CastMembers.scoping(&d, ids: names, group: group)
                result.append(Table(d, path: here))
                resultCopies.append(nil)
                indices.append(t.index)
            }
        }
        return (result, resultCopies, indices)
    }
}
