import Foundation

/// A scene's `[[diagram]]` entries, each unfolded as a take is: a group at the entry's place, addressed at the entry,
/// and under it a group per layer and the parts its form lays out in its box, ordinary shapes drawn by the pen, which
/// carry no address since no file writes them. Their shapes come first in the scene's list, beneath every `[[shape]]`,
/// so a thing placed `on` a part stands over it.
enum Diagrams {
    /// The six forms a diagram may name, and those Liven draws.
    static let forms = ["flow", "sequence", "layers", "stack", "states", "tree"]
    static let drawn = ["layers", "states"]
    /// A group's keys a diagram does not take: each works a thing out per copy or per frame, and a diagram is laid
    /// out once.
    static let refused = ["each", "frame", "physics", "behave"]
    /// Each drawn form's own fields.
    static let fields = ["layers": ["layers"], "states": StatesForm.entryKeys]
    /// What an entry of `form` holds: its own keys, its form's fields and a group's keys but the refused.
    static func keys(_ form: String) -> [String] {
        ["form", "id", "size", "title"] + (fields[form] ?? []) + Scene.groupKeys.filter { !refused.contains($0) }
    }

    /// Each entry read, refused where it leaves nothing to draw, and laid out: its groups put into `out.groups`, its
    /// slips into `out.diagramNotes`, and its parts' shape tables returned in draw order, entry after entry.
    static func unfold(_ entries: [Table], into out: inout CastMembers.Expanded, env: Env) throws -> [Table] {
        var shapes: [Table] = []
        let pen = Pen(env: env)
        for (k, entry) in entries.enumerated() {
            for key in refused where entry.has(key) {
                throw LivenError("\(entry.here(key)): a diagram is laid out once by its form, so it takes no `\(key)`")
            }
            try plain(entry.values, entry.path)
            guard let form = try entry.string("form") else {
                throw LivenError("\(entry.here("form")) is missing: a diagram names its form, one of \(forms.joined(separator: ", "))")
            }
            guard forms.contains(form) else {
                throw LivenError("\(entry.here("form")) is `\(form)`, which is no form: a diagram's form is one of \(forms.joined(separator: ", "))")
            }
            guard drawn.contains(form) else {
                throw LivenError("\(entry.here("form")) is `\(form)`, which Liven does not draw yet: it draws \(drawn.joined(separator: ", "))")
            }
            let size = try entry.require("size", try entry.numbers("size", count: [2]))
            guard size.allSatisfy({ $0 > 0 }) else { throw LivenError("\(entry.here("size")) is the box the form lays out in: two numbers above 0") }
            let id = try entry.string("id") ?? "diagram-\(k + 1)"
            if id.contains(".") { throw LivenError("\(entry.here("id")) cannot have a dot, which `on` reads as the start of a part") }
            if out.groups[id] != nil { throw LivenError("\(entry.here("id")): `\(id)` is already a group's name or another shape's `id`") }

            var notes: [String] = []
            let known = keys(form)
            for key in entry.values.keys.sorted() where !known.contains(key) {
                notes.append("\(entry.here(key)) is not a key of a diagram, so it is ignored")
            }
            out.groups[id] = Table(entry.values.filter { Scene.groupKeys.contains($0.key) }, path: entry.path, written: entry.written)
            out.diagramGroups[id] = form
            var parts: [Pen.Part] = []
            switch form {
            case "states":
                let figure = try StatesForm.read(entry, notes: &notes)
                parts = figure.layout(in: (size[0], size[1]), title: try entry.string("title"), id: id, path: entry.path, env: env, notes: &notes)
                for (n, state) in figure.states.enumerated() {
                    let name = "\(id)/state-\(n + 1)"
                    out.groups[name] = Table(["at": [0.0, 0.0], "in": id], path: state.path)
                    out.diagramParts.insert(name)
                }
            default:
                let layers = try Layers.read(entry, notes: &notes)
                parts = layers.layout(in: (size[0], size[1]), title: try entry.string("title"), id: id, path: entry.path, env: env, notes: &notes)
                for n in layers.layers.indices {
                    let name = "\(id)/layer-\(n + 1)"
                    out.groups[name] = Table(["at": [0.0, 0.0], "in": id], path: layers.layers[n].path)
                    out.diagramParts.insert(name)
                }
            }
            shapes += parts.compactMap { part in pen.table(part).map { Table($0, path: part.path) } }
            out.diagramNotes += notes
        }
        return shapes
    }

    /// Refuses a formula anywhere in an entry: a diagram is written as it stands.
    private static func plain(_ v: Any, _ at: String) throws {
        if let s = v as? String, BingoValues.isExpression(s) {
            throw LivenError("`\(at)` is `\(s)`: a diagram is written as it stands, never worked out by a formula")
        }
        if let t = v as? [String: Any] { for (k, w) in t { try plain(w, "\(at).\(k)") } }
        if let a = v as? [Any] { for (i, w) in a.enumerated() { try plain(w, "\(at)[\(i)]") } }
    }
}
