import Foundation

/// A set: a cast member's marks, views, haze and light, read from its file's values after its params are filled.
///
/// A mark is a place a sprite stands, a view a camera's keys, each a point of the member's own space with y up and
/// z toward the viewer about its origin; the sprite's scale, place, tilt and depth carry them into the world.
/// `[haze]` gives far things the sky's tone by how far they rest from the camera, and `[light]` is the light a movie
/// seen through one of its views stands under, each key the movie's own `[light]` leaves out (`SceneLight.ofSet`).
struct SetFile {
    /// A view: a camera's keys as written, in the member's space.
    struct View {
        var name: String
        var camera: SceneCamera
    }
    /// What `[haze]` asks: from how far it starts, how far it is at its most, and how much that is.
    struct Haze {
        var from: Double
        var to: Double
        var most: Double
        /// Where it is written, for a refusal.
        var path: String
    }

    var marks: [String: SIMD3<Double>] = [:]
    var views: [String: View] = [:]
    /// The views' names in the order the file writes them where that is known, else by name.
    var viewOrder: [String] = []
    var haze: Haze?
    /// What `[light]` writes, a movie's keys but its lamps, checked and as written: `from` in the member's space.
    var light: [String: Any]?

    /// The keys of a member's file a set reads.
    static let keys = ["mark", "view", "haze", "light"]
    /// The keys `[haze]` takes.
    static let hazeKeys = ["from", "to", "most"]
    /// The keys a set's `[light]` takes: a movie's, less its lamps.
    static let lightKeys = ["sky", "from", "amount", "shine", "soft"]

    /// The set of the member `member` in its filled `values`, nil for a member with no mark, view, haze or light. `order`
    /// is the views' names as the file writes them, where its text is known.
    static func read(_ values: [String: Any], member: String, order: [String] = []) throws -> SetFile? {
        guard keys.contains(where: { values[$0] != nil }) else { return nil }
        var set = SetFile()
        let file = Table(values, path: "cast member \(member):")
        func point(_ t: Table, _ key: String, _ what: String) throws -> SIMD3<Double> {
            guard let p = try? t.numbers(key, count: [3]) else {
                throw LivenError("\(t.here(key)) is \(what), three numbers in the member's space, `[x, y, z]`: x right, y up and z toward the viewer")
            }
            return SIMD3(p[0], p[1], p[2])
        }
        if let marks = try file.table("mark") {
            for name in marks.values.keys.sorted() {
                let m = try marks.require(name, try marks.table(name))
                try m.only(["at"])
                set.marks[name] = try point(m, "at", "where a sprite stands on the mark")
            }
        }
        if let views = try file.table("view") {
            for name in views.values.keys.sorted() {
                let v = try views.require(name, try views.table(name))
                for key in ["move", "frame", "view", "aperture", "focus"] where v.has(key) {
                    throw LivenError("\(v.here(key)): a view is where a camera stands and what it sees, so it takes no `\(key)`")
                }
                for key in ["at", "look"] where !v.has(key) {
                    throw LivenError("`\(v.path)` gives no `\(key)`: a view says where the camera stands, `at`, and what it looks at, `look`")
                }
                let camera = try SceneCamera.read(v, frame: (1, 1))
                set.views[name] = View(name: name, camera: camera)
            }
            set.viewOrder = order.filter { set.views[$0] != nil } + set.views.keys.sorted().filter { !order.contains($0) }
        }
        if let haze = try file.table("haze") {
            try haze.only(hazeKeys)
            let from = try haze.require("from", try haze.number("from"))
            let to = try haze.require("to", try haze.number("to"))
            let most = try haze.number("most", or: 0.5)
            guard from >= 0, from.isFinite else { throw LivenError("\(haze.here("from")) is how far from the camera the haze starts, 0 or more") }
            guard to > from, to.isFinite else { throw LivenError("\(haze.here("to")) is how far the haze is at its most, more than `from`") }
            guard (0...1).contains(most) else { throw LivenError("\(haze.here("most")) is \(most): how far toward the sky the farthest things are taken, 0 to 1") }
            set.haze = Haze(from: from, to: to, most: most, path: haze.path)
        }
        set.light = try light(values, member: member)
        return set
    }

    /// A member's `[light]` as written, checked: a movie's keys but its lamps, each a value and none a formula or a
    /// param, since a light is read before any use's params are filled. Nil for a member that writes none.
    static func light(_ values: [String: Any], member: String) throws -> [String: Any]? {
        guard let written = values["light"] else { return nil }
        guard let table = written as? [String: Any] else {
            throw LivenError("cast member \(member): `light` is a table: `[light]`, the light a movie seen through one of this set's views stands under")
        }
        let light = Table(table, path: "cast member \(member): light")
        if light.has("lamp") {
            throw LivenError("\(light.here("lamp")): a set's light takes no lamp. A lamp stands at a place in a movie's frame, so the movie's own `[light]` writes it")
        }
        try light.only(lightKeys)
        try SceneLight.fixed(light)
        for key in table.keys.sorted() {
            if let s = table[key] as? String, s.contains("$") {
                throw LivenError("\(light.here(key)) is fixed for the member: a set's light is read before a use's params are filled, so it takes a value, not `$`")
            }
        }
        if light.has("sky"), try light.string("sky") == nil {
            throw LivenError("\(light.here("sky")) is the sky, a role or hex such as \"#b9dfea\"")
        }
        _ = try SceneLight.numbers(light)
        return table
    }

    /// The names of the views in the order `[view.<name>]` headers stand in a member file's `text`.
    static func viewOrder(in text: String) -> [String] {
        var out: [String] = []
        for line in text.split(separator: "\n") {
            let s = line.trimmingCharacters(in: .whitespaces)
            guard s.hasPrefix("[view."), let close = s.firstIndex(of: "]") else { continue }
            let name = String(s[s.index(s.startIndex, offsetBy: 6)..<close]).trimmingCharacters(in: CharacterSet(charactersIn: "\" "))
            if !name.isEmpty, !out.contains(name) { out.append(name) }
        }
        return out
    }

    /// The line `liven check` prints of a member's set: `set: marks door, window; views wide; haze`. Nil for a
    /// member with none.
    var line: String {
        var kinds: [String] = []
        if !marks.isEmpty { kinds.append("marks " + marks.keys.sorted().joined(separator: ", ")) }
        if !views.isEmpty { kinds.append("views " + viewOrder.joined(separator: ", ")) }
        if haze != nil { kinds.append("haze") }
        if let light {
            func number(_ v: Any?) -> String { Table.double(v).map { $0 == $0.rounded() ? String(Int($0)) : String($0) } ?? "\(v ?? "")" }
            let said = SetFile.lightKeys.compactMap { key -> String? in
                guard let v = light[key] else { return nil }
                if let list = v as? [Any] { return "\(key) [\(list.map(number).joined(separator: ", "))]" }
                return "\(key) \(v is String ? "\(v)" : number(v))"
            }
            kinds.append((["light"] + said).joined(separator: " "))
        }
        return "set: " + kinds.joined(separator: "; ")
    }

    /// The haze's share at `distance` from the camera, with its sprite drawn at `scale`.
    func hazeShare(at distance: Double, scale: Double) -> Double {
        guard let haze else { return 0 }
        let from = haze.from * scale, to = haze.to * scale
        return haze.most * min(1, max(0, (distance - from) / (to - from)))
    }
}
