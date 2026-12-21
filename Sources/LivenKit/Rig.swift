import Foundation

/// A cast member's rig: what makes a member easy to animate, written once in the cast member file and given to every use.
///
/// A part is a `[group.<name>]` of the cast member: a group the scene knows as `<use>/<name>`, standing at its `joint`, the
/// point it turns about, which is written in the cast member's own space. A cast member shape that says `in = "<part>"` is in it,
/// and every number of the shape is still written where it is drawn in the cast member's space: the shape's place is moved
/// into the part's own space, the joint at its origin, as the cast member is expanded. Nothing is added at run time: a
/// part is a group, and draws, times and lays out as one.
extension CastMembers {
    /// What a group a use made is to its cast member's rig.
    struct Rig: Equatable {
        enum Role: Equatable {
            /// One of the cast member's parts, by the cast member's own name of it.
            case part(String)
            /// One of the cast member's slots, by the cast member's own name of it.
            case slot(String)
        }
        /// The use's group.
        var use: String
        var castMember: String
        var role: Role

        /// The cast member's own name of the part or slot.
        var name: String {
            switch role {
            case .part(let n), .slot(let n): return n
            }
        }

        var isSlot: Bool { if case .slot = role { return true } else { return false } }
    }

    /// What a part may say: its joint, the part it is in, and a group's keys but those that place a group, which a
    /// part's joint does, and `each`, since a part is one thing of its member.
    static let partKeys = ["joint"] + Scene.groupKeys.filter { !["at", "on", "fit", "each"].contains($0) }

    /// Names a cast member keeps for itself among its rig's: a pose's `order` and a gesture's `span` and `stride`,
    /// and `reach` and `look`, the tables that turn its parts in depth.
    static let rigReserved: Set<String> = ["order", "span", "stride", "params", "reach", "look"]

    /// A gesture's keys that are its own rather than an entry naming a thing it moves.
    static let gestureOwnKeys: Set<String> = ["span", "stride"]

    /// What a refused `stride` is told.
    static func strideRefusal(_ t: Table) -> LivenError {
        LivenError("\(t.here("stride")) is the px one play of the gesture carries the member the way it faces, drawn 240 px tall, a number above 0")
    }

    /// Refuses a gesture's `stride` that is not a number above 0. It is the distance, in px at the 240 px a member is
    /// drawn at, whatever its own `height`, that one play carries the member the way it faces: said for a scene's
    /// writer to carry the sprite by, in the same px in every manner though each manner's drawing states its own,
    /// and applied to nothing. Where `filled` is false, a `stride` still to be filled from a param or worked out is left
    /// to be checked once it has been.
    static func checkStride(_ t: Table, filled: Bool) throws {
        guard t.has("stride") else { return }
        if let s = t.values["stride"] as? String, !filled, s.hasPrefix("$") || s.hasPrefix("=") { return }
        guard let stride = Table.double(t.values["stride"]), stride > 0 else { throw strideRefusal(t) }
    }

    /// A name of a cast member's rig: lowercase letters, digits and hyphens, starting with a letter.
    static func isRigName(_ s: String) -> Bool {
        guard let first = s.unicodeScalars.first, ("a"..."z").contains(first) else { return false }
        return s.unicodeScalars.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "-" }
    }

    /// One of a cast member's parts as its file writes it.
    struct Part {
        var name: String
        /// The part it is in, if any.
        var parent: String?
        /// Its table as written, `joint` and `in` among its keys.
        var table: Table
    }

    /// A cast member file's parts, in name order, each `in` a part the cast member has and none inside itself. `taken` are the
    /// other names of the cast member (its full form's shape ids), which a part may not take.
    static func parts(of file: Table, name: String, taken: Set<String>) throws -> [Part] {
        guard let table = try file.table("group") else { return [] }
        var out: [Part] = []
        for part in table.values.keys.sorted() {
            let t = try table.require(part, try table.table(part))
            let here = "`\(t.path)`"
            guard isRigName(part) else {
                throw LivenError("\(here): a part's name is lowercase letters, digits and hyphens, starting with a letter")
            }
            if rigReserved.contains(part) || taken.contains(part) {
                throw LivenError("\(here): `\(part)` is already a name in the cast member `\(name)`")
            }
            if t.has("at") { throw LivenError("\(t.here("at")): a part stands at its `joint`, the point it turns about, in the cast member's space") }
            for k in ["on", "fit", "each"] where t.has(k) {
                throw LivenError("\(t.here(k)) is not a key of a part: a part stands at its `joint` in its member, and is one thing of it")
            }
            try t.only(partKeys)
            out.append(Part(name: part, parent: try t.string("in"), table: t))
        }
        let names = out.map(\.name)
        for p in out {
            if let up = p.parent, !names.contains(up) {
                throw LivenError("\(p.table.here("in")) names `\(up)`, which is no part of the cast member `\(name)` (its parts: \(names.joined(separator: ", ")))")
            }
            var chain = [p.name], up = p.parent
            while let u = up {
                chain.append(u)
                if u == p.name { throw LivenError("`\(p.table.path)` is inside itself (\(chain.joined(separator: " → ")))") }
                if chain.count > out.count + 1 { break }    // a circle further up, reported under its own name
                up = out.first { $0.name == u }?.parent
            }
        }
        return out
    }

    /// One of a cast member's slots as its file writes it: a place in the member's draw order that a scene's content is
    /// drawn at, a group of each use's at `at`, sized `size` for the content, in a part or the use, and clipped by
    /// one of the cast member's shapes where it says so.
    struct Slot {
        var name: String
        var table: Table
        var at: [Double]
        var size: [Double]
        var part: String?
        var clip: String?
        /// The shape id it is drawn just after, or just before; with neither, after the cast member's last shape.
        var after: String?
        var before: String?
    }

    static let slotKeys = ["at", "size", "in", "clip", "after", "before"]

    /// A cast member file's slots, in name order. `parts` are its parts' names and `ids` its full form's shape ids, which a
    /// slot's name may not take and its `clip`, `after` and `before` must name.
    static func slots(of file: Table, name: String, parts: [String], ids: Set<String>) throws -> [Slot] {
        guard let table = try file.table("slot") else { return [] }
        var out: [Slot] = []
        let shapes = ids.sorted().joined(separator: ", ")
        for slot in table.values.keys.sorted() {
            let t = try table.require(slot, try table.table(slot))
            let here = "`\(t.path)`"
            guard isRigName(slot) else {
                throw LivenError("\(here): a slot's name is lowercase letters, digits and hyphens, starting with a letter")
            }
            if rigReserved.contains(slot) || ids.contains(slot) || parts.contains(slot) {
                throw LivenError("\(here): `\(slot)` is already a name in the cast member `\(name)`")
            }
            try t.only(slotKeys)
            let at = try t.require("at", try t.numbers("at", count: [2]))
            let size = try t.require("size", try t.numbers("size", count: [2]))
            guard size.allSatisfy({ $0 > 0 }) else {
                throw LivenError("\(t.here("size")) is the box the slot's content is drawn for, `[w, h]`, each above 0")
            }
            let part = try t.string("in")
            if let part, !parts.contains(part) {
                throw LivenError("\(t.here("in")) names `\(part)`, which is no part of the cast member `\(name)` (\(parts.isEmpty ? "it has none" : "its parts: \(parts.joined(separator: ", "))"))")
            }
            var named: [String: String] = [:]
            for k in ["clip", "after", "before"] {
                guard let id = try t.string(k) else { continue }
                guard ids.contains(id) else {
                    throw LivenError("\(t.here(k)) names `\(id)`, which is no shape's `id` of the cast member `\(name)`" + (shapes.isEmpty ? " (it has none)" : " (there are: \(shapes))"))
                }
                named[k] = id
            }
            if named["after"] != nil, named["before"] != nil {
                throw LivenError("\(here) says both `after` and `before`: a slot stands at one place in the member's draw order")
            }
            out.append(Slot(name: slot, table: t, at: at, size: size, part: part, clip: named["clip"], after: named["after"], before: named["before"]))
        }
        return out
    }

    /// One scene entry's run of the expanded output: its entries, and for a use the places of its slots among them.
    struct Block {
        /// An entry of the output; a slot's place, by the slot's group; or a held use's place, by the held use's group.
        enum Item { case entry(Int), slot(String), held(String) }
        var items: [Item]
        /// The entry's own `in`: a scene shape's, or a use's.
        var within: String?
        /// The entry's path, as a refusal names it.
        var path: String
        /// For a held use's block, the held use's group, whose `.held` item in its holder's block is where it is drawn.
        var heldAt: String? = nil
    }

    /// The output put in its drawing order: each block whose `in` reaches a slot, through the scene's own groups
    /// and the groups the uses made, is drawn at that slot's place in its member, in file order among the blocks
    /// that reach the same slot, and every other block where the file writes it. A slot's content may hold slots
    /// of its own; a block drawn in a slot of its own member is refused.
    static func reorder(_ out: inout Expanded, blocks: [Block], groups: [String: [String: Any]]) throws {
        func up(_ name: String) -> String? { groups[name]?["in"] as? String ?? out.groups[name]?.values["in"] as? String }
        var targets: [String?] = []
        for b in blocks {
            // A held use is drawn at its place in its holder, never at a slot its holder stands in.
            if b.heldAt != nil { targets.append(nil); continue }
            var name = b.within, seen: Set<String> = [], target: String?
            while let n = name, seen.insert(n).inserted {
                if out.rigs[n]?.isSlot == true { target = n; break }
                name = up(n)
            }
            targets.append(target)
        }
        var order: [Int] = []
        var drawing: Set<Int> = [], done: Set<Int> = []
        func emit(_ b: Int) throws {
            drawing.insert(b)
            for item in blocks[b].items {
                switch item {
                case .entry(let n): order.append(n)
                case .slot(let slot):
                    for c in blocks.indices where targets[c] == slot {
                        if drawing.contains(c) {
                            throw LivenError("`\(blocks[c].path)` is drawn in `\(slot)`, a slot of a member it holds itself")
                        }
                        try emit(c)
                    }
                case .held(let held):
                    for c in blocks.indices where blocks[c].heldAt == held { try emit(c) }
                }
            }
            drawing.remove(b)
            done.insert(b)
        }
        for b in blocks.indices where targets[b] == nil && blocks[b].heldAt == nil { try emit(b) }
        if let b = blocks.indices.first(where: { !done.contains($0) }) {
            throw LivenError("`\(blocks[b].path)` is drawn in `\(targets[b]!)`, a slot of a member it holds itself")
        }
        let taken = out.takenShapes, diagram = out.diagramShapes, held = out.heldShapes
        out.shapes = order.map { out.shapes[$0] }
        out.indices = order.map { out.indices[$0] }
        out.copies = order.map { out.copies[$0] }
        out.forms = order.map { out.forms[$0] }
        // The sets that name places among the shapes name the same shapes in their new places.
        out.takenShapes = Set(order.indices.filter { taken.contains(order[$0]) })
        out.diagramShapes = Set(order.indices.filter { diagram.contains(order[$0]) })
        out.heldShapes = Set(order.indices.filter { held.contains(order[$0]) })
    }

    /// The output with its shapes put in their draw order by the written `z` of each shape, use, part and group, the
    /// stacks and their rules `DrawOrder`'s: larger in front, none counting as 0, equal ones in the file's order, a
    /// use's shapes sorted across its parts and a stack none of whose members gives a `z` left as it stands. A shape
    /// the sort moves that has no `index` is given its place before the sort, so a `stagger` reads what it read; and
    /// `ranks` is set to each shape's place before the sort.
    ///
    /// `groups` are the movie's own groups as written, and `templates` its `[template]` table, through which a
    /// movie's shape with `like` gives its `z` and `frame.z` as the shape loop will read them.
    static func sortByZ(_ out: inout Expanded, groups: [String: [String: Any]] = [:], templates: Table? = nil) throws {
        out.ranks = Array(out.shapes.indices)
        func gives(_ values: [String: Any]) -> Bool { (values["frame"] as? [String: Any])?["z"] != nil }
        // Every group by name, its parent and its role, with any name an `in` gives that none holds as a movie group.
        var names: [String] = []
        var index: [String: Int] = [:]
        var inputs: [DrawOrder.GroupInput] = []
        func add(_ name: String) -> Int {
            if let i = index[name] { return i }
            index[name] = names.count
            names.append(name)
            let role: DrawOrder.Role = out.castMembers[name] != nil ? .use : out.rigs[name].map { $0.isSlot ? .slot : .part } ?? .movie
            inputs.append(DrawOrder.GroupInput(parent: nil, role: role, writtenZ: nil, framed: false))
            return names.count - 1
        }
        for name in Set(out.groups.keys).union(groups.keys).sorted() { _ = add(name) }
        for name in names {
            let i = index[name]!
            let values: [String: Any]
            let where_: String
            if let t = out.groups[name] {
                values = t.values
                where_ = t.here("z")
            } else {
                values = groups[name] ?? [:]
                where_ = "`group.\(name).z`"
            }
            if let up = values["in"] as? String { inputs[i].parent = add(up) }
            if inputs[i].role == .slot { continue }
            if let v = values["z"] {
                guard let d = Table.double(v), d.isFinite else {
                    throw LivenError("\(where_) is a group's place among the things beside it, a number: larger is drawn in front")
                }
                inputs[i].writtenZ = d
            }
            inputs[i].framed = gives(values)
        }
        var shapes: [DrawOrder.ShapeInput] = []
        // Each shape's `in`, `z` and whether a formula gives its `z`, read across the cores above the build's floor,
        // each read on its own; the groups an `in` names are then added in shape order, and the first refusal in
        // shape order is the one thrown, as one thread reading them in order would.
        typealias ShapeRead = (group: String?, z: Double?, framed: Bool)
        let count = out.shapes.count
        let workers = count >= Scene.buildFloor || Cores.ignoresFloors ? Cores.workers : 1
        let reads: [Result<ShapeRead, Error>] = Cores.chunks(count, workers: workers) { range in
            range.map { n in
                Result {
                    let s = out.shapes[n]
                    var values = s.values
                    if let like = values["like"] as? String, let base = try? Templates.resolve(like, in: templates, missing: { LivenError("") }) {
                        values = deepMerge(base, values)
                    }
                    var value: Double?
                    if let v = values["z"] {
                        guard let d = Table.double(v), d.isFinite else {
                            throw LivenError("\(s.here("z")) is a shape's place among its group's shapes, a number: larger is drawn in front" + s.note("z"))
                        }
                        value = d
                    }
                    return (values["in"] as? String, value, gives(values))
                }
            }
        }.flatMap { $0 }
        shapes.reserveCapacity(count)
        for (n, read) in reads.enumerated() {
            let r = try read.get()
            shapes.append(DrawOrder.ShapeInput(group: r.group.map(add), writtenZ: r.z, framed: r.framed, rank: n))
        }
        guard let order = DrawOrder(shapes: shapes, groups: inputs).loadOrder() else { return }
        var sorted: [Table] = []
        for (place, n) in order.enumerated() {
            let s = out.shapes[n]
            if place != n, s.values["index"] == nil {
                var values = s.values
                values["index"] = Double(n)
                sorted.append(Table(values, path: s.path, written: s.written))
            } else {
                sorted.append(s)
            }
        }
        let taken = out.takenShapes, diagram = out.diagramShapes, held = out.heldShapes
        out.shapes = sorted
        out.ranks = order
        out.indices = order.map { out.indices[$0] }
        out.copies = order.map { out.copies[$0] }
        out.forms = order.map { out.forms[$0] }
        out.takenShapes = Set(order.indices.filter { taken.contains(order[$0]) })
        out.diagramShapes = Set(order.indices.filter { diagram.contains(order[$0]) })
        out.heldShapes = Set(order.indices.filter { held.contains(order[$0]) })
    }

    /// One use's poses: pictures of its member by name, which a scene's `[[go]] use` takes the use to.
    struct UsePoses {
        /// The use's group.
        var use: String
        var castMember: String
        /// The form the use is drawn in; nil for the full form. A smaller form rests, and no go moves it.
        var form: String?
        var poses: [String: Pose]
        /// The member's parts as the scene knows them (`<use>/<part>`), each with the part it is in, in name order:
        /// what a go's `order = "rig"` counts its joints over.
        var parts: [(name: String, parent: String?)] = []

        struct Pose {
            /// Each thing's entry, keyed by its name as the scene knows it (`<use>/<name>`), its numbers moved
            /// into the space the thing's own `at` is written in.
            var entries: [String: Table]
            /// The entries a go to the pose moves first, in this order, as the scene knows them.
            var order: [String]
            /// The params it sets, each a number or a point, which a go to it eases.
            var params: [String: Bingo.Value] = [:]
            /// The params it sets of each use the member holds, by the held use's group, which a go to it eases there.
            var held: [String: [String: Bingo.Value]] = [:]
        }

        /// The pose names, sorted, with `rest`, as a refusal lists them.
        var known: String { (poses.keys.sorted() + ["rest"]).joined(separator: ", ") }
    }

    /// A cast member file's `[pose.<name>]` tables as written: each entry names a part or a full-form shape id, and
    /// `order` lists entries. The entries' values are checked as a state's are, when the scene reads its gos.
    static func poses(of file: Table, name: String, parts: [String], ids: Set<String>, face: Bool = false) throws -> [(name: String, table: Table)] {
        guard let table = try file.table("pose") else { return [] }
        var out: [(name: String, table: Table)] = []
        let there = (parts + ids).sorted()
        for pose in table.values.keys.sorted() {
            let t = try table.require(pose, try table.table(pose))
            if pose == "rest" { throw LivenError("`\(t.path)`: `rest` is the member as written, which no pose redefines") }
            guard isRigName(pose) else {
                throw LivenError("`\(t.path)`: a pose's name is lowercase letters, digits and hyphens, starting with a letter")
            }
            for key in t.values.keys.sorted() where key != "order" && key != "params" {
                if face, faceNames.contains(key) {
                    throw LivenError("\(t.here(key)): a pose leaves the face as it is; set it with `expression` or `face`")
                }
                guard parts.contains(key) || ids.contains(key) else {
                    throw LivenError("\(t.here(key)) names `\(key)`, which is no part and no shape's `id` of the cast member `\(name)`" + (there.isEmpty ? "" : " (there are: \(there.joined(separator: ", ")))"))
                }
                guard try t.table(key) != nil else { throw LivenError("\(t.here(key)) must be a table") }
            }
            if t.has("order") {
                guard let order = t.values["order"] as? [Any], let names = order as? [String] else {
                    throw LivenError("\(t.here("order")) is a list of the names the pose gives, in the order a go to it moves them")
                }
                for n in names where t.values[n] == nil || n == "order" || n == "params" {
                    throw LivenError("\(t.here("order")) lists `\(n)`, which the pose gives nothing")
                }
                if Set(names).count != names.count { throw LivenError("\(t.here("order")) lists a name twice") }
            }
            // The params the pose sets, which a go to it eases as it moves the pose's things.
            if t.has("params"), try t.table("params") == nil {
                throw LivenError("\(t.here("params")) is a table of the params the pose sets, each to a number or a point")
            }
            out.append((pose, t))
        }
        return out
    }

    /// What an accent of a gesture may say: an accent's keys, with no `move`, since a gesture is accents alone.
    static let gestureAccentKeys = ["at", "stagger", "dur", "scale", "by", "tilt", "fade", "color", "wave", "count", "decay", "ease"]

    /// A cast member file's `[gesture.<name>]` tables, in name order, each entry naming one of its parts or its full form's
    /// shape ids and holding one accent table or a list of them, beside an optional `span` and `stride`. Their numbers are checked
    /// once each use has filled and worked them out (`gestureAccents`).
    static func gestures(of file: Table, name: String, parts: [String], ids: Set<String>, face: Bool = false) throws -> [(name: String, table: Table)] {
        guard let table = try file.table("gesture") else { return [] }
        var out: [(name: String, table: Table)] = []
        let ids = face ? ids.union(faceNames) : ids
        let there = (parts + ids).sorted()
        for gesture in table.values.keys.sorted() {
            let t = try table.require(gesture, try table.table(gesture))
            guard isRigName(gesture) else {
                throw LivenError("`\(t.path)`: a gesture's name is lowercase letters, digits and hyphens, starting with a letter")
            }
            try checkStride(t, filled: false)
            for key in t.values.keys.sorted() where !gestureOwnKeys.contains(key) {
                guard parts.contains(key) || ids.contains(key) else {
                    throw LivenError("\(t.here(key)) names `\(key)`, which is no part and no shape's `id` of the cast member `\(name)`" + (there.isEmpty ? "" : " (there are: \(there.joined(separator: ", ")))"))
                }
                let list: [Any] = t.values[key] as? [Any] ?? [t.values[key]!]
                for (i, a) in list.enumerated() {
                    let here = t.values[key] is [Any] ? "`\(t.path).\(key)[\(i)]`" : t.here(key)
                    guard let d = a as? [String: Any] else {
                        throw LivenError("\(here) is an accent table: a gesture holds accents alone, and a named move is the movie's `accent` on the use")
                    }
                    if d["move"] != nil {
                        throw LivenError("\(here) names a move: a gesture holds accents alone, and a named move is the movie's `accent` on the use")
                    }
                    for k in d.keys.sorted() where !gestureAccentKeys.contains(k) {
                        throw LivenError("\(here): `\(k)` is not a key of a gesture's accent (it takes: \(gestureAccentKeys.joined(separator: ", ")))")
                    }
                    if d["at"] == nil { throw LivenError("\(here) needs `at`, its time in seconds from the gesture's start") }
                }
            }
            out.append((gesture, t))
        }
        return out
    }

    /// A gesture's accents as one use worked them out, by the cast member's own name of the thing each moves, with its span:
    /// its `span`, else the latest end among its accents. `values` is the gesture's table filled and worked out, and
    /// `parts` the cast member's parts, whose accents are a group's. Each accent is checked here, where the cast member file writes
    /// it, as the scene would check it on the thing it is copied onto, so a refusal names the gesture. `arithmetic` is
    /// what each entry wrote as `=` arithmetic, by its key, as `BingoValues.evaluate` gives it: an accent that changes
    /// nothing is left out where it wrote any and refused where it wrote plain numbers.
    static func gestureAccents(_ values: [String: Any], at path: String, move: Double, parts: Set<String> = [], arithmetic: [String: Any] = [:]) throws -> (accents: [String: [[String: Any]]], span: Double) {
        let t = Table(values, path: path)
        var accents: [String: [[String: Any]]] = [:]
        var end = 0.0
        try checkStride(t, filled: true)
        for key in values.keys.sorted() where !gestureOwnKeys.contains(key) {
            let list: [Any] = values[key] as? [Any] ?? [values[key]!]
            for (i, a) in list.enumerated() {
                let d = a as? [String: Any] ?? [:]
                let c = Table(d, path: values[key] is [Any] ? "\(path).\(key)[\(i)]" : "\(path).\(key)")
                guard let at = try c.number("at"), at >= 0 else {
                    throw LivenError("\(c.here("at")) is seconds from the gesture's start, a number 0 or above")
                }
                let dur = try c.number("dur", or: move)
                let group = parts.contains(key)
                if group, c.has("stagger") {
                    throw LivenError("\(c.here("stagger")) is for a shape: `\(key)` is a part, one thing, with nothing to stagger")
                }
                let wave = try c.string("wave") ?? "bump"
                guard ["bump", "swing"].contains(wave) else { throw LivenError("\(c.here("wave")) is bump or swing, not `\(wave)`") }
                let count = try c.number("count", or: 1)
                guard count == count.rounded(), (1...100).contains(count) else { throw LivenError("\(c.here("count")) is a whole number from 1 to 100") }
                let scale = try Scene.scale(c, group: group)
                let by = try c.numbers("by", count: [2]) ?? [0, 0]
                _ = try c.number("stagger")
                _ = try c.bool("decay")
                let tilt = try c.number("tilt", or: 0), fade = try c.number("fade", or: 0)
                let scales = scale.one.map { $0 != 1 } ?? scale.two.map { $0 != [1, 1] } ?? false
                guard scales || by != [0, 0] || tilt != 0 || fade != 0 || c.has("color") else {
                    // Arithmetic that works out to no change, as a gain times a `jaunt` of 0 does, leaves the accent
                    // out, and it counts for nothing toward the gesture's length.
                    let wrote = values[key] is [Any] ? (arithmetic[key] as? [Any]).flatMap { i < $0.count ? $0[i] : nil } : arithmetic[key]
                    if let wrote, (wrote as? [String: Any])?.isEmpty != true { continue }
                    throw LivenError("`\(c.path)`: an accent changes at least one of scale, by, tilt, fade, color")
                }
                end = max(end, at + dur)
                accents[key, default: []].append(d)
            }
        }
        if t.has("span") {
            guard let span = try t.number("span"), span > 0 else {
                throw LivenError("\(t.here("span")) is the seconds between one play of the gesture and the next, a number above 0")
            }
            return (accents, span)
        }
        return (accents, end)
    }

    /// Whether a value holds `=` arithmetic anywhere in it.
    static func holdsArithmetic(_ any: Any) -> Bool {
        if let d = any as? [String: Any] { return d.values.contains(where: holdsArithmetic) }
        if let a = any as? [Any] { return a.contains(where: holdsArithmetic) }
        return (any as? String)?.hasPrefix("=") ?? false
    }

    /// A thing's `accent` as written, one table, a list or a named move's name, with `more` after it, as a list.
    static func appended(_ written: Any?, _ more: [[String: Any]]) -> [Any] {
        switch written {
        case nil: return more
        case let list as [Any]: return list + more
        case let one?: return [one] + more
        }
    }

    /// A part's joint as its worked-out table gives it, `[0, 0]` where it says none: two numbers in a flat member,
    /// three in a member in depth (`SkeletonRig.swift`).
    static func joint(_ values: [String: Any], at path: String) throws -> [Double] {
        try Table(values, path: path).numbers("joint", count: [2, 3]) ?? [0, 0]
    }

    /// `values` moved by `-by` where they place a thing in its group: `at`, `corner`, a line's `from` and `to`,
    /// and each move's `to`. Every other number is relative to the thing's own place, or in the frame.
    static func shifted(_ values: [String: Any], by j: [Double], shape: Bool) -> [String: Any] {
        guard j != [0, 0] else { return values }
        func moved(_ v: Any?) -> Any? {
            guard let a = v as? [Any], a.count == 2, let x = Table.double(a[0]), let y = Table.double(a[1]) else { return v }
            return [x - j[0], y - j[1]]
        }
        var out = values
        let keys = !shape ? ["at"] : TwoEndedKinds.names.contains(values["kind"] as? String ?? "") ? ["at", "corner", "from", "to"] : ["at", "corner"]
        for k in keys where out[k] != nil { out[k] = moved(out[k]) }
        func move(_ m: Any) -> Any {
            guard var t = m as? [String: Any], t["to"] != nil else { return m }
            t["to"] = moved(t["to"])
            return t
        }
        if let m = out["move"] as? [Any] { out["move"] = m.map(move) } else if let m = out["move"] { out["move"] = move(m) }
        return out
    }
}
