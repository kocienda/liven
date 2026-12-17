import Foundation
import LivenEngine
import os

/// A cast member file read for what a library needs to know of it without drawing it: that it is one, the params it
/// declares, the pictures it names, which are copied with it, and its note.
public struct CastMemberFile {
    /// The cast member's name: the file's, without `.toml`.
    public let name: String
    /// The params it declares, by name.
    public let params: [String]
    /// The files its `picture` shapes name, as written: relative to the cast member's folder, or absolute. A path that
    /// uses a param is given with the param's default.
    public let pictures: [String]
    /// The cast member's note, its top-level `about`: one line saying what it is. Nil where it has none.
    public let about: String?
    /// The word a use with `label = true` draws under the cast member, its top-level `label`. Nil where it has none.
    public let label: String?
    /// The category a list of cast members groups it under, its top-level `category`: one word, as `people`. Nil where it
    /// has none.
    public let category: String?
    /// The height its full form is drawn at, its top-level `height`. Nil where it states none.
    public let height: Double?
    /// The height a use that gives no `size` is drawn at, its top-level `drawn`. Nil where it states none, and
    /// such a use is drawn at `height`.
    public let drawn: Double?
    /// Its smaller forms, `[form.<name>]`, by name in order.
    public let forms: [Form]
    /// Its rig: its parts, `[group.<name>]`, its poses, its gestures and its slots, each by name in order.
    public let parts: [String]
    public let poses: [String]
    public let gestures: [String]
    /// The strides its gestures state, by gesture: the px one play carries the member the way it faces, drawn 240 px
    /// tall. A gesture with no `stride`, or one still to be filled from a param, has none here.
    public let strides: [String: Double]
    public let slots: [Slot]
    /// Its set: its marks and its views, by name, the views in the order the file writes them.
    public let marks: [String]
    public let views: [String]
    /// The line `liven check` prints of its set, nil for a member with no mark, view or haze.
    public let setLine: String?
    /// Whether it asks for haze, `[haze]`, which a member drawn alone is drawn under a light for.
    public let hazy: Bool
    /// The face set its `[face]` names; empty for a `[face]` that names none, which wears its style's; nil for a member
    /// with no `[face]`.
    public let face: String?
    /// What the member is made of: its top-level `material`; nil for a member that names none.
    public let material: String?
    /// The materials its parts name in the place of the member's, by part.
    public let partMaterials: [String: String]
    /// One of a cast member's slots: its name and the box, `[w, h]`, a scene's content is drawn for.
    public struct Slot: Equatable {
        public let name: String
        public let size: [Double]
    }
    /// The members it holds: each `[[shape]]` of its full form that says `cast-member`, by its `id` and the member it
    /// names, in file order.
    public let holds: [(id: String, member: String)]
    /// For a member in depth, its parts whose joints give three numbers, the joints of its skeleton; 0 for a flat member.
    public let skeletonJoints: Int
    /// Whether it is a member in depth that rides a route: its `bingo` block or a formula of it reads `travel`,
    /// `route_at` or `route_heading`, which only a use that writes `route` answers.
    public let ridesRoute: Bool
    /// Whether the uncommented `bingo` block or any formula in `values` names `travel`, `route_at` or `route_heading`.
    static func readsRoute(_ values: [String: Any]) -> Bool {
        let names = #/\b(travel|route_at|route_heading)\b/#
        func reads(_ v: Any, key: String?) -> Bool {
            switch v {
            case let s as String:
                if key == "bingo" { return Bingo.uncommented(s).contains(names) }
                return BingoValues.isExpression(s) && s.contains(names)
            case let d as [String: Any]: return d.contains { reads($0.value, key: $0.key) }
            case let a as [Any]: return a.contains { reads($0, key: nil) }
            default: return false
            }
        }
        return reads(values, key: nil)
    }

    /// The keys a cast member file holds at its top level.
    static let keys = ["about", "bingo", "category", "drawn", "face", "form", "gesture", "group", "haze", "height", "label", "light", "lines", "look", "mark", "material", "mm", "params", "pose", "reach", "shape", "slot", "template", "view"]

    /// Whether the file at `url` is a cast member rather than a scene: a `.toml` in a folder named `props`, or one whose
    /// text has a top-level `params`. A file that does not parse is no cast member.
    public static func isCastMember(_ url: URL) -> Bool {
        guard url.pathExtension.lowercased() == "toml" else { return false }
        if url.deletingLastPathComponent().lastPathComponent == "props" { return true }
        guard let text = try? String(contentsOf: url, encoding: .utf8), let values = try? TOML.parse(text) else { return false }
        return values["params"] != nil
    }

    /// Reads `url` as a cast member, and throws where it is none: a file that does not parse, a name with a dot or a
    /// slash, or a key a cast member file does not hold.
    public init(contentsOf url: URL) throws {
        let name = url.deletingPathExtension().lastPathComponent
        guard url.pathExtension == "toml", !name.isEmpty, !name.contains(".") else {
            throw LivenError("\(url.lastPathComponent) is not a cast member: a cast member is `<name>.toml`, its name with no dot")
        }
        let text: String
        do { text = try String(contentsOf: url, encoding: .utf8) } catch { throw LivenError("cast member `\(name)` (\(url.path)): \(error)") }
        try self.init(name: name, text: text, at: url.path)
    }

    /// Reads `text` as the cast member named `name`, before any file holds it, and throws where it is none.
    public init(name: String, text: String) throws {
        try self.init(name: name, text: text, at: "\(name).toml")
    }

    init(name: String, text: String, at path: String) throws {
        let values: [String: Any]
        do { values = try Upgrade.values(try TOML.parse(text)) } catch { throw LivenError("cast member `\(name)` (\(path)): \(error)") }
        try CastMemberFile.check(values, name: name)
        let file = Table(values, path: "cast member \(name):")
        let params = try file.table("params")?.values ?? [:]
        let templates = try file.table("template")
        var pictures: [String] = []
        var holds: [(id: String, member: String)] = []
        let forms = try CastMemberFile.forms(values, name: name)
        let formShapes = try forms.flatMap { try file.table("form")?.table($0.name)?.tables("shape") ?? [] }
        for raw in try file.tables("shape") + formShapes {
            var shape = raw.values
            if let like = try raw.string("like"), let base = try? Templates.resolve(like, in: templates, missing: { LivenError("") }) {
                shape = deepMerge(base, shape)
            }
            guard shape["kind"] as? String == "picture", let written = shape["path"] as? String else { continue }
            let path = (try? CastMembers.substitute(written, params) { LivenError("no param `\($0)`") }) as? String ?? written
            if !pictures.contains(path) { pictures.append(path) }
        }
        for raw in try file.tables("shape") {
            var shape = raw.values
            if let like = try raw.string("like"), let base = try? Templates.resolve(like, in: templates, missing: { LivenError("") }) {
                shape = deepMerge(base, shape)
            }
            if let member = shape["cast-member"] as? String { holds.append((shape["id"] as? String ?? "", member)) }
        }
        self.name = name
        self.params = params.keys.sorted()
        self.pictures = pictures
        self.holds = holds
        self.about = values["about"] as? String
        self.label = values["label"] as? String
        self.category = values["category"] as? String
        self.height = Table.double(values["height"])
        self.drawn = Table.double(values["drawn"])
        self.forms = forms
        func names(_ key: String) -> [String] { (values[key] as? [String: Any])?.keys.sorted() ?? [] }
        // A member with a face has the part `eyes`, the group its face's eyes are in, as one that writes the group has.
        self.parts = values["face"] != nil ? Array(Set(names("group") + ["eyes"])).sorted() : names("group")
        self.poses = names("pose")
        self.marks = names("mark")
        let order = SetFile.viewOrder(in: text)
        self.views = order.filter { names("view").contains($0) } + names("view").filter { !order.contains($0) }
        self.setLine = (try? SetFile.read(values, member: name, order: order))??.line
        self.hazy = values["haze"] != nil
        self.skeletonJoints = ((values["group"] as? [String: Any]) ?? [:]).values.filter { (($0 as? [String: Any])?["joint"] as? [Any])?.count == 3 }.count
        self.ridesRoute = skeletonJoints > 0 && CastMemberFile.readsRoute(values)
        self.gestures = names("gesture")
        self.strides = ((values["gesture"] as? [String: Any]) ?? [:]).reduce(into: [:]) { out, g in
            if let stride = Table.double((g.value as? [String: Any])?["stride"]) { out[g.key] = stride }
        }
        self.face = (values["face"] as? [String: Any]).map { $0["set"] as? String ?? "" }
        self.material = values["material"] as? String
        self.partMaterials = ((values["group"] as? [String: Any]) ?? [:]).reduce(into: [:]) { out, g in
            if let m = (g.value as? [String: Any])?["material"] as? String { out[g.key] = m }
        }
        self.slots = names("slot").map { name in
            let size = ((values["slot"] as? [String: Any])?[name] as? [String: Any])?["size"] as? [Any] ?? []
            return Slot(name: name, size: size.compactMap { Table.double($0) })
        }
    }

    /// The line `liven check` prints of a cast member's rig, each kind it has named in turn, a gesture with its stride where
    /// it states one, and the face set it wears: `rig: parts head, arm-left; poses wave; gestures nod, walk (stride 60);
    /// slots screen (164 × 98); face neomod`.
    /// Nil for a cast member with no rig.
    public var rigLine: String? {
        func n(_ x: Double) -> String { x == x.rounded() ? String(Int(x)) : String(x) }
        var kinds: [String] = []
        if !parts.isEmpty { kinds.append("parts " + parts.joined(separator: ", ")) }
        if !poses.isEmpty { kinds.append("poses " + poses.joined(separator: ", ")) }
        if !gestures.isEmpty {
            kinds.append("gestures " + gestures.map { g in strides[g].map { "\(g) (stride \(n($0)))" } ?? g }.joined(separator: ", "))
        }
        if !slots.isEmpty {
            kinds.append("slots " + slots.map { s in s.size.count == 2 ? "\(s.name) (\(n(s.size[0])) × \(n(s.size[1])))" : s.name }.joined(separator: ", "))
        }
        if !holds.isEmpty { kinds.append("holds " + holds.map { "\($0.id) (\($0.member))" }.joined(separator: ", ")) }
        if skeletonJoints > 0 { kinds.append("skeleton: \(skeletonJoints) joints") }
        if let face { kinds.append(face.isEmpty ? "face" : "face \(face)") }
        return kinds.isEmpty ? nil : "rig: " + kinds.joined(separator: "; ")
    }

    /// The line `liven check` prints of what a cast member is made of, after its rig: its own material and each part's
    /// that names another, each with the chain it is found by in `style`, or in the materials laid under every style
    /// with none (`Style.materialChain`), `material: oak ← wood; parts crown leaf`, or `material: none` for a member
    /// that names none.
    public func materialLine(in style: Style? = nil) -> String {
        func said(_ name: String) -> String {
            (style?.materialChain(name) ?? Material.chain(name, in: [Style.underlayTables])).joined(separator: " ← ")
        }
        var line = "material: " + (material.map(said) ?? "none")
        if !partMaterials.isEmpty {
            line += "; parts " + partMaterials.keys.sorted().map { "\($0) \(said(partMaterials[$0]!))" }.joined(separator: ", ")
        }
        return line
    }

    /// Refuses a cast member file's top-level key that is none of `keys`, an `about` that is not a string, a `height` that
    /// is not a number above 0, `lines` other than `scale` or `frame`, and a form that is not one (`forms`).
    static func check(_ values: [String: Any], name: String) throws {
        for k in values.keys.sorted() where !keys.contains(k) {
            throw LivenError("cast member `\(name)`: `\(k)` is not a key here (known: \(keys.joined(separator: ", ")))")
        }
        if let about = values["about"], !(about is String) {
            throw LivenError("cast member `\(name)`: `about` is one line of text, in quotes")
        }
        if let category = values["category"], !((category as? String).map { !$0.isEmpty } ?? false) {
            throw LivenError("cast member `\(name)`: `category` is the word a list of cast members groups it under, in quotes")
        }
        if let label = values["label"], !((label as? String).map { !$0.isEmpty } ?? false) {
            throw LivenError("cast member `\(name)`: `label` is the word a use with `label = true` draws under it, in quotes")
        }
        if let height = values["height"], !((Table.double(height) ?? 0) > 0) {
            throw LivenError("cast member `\(name)`: `height` is the height in pixels it is drawn at, a number above 0")
        }
        if let mm = values["mm"], !((Table.double(mm) ?? 0) > 0) {
            throw LivenError("cast member `\(name)`: `mm` is how many pixels a millimeter is at its written size, a number above 0")
        }
        if let drawn = values["drawn"] {
            guard (Table.double(drawn) ?? 0) > 0 else {
                throw LivenError("cast member `\(name)`: `drawn` is the height in pixels a use with no `size` is drawn at, a number above 0")
            }
            guard values["height"] != nil else {
                throw LivenError("cast member `\(name)`: a cast member with `drawn` states its own `height`, the height its numbers are written for")
            }
        }
        if let lines = values["lines"], !["scale", "frame"].contains(lines as? String ?? "") {
            throw LivenError("cast member `\(name)`: `lines` is `scale`, its lines following the scale it is used at, or `frame`, their width in the frame's pixels")
        }
        _ = try forms(values, name: name)
    }

    /// One of a cast member's smaller forms: drawn in the place of its own shapes for a use under `under` px tall, designed
    /// at `height`.
    public struct Form: Equatable {
        public var name: String
        public var height: Double
        public var under: Double

        /// The height a use is drawn at to show this form at its own size: its `height`, or, where that is not under
        /// its `under`, just under the `under`, so a use takes this form.
        public var shown: Double { height < under ? height : under * 0.9 }
    }

    /// A cast member file's `[form.<name>]` tables, by name, each refused where it is not a form: a key other than
    /// `height`, `under` and `shape`, a `height` or `under` that is not a number above 0, no shape, or a file with
    /// forms that states no `height` of its own.
    static func forms(_ values: [String: Any], name: String) throws -> [Form] {
        guard let raw = values["form"] else { return [] }
        guard let all = raw as? [String: Any] else {
            throw LivenError("cast member `\(name)`: `form` is a table of the cast member's smaller forms, each `[form.<name>]`")
        }
        if !all.isEmpty, values["height"] == nil {
            throw LivenError("cast member `\(name)`: a cast member with forms states its own `height`, the height its full form is drawn at")
        }
        return try all.keys.sorted().map { f in
            let at = "form.\(f)"
            guard !f.contains("."), let t = all[f] as? [String: Any] else {
                throw LivenError("cast member `\(name)`: `\(at)` is a form: a table of `height`, `under` and its `[[\(at).shape]]`")
            }
            for k in t.keys.sorted() where !["height", "under", "shape"].contains(k) {
                throw LivenError("cast member `\(name)`: `\(at).\(k)` is not a key here (known: height, shape, under)")
            }
            guard let height = Table.double(t["height"]), height > 0 else {
                throw LivenError("cast member `\(name)`: `\(at).height` is the height in pixels the form is drawn at, a number above 0")
            }
            guard let under = Table.double(t["under"]), under > 0 else {
                throw LivenError("cast member `\(name)`: `\(at).under` is the height in pixels a use is under when it takes this form, a number above 0")
            }
            let shapes = t["shape"] as? [Any] ?? (t["shape"] is [String: Any] ? [t["shape"]!] : [])
            guard !shapes.isEmpty else {
                throw LivenError("cast member `\(name)`: `\(at)` has no `[[\(at).shape]]`: a form draws at least one shape")
            }
            return Form(name: f, height: height, under: under)
        }
    }

    /// How a cast member's lines are drawn: whether they follow the scale it is used at, and the height it is drawn at.
    struct Lines {
        var follows: Bool
        var height: Double?
    }

    /// What a cast member file's `lines` and `height` say; nil for a file that says neither, drawn as it always was.
    static func lines(_ values: [String: Any]) -> Lines? {
        let height = Table.double(values["height"])
        let follows = values["lines"] as? String == "scale"
        return follows || height != nil ? Lines(follows: follows, height: height) : nil
    }
}

/// A cast member is a saved group: a file `<name>.toml` holding `[params]` (names and their defaults), optional
/// `[template.*]` tables, and `[[shape]]` entries written in the cast member's own space. A scene uses one with a
/// `[[shape]]` entry that says `cast-member = "<name>"`; before the scene is read, that entry is replaced, where it
/// stands, by a group and the cast member's shapes as the group's children. So a cast member keeps its place in the draw order,
/// and everything a group can do (`at`, `fly`, `on`, `blink`, …) the use can say.
///
/// `with = { name = value }` on the use overrides params. In the cast member's templates and shapes a string that is
/// exactly `$name` becomes that param's value, with its type; `$name` among other text is replaced by the value
/// written out (`"$lit+0.15"`). A `$` not followed by a name is a `$`.
///
/// A `picture` in a cast member names its file from the cast member's folder, not the scene's, so a cast member and its pictures are
/// copied together and draw the same in every scene.
enum CastMembers {
    /// The text of the cast member `name` as a load finds it: the member drawn alone, then `props/` beside the
    /// scene, then beside a file the scene refers to, then the scene's style's cast and the fallback's. The scene's
    /// own of the name wins. `watched` is its file where the app watches it: a member beside the scene or of a
    /// library's style is, one carried in the engine's bundle is not, as a carried look has no file.
    static func text(of name: String, env: Env, cast: StyleCast) -> (text: String, watched: URL?)? {
        let url = (env.props ?? env.folder.appendingPathComponent("props")).appendingPathComponent("\(name).toml")
        if let alone = env.alone, alone.name == name { return (alone.text, nil) }
        if let read = try? String(contentsOf: url, encoding: .utf8) { return (read, url) }
        if let near = env.referred("props").map({ $0.appendingPathComponent("\(name).toml") }).first(where: { FileManager.default.fileExists(atPath: $0.path) }),
           let read = try? String(contentsOf: near, encoding: .utf8) {
            return (read, near)
        }
        if let member = cast.file(named: name), let read = try? String(contentsOf: member, encoding: .utf8) {
            return (read, StyleFolder.isCarried(member) ? nil : member)
        }
        return nil
    }

    /// What a use may say: the cast member, a name for its group, its params, the height it is drawn at, whether its label
    /// is drawn under it, its face's expression and setting, its head's setting, and a group's keys.
    static let useKeys = ["cast-member", "id", "with", "size", "label", "play", "expression", "face", "head", "shine"] + Scene.groupKeys
    /// What a cast member's shape may not say: places belong to the scene that uses it. Its `in` names one of its parts.
    /// A shape that says `cast-member` holds another member: a held use, expanded as a use is in the round after its holder's.
    static let refused = ["on", "tuck"]

    /// A cast member's own `id`, as the scene knows it: the use's name, a slash, and the id, so every use has its own.
    static func scoped(_ id: String, in group: String) -> String { "\(group)/\(id)" }

    /// Whether `text` reads the param `param` as `$param`, and not a longer name that starts with it.
    static func reads(_ text: String, param: String) -> Bool {
        var rest = Substring(text)
        while let r = rest.range(of: "$" + param) {
            let after = rest[r.upperBound...].first
            if after.map({ !($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }) ?? true { return true }
            rest = rest[r.upperBound...]
        }
        return false
    }

    /// A shape's `clip`, `trace`, `of`, moves' `along` and `physics.spring.to` that name one of the cast member's own ids,
    /// named as the scene knows them; and its `frame` and `physics.step` formulas read the names of its own use's cast member.
    static func scoping(_ shape: inout [String: Any], ids: Set<String>, group: String) {
        scopingNames(&shape, ids: ids, group: group)
        namespacing(&shape, group: group)
    }

    /// A thing's own `id`, and its `clip`, `trace`, `of`, `cast`, `onto`, `floor`, `route`, moves' `along` and
    /// `physics.spring.to` that name one of
    /// `ids`, named as the scene knows them: `<group>/<name>`. A movie's shot scopes its things' names this way
    /// before anything reads them, as a cast member's use does its shapes'.
    static func scopingNames(_ shape: inout [String: Any], ids: Set<String>, group: String) {
        // A name of one of `ids`, or a path into one, `<use>/<shape>`, as a floor inside a set is named.
        func scope(_ v: Any?) -> Any? {
            guard let s = v as? String else { return v }
            let head = s.split(separator: "/", maxSplits: 1).first.map(String.init) ?? s
            guard ids.contains(s) || ids.contains(head) else { return v }
            return scoped(s, in: group)
        }
        if let id = shape["id"] as? String { shape["id"] = scoped(id, in: group) }
        if shape["clip"] != nil { shape["clip"] = scope(shape["clip"]) }
        if shape["trace"] != nil { shape["trace"] = scope(shape["trace"]) }
        if let of = shape["of"] as? [Any] { shape["of"] = of.map { scope($0) ?? $0 } } else if shape["of"] is String { shape["of"] = scope(shape["of"]) }
        for key in ["cast", "onto", "floor", "route"] where shape[key] != nil { shape[key] = scope(shape[key]) }
        func along(_ m: Any) -> Any {
            guard var t = m as? [String: Any], t["along"] != nil else { return m }
            t["along"] = scope(t["along"])
            return t
        }
        if let m = shape["move"] as? [Any] { shape["move"] = m.map(along) } else if let m = shape["move"] { shape["move"] = along(m) }
        if var physics = shape["physics"] as? [String: Any], let spring = physics["spring"] {
            physics["spring"] = Physics.renamingSprings(spring) { scope($0) ?? $0 }
            shape["physics"] = physics
        }
    }

    /// A thing's `frame` and `physics.step` formulas, each made to read the names of `group`: a cast member's use's, or a
    /// movie's shot's.
    static func namespacing(_ shape: inout [String: Any], group: String) {
        func namespaced(_ formulas: [String: Any]) -> [String: Any] {
            formulas.mapValues { v -> Any in
                // A chain under `frame`: every link reads the names of the use's cast member.
                if let chain = v as? [Any] {
                    return chain.map { link -> Any in
                        guard var kept = link as? Bingo.Kept else { return link }
                        kept.namespace = group
                        return kept
                    }
                }
                guard var kept = v as? Bingo.Kept else { return v }
                kept.namespace = group
                return kept
            }
        }
        if var physics = shape["physics"] as? [String: Any] {
            if let step = physics["step"] as? [String: Any] { physics["step"] = namespaced(step) }
            shape["physics"] = physics
        }
        // A formula under `frame` reads the names of its own use's cast member.
        if let frame = shape["frame"] as? [String: Any] {
            shape["frame"] = namespaced(frame)
        }
        // A use's param that moves in time reads its formula's names where the use stands: a shot's, in a shot.
        if let with = shape["with"] as? [String: Any], with.values.contains(where: { $0 is Bingo.Kept }) {
            shape["with"] = namespaced(with)
        }
    }

    /// How a use's param that moves in time gets its value: a `with` formula worked out in each frame, or a rest
    /// value the use's gos ease it from.
    enum LiveParam {
        /// `point` says the member's default is a point, so the formula gives one; else a number.
        case formula(Bingo.Kept, point: Bool)
        case rest(Bingo.Value)
    }

    /// What a param's default is, said in a refusal, where it is not a number or a point and so cannot move in time;
    /// nil for one that can.
    static func unmovingKind(_ value: Any) -> String? {
        if value is Bool { return "true or false" }
        if Table.double(value) != nil { return nil }
        if let a = value as? [Any] {
            if a.count == 2, a.allSatisfy({ Table.double($0) != nil && !($0 is Bool) }) { return nil }
            return "a list"
        }
        if value is String { return "a word" }
        return "a table"
    }

    /// A value a param rests at, as a frame reads it: a number or a two-number point; nil for any other.
    static func liveValue(_ value: Any) -> Bingo.Value? {
        if value is Bool { return nil }
        if let d = Table.double(value) { return .number(d) }
        if let a = value as? [Any], a.count == 2, !a.contains(where: { $0 is Bool }), let x = Table.double(a[0]), let y = Table.double(a[1]) {
            return .point(x, y)
        }
        return nil
    }

    /// A `[[go]]` that names a use, as `expand` reads it before the gos are read: where the file writes it, the
    /// params it eases, and the pose it goes to.
    struct GoParams {
        var path: String
        var params: [String]
        var to: String?
        /// Where a refusal names a param it eases, before `.<name>`: for a held use, the holder's pose entry's
        /// `params` or the go's table under the held use's `id`; nil for the go's own `params`.
        var place: String? = nil
        /// The params it eases of each use its use holds, by the held use's `id`: a table-valued key of its `params`.
        var held: [String: [String]] = [:]
    }

    struct Expanded {
        /// The scene's shapes, each use replaced by its cast member's shapes.
        var shapes: [Table] = []
        /// One group per use, by name: the use's group keys.
        var groups: [String: Table] = [:]
        /// Which cast member each of those groups came from.
        var castMembers: [String: String] = [:]
        /// Beside each of `shapes`, its place among its cast member file's `[[shape]]` entries; nil for the scene's own.
        var indices: [Int?] = []
        /// Beside each of `shapes`, which copy it is of its own `each`: a scene's shape's as the scene's pass gave
        /// it, a cast member's shape's from the cast member file's `each`.
        var copies: [SceneLayout.Copy?] = []
        /// For a group a use made, which copy the use is of its own `each`, by the group's name.
        var groupCopies: [String: SceneLayout.Copy] = [:]
        /// For a group a use made, how its cast member's lines are drawn, by the group's name; none for a cast member that says
        /// neither `lines` nor `height`. Its `height` is the height of the form the use draws.
        var lines: [String: CastMemberFile.Lines] = [:]
        /// Beside each of `shapes`, the cast member's form it is a shape of; nil for the full form and the scene's own.
        var forms: [String?] = []
        /// Beside each of `shapes`, its place before `sortByZ` put the shapes in their draw order: the file's order,
        /// by which equal `z` is broken in every frame as at the load.
        var ranks: [Int] = []
        /// Each use's face, for a use whose cast member has one.
        var faces: [UseFace] = []
        /// Each use's head, for a use whose cast member has the part `head`.
        var heads: [UseHead] = []
        /// For each group a use's rig made, a part's, by the group's name: whose use it is and what it is.
        var rigs: [String: Rig] = [:]
        /// Each use's poses, for a use whose cast member has any.
        var poses: [UsePoses] = []
        /// Each use's set, by the use's name, for a use whose member has marks, views or haze.
        var sets: [String: SetFile] = [:]
        /// The plays asked of uses drawn in a smaller form, which rests: one line each for `liven check`'s note.
        var notes: [String] = []
        /// Each member's `bingo` block as written, in the order the members were read, for `BingoLint`.
        var bingoBlocks: [(what: String, text: String)] = []
        /// For a group a take made, the name it takes, by the group's name.
        var takes: [String: String] = [:]
        /// Every group unfolded from inside a take: a taken group's groups, and its cast member uses' groups.
        var taken: Set<String> = []
        /// The places among `shapes` of everything a take carried, which has no address in the scene.
        var takenShapes: Set<Int> = []
        /// For each diagram's group, its form, by the group's name.
        var diagramGroups: [String: String] = [:]
        /// The groups a diagram's form made, one a layer, which no file writes.
        var diagramParts: Set<String> = []
        /// The places among `shapes` of the parts a diagram's form laid out, which have no address in the scene.
        var diagramShapes: Set<Int> = []
        /// What each diagram left out, cut or drew past its budget: one line each for `liven check`'s note.
        var diagramNotes: [String] = []
        /// The things of a use a `hide` formula left out, each by its scoped name (`<use>/<part>` or `<use>/<id>`),
        /// with the place of the formula that left it out: nothing else of them was filled or worked out.
        var leftOut: [String: String] = [:]
        /// For each use with params that move in time, by its group's name: each such param and how it gets its value.
        var liveParams: [String: [String: LiveParam]] = [:]
        /// Every held use's group: a use a cast member's shape makes of another member, whose insides are addressed nowhere.
        var heldGroups: Set<String> = []
        /// For a held use whose holder is a movie's own use, by its group: its entry's address in its holder's file, which
        /// the member drawn alone edits it by.
        var heldEntries: [String: SceneFile.Address] = [:]
        /// The places among `shapes` of every shape a held use made, which have no address.
        var heldShapes: Set<Int> = []
        /// Each use of a member in depth, by the use's group: its skeleton, its parts in parent order (`SkeletonRig.swift`).
        var skeletons: [String: UseSkeleton] = [:]
    }

    /// `beats` are the scene's, which a cast member's formulas may name whether or not the scene itself uses Bingo.
    /// `copies` is beside `shapes` (or empty, for none): which copy each is of its own `each`, which the scene's
    /// pass has already copied out, so a use's copies arrive here as uses of their own.
    ///
    /// `groups` are the scene's own groups by name, as written: a use inside one that is scaled is drawn that much
    /// smaller or larger, which counts toward the height that chooses its form.
    ///
    /// `diagrams` are the scene's `[[diagram]]` entries, whose parts are put at the head of the shapes, beneath
    /// everything the scene writes.
    static func expand(_ shapes: [Table], copies: [SceneLayout.Copy?] = [], groups: [String: [String: Any]] = [:], env: Env, beats: [String: Double] = [:],
                       diagrams: [Table] = [], goParams: [String: [GoParams]] = [:], jaunt: Double? = nil) throws -> Expanded {
        let sceneBeats = beats
        // The jaunt the movie gives a thing that sets none, which a gesture's arithmetic reads: its top-level `jaunt`,
        // handed in, else its style's.
        let movieJaunt = jaunt ?? env.style.motion.jaunt
        // The exact text of each list of the movie's data a use takes by name, made once a load.
        let dataMarks = OSAllocatedUnfairLock(initialState: [String: String]())
        var out = Expanded()
        var shapes = shapes
        var copies = copies.isEmpty ? shapes.map { _ in nil } : copies
        for s in shapes { for k in internalShapeKeys where s.has(k) { throw LivenError("\(s.here(k)) is not a key here") } }
        // A take is its group and the things it takes, in its place, before the uses among them are expanded.
        var takenFrom: [Int?] = shapes.map { _ in nil }
        if shapes.contains(where: { $0.has("take") }) {
            (shapes, copies, takenFrom) = try unfoldTakes(shapes, copies: copies, into: &out, env: env)
            out.takenShapes = Set(takenFrom.indices.filter { takenFrom[$0] != nil })
        }
        var fromDiagram: [Bool] = shapes.map { _ in false }
        if !diagrams.isEmpty {
            let drawn = try Diagrams.unfold(diagrams, into: &out, env: env)
            shapes = drawn + shapes
            copies = drawn.map { _ in nil } + copies
            takenFrom = drawn.map { _ in nil } + takenFrom
            fromDiagram = drawn.map { _ in true } + fromDiagram
            out.takenShapes = Set(takenFrom.indices.filter { takenFrom[$0] != nil })
        }
        guard shapes.contains(where: { $0.has("cast-member") }) else {
            out.shapes = shapes
            out.indices = takenFrom
            out.forms = shapes.map { _ in nil }
            out.copies = copies
            out.diagramShapes = Set(fromDiagram.indices.filter { fromDiagram[$0] })
            return out
        }
        out.takenShapes = []
        let folder = env.props ?? env.folder.appendingPathComponent("props")
        // The catalogs and the shared names are made here, on the calling thread, so none is first made on a worker;
        // the shared program is read once, and listed among the sources where the merge reaches the first use that
        // asks for it, as the walk in entry order listed it.
        _ = env.catalog
        _ = env.behaviorCatalog
        _ = env.shared
        let sharedResult = Result { try env.shared.program() }
        // The cast a use's member is found in after the scene's own: the style's, then the fallback chain's.
        let cast = StyleCast(style: env.style)
        var readFiles: [String: [String: Any]] = [:]
        // For each cast member file that uses Bingo, its own `bingo` block, read once: a cast member's names are its own.
        var readPrograms: [String: Bingo.Program] = [:]
        // A block that reads the use's params (`$name`) is read for each use, with them filled in: the member's block
        // as written and the params it reads; each program it gave is kept in `memos`, by the member, the beats and
        // the text it was read from.
        var readOwnBlocks: [String: String] = [:]
        // Each such block with its comments taken out, once a member rather than once a use.
        var readOwnBare: [String: String] = [:]
        var readOwnBlockParams: [String: [String]] = [:]
        var uses: [String: Int] = [:]
        // Each member text read, numbered, and the name every key of a member's work is built from, `<name>@<id>`.
        // A load handed a memory takes the last load's work where the two read the same context, its member texts
        // numbered as that load numbered them, so a text both read keys the same work.
        let context = env.memory.map { _ in LoadContext(env: env) }
        let behind = context.flatMap { env.memory?.take($0) }
        var textIDs = behind.map { TextIDs(continuing: $0.textIDs) } ?? TextIDs()
        var readTexts: Set<String> = []
        var readKeys: [String: String] = [:]
        // Each member as the cache on disk names it, by its text's digest, and the part of every kept `let`'s name
        // there the load's context gives (`KeptDisk`); none where no cache is on.
        var readDiskKeys: [String: String] = [:]
        let diskContext = DiskCache.shared == nil || !env.sharesKept ? nil
            : KeptDisk.context((context ?? LoadContext(env: env)).text, alone: env.alone != nil)
        // What each shape entry, part and pose entry of a cast member made, by `MadeKey`, the params each entry
        // names, each own block's program and each face set, shared by every use and kept by the first to make it.
        let memos = ExpandMemos(behind: behind?.memos)
        /// Reads the cast member `name` for the first use that names it: its text found, parsed, upgraded and checked,
        /// its key and its own `bingo` block recorded, and the files it reads appended to `events`.
        func readMember(_ name: String, use: Table, beats: [String: Double], events: inout [SourceEvent]) throws {
            let url = folder.appendingPathComponent("\(name).toml")
            guard let found = CastMembers.text(of: name, env: env, cast: cast) else {
                throw LivenError("\(use.here("cast-member")): no cast member `\(name)` (looked for \(([url] + env.referred("props").map { $0.appendingPathComponent("\(name).toml") }).map(\.path).joined(separator: ", ")), and in the cast of style `\(env.style.name)` and its fallbacks: \(cast.names.joined(separator: ", ")))")
            }
            let text = found.text
            if let file = found.watched { events.append(.file(file)) }
            let values: [String: Any]
            do { values = try Upgrade.values(try TOML.parse(text)) } catch { throw LivenError("cast member `\(name)` (\(url.path)): \(error)") }
            try CastMemberFile.check(values, name: name)
            readFiles[name] = values
            if let block = values["bingo"] as? String { out.bingoBlocks.append(("cast member `\(name)`", block)) }
            readKeys[name] = "\(name)@\(textIDs.id(text))"
            readDiskKeys[name] = diskContext == nil ? readKeys[name]! : KeptDisk.member(name, text: text)
            readTexts.insert(text)
            if let block = values["bingo"] as? String, case let bare = Bingo.uncommented(block), bare.contains("$") {
                readOwnBlocks[name] = block
                readOwnBare[name] = bare
                readPrograms[name] = Bingo.Program()
                // The params the block reads, which count toward every entry's `MadeKey`.
                let runs = MadeKey.runs(in: bare)
                let params = (try? Table(values, path: "cast member \(name):").table("params"))?.values ?? [:]
                readOwnBlockParams[name] = params.keys.filter { k in runs.contains { $0.hasPrefix(k) } }.sorted()
            }
            if BingoValues.uses(values, catalog: env.catalog, standing: env.standing), readOwnBlocks[name] == nil {
                let own = try BingoValues.program(values, reserved: Set(beats.keys), file: "cast member `\(name)`")
                let shared = try sharedResult.get()
                events.append(.shared)
                readPrograms[name] = try own.over(shared, leaving: Set(beats.keys))
            }
        }
        /// What one use makes, on whichever thread runs it: everything the walk wrote into the expansion for the use,
        /// written into the use's own record, which the merge lays into the expansion in entry order. It reads what
        /// its round's prelude read, handed in as `reading`, and writes nothing any other use reads, but through `memos`.
        func body(_ p: Prepared, reading: Reading, into out: inout UseExpansion) throws {
            let files = reading.files, programs = reading.programs, ownBlocks = reading.ownBlocks, ownBare = reading.ownBare
            let ownBlockParams = reading.ownBlockParams, memberKeys = reading.memberKeys, groups = reading.groups
            let use = p.use, name = p.name, beats = p.beats, labeled = p.labeled
            // The member as every key of its work names it: its name and its text's id.
            let keyName = memberKeys[name]!
            /// The shared names, asked for here: listed among the sources where the merge reaches this point.
            func shared() throws -> Bingo.Program {
                let program = try sharedResult.get()
                out.sources.append(.shared)
                return program
            }
            // The program the use's formulas read: its member's, or for a member whose block reads the params, the
            // use's own. A list param is checked against the member's program as the prelude read it, never another
            // use's: an own block's names are checked once the use's program is made.
            var useProgram = programs[name]
            // The behaviors the use hands each part (`parts = true`), as written: a member that works nothing out of
            // its own reads them over the shared names alone.
            let handed = use.values[BingoValues.partsKey] as? [Any] ?? []
            if useProgram == nil, !handed.isEmpty { useProgram = try shared() }
            let file = Table(files[name]!, path: "cast member \(name):")
            // A held use its holder left out makes nothing: what is in it, its parts, slots, face and shapes, and the
            // uses it holds in turn, are left out for the same reason, so a name that reaches one says why.
            if let why = p.leftOut {
                let group = try use.string("id") ?? name
                let shapes = try file.tables("shape")
                let ids = Set(try shapes.compactMap { try $0.string("id") })
                let parts = try CastMembers.parts(of: file, name: name, taken: ids).map(\.name)
                let slots = try CastMembers.slots(of: file, name: name, parts: parts, ids: ids).map(\.name)
                for inside in ids.union(parts).union(slots).union(file.has("face") ? ["eyes"] : []) {
                    out.leftOut[CastMembers.scoped(inside, in: group)] = why
                }
                for (i, s) in shapes.enumerated() {
                    guard let member = try s.string("cast-member"), let id = try s.string("id"), !id.isEmpty else { continue }
                    out.held.append(RoundUse(table: Table(["cast-member": member, "id": CastMembers.scoped(id, in: group)], path: s.path),
                                             copy: nil, taken: p.taken, beats: beats, chain: p.chain + [name], holder: group,
                                             entry: i, leftOut: why))
                }
                return
            }

            var params = try file.table("params")?.values ?? [:]
            let have = params.keys.sorted().joined(separator: ", ")
            let with = try use.table("with")
            // The params this use moves in time, each with why: a `with` formula that reads the time. Only a number
            // or a point param moves; the member reads one as its hole `$name` in each frame.
            var moving: [String: String] = [:]
            var live: [String: LiveParam] = [:]
            if let with {
                for (k, v) in with.values {
                    guard let defaultValue = params[k] else {
                        throw LivenError("\(with.here(k)) is not a param of the cast member `\(name)` (it has: \(have.isEmpty ? "none" : have))")
                    }
                    if let kept = v as? Bingo.Kept {
                        if let kind = CastMembers.unmovingKind(defaultValue) {
                            throw LivenError("\(with.here(k)): the cast member's `\(k)` is \(kind), and only a number or a point param moves in time")
                        }
                        moving[k] = "`with.\(k)` is a formula of `t`"
                        live[k] = .formula(kept, point: defaultValue is [Any])
                        continue
                    }
                    params[k] = v
                }
            }
            // A go that names this use eases the params it names, and the params the pose it goes to sets (every
            // param a pose sets, for a go to `rest`), from where the use rests them. A param a go eases is a number or
            // a point the member has, and no `with` formula gives it.
            let useName = (try use.string("id")) ?? p.numbered ?? name
            let poseTables = (try file.table("pose"))?.values ?? [:]
            func poseParams(_ pose: String) -> [String] {
                ((poseTables[pose] as? [String: Any])?["params"] as? [String: Any])?.keys.sorted() ?? []
            }
            // A held use's holder hands it the gos that reach its params: its own gos to a pose that sets them, and
            // a table under the held use's `id` in a go's `params`, each named where the holder or the go writes it.
            for go in (goParams[useName] ?? []) + p.heldGoParams {
                let fromPose: [String: String] = go.to.map { to in
                    let poses = to == "rest" ? poseTables.keys.sorted() : [to]
                    var out: [String: String] = [:]
                    for pose in poses { for k in poseParams(pose) where out[k] == nil { out[k] = pose } }
                    return out
                } ?? [:]
                for k in Set(go.params).union(fromPose.keys).sorted() {
                    let own = go.params.contains(k)
                    let pose = fromPose[k] ?? ""
                    let place = own ? "`\(go.place ?? "\(go.path).params").\(k)`" : "`cast member \(name): pose.\(pose).params.\(k)`"
                    guard let defaultValue = try file.table("params")?.values[k] else {
                        throw LivenError("\(place) is not a param of the cast member `\(name)` (it has: \(have.isEmpty ? "none" : have))")
                    }
                    if let kind = CastMembers.unmovingKind(defaultValue) {
                        throw LivenError("\(place): the cast member's `\(k)` is \(kind), and only a number or a point param moves in time")
                    }
                    if case .formula? = live[k] {
                        if own { throw LivenError("\(place): `\(useName)`'s `\(k)` is given a formula by `with.\(k)`, so no go eases it") }
                        throw LivenError("`\(go.path)`: `\(useName)`'s `\(k)` is given a formula by `with.\(k)`, so no go to the pose `\(pose)`, which sets it, eases it")
                    }
                    guard live[k] == nil else { continue }
                    guard let rest = CastMembers.liveValue(params[k] as Any) else {
                        throw LivenError("\(place): the cast member's `\(k)` is \(defaultValue is [Any] ? "a point" : "a number"), and `\(useName)` gives it a value that is not")
                    }
                    moving[k] = own ? "`\(go.path)` eases it" : "the go to the pose `\(pose)` eases it"
                    live[k] = .rest(rest)
                }
            }
            // Each param a holder's pose sets of this held use is a number or a point param of the member's, of the
            // param's kind, whether or not a go goes to the pose.
            for posed in p.heldPosed {
                for k in posed.values.keys.sorted() {
                    let place = "`\(posed.place).\(k)`"
                    guard let defaultValue = try file.table("params")?.values[k] else {
                        throw LivenError("\(place) is not a param of the cast member `\(name)` (it has: \(have.isEmpty ? "none" : have))")
                    }
                    if let kind = CastMembers.unmovingKind(defaultValue) {
                        throw LivenError("\(place): the cast member's `\(k)` is \(kind), and only a number or a point param moves in time")
                    }
                    let point = defaultValue is [Any]
                    guard let value = CastMembers.liveValue(posed.values[k]!), (value.kind == "a point") == point else {
                        let gives = CastMembers.liveValue(posed.values[k]!)?.kind ?? "neither a number nor a point"
                        throw LivenError("\(place): the cast member's `\(k)` is \(point ? "a point" : "a number"), and this gives \(gives)")
                    }
                }
            }
            // A list param, its default a sample list of rows, words or points, takes the scene's data by name or a
            // list written in place, of the sample's kind; the cast member reads it by the param's name.
            var lists: [String: DataList] = [:]
            var listMarks: [String: String] = [:]
            for (k, sample) in try file.table("params")?.values ?? [:] {
                guard let kind = listKind(sample) else { continue }
                let place = with?.values[k] != nil ? with!.here(k) : "`cast member \(name): params.\(k)`"
                let path = with.map { $0.path.isEmpty ? k : "\($0.path).\(k)" } ?? "cast member \(name): params.\(k)"
                let list: DataList
                var named = ""
                if let s = params[k] as? String {
                    guard let found = env.data.lists[s] else {
                        let has = env.data.lists.keys.sorted().joined(separator: ", ")
                        throw LivenError("\(place) is `\(s)`, which is no data of the movie (\(has.isEmpty ? "it has none" : "it has: \(has)"))")
                    }
                    list = found
                    named = " names `\(s)`,"
                    listMarks[k] = dataMarks.withLock { marks in
                        if let mark = marks[s] { return mark }
                        let mark = found.mark
                        marks[s] = mark
                        return mark
                    }
                } else {
                    list = try DataList(array: params[k] as Any, path: path)
                    named = " is"
                }
                if let got = list.kind, got != kind {
                    throw LivenError("\(place)\(named) \(said(got)): the cast member's `\(k)` takes \(said(kind, plain: true))")
                }
                lists[k] = list
                params[k] = list.tomlValue
            }
            if let program = programs[name] {
                // A list param is read by its name, so no other name of the cast member may take it.
                for k in lists.keys.sorted() {
                    let taken: String? = Bingo.reserved.contains(k) ? "a name Bingo keeps"
                        : program.lets[k] != nil ? "a `let` the cast member reads"
                        : program.functions[k] != nil ? "a `fn` the cast member reads"
                        : beats[k] != nil ? "a beat" : nil
                    if let taken { throw LivenError("cast member `\(name)`: its param `\(k)` is a list, read by its name, and `\(k)` is \(taken)") }
                }
            }
            // Each param as the one filler takes it, read as it is written: a use's `with` reaches the cast member as
            // written, so a formula there is worked out where the cast member's value reads it, and a word escaped there
            // with `==` stays escaped.
            // A word a formula in the `with` gave is a word, as a data word is: in a cast member that works its own
            // formulas out it is escaped where it starts a text, so it is never read again as a formula, whatever it
            // starts with, and a formula reads it in quotes alone. A cast member that works nothing out reads nothing again.
            var alone = params.mapValues { Filler.Value.given($0) }
            var withRows = params.mapValues { Filler.Value.given($0, write: BingoValues.writtenField) }
            if let with, programs[name] != nil {
                for (k, v) in with.values where with.written[k] != nil && !(with.written[k] is [String: Any]) {
                    guard let s = v as? String else { continue }
                    let word = Filler.Value(plain: s, text: s, formula: nil, word: true, origin: "which \(with.here(k)) gave")
                    alone[k] = word
                    withRows[k] = word
                }
            }
            // A param that moves is filled as its hole under `frame` and in the block, and refused anywhere else.
            for (k, why) in moving {
                alone[k] = .moving(k, because: why)
                withRows[k] = alone[k]
            }
            /// The refusal of a param that moves read where the member reads it once, at `place`.
            func readOnce(_ place: String) -> (String, Filler.Value) -> Error {
                { k, v in
                    let key = place.split(separator: ".").last.map(String.init) ?? place
                    let who = (try? use.string("id")) ?? nil ?? p.numbered ?? name
                    return LivenError("`\(place)` reads `$\(k)`, which `\(who)` moves in time (\(v.live ?? "")): the cast member reads `\(key)` once, when the movie is read, so it cannot follow; read `$\(k)` under `frame` to make it follow")
                }
            }
            // A block that reads the use's params is the use's own: each `$name` filled as a formula's is, a number
            // or a point as written and a word in quotes, so its `let`s and `fn`s are worked out for this use. Two
            // uses with the same params read one program.
            var programKey = keyName
            var keptOrigin = KeptOrigin(member: keyName, disk: reading.diskKeys[name]!)
            if let block = ownBlocks[name] {
                let bare = ownBare[name]!
                // Read once for the member as a template, kept in `memos`, each use's values filled into the parsed
                // tree; where the template cannot give what the filled text gives, the text is filled and read for
                // the use, as it always was, so every refusal of a slip in it is the text's.
                let beatNames = beats.keys.sorted().joined(separator: ",")
                let templateKey = "\(keyName)\n\(beatNames)"
                let template: Bingo.Template?
                if let known = memos.template(templateKey) {
                    out.sources.append(.shared)
                    template = known
                } else {
                    template = memos.keep(template: Bingo.Template(block: block, params: Set(params.keys), reserved: Set(beats.keys),
                                                                   file: "cast member `\(name)`", shared: try shared(), leaving: Set(beats.keys)),
                                          for: templateKey)
                }
                let valuesKey = (ownBlockParams[name] ?? []).map { moving[$0] != nil ? "\($0)=~" : "\($0)=\(alone[$0]!.text)|\(alone[$0]!.word)" }.joined(separator: "\n")
                let program: Bingo.Program
                if let template, case let key = "template\n\(templateKey)\n\(valuesKey)",
                   let made = memos.ownProgram(key) ?? template.program(for: alone, live: Set(moving.keys)) {
                    program = memos.keep(ownProgram: made, for: key)
                    programKey = key
                    keptOrigin = KeptOrigin(member: keyName, disk: reading.diskKeys[name]!, template: template, key: templateKey)
                } else {
                    let lines = try bare.components(separatedBy: "\n").enumerated().map { n, line -> String in
                        guard line.contains("$") else { return line }
                        let place = "cast member \(name): bingo, line \(n + 1)"
                        return CastMembers.written(try Filler.fill(line, alone, formula: true, framed: true, live: readOnce(place), missing: { missing in
                            LivenError("`\(place)` asks for `$\(missing)`, which is not a param of the cast member `\(name)` (it has: \(have.isEmpty ? "none" : have))")
                        }, bare: { k, v in Filler.refusedWord(place, line.trimmingCharacters(in: .whitespaces), k, v) }))
                    }
                    let text = lines.joined(separator: "\n")
                    let key = "text\n\(keyName)\n\(beatNames)\n\(text)"
                    if let known = memos.ownProgram(key) {
                        // Another use made it, reading the shared names, which this use reads too.
                        out.sources.append(.shared)
                        program = known
                    } else {
                        let own = try BingoValues.program(["bingo": text], reserved: Set(beats.keys), file: "cast member `\(name)`", template: !moving.isEmpty)
                        program = memos.keep(ownProgram: try own.over(try shared(), leaving: Set(beats.keys)), for: key)
                    }
                    programKey = key
                    keptOrigin = KeptOrigin(text: key, disk: "text\n\(reading.diskKeys[name]!)\n\(beatNames)\n\(text)")
                }
                useProgram = program
                for k in lists.keys.sorted() where program.lets[k] != nil || program.functions[k] != nil {
                    throw LivenError("cast member `\(name)`: its param `\(k)` is a list, read by its name, and `\(k)` is a `\(program.lets[k] != nil ? "let" : "fn")` the cast member reads")
                }
            }
            /// `any` with each `$name` filled from the params, and from `fields` over them, a row's winning.
            /// `thing` says `any` is a shape's or a part's table, whose `frame` is read in each frame: a param that moves
            /// is left as its hole there (`framed`), and refused everywhere else. Decided by where the walk is, never
            /// by the place's text, which a part named `frame` would fool.
            func filled(_ any: Any, at place: String, fields: [String: Filler.Value] = [:], thing: Bool = false, framed: Bool = false) throws -> Any {
                if let d = any as? [String: Any] {
                    var o: [String: Any] = [:]
                    for (k, v) in d { o[k] = try filled(v, at: "\(place).\(k)", fields: fields, framed: framed || (thing && k == "frame")) }
                    return o
                }
                if let a = any as? [Any] { return try a.enumerated().map { try filled($1, at: "\(place)[\($0)]", fields: fields, framed: framed) } }
                guard let s = any as? String, s.contains("$") else { return any }
                if fields.isEmpty {
                    return try Filler.fill(s, alone, framed: framed, live: readOnce(place), missing: { missing in
                        LivenError("`\(place)` asks for `$\(missing)`, which is not a param of the cast member `\(name)` (it has: \(have.isEmpty ? "none" : have))")
                    }, bare: { k, v in Filler.refusedWord(place, s, k, v) })
                }
                let both = withRows.merging(fields) { _, row in row }
                return try Filler.fill(s, both, drawn: Filler.drawn(place), framed: framed, live: readOnce(place), missing: { missing in
                    LivenError("`\(place)` asks for `$\(missing)`, which is no field of the row and no param of the cast member `\(name)` (it has: \(both.keys.sorted().joined(separator: ", ")))")
                }, bare: { k, v in Filler.refusedWord(place, s, k, v) })
            }
            // What of this use an entry's work hangs on beside the params it names: the beats it reads. A use that
            // hands the member a list is worked out whole, since a formula reads a list by its name alone.
            // The light it stands under, its shot's or the movie's, and its own `shine`, count too: two uses under two
            // lights read two values of the light's names.
            let useLight = env.light(ofShot: CastMembers.outermost(of: use.values, in: groups).flatMap { env.shots?.shotIndex(ofGroup: $0) })
            let useShine = try use.number("shine")
            if let useShine, !(0...1).contains(useShine) {
                throw LivenError("\(use.here("shine")) is how strong a shine is on this use, from 0 to 1")
            }
            let lightMark = "light=\(useLight?.key ?? "panel")|shine=\(useShine.map { "\($0.bitPattern)" } ?? "")"
            let memoBeats = lists.isEmpty ? beats.keys.sorted().map { "\($0)=\(beats[$0]!.bitPattern)" }.joined(separator: ",") + "\n" + lightMark : nil
            // A param that moves is marked as moving, not by a value: uses that move the same params share the work.
            let paramMarks = memoBeats == nil ? [:] : alone.mapValues { $0.live != nil ? "~" : "\(MadeKey.mark($0.plain))\($0.word ? "w" : "")" }
            // Each param's part of a key, written once a use rather than once an entry.
            var paramParts: [String: String] = [:]
            for (k, mark) in paramMarks { paramParts[k] = "\(k)=\(mark)" }
            /// The key the work on `values`, the entry `entry` of this member, is kept under; nil where it is not kept.
            func memoKey(_ entry: String, _ values: [String: Any]) -> MadeKey? {
                guard let memoBeats else { return nil }
                let entry = "\(keyName)|\(entry)"
                let names: [String]
                if let known = memos.namedParams(entry) {
                    names = known
                } else {
                    let runs = MadeKey.runs(in: values)
                    // The params the member's own block reads count for every entry: an entry that calls a `fn` or
                    // reads a `let` of the block hangs on them though its own text names none.
                    names = Set(params.keys.filter { k in runs.contains { $0.hasPrefix(k) } }).union(ownBlockParams[name] ?? []).sorted()
                    memos.keep(namedParams: names, for: entry)
                }
                return MadeKey(entry: entry, beats: memoBeats, params: names.map { paramParts[$0] ?? "\($0)=" })
            }

            let group: String
            if let id = try use.string("id") {
                group = id
            } else {
                // Numbered by the prelude, among the uses of the member in entry order.
                group = p.numbered ?? name
            }
            if group.contains(".") { throw LivenError("\(use.here("id")) cannot have a dot, which `on` reads as the start of a part") }
            try out.claim(group, taken: "\(use.here("id")): `\(group)` is already a group's name or another shape's `id`")
            var block = Block(items: [], within: try use.string("in"), path: use.path)
            // The height the use is drawn at in the frame, where the scene says it: its `size`, or a cast member's `height`
            // times a use's one-number `scale`, times the scale of every group it is in as each stands at rest. It
            // chooses the form, among those whose `under` is above it the one with the smallest; none, the full form.
            let castMemberHeight = Table.double(files[name]!["height"])
            let asked = try use.number("size")
            if let size = asked {
                guard size > 0 else { throw LivenError("\(use.here("size")) is the height in pixels the use is drawn at, a number above 0") }
                if use.has("scale") || use.has("fit") {
                    throw LivenError("\(use.here("size")): a use's size is its height, and it sets the scale, so it cannot stand beside `\(use.has("scale") ? "scale" : "fit")`")
                }
                guard castMemberHeight != nil else {
                    throw LivenError("\(use.here("size")): the cast member `\(name)` states no `height`, so a size cannot set the scale it is drawn at")
                }
            }
            // A cast member that states `drawn` is drawn at that height by a use that gives no `size`: the use's own
            // `scale`, or 1, times that height over the cast member's own. A `fit` sets the scale itself.
            let standing = asked == nil && !use.has("fit") ? Table.double(files[name]!["drawn"]).flatMap { s in castMemberHeight.map { s / $0 } } ?? 1 : 1
            let size = asked ?? (standing != 1 && !use.has("scale") ? Table.double(files[name]!["drawn"]) : nil)
            let written = Table.double(use.values["scale"]).map { $0 * standing }
            let outer = CastMembers.outerScale(of: use.values, in: groups)
            let own = size ?? castMemberHeight.flatMap { h in (written ?? (outer == 1 ? nil : 1)).map { abs(h * $0) } }
            let drawnHeight = own.map { $0 * outer }
            let form = try drawnHeight.flatMap { h in try CastMemberFile.forms(files[name]!, name: name).filter { $0.under > h }.min { $0.under < $1.under } }
            let designHeight = form?.height ?? castMemberHeight
            var groupValues = use.values.filter { Scene.groupKeys.contains($0.key) }
            CastMembers.carryMemberKeys(files[name]!, into: &groupValues)
            // The scale the use is drawn at, from the height it asks for over the height its form is designed at.
            if let size, let designHeight {
                groupValues["scale"] = size / designHeight
            } else if let form, let castMemberHeight {
                groupValues["scale"] = (written ?? 1) * castMemberHeight / form.height
            } else if standing != 1 {
                if let written {
                    groupValues["scale"] = written
                } else if let two = use.values["scale"] as? [Any] {
                    groupValues["scale"] = two.map { Table.double($0).map { $0 * standing } ?? $0 }
                }
            }
            out.groups[group] = Table(groupValues, path: use.path, written: use.written)
            out.castMembers[group] = name
            if p.taken { out.taken.insert(group) }
            var lines = CastMemberFile.lines(files[name]!)
            lines?.height = designHeight
            if let lines { out.lines[group] = lines }
            if let copy = p.copy { out.groupCopies[group] = copy }

            let templates = try file.table("template")
            // A cast member's formulas see its own block, the scene's beats and the frame; drawn alone, a beat its host
            // did not supply reads as 0 and is noted, as a written beat is.
            let scope = useProgram.map { program in
                var scope = Bingo.Scope(program: program, beats: beats, frame: (env.width, env.height), missing: env.alone == nil ? nil : { beat in
                    env.miss(beat)
                    return 0
                }, lists: lists, style: env.style)
                // A cast member used in a movie's shot reads the shots' lengths as the scene does.
                scope.shots = env.shots?.lengths
                scope.light = useLight
                scope.shine = useShine
                // Its `let`s that cannot change are worked out once for the uses that read this program with these
                // beats and these lists, after every input they read is set. A list is keyed by its whole text and
                // never by its name in the movie's data: the kept tables are carried to the next load, whose data
                // may have changed under the same name.
                let listsMark = lists.keys.sorted().map { "\($0.utf8.count):\($0)=\(listMarks[$0] ?? lists[$0]!.mark)" }.joined(separator: "\n")
                let keptKey = programKey + "\n" + beats.keys.sorted().map { "\($0)=\(beats[$0]!.bitPattern)" }.joined(separator: ",") + "\n" + lightMark
                    + (lists.isEmpty ? "" : "\nlists\n" + listsMark)
                scope = memos.keptScope(scope, key: keptKey, origin: keptOrigin, program: program, sharing: env.sharesKept, workers: env.keptWorkers, flat: env.compiles,
                                        use: KeptUse(alone: alone, moving: Set(moving.keys), blockParams: ownBlockParams[name] ?? [], lists: lists, listMarks: listMarks),
                                        disk: diskContext)
                // Laid on after what uses share, which may differ between them: the params it moves, and whether it runs flat.
                scope.liveParams = Set(moving.keys)
                scope.flat = env.compiles
                return scope
            }
            if !live.isEmpty { out.liveParams[group] = live }
            // Its set, read from its values with its params filled, given back by the use's name and kept in no
            // entry's work.
            if SetFile.keys.contains(where: { file.has($0) }) {
                var raw: [String: Any] = [:]
                for k in SetFile.keys { if let v = file.values[k] { raw[k] = try filled(v, at: "\(name).\(k)") } }
                if let set = try SetFile.read(raw, member: name) { out.sets[group] = set }
            }
            // The cast member's parts: each a group of the use's, `<use>/<part>`, standing at its joint in the part it is
            // in, or in the use. Made in every form, so every address a scene writes resolves; in a smaller form
            // nothing is in them.
            let fullIds = Set(try file.tables("shape").compactMap { try $0.string("id") })
            // The ids of the members it holds, which its poses, gestures and its gos' `params` reach by name.
            let heldIds = Set(try file.tables("shape").filter { $0.has("cast-member") }.compactMap { try $0.string("id") })
            let parts = try CastMembers.parts(of: file, name: name, taken: fullIds)
            let partNames = parts.map(\.name)
            let posesWritten = try CastMembers.poses(of: file, name: name, parts: partNames, ids: fullIds, face: file.has("face"))
            let slots = try CastMembers.slots(of: file, name: name, parts: partNames, ids: fullIds)
            let gesturesWritten = try CastMembers.gestures(of: file, name: name, parts: partNames, ids: fullIds, face: file.has("face"))
            // The member's face: where its style's face set sits on it, and the setting it rests in.
            let face = try CastMembers.face(of: file, name: name, parts: partNames, slots: slots.map(\.name), ids: fullIds, params: params.keys.sorted()) { named in
                if let set = memos.faceSet(named ?? "") { return set }
                return memos.keep(faceSet: try FaceSet.find(named: named, style: env.style, styles: env.styles), for: named ?? "")
            }
            // What the sprite asks of its face and its head: its resting face is the member's, with its `expression`
            // and then its `face` laid over, and its head stands where the pose puts it, moved by its `head`.
            let expressionWritten = try use.string("expression")
            let faceWritten = try use.table("face")
            let headWritten = try use.table("head").map(HeadSetting.init)
            if face == nil, let key = ["expression", "face"].first(where: use.has) {
                throw LivenError("\(use.here(key)): the cast member `\(name)` has no `[face]`")
            }
            if headWritten != nil, !partNames.contains("head") {
                throw LivenError("\(use.here("head")): the cast member `\(name)` has no part `head`")
            }
            let faceRest = try face.map { f in
                try f.rest.applying(expression: expressionWritten.map { ($0, use.here("expression")) }, face: faceWritten, of: f,
                                    movie: env.expressions, castMember: name)
            }
            // A sprite drawn in a smaller form rests: what it asks of its face and head is noted and not shown.
            if let form {
                let asked = [expressionWritten.map { "its expression `\($0)`" }, faceWritten.map { _ in "its `face`" }, headWritten.map { _ in "its `head`" }]
                for what in asked.compactMap({ $0 }) {
                    out.notes.append("`\(use.path)`: `\(group)` is drawn in its `\(form.name)` form, so \(what) is not shown")
                }
            }
            // The parts a `hide` formula leaves out, worked out before anything else of them, and every part in one.
            var partsOut: [String: String] = [:]
            var partsShown: Set<String> = []
            if let scope {
                for p in parts {
                    let place = "\(p.table.path).hide"
                    guard let raw = p.table.values["hide"],
                          let hide = try BingoValues.hidden(try filled(raw, at: place), at: place, in: scope) else { continue }
                    if hide { partsOut[p.name] = place } else { partsShown.insert(p.name) }
                }
                var grew = !partsOut.isEmpty
                while grew {
                    grew = false
                    for p in parts where partsOut[p.name] == nil {
                        if let up = p.parent, let why = partsOut[up] {
                            partsOut[p.name] = why
                            grew = true
                        }
                    }
                }
                for (part, why) in partsOut { out.leftOut[CastMembers.scoped(part, in: group)] = why }
            }
            // The face goes with the part it is in.
            let faceOut = face?.part.flatMap { partsOut[$0] }
            if let faceOut { out.leftOut[CastMembers.scoped("eyes", in: group)] = faceOut }
            if partNames.contains("head"), partsOut["head"] == nil {
                out.heads.append(UseHead(use: group, castMember: name, form: form?.name, head: headWritten ?? HeadSetting()))
            }
            // The part each full-form shape with an `id` is in, which its pose entries' numbers are moved by.
            var shapeParts: [String: String] = [:]
            for raw in try file.tables("shape") {
                guard let id = try raw.string("id") else { continue }
                var values = raw.values
                if let like = try raw.string("like"), let base = try? Templates.resolve(like, in: templates, missing: { LivenError("") }) { values = deepMerge(base, values) }
                if let part = values["in"] as? String { shapeParts[id] = part }
            }
            var joints: [String: [Double]] = [:]
            var partTables: [(part: Part, values: [String: Any], written: [String: Any])] = []
            for p in parts where partsOut[p.name] == nil {
                let place = p.table.path
                // The behaviors handed to the part are what its work hangs on too: two uses that hand it different
                // ones never share it.
                let memoKey = memoKey("part|\(p.name)" + (handed.isEmpty ? "" : "|" + MadeKey.mark(handed)), p.table.values)
                if let memoKey, let known = memos.part(memoKey) {
                    joints[p.name] = try CastMembers.joint(known.values, at: place)
                    partTables.append((p, known.values, known.written))
                    out.sources += known.sources
                    continue
                }
                let sourcesBefore = out.sources.count
                try BingoValues.literal(p.table.values, at: place)
                var d = try filled(p.table.values, at: place, thing: true) as? [String: Any] ?? [:]
                if partsShown.contains(p.name) { d["hide"] = false }
                var w: [String: Any] = [:]
                if let scope {
                    var heard: [SourceEvent] = []
                    try BingoValues.keepBehaviors(&d, at: place, in: scope, env: env, beats: beats, group: true, handed: handed,
                                                  sharedProgram: { let program = try sharedResult.get(); heard.append(.shared); return program }, listSource: { heard.append(.behavior($0)) })
                    out.sources += heard
                    try BingoValues.keepFrame(&d, at: place, in: scope)
                    try BingoValues.keepClock(&d, at: place, in: scope)
                    try BingoValues.keepStep(&d, at: place, in: scope)
                    let (worked, written) = try BingoValues.evaluate(d, at: place, in: scope)
                    d = worked as! [String: Any]
                    w = written as? [String: Any] ?? [:]
                }
                joints[p.name] = try CastMembers.joint(d, at: place)
                partTables.append((p, d, w))
                if let memoKey { memos.keep(part: d, written: w, sources: Array(out.sources[sourcesBefore...]), for: memoKey) }
            }
            // The eyes of a face are a part: its shapes are written about the point between the eyes.
            if let face { joints["eyes"] = face.at }
            // A member whose parts give three-number joints is in depth: its parts stand at its use's origin for the
            // flat machinery, its shapes are not moved into their parts' spaces, and its skeleton is kept for the scene.
            var skeleton = try CastMembers.skeleton(of: partTables.map { ($0.part, $0.values) }, joints: joints, use: group, castMember: name)
            // Its reaches and looks, each filled for this use, its `frame` formulas kept in the use's scope and reading
            // the names of its cast member, as a part's are.
            func aimTables(_ key: String) throws -> [(name: String, path: String, values: [String: Any])] {
                guard let table = try file.table(key) else { return [] }
                return try table.values.keys.sorted().map { n in
                    let t = try table.require(n, try table.table(n))
                    var d = try filled(t.values, at: t.path, thing: true) as? [String: Any] ?? [:]
                    if let scope {
                        try BingoValues.keepFrame(&d, at: t.path, in: scope)
                        d = try BingoValues.evaluate(d, at: t.path, in: scope).0 as? [String: Any] ?? d
                    }
                    CastMembers.namespacing(&d, group: group)
                    return (n, t.path, d)
                }
            }
            try CastMembers.aims(reaches: try aimTables("reach"), looks: try aimTables("look"), into: &skeleton, castMember: name)
            if let skeleton {
                out.skeletons[group] = skeleton
                for k in joints.keys { joints[k] = [0, 0] }
                if let head = headWritten, head.by != [0, 0] {
                    throw LivenError("\(use.here("head")): the cast member `\(name)` is in depth, so its `head` turns its part and does not move it")
                }
            }
            // The cast member's shapes, each `each` copied out where it stands.
            var made: [Made] = []
            let entries = try form.map { try file.table("form")?.table($0.name)?.tables("shape") ?? [] } ?? file.tables("shape")
            for (i, raw) in entries.enumerated() {
                let place = "cast member \(name): \(form.map { "form.\($0.name)." } ?? "")shape[\(i)]"
                var values = raw.values
                if let like = try raw.string("like") {
                    let base = try Templates.resolve(like, in: templates) {
                        LivenError("`\(place).like` names the template `\(like)`, which the cast member's `[template]` does not have")
                    }
                    values = deepMerge(base, values)
                    values["like"] = nil
                }
                for k in refused where values[k] != nil {
                    throw LivenError("`\(place).\(k)` is not a key here: a cast member's shape cannot have `on` or `tuck`, which belong to the movie that uses it")
                }
                for k in internalShapeKeys where values[k] != nil { throw LivenError("`\(place).\(k)` is not a key here") }
                // A held use's `with` is worked out in the holder's scope, once: a param the holder moves in time is
                // handed down by a pose's or a go's `params`, never by a formula of it.
                if values["cast-member"] != nil, let handed = values["with"] as? [String: Any] {
                    for (k, v) in handed.sorted(by: { $0.key < $1.key }) {
                        guard let s = v as? String, s.contains("$") else { continue }
                        if let m = moving.keys.sorted().first(where: { CastMembers.reads(s, param: $0) }) {
                            let held = values["id"] as? String ?? "the held use"
                            throw LivenError("`\(place).with.\(k)` hands `$\(m)` down to `\(held)`, but `\(useName)` moves `\(m)` in time: hand a moving value down by a pose's or a go's `params` for `\(held)`")
                        }
                    }
                }
                // A shape in a part left out is left out with it, read no further. Asked before the memo, and never
                // kept there: whether its part is out hangs on the part's `hide`, whose params the entry need not name.
                if let part = values["in"] as? String, let why = partsOut[part] {
                    var gone: [String: Any] = [CastMembers.leftOutKey: why, "id": try filled(values["id"] ?? "", at: "\(place).id")]
                    if let held = values["cast-member"] { gone["cast-member"] = held }
                    made.append((i, place, gone, [:], nil))
                    continue
                }
                let memoKey = memoKey("shape|\(form?.name ?? "")|\(i)", values)
                if let memoKey, let known = memos.made(memoKey) {
                    made += known.made
                    out.sources += known.sources
                    continue
                }
                let madeBefore = made.count
                let sourcesBefore = out.sources.count
                if let part = values["in"] {
                    if form != nil { throw LivenError("`\(place).in`: a form has no parts; its shapes stand in the use") }
                    guard let part = part as? String, partNames.contains(part) else {
                        throw LivenError("`\(place).in` names `\(part)`, which is no part of the cast member `\(name)` (\(partNames.isEmpty ? "it has none" : "its parts: \(partNames.joined(separator: ", "))"))")
                    }
                }
                try BingoValues.literal(values, at: place)
                guard let scope else {
                    made.append((i, place, try filled(values, at: place, thing: true) as? [String: Any] ?? [:], [:], nil))
                    continue
                }
                // The `each` alone first: over a list, each copy is filled with its row's fields as well as the
                // params, which a fill of the whole shape by the params alone would refuse.
                var rest = values
                let repeats = try rest.removeValue(forKey: "each").map {
                    // `$rows` naming a list param is that list, read by its name: its fields keep the order they
                    // were written in, which the list's value, a dictionary a row, does not.
                    if let s = $0 as? String, s.hasPrefix("$"), lists[String(s.dropFirst())] != nil {
                        return try BingoValues.repeats(String(s.dropFirst()), at: "\(place).each", in: scope)
                    }
                    return try BingoValues.repeats(try filled($0, at: "\(place).each"), at: "\(place).each", in: scope)
                }
                // Filled once for every copy that is not over a list, on the first copy a `hide` formula shows.
                var whole: [String: Any]?
                for k in 0..<(repeats?.n ?? 1) {
                    var inner = scope
                    if let repeats { inner.each = (k, repeats.n) }
                    let row = repeats.flatMap { $0.list == nil ? nil : $0.values(k, source: "handed to the cast member `\(name)`") }
                    // A `hide` formula is worked out first, in the copy's scope: a copy it leaves out is filled no further.
                    var shown = false
                    if let raw = rest["hide"] {
                        let hidePlace = "\(place).hide"
                        let hideFilled = try row.map { try filled(raw, at: hidePlace, fields: $0) } ?? filled(raw, at: hidePlace)
                        if let hide = try BingoValues.hidden(hideFilled, at: hidePlace, in: inner) {
                            if hide {
                                var id = try rest["id"].map { try row.map { r in try filled(rest["id"]!, at: "\(place).id", fields: r) } ?? filled($0, at: "\(place).id") } as? String
                                if repeats != nil, let written = id { id = "\(written)-\(k + 1)" }
                                var gone: [String: Any] = [CastMembers.leftOutKey: hidePlace, "id": id ?? ""]
                                if let held = values["cast-member"] { gone["cast-member"] = held }
                                made.append((i, place, gone, [:], nil))
                                continue
                            }
                            shown = true
                        }
                    }
                    var d: [String: Any]
                    if let row {
                        d = try filled(rest, at: place, fields: row, thing: true) as? [String: Any] ?? [:]
                    } else {
                        if whole == nil { whole = try filled(rest, at: place, thing: true) as? [String: Any] ?? [:] }
                        d = whole!
                    }
                    if shown { d["hide"] = false }
                    var copy: SceneLayout.Copy?
                    if let repeats {
                        copy = SceneLayout.Copy(index: k, count: repeats.n, label: repeats.label(k))
                        if let id = d["id"] as? String { d["id"] = "\(id)-\(k + 1)" }
                    }
                    var heard: [SourceEvent] = []
                    // A held use is a group, as a movie's use is, and its `with` formulas of `t` move its params.
                    try BingoValues.keepBehaviors(&d, at: place, in: inner, env: env, beats: beats, group: d["cast-member"] != nil,
                                                  sharedProgram: { let program = try sharedResult.get(); heard.append(.shared); return program }, listSource: { heard.append(.behavior($0)) })
                    out.sources += heard
                    try BingoValues.keepWith(&d, at: place, in: inner)
                    try BingoValues.keepFrame(&d, at: place, in: inner)
                    try BingoValues.keepClock(&d, at: place, in: inner)
                    try BingoValues.keepStep(&d, at: place, in: inner)
                    let (worked, w) = try BingoValues.evaluate(d, at: place, in: inner)
                    made.append((i, place, try BingoValues.surfaced(worked as! [String: Any], at: place, in: inner), w as? [String: Any] ?? [:], copy))
                }
                if made.count > BingoValues.tablesCap { throw LivenError("cast member `\(name)`: its `each` makes more than 10,000 shapes: a file makes at most 10,000") }
                if let memoKey { memos.keep(made: Array(made[madeBefore...]), sources: Array(out.sources[sourcesBefore...]), for: memoKey) }
            }
            // The cast member's own ids, copies' among them, which its shapes' `clip`, `of` and `along` may name.
            // A shape whose `shed_below` is above the height the use is drawn at is left out of it.
            var kept: [Made] = []
            var shed: [String: String] = [:]
            // Where each shape left out would have stood among those kept, which a face placed by it still stands at.
            var shedAt: [String: Int] = [:]
            // The ids a `hide` formula left out, each with the place of its formula, refused where a name reaches one.
            var hiddenIds: [String: String] = [:]
            for var m in made {
                if let why = m.values[CastMembers.leftOutKey] as? String {
                    if let id = m.values["id"] as? String, !id.isEmpty {
                        hiddenIds[id] = why
                        shedAt[id] = kept.count
                        out.leftOut[CastMembers.scoped(id, in: group)] = why
                        // A held use left out is still read in the next round, which makes nothing of it but the
                        // names of what is in it, each left out for the same reason.
                        if let member = m.values["cast-member"] as? String {
                            out.held.append(RoundUse(table: Table(["cast-member": member, "id": CastMembers.scoped(id, in: group)], path: m.place),
                                                     copy: nil, taken: p.taken, beats: beats, chain: p.chain + [name], holder: group,
                                                     entry: m.index, leftOut: why))
                        }
                    }
                    continue
                }
                if let below = m.values.removeValue(forKey: "shed_below") {
                    guard let below = Table.double(below), below > 0 else {
                        throw LivenError("`\(m.place).shed_below` is the height in pixels a use is under when the shape is left out of it, a number above 0")
                    }
                    if let h = drawnHeight, h < below {
                        if let id = m.values["id"] as? String {
                            shed[id] = m.place
                            shedAt[id] = kept.count
                        }
                        continue
                    }
                }
                kept.append(m)
            }
            // The face's shapes, among the full form's at the face's places: each run of its parts just after the
            // shape it names, or just before, else after the last. No file addresses them. A smaller form has none.
            if let face, let faceRest, form == nil, faceOut == nil {
                let shapes = try CastMembers.faceShapes(face, setting: faceRest, use: group).map { thing, family, values in
                    let place = CastMembers.facePlace(name, thing)
                    return (family: family, shape: (index: Int?.none, place: place, values: try filled(values, at: place) as? [String: Any] ?? [:], written: [String: Any](), copy: SceneLayout.Copy?.none))
                }
                var runs: [(index: Int, order: Int, families: [String])] = []
                for (order, run) in face.runs.enumerated() {
                    guard let id = run.id else {
                        runs.append((kept.count, order, run.families))
                        continue
                    }
                    let named = kept.indices.filter { n in
                        guard let own = kept[n].values["id"] as? String else { return false }
                        return own == id || kept[n].copy.map { own == "\(id)-\($0.index + 1)" } ?? false
                    }
                    guard let first = named.first, let last = named.last else {
                        // A shape too fine for this size is left out, and the face keeps the place it gave.
                        guard let at = shedAt[id] else {
                            throw LivenError("\(face.table.here(run.after ? "after" : "before")) names `\(id)`, which no shape of the full form has as its `id`")
                        }
                        runs.append((at, order, run.families))
                        continue
                    }
                    runs.append((run.after ? last + 1 : first, order, run.families))
                }
                // The later place first, so an earlier one stays where it was counted.
                for run in runs.sorted(by: { ($0.index, $0.order) > ($1.index, $1.order) }) {
                    kept.insert(contentsOf: shapes.filter { run.families.contains($0.family) }.map(\.shape), at: run.index)
                }
            }
            for m in kept {
                var named: [String] = [m.values["clip"], m.values["trace"], m.values["cast"], m.values["onto"], m.values["floor"]].compactMap { $0 as? String }
                named += (m.values["of"] as? [Any] ?? [m.values["of"] as Any]).compactMap { $0 as? String }
                let moves = m.values["move"] as? [Any] ?? (m.values["move"].map { [$0] } ?? [])
                named += moves.compactMap { ($0 as? [String: Any])?["along"] as? String }
                if let id = named.first(where: { shed[$0] != nil }) {
                    throw LivenError("`\(m.place)` names `\(id)`, the shape `\(shed[id]!)`, which its `shed_below` leaves out of a use \(CastMembers.written(drawnHeight!)) px tall")
                }
                if let id = named.first(where: { hiddenIds[$0] != nil }) {
                    throw LivenError("`\(m.place)` names `\(id)`, which is left out by its `hide` formula, `\(hiddenIds[id]!)`")
                }
            }
            let ids = Set(kept.compactMap { $0.values["id"] as? String })
            // A part's own keys are its group's; its joint is where it stands in the part it is in, and its moves'
            // `to` are written in the cast member's space, as its joint is.
            let names = ids.union(partNames.filter { partsOut[$0] == nil }).union(face == nil || faceOut != nil ? [] : ["eyes"])
            // The use's plays: each copies its gesture's accents onto the things they move, at the play's time and
            // `count` times a span apart, after the accents the cast member wrote there. A smaller form rests, so its plays
            // are noted and dropped.
            // The jaunt and the material of a thing a gesture's entry names, which the entry's arithmetic reads: its
            // own, else its part's and the parts' above it, else the use's (the member's material where the use
            // names none), else the nearest movie group's above the use, else the movie's jaunt and no material. It
            // is what the scene resolves for the same thing (`Scene.resolveJaunts`, `resolveMaterials`).
            func thingChain(_ thing: String) -> (chain: [[String: Any]], own: Bool) {
                var chain: [[String: Any]] = []
                var part: String?
                var own = true
                if let t = partTables.first(where: { $0.part.name == thing }) {
                    chain.append(t.values)
                    part = t.part.parent
                } else if let s = kept.first(where: { $0.values["id"] as? String == thing }) {
                    chain.append(s.values)
                    part = shapeParts[thing]
                } else if let f = face, CastMembers.faceNames.contains(thing) {
                    part = f.part
                    own = false
                } else {
                    part = shapeParts[thing]
                    own = false
                }
                var seen: Set<String> = []
                while let name = part, seen.insert(name).inserted {
                    if let t = partTables.first(where: { $0.part.name == name }) { chain.append(t.values) }
                    part = parts.first { $0.name == name }?.parent
                }
                chain.append(groupValues)
                var up = use.values["in"] as? String
                seen = []
                while let name = up, let g = groups[name], seen.insert(name).inserted {
                    chain.append(g)
                    up = g["in"] as? String
                }
                return (chain, own)
            }
            func thingJaunt(_ thing: String) -> Double {
                thingChain(thing).chain.lazy.compactMap { Table.double($0["jaunt"]) }.first ?? movieJaunt
            }
            func thingMaterial(_ thing: String) -> Material {
                let (chain, own) = thingChain(thing)
                var material = chain.lazy.compactMap { $0["material"] as? String }.first.flatMap { env.style.material($0) } ?? Material.neutral
                // A number its own `physics` writes comes first, as `material('key')` reads it in a frame.
                if own, let physics = chain.first?["physics"] as? [String: Any] {
                    if let mass = Table.double(physics["mass"]), mass > 0 { material.weight = mass }
                    if let b = Table.double(physics["bounce"]) { material.bounce = b }
                    if let f = Table.double(physics["friction"]) { material.friction = f }
                }
                return material
            }
            var played: [String: [[String: Any]]] = [:]
            if let play = use.values["play"] {
                let list: [Any] = play as? [Any] ?? [play]
                let known = gesturesWritten.map(\.name)
                var made = 0
                for (i, p) in list.enumerated() {
                    let here = play is [Any] ? "\(use.path).play[\(i)]" : "\(use.path).play"
                    guard let d = p as? [String: Any] else {
                        throw LivenError("`\(here)` is a table of `gesture`, `at` and `count`, or a list of them")
                    }
                    let c = Table(d, path: here)
                    try c.only(["gesture", "at", "count"])
                    guard let g = try c.string("gesture") else { throw LivenError("`\(here)` needs `gesture`, the name of one of the cast member's gestures") }
                    guard let written = gesturesWritten.first(where: { $0.name == g }) else {
                        throw LivenError("\(c.here("gesture")) names `\(g)`, which is no gesture of the cast member `\(name)` (\(known.isEmpty ? "it has none" : "there are: \(known.joined(separator: ", "))"))")
                    }
                    let count = try c.number("count", or: 1)
                    guard count == count.rounded(), (1...100).contains(count) else { throw LivenError("\(c.here("count")) is a whole number from 1 to 100") }
                    let at: Double
                    if let s = d["at"] as? String {
                        at = try Scene.seconds(s, beats: beats, env: env, at: c.here("at"))
                    } else {
                        at = try c.require("at", try c.number("at"))
                    }
                    if let form {
                        out.notes.append("`\(here)`: `\(group)` is drawn in its `\(form.name)` form, so its play of `\(g)` moves nothing")
                        continue
                    }
                    let place = written.table.path
                    try BingoValues.literal(written.table.values, at: place)
                    var v = try filled(written.table.values, at: place) as? [String: Any] ?? [:]
                    // Each entry's arithmetic is worked out for the thing it is on: `jaunt()` its jaunt and
                    // `material('key')` its material's number, as a named move's acts read their thing's. A copy of
                    // the scope carries them, made only for an entry that writes arithmetic.
                    var arithmetic: [String: Any] = [:]
                    if let scope {
                        for key in v.keys.sorted() {
                            var own = scope
                            if !CastMembers.gestureOwnKeys.contains(key), CastMembers.holdsArithmetic(v[key]!) {
                                own.jaunt = thingJaunt(key)
                                own.material = thingMaterial(key)
                            }
                            let (worked, w) = try BingoValues.evaluate(v[key]!, at: "\(place).\(key)", in: own)
                            v[key] = worked
                            if let w { arithmetic[key] = w }
                        }
                    }
                    let (accents, span) = try CastMembers.gestureAccents(v, at: place, move: env.style.motion.move, parts: Set(partNames + (face == nil ? [] : ["eyes"])).union(heldIds), arithmetic: arithmetic)
                    for k in 0..<Int(count) {
                        for thing in accents.keys.sorted() {
                            for a in accents[thing]! {
                                var a = a
                                a["at"] = at + Double(k) * span + (Table.double(a["at"]) ?? 0)
                                played[thing, default: []].append(a)
                            }
                        }
                    }
                    made += Int(count) * accents.values.reduce(0) { $0 + $1.count }
                    if made > 10_000 { throw LivenError("\(use.here("play")) makes more than 10,000 accents: a use's plays make at most 10,000") }
                }
            }
            // A gesture that names `lids` or `brows` plays on both sides of the face.
            if face != nil {
                for (both, sides) in CastMembers.faceSides {
                    guard let more = played.removeValue(forKey: both) else { continue }
                    for side in sides { played[side, default: []] += more }
                }
            }
            for (p, values, written) in partTables {
                let up = p.parent.flatMap { joints[$0] } ?? [0, 0]
                let j = joints[p.name]!
                var g = CastMembers.shifted(values, by: up, shape: false)
                g["joint"] = nil
                g["at"] = [j[0] - up[0], j[1] - up[1]]
                // The sprite's `head` is added to the part's own tilt and place.
                if p.name == "head", form == nil, let head = headWritten {
                    if head.tilt != 0 {
                        if let written = g["tilt"], Table.double(written) == nil {
                            throw LivenError("\(use.here("head")): the cast member `\(name)`'s part `head` turns by a formula, so a `head` tilt cannot be added to it")
                        }
                        if (g["frame"] as? [String: Any])?["tilt"] != nil {
                            throw LivenError("\(use.here("head")): the cast member `\(name)`'s part `head` turns by a `frame` formula, so a `head` tilt cannot be added to it")
                        }
                        g["tilt"] = (Table.double(g["tilt"]) ?? 0) + head.tilt
                    }
                    g["at"] = [j[0] - up[0] + head.by[0], j[1] - up[1] + head.by[1]]
                }
                g["in"] = p.parent.map { CastMembers.scoped($0, in: group) } ?? group
                if let more = played[p.name] { g["accent"] = CastMembers.appended(g["accent"], more) }
                CastMembers.scoping(&g, ids: names, group: group)
                let partGroup = CastMembers.scoped(p.name, in: group)
                try out.claim(partGroup, taken: "`\(p.table.path)`: `\(partGroup)` is already a group's name or another shape's `id`")
                out.groups[partGroup] = Table(g, path: p.table.path, written: written)
                out.rigs[partGroup] = Rig(use: group, castMember: name, role: .part(p.name))
                if let lines { out.lines[partGroup] = lines }
            }
            // The face's eyes: a group at the point between them, in the face's part, made in every form as a part's
            // is, so `blink` and a gaze have one thing to move.
            if let face, let faceRest, faceOut == nil {
                var g = CastMembers.eyesGroup(face, setting: form == nil ? faceRest : FaceSetting(), joint: face.part.flatMap { joints[$0] } ?? [0, 0])
                g["in"] = face.part.map { CastMembers.scoped($0, in: group) } ?? group
                if let more = played["eyes"] { g["accent"] = more }
                let eyes = CastMembers.scoped("eyes", in: group)
                try out.claim(eyes, taken: "`\(face.table.path)`: `\(eyes)` is already a group's name or another shape's `id`")
                out.groups[eyes] = Table(g, path: face.table.path)
                out.rigs[eyes] = Rig(use: group, castMember: name, role: .part("eyes"))
                if let lines { out.lines[eyes] = lines }
                out.faces.append(UseFace(use: group, castMember: name, form: form?.name, face: face, rest: faceRest, head: headWritten ?? HeadSetting(),
                                         expression: expressionWritten, written: faceWritten?.values, headWritten: headWritten,
                                         movie: env.expressions))
            }
            // The use's poses: each entry filled and worked out as the thing it names is, and moved into the space
            // that thing's `at` is written in. A smaller form rests, so its poses keep their names and nothing else;
            // a shape `shed_below` leaves out is not posed.
            // The params each pose sets of each held use, by the held use's `id` and the pose, where the pose writes them.
            var heldPoseParams: [String: [String: (place: String, values: [String: Any])]] = [:]
            if !posesWritten.isEmpty {
                // A shape repeated by `each` is posed by the `id` it was written with: each of its copies is given
                // the entry, as a gesture's accents are.
                var copiesOf: [String: [String]] = [:]
                for m in kept {
                    guard let c = m.copy, let id = m.values["id"] as? String, id.hasSuffix("-\(c.index + 1)") else { continue }
                    copiesOf[String(id.dropLast("-\(c.index + 1)".count)), default: []].append(id)
                }
                func posed(_ key: String) -> [String] {
                    if partsOut[key] != nil { return [] }
                    if partNames.contains(key) || ids.contains(key) { return [key] }
                    return copiesOf[key] ?? []
                }
                var poses: [String: UsePoses.Pose] = [:]
                for (pose, t) in posesWritten {
                    var entries: [String: Table] = [:]
                    var held: [String: [String: Bingo.Value]] = [:]
                    for key in t.values.keys.sorted() where key != "order" && key != "params" && form == nil && !posed(key).isEmpty {
                        let place = "\(t.path).\(key)"
                        var raw = t.values[key] as? [String: Any] ?? [:]
                        // An entry for a held use may set its params, filled and worked out in this use's scope; the rest
                        // of the entry moves the held use's group, as a part's entry moves the part.
                        if heldIds.contains(key), let given = raw.removeValue(forKey: "params") {
                            let here = "cast member \(name): pose.\(pose).\(key).params"
                            guard let given = given as? [String: Any] else {
                                throw LivenError("`\(here)` is a table of the params the pose sets of `\(key)`, each to a number or a point")
                            }
                            try BingoValues.literal(given, at: here)
                            var v = try filled(given, at: here) as? [String: Any] ?? [:]
                            if let scope { v = try BingoValues.evaluate(v, at: here, in: scope).value as? [String: Any] ?? v }
                            heldPoseParams[key, default: [:]][pose] = (here, v)
                            held[CastMembers.scoped(key, in: group)] = v.compactMapValues { CastMembers.liveValue($0) }
                            if raw.isEmpty { continue }
                        }
                        let memoKey = memoKey("pose|\(pose)|\(key)", raw)
                        var v: [String: Any]
                        if let memoKey, let known = memos.pose(memoKey) {
                            v = known
                        } else {
                            try BingoValues.literal(raw, at: place)
                            v = try filled(raw, at: place) as? [String: Any] ?? [:]
                            if let scope { v = try BingoValues.evaluate(v, at: place, in: scope).value as? [String: Any] ?? v }
                            if let memoKey { memos.keep(pose: v, for: memoKey) }
                        }
                        if let part = parts.first(where: { $0.name == key }) {
                            v = CastMembers.shifted(v, by: part.parent.flatMap { joints[$0] } ?? [0, 0], shape: false)
                        } else if let part = shapeParts[key] {
                            v = CastMembers.shifted(v, by: joints[part]!, shape: true)
                        }
                        for thing in posed(key) { entries[CastMembers.scoped(thing, in: group)] = Table(v, path: place) }
                    }
                    // The params it sets, filled and worked out as its entries are: each a number or a point param of
                    // the member's, of the param's kind, and never one this use moves.
                    var posedParams: [String: Bingo.Value] = [:]
                    if let raw = t.values["params"] as? [String: Any] {
                        let place = "\(t.path).params"
                        try BingoValues.literal(raw, at: place)
                        var v = try filled(raw, at: place) as? [String: Any] ?? [:]
                        if let scope { v = try BingoValues.evaluate(v, at: place, in: scope).value as? [String: Any] ?? v }
                        let defaults = try file.table("params")?.values ?? [:]
                        for k in v.keys.sorted() {
                            let here = "`\(place).\(k)`"
                            guard let defaultValue = defaults[k] else {
                                throw LivenError("\(here) is not a param of the cast member `\(name)` (it has: \(have.isEmpty ? "none" : have))")
                            }
                            if let kind = CastMembers.unmovingKind(defaultValue) {
                                throw LivenError("\(here): the cast member's `\(k)` is \(kind), and only a number or a point param moves in time")
                            }
                            let point = defaultValue is [Any]
                            guard let value = CastMembers.liveValue(v[k]!), (value.kind == "a point") == point else {
                                let gives = CastMembers.liveValue(v[k]!)?.kind ?? "neither a number nor a point"
                                throw LivenError("\(here): the cast member's `\(k)` is \(point ? "a point" : "a number"), and this gives \(gives)")
                            }
                            posedParams[k] = value
                        }
                    }
                    let order = (t.values["order"] as? [String] ?? []).flatMap(posed).map { CastMembers.scoped($0, in: group) }.filter { entries[$0] != nil }
                    poses[pose] = UsePoses.Pose(entries: entries, order: form == nil ? order : [],
                                                params: form == nil ? posedParams : [:], held: form == nil ? held : [:])
                }
                out.poses.append(UsePoses(use: group, castMember: name, form: form?.name, poses: poses,
                                          parts: parts.filter { partsOut[$0.name] == nil }.map { p in
                                              (CastMembers.scoped(p.name, in: group), p.parent.map { CastMembers.scoped($0, in: group) })
                                          }))
            }
            // The cast member's slots: each a group of the use's at its place, in its part or the use, clipped by one of the
            // cast member's shapes where it says so. In a smaller form it is there and shows nothing.
            for s in slots {
                // A slot in a part left out is left out with it.
                if let part = s.part, let why = partsOut[part] {
                    out.leftOut[CastMembers.scoped(s.name, in: group)] = why
                    continue
                }
                for id in [s.clip, s.after, s.before].compactMap({ $0 }) where form == nil && shed[id] != nil {
                    throw LivenError("`\(s.table.path)` names `\(id)`, the shape `\(shed[id]!)`, which its `shed_below` leaves out of a use \(CastMembers.written(drawnHeight!)) px tall")
                }
                for id in [s.clip, s.after, s.before].compactMap({ $0 }) where form == nil && hiddenIds[id] != nil {
                    throw LivenError("`\(s.table.path)` names `\(id)`, which is left out by its `hide` formula, `\(hiddenIds[id]!)`")
                }
                let j = s.part.flatMap { joints[$0] } ?? [0, 0]
                var g: [String: Any] = ["at": [s.at[0] - j[0], s.at[1] - j[1]], "in": s.part.map { CastMembers.scoped($0, in: group) } ?? group]
                if form != nil { g["opacity"] = 0.0 } else if let clip = s.clip { g["clip"] = CastMembers.scoped(clip, in: group) }
                let slotGroup = CastMembers.scoped(s.name, in: group)
                try out.claim(slotGroup, taken: "`\(s.table.path)`: `\(slotGroup)` is already a group's name or another shape's `id`")
                out.groups[slotGroup] = Table(g, path: s.table.path)
                out.rigs[slotGroup] = Rig(use: group, castMember: name, role: .slot(s.name))
            }
            // Where each slot stands among the use's shapes: just after or before the shape it names, else after
            // the last; a smaller form's, after its last.
            var placed: Set<String> = []
            for s in slots where s.part.map({ partsOut[$0] != nil }) ?? false { placed.insert(s.name) }
            func place(_ s: Slot) {
                block.items.append(.slot(CastMembers.scoped(s.name, in: group)))
                placed.insert(s.name)
            }
            // The gos that reach each held use's params: a go to a pose that sets them (every such pose, for a go to
            // `rest`), and a table under the held use's `id` in a go's `params`, which must name a held use.
            var heldGos: [String: [GoParams]] = [:]
            for go in goParams[useName] ?? [] {
                for k in go.held.keys.sorted() {
                    guard heldIds.contains(k) else {
                        throw LivenError("`\(go.path).params.\(k)` is a table, which names a held use, and `\(useName)` holds none called `\(k)`"
                                         + " (it holds: \(heldIds.isEmpty ? "none" : heldIds.sorted().joined(separator: ", ")))")
                    }
                    heldGos[k, default: []].append(GoParams(path: go.path, params: go.held[k]!, to: nil, place: "\(go.path).params.\(k)"))
                }
                guard let to = go.to else { continue }
                for id in heldIds.sorted() {
                    for (pose, given) in (heldPoseParams[id] ?? [:]).sorted(by: { $0.key < $1.key }) where to == "rest" || to == pose {
                        heldGos[id, default: []].append(GoParams(path: go.path, params: given.values.keys.sorted(), to: nil, place: given.place))
                    }
                }
            }
            for m in kept {
                var shape = m.values
                let id = form == nil ? m.values["id"] as? String : nil
                for s in slots where id != nil && s.before == id && !placed.contains(s.name) { place(s) }
                // A held use: a use of another member, drawn here among the holder's shapes and expanded in the next round,
                // standing at its part's joint unless it says `at`, written in the holder's space as every shape is.
                if let held = shape["cast-member"] {
                    guard let heldId = shape["id"] as? String, !heldId.isEmpty else {
                        throw LivenError("`\(m.place)` holds the cast member `\(held)` and needs an `id`, the name the member and the movie reach it by")
                    }
                    if heldId.contains("/") || heldId.contains(".") {
                        throw LivenError("`\(m.place).id` is `\(heldId)`: a held use's `id` has no slash and no dot")
                    }
                    if (try file.table("params"))?.values[heldId] != nil {
                        throw LivenError("`\(m.place).id` is `\(heldId)`, a param of the cast member `\(name)`: a held use's `id` is no param's name, so a go's `params` reads one way")
                    }
                    if let part = shape["in"] as? String {
                        if shape["at"] == nil { shape["at"] = joints[part]! }
                        shape = CastMembers.shifted(shape, by: joints[part]!, shape: true)
                        shape["in"] = CastMembers.scoped(part, in: group)
                    } else {
                        shape["in"] = group
                    }
                    CastMembers.scoping(&shape, ids: names, group: group)
                    let heldGroup = CastMembers.scoped(heldId, in: group)
                    // A gesture of the holder that names the held use moves its group, as it moves a part.
                    if let more = played[heldId] { shape["accent"] = CastMembers.appended(shape["accent"], more) }
                    block.items.append(.held(heldGroup))
                    out.held.append(RoundUse(table: Table(shape, path: m.place, written: m.written), copy: m.copy, taken: p.taken, beats: beats,
                                             chain: p.chain + [name], holder: group, entry: m.index, heldGoParams: heldGos[heldId] ?? [],
                                             heldPosed: (heldPoseParams[heldId] ?? [:]).sorted { $0.key < $1.key }.map(\.value),
                                             entryForm: form?.name, heldAt: heldGroup))
                    for s in slots where id != nil && s.after == id && !placed.contains(s.name) { place(s) }
                    continue
                }
                // A picture a cast member names is beside the cast member, wherever the scene that uses it is.
                if shape["kind"] as? String == "picture", let path = shape["path"] as? String, !path.hasPrefix("/") {
                    shape["path"] = folder.appendingPathComponent(path).path
                }
                // A shape in a part stands in the part's space, its joint at the origin; written in the cast member's.
                if let part = shape["in"] as? String {
                    shape = CastMembers.shifted(shape, by: joints[part]!, shape: true)
                    shape["in"] = CastMembers.scoped(part, in: group)
                } else {
                    shape["in"] = group
                }
                // A width named by the style is the style's at the height the cast member is drawn at.
                if let h = lines?.height {
                    for key in ["stroke_width", "core_width"] {
                        switch shape[key] as? String {
                        case "line": shape[key] = env.style.drawing.line(at: h)
                        case "detail": shape[key] = env.style.drawing.detail(at: h)
                        case "fine": shape[key] = env.style.drawing.fine(at: h)
                        default: break
                        }
                    }
                }
                CastMembers.scoping(&shape, ids: names, group: group)
                if let id = m.values["id"] as? String {
                    if let more = played[id] {
                        shape["accent"] = CastMembers.appended(shape["accent"], more)
                    } else if let c = m.copy, id.hasSuffix("-\(c.index + 1)"), let more = played[String(id.dropLast("-\(c.index + 1)".count))] {
                        // A gesture names an `each` shape by the `id` it is written with, and every copy takes the
                        // accent; its `stagger` is each copy's delay by its place among the copies, so they go in turn.
                        shape["accent"] = CastMembers.appended(shape["accent"], more.map { a in
                            var a = a
                            if let s = Table.double(a.removeValue(forKey: "stagger")) { a["at"] = (Table.double(a["at"]) ?? 0) + s * Double(c.index) }
                            return a
                        })
                    }
                }
                block.items.append(.entry(out.shapes.count))
                if p.taken { out.takenShapes.insert(out.shapes.count) }
                out.shapes.append(Table(shape, path: m.place, written: m.written))
                out.indices.append(m.index)
                out.forms.append(form?.name)
                out.copies.append(m.copy)
                for s in slots where id != nil && s.after == id && !placed.contains(s.name) { place(s) }
            }
            for s in slots where !placed.contains(s.name) { place(s) }
            // The cast member's name under it, where the use asks for it and is drawn 96 px tall or more.
            if labeled {
                guard let word = files[name]!["label"] as? String else {
                    throw LivenError("\(use.here("label")): the cast member `\(name)` carries no `label`, the word a use's `label = true` draws")
                }
                if drawnHeight.map({ $0 >= env.style.label.least }) ?? true {
                    let scale = (Table.double(groupValues["scale"]).map(abs) ?? 1) * outer
                    out.shapes.append(Table(CastMembers.label(word, drawn: drawnHeight, scale: scale, below: kept.map(\.values), style: env.style, group: group),
                                            path: "\(use.path).label"))
                    block.items.append(.entry(out.shapes.count - 1))
                    out.indices.append(nil)
                    out.forms.append(form?.name)
                    out.copies.append(nil)
                }
            }
            out.block = block
        }

        /// `body` of one use, its first refusal kept in its record rather than thrown, so no worker throws.
        func expandUse(_ p: Prepared, reading: Reading) -> UseExpansion {
            var out = UseExpansion()
            do { try body(p, reading: reading, into: &out) } catch { out.failure = error }
            return out
        }

        // The merge, in entry order on this thread: each entry's sources, each use's groups checked against all
        // merged before it, then its refusal, then all it made, so the expansion and the first refusal are the
        // walk's.
        func replay(_ events: [SourceEvent]) {
            for event in events {
                switch event {
                case .file(let url): env.sources.append(url)
                case .shared: env.listShared()
                case .behavior(let url): if !env.sources.contains(url) { env.sources.append(url) }
                }
            }
        }
        // Each scene entry is a block of the output: a scene's shape its one entry, a use its cast member's shapes, label
        // and the places of its slots. A block whose `in` reaches a slot is drawn at that slot's place (`reorder`).
        var blocks: [Block] = []

        /// One round of the expansion: the prelude over `inputs`, the bodies across the cores and the merge, each in
        /// entry order. Round 0's inputs are the scene's entries, and each later round's the held uses the round before
        /// it made, in the merge's order; it gives the held uses this round made. `readGroups` are the groups a body
        /// reads for the scale and the light above a use.
        func round(_ inputs: [RoundUse], groups readGroups: [String: [String: Any]]) throws -> [RoundUse] {
            // The prelude, in entry order on this thread: each use's own keys checked, its cast member's file read and
            // checked once, the sources it reads recorded, and its group numbered among the uses of its member. It
            // stops at its first refusal, which is thrown once every entry before it is merged.
            var entries: [Entry] = []
            var stopped: (error: Error, sources: [SourceEvent])?
            for (u, input) in inputs.enumerated() {
                let use = input.table
                var events: [SourceEvent] = []
                do {
                    guard let name = try use.string("cast-member") else {
                        entries.append(.plain(u, Block(items: [], within: try use.string("in"), path: use.path)))
                        continue
                    }
                    // A use in a movie's shot reads its markers in the shot's own time; a held use reads its holder's.
                    let beats = input.beats ?? env.shots?.beats(at: use.path, scene: sceneBeats) ?? sceneBeats
                    // The behaviors the movie's pass took off the use for its parts are its own key, never the file's.
                    try Scene.refuseGroupGlow(use)
                    try Table(use.values.filter { $0.key != BingoValues.partsKey }, path: use.path, written: use.written).only(useKeys)
                    let labeled = try use.bool("label")
                    if name.isEmpty || name.contains("/") || name.contains(".") {
                        throw LivenError("\(use.here("cast-member")): a cast member's name is its file's name without `.toml`, with no dot and no slash")
                    }
                    // A held use that would hold its own holder is refused before its member is read again.
                    if !input.chain.isEmpty, let i = input.chain.firstIndex(of: name) {
                        let loop = Array(input.chain[i...]) + [name]
                        let what = loop.count == 2 ? "the cast member `\(name)` holds itself"
                            : loop.count == 3 ? "the cast member `\(loop[0])` holds `\(loop[1])`, which holds `\(loop[0])`"
                            : "the cast member `\(loop[0])` holds `\(loop[1])`, which in the end holds `\(loop[0])`"
                        throw LivenError("\(use.here("cast-member")): \(what): a member cannot hold itself (\(loop.joined(separator: " → ")))")
                    }
                    if readFiles[name] == nil { try readMember(name, use: use, beats: beats, events: &events) }
                    // A set is placed by a movie, never held.
                    if !input.chain.isEmpty, SetFile.keys.contains(where: { readFiles[name]?[$0] != nil }) {
                        throw LivenError("\(use.here("cast-member")): `\(name)` is a set, which a movie places; a member cannot hold one")
                    }
                    // A use with no `id` is numbered among the uses of its member, in entry order. An `id` that is no
                    // word is refused in the body, where the walk refused it.
                    var numbered: String?
                    if case .success(nil) = Result(catching: { try use.string("id") }) {
                        uses[name, default: 0] += 1
                        numbered = "\(name)#\(uses[name]!)"
                    }
                    entries.append(.use(Prepared(u: u, use: use, name: name, beats: beats, labeled: labeled, numbered: numbered,
                                                 copy: input.copy, taken: input.taken, sources: events, chain: input.chain,
                                                 holder: input.holder, entry: input.entry, heldGoParams: input.heldGoParams, heldPosed: input.heldPosed, leftOut: input.leftOut)))
                } catch {
                    stopped = (error, events)
                    break
                }
            }
            // What the bodies read, taken once this round's prelude has read its members: no worker reads what a later
            // round's prelude writes.
            let reading = Reading(files: readFiles, programs: readPrograms, ownBlocks: readOwnBlocks, ownBare: readOwnBare,
                                  ownBlockParams: readOwnBlockParams, memberKeys: readKeys, diskKeys: readDiskKeys, groups: readGroups)

            // The bodies, across the cores where there are enough uses to split, else in order on this thread.
            let prepared = entries.compactMap { entry -> Prepared? in
                if case .use(let p) = entry { return p }
                return nil
            }
            let workers = Cores.workers
            let split = workers > 1 && (prepared.count >= CastMembers.splitFloor || Cores.ignoresFloors) ? workers : 1
            // Uses of one member given the same `with` share every entry's work (`MadeKey`), but only once one of them
            // has made it: worked at once on several threads, each would make it all for itself. So the first use of
            // each such set is worked in one wave across the cores and the rest in a second, which take what the
            // first kept. The sets are a guess at what shares and decide the order alone, never a result.
            var firsts: [Int] = [], rest: [Int] = []
            if split > 1 {
                var seen = Set<String>()
                for (k, p) in prepared.enumerated() {
                    let with = (p.use.values["with"] as? [String: Any]) ?? [:]
                    let said = with.keys.sorted().map { "\($0)=\(with[$0]!)" }.joined(separator: "\u{1}")
                    if seen.insert("\(p.name)\u{2}\(said)").inserted { firsts.append(k) } else { rest.append(k) }
                }
            }
            let bodies: [UseExpansion]
            if rest.isEmpty {
                bodies = Cores.each(prepared.count, workers: split) { expandUse(prepared[$0], reading: reading) }
            } else {
                let early = Cores.each(firsts.count, workers: split) { expandUse(prepared[firsts[$0]], reading: reading) }
                let late = Cores.each(rest.count, workers: split) { expandUse(prepared[rest[$0]], reading: reading) }
                var all = [UseExpansion?](repeating: nil, count: prepared.count)
                for (j, k) in firsts.enumerated() { all[k] = early[j] }
                for (j, k) in rest.enumerated() { all[k] = late[j] }
                bodies = all.map { $0! }
            }

            var held: [RoundUse] = []
            var next = 0
            for entry in entries {
                switch entry {
                case .plain(let u, var block):
                    let input = inputs[u]
                    if input.takenFrom != nil { out.takenShapes.insert(out.shapes.count) }
                    if input.fromDiagram { out.diagramShapes.insert(out.shapes.count) }
                    block.items = [.entry(out.shapes.count)]
                    block.heldAt = input.heldAt
                    blocks.append(block)
                    out.shapes.append(input.table)
                    out.indices.append(input.takenFrom)
                    out.forms.append(nil)
                    out.copies.append(input.copy)
                case .use(let p):
                    let x = bodies[next]
                    next += 1
                    replay(p.sources)
                    replay(x.sources)
                    // A held use left out made nothing but the names of what is in it, and the uses it holds.
                    if inputs[p.u].leftOut != nil {
                        if let failure = x.failure { throw failure }
                        out.leftOut.merge(x.leftOut) { $1 }
                        held += x.held
                        continue
                    }
                    for claim in x.claims {
                        if out.groups[claim.name] != nil { throw LivenError(claim.taken) }
                        out.groups[claim.name] = x.groups[claim.name] ?? Table([:], path: claim.name)
                    }
                    if let failure = x.failure { throw failure }
                    out.castMembers.merge(x.castMembers) { $1 }
                    out.rigs.merge(x.rigs) { $1 }
                    out.lines.merge(x.lines) { $1 }
                    out.groupCopies.merge(x.groupCopies) { $1 }
                    out.taken.formUnion(x.taken)
                    out.leftOut.merge(x.leftOut) { $1 }
                    out.notes += x.notes
                    out.heads += x.heads
                    out.faces += x.faces
                    out.poses += x.poses
                    out.sets.merge(x.sets) { $1 }
                    out.skeletons.merge(x.skeletons) { $1 }
                    out.liveParams.merge(x.liveParams) { $1 }
                    let base = out.shapes.count
                    out.takenShapes.formUnion(x.takenShapes.map { $0 + base })
                    // A held use's group and everything it made are addressed nowhere; drawn alone, a held use of the
                    // member on show is edited by its entry in that member's file.
                    if let heldAt = inputs[p.u].heldAt {
                        out.heldGroups.insert(heldAt)
                        out.heldShapes.formUnion(base..<(base + x.shapes.count))
                        if p.chain.count == 1, let e = inputs[p.u].entry {
                            out.heldEntries[heldAt] = SceneFile.Address((inputs[p.u].entryForm.map { [.key("form"), .key($0)] } ?? []) + [.key("shape"), .index(e)])
                        }
                    }
                    out.shapes += x.shapes
                    out.indices += x.indices
                    out.forms += x.forms
                    out.copies += x.copies
                    var block = x.block!
                    block.items = block.items.map { item in
                        if case .entry(let i) = item { return .entry(i + base) }
                        return item
                    }
                    block.heldAt = inputs[p.u].heldAt
                    blocks.append(block)
                    held += x.held
                }
            }
            if let stopped {
                replay(stopped.sources)
                throw stopped.error
            }
            return held
        }

        var inputs = shapes.indices.map { u in
            RoundUse(table: shapes[u], copy: copies[u], takenFrom: takenFrom[u], fromDiagram: fromDiagram[u], taken: takenFrom[u] != nil)
        }
        var first = true
        while !inputs.isEmpty {
            // A held use's scale and light read the groups above it, which the rounds before it made.
            let readGroups = first ? groups : groups.merging(out.groups.mapValues(\.values)) { mine, _ in mine }
            inputs = try round(inputs, groups: readGroups)
            first = false
        }
        // Handed to the memory by the load once the whole load has succeeded, never by a load that throws.
        if let memory = env.memory, let context {
            env.pendingMemory = PendingMemory(memory: memory, work: LoadMemory.Held(context: context, memos: memos, textIDs: textIDs.pruned(to: readTexts)))
        }

        if !out.rigs.values.contains(where: \.isSlot) && !blocks.contains(where: { $0.heldAt != nil }) { return out }
        try CastMembers.reorder(&out, blocks: blocks, groups: groups)
        return out
    }

    /// Below this many cast member uses their bodies run in order on the calling thread, unless `Cores.ignoresFloors`.
    static let splitFloor = 8

    /// A file the drawing reads, as the walk in entry order appended it to `Env.sources`: recorded where a use reads
    /// it and replayed in entry order by the merge, so the sources are in the walk's order on any number of workers.
    enum SourceEvent {
        /// A cast member's file, appended.
        case file(URL)
        /// The shared program's files, listed the first time.
        case shared
        /// A behavior's file, appended where it is not already there.
        case behavior(URL)
    }

    /// One scene entry as the prelude read it: a shape of the scene's own, by its place and its block, or a use.
    enum Entry {
        case plain(Int, Block)
        case use(Prepared)
    }

    /// A use as the prelude read it: everything its body needs that the walk worked out in entry order.
    struct Prepared {
        /// Its place among the scene's entries.
        let u: Int
        let use: Table
        let name: String
        /// The beats it reads: the scene's, or its shot's.
        let beats: [String: Double]
        let labeled: Bool
        /// The group's name for a use with no `id`: its member's name and its number among that member's uses.
        let numbered: String?
        /// Which copy it is of its own `each`.
        let copy: SceneLayout.Copy?
        /// Whether a take carried it.
        let taken: Bool
        /// The files reading it read, in order.
        let sources: [SourceEvent]
        /// The members holding it, outermost first; empty for a movie's use.
        var chain: [String] = []
        /// For a held use, its holder's use group.
        var holder: String? = nil
        /// For a held use, its entry's place among its holder file's `[[shape]]` entries.
        var entry: Int? = nil
        /// For a held use, the gos of its holder that reach its params.
        var heldGoParams: [GoParams] = []
        /// For a held use, the params each of its holder's poses sets of it, where the holder writes them, checked
        /// against the member's params whether or not a go goes to the pose.
        var heldPosed: [(place: String, values: [String: Any])] = []
        /// For a held use its holder left out, why.
        var leftOut: String? = nil
    }

    /// What a round's bodies read of what its prelude read: each member's file, program, own block, the params its
    /// block reads and its key, and the groups a use's scale and light are read through.
    struct Reading {
        let files: [String: [String: Any]]
        let programs: [String: Bingo.Program]
        let ownBlocks: [String: String]
        let ownBare: [String: String]
        let ownBlockParams: [String: [String]]
        let memberKeys: [String: String]
        /// Each member as the cache on disk names it (`KeptDisk.member`).
        let diskKeys: [String: String]
        let groups: [String: [String: Any]]
    }

    /// A use a round of the expansion reads: an entry of the scene in the first round, a held use in a later one.
    struct RoundUse {
        var table: Table
        /// Which copy it is of its own `each`.
        var copy: SceneLayout.Copy?
        /// For a scene entry a take carried, its place in the take; nil otherwise.
        var takenFrom: Int? = nil
        /// Whether a diagram's form laid it out.
        var fromDiagram: Bool = false
        /// Whether a take carried it, or carried its holder.
        var taken: Bool = false
        /// The beats a held use reads, its holder's; nil for a scene entry, which reads its shot's or the scene's.
        var beats: [String: Double]? = nil
        var chain: [String] = []
        var holder: String? = nil
        var entry: Int? = nil
        var heldGoParams: [GoParams] = []
        var heldPosed: [(place: String, values: [String: Any])] = []
        /// For a held use, the form of its holder its entry is written in; nil for the full form.
        var entryForm: String? = nil
        /// For a held use, its group, where its holder's block draws it.
        var heldAt: String? = nil
        /// For a held use its holder left out, why: it is read only for the names of what is in it.
        var leftOut: String? = nil
    }

    /// What one use's body made: the fields of `Expanded` it writes, its shapes numbered from 0 within the use, and
    /// every group's name it claimed, in order, with the refusal a name already taken gives.
    struct UseExpansion {
        var sources: [SourceEvent] = []
        private(set) var claims: [(name: String, taken: String)] = []
        private var claimed: Set<String> = []
        var groups: [String: Table] = [:]
        var castMembers: [String: String] = [:]
        var rigs: [String: Rig] = [:]
        var lines: [String: CastMemberFile.Lines] = [:]
        var groupCopies: [String: SceneLayout.Copy] = [:]
        var taken: Set<String> = []
        /// The parts, shapes, slots and eyes of the use a `hide` formula left out, each with the formula's place.
        var leftOut: [String: String] = [:]
        var notes: [String] = []
        var heads: [UseHead] = []
        var faces: [UseFace] = []
        var poses: [UsePoses] = []
        var sets: [String: SetFile] = [:]
        var skeletons: [String: UseSkeleton] = [:]
        var liveParams: [String: [String: LiveParam]] = [:]
        var shapes: [Table] = []
        var indices: [Int?] = []
        var forms: [String?] = []
        var copies: [SceneLayout.Copy?] = []
        var takenShapes: Set<Int> = []
        var block: Block?
        /// The held uses this use's shapes make, in its holder's entry order, for the next round.
        var held: [RoundUse] = []
        /// The body's first refusal; nothing after it was made.
        var failure: Error?

        /// Claims `name` for a group of this use, refused as `taken` says where the use already has it; the merge
        /// checks it against every group merged before.
        mutating func claim(_ name: String, taken: String) throws {
            guard claimed.insert(name).inserted else { throw LivenError(taken) }
            claims.append((name, taken))
        }
    }

    /// What uses of cast members share: each entry's work by `MadeKey`, with the sources it read, the params each
    /// entry names, each own block's program and each face set. A hit gives what the work would give, so whichever
    /// use does it first is kept, and two that do it at once keep the first; the work itself is done outside the lock.
    /// Each memo is striped (`Striped`), and every key's hash is worked out before any stripe is locked, so the
    /// expansion's workers wait on one another only where two ask one stripe at once.
    ///
    /// A load handed a memory reads through to the last load's memos (`behind`) where its own has nothing under a
    /// key, and keeps what it found as its own, so its memos end holding exactly the work it used. The face sets are
    /// never read through: they are read from files the load's context does not hold.
    final class ExpandMemos {
        /// A use's scope with its kept `let`s, and where its values came from: the cells' keys and the reads' key.
        struct KeptScope {
            let scope: Bingo.Scope
            let cells: [String]
            let reads: String?
        }
        private let made = Striped<MadeKey, (made: [Made], sources: [SourceEvent])>()
        private let parts = Striped<MadeKey, (values: [String: Any], written: [String: Any], sources: [SourceEvent])>()
        private let poses = Striped<MadeKey, [String: Any]>()
        private let named = Striped<HashedKey, [String]>()
        private let programs = Striped<HashedKey, Bingo.Program>()
        private let faceSets = Striped<HashedKey, FaceSet>()
        private let templates = Striped<HashedKey, Bingo.Template?>()
        private let kept = Striped<HashedKey, KeptScope>()
        private let keptCells = Striped<HashedKey, KeptCell>()
        private let reads = Striped<HashedKey, [String: Bingo.Program.LetReads]>()
        /// The last load's memos, read where these have nothing; dropped once this load is kept, so memos never chain.
        private var behind: ExpandMemos?
        private let carriedCount = OSAllocatedUnfairLock(initialState: 0)

        init(behind: ExpandMemos? = nil) {
            self.behind = behind
        }

        /// The value under `key` in `own`, else in `old`, kept in `own` and counted as carried.
        private func look<K, V>(_ own: Striped<K, V>, _ old: Striped<K, V>?, _ key: K) -> V? {
            if let value = own.get(key) { return value }
            guard let old, let value = old.get(key) else { return nil }
            let (kept, first) = own.keepFirst(key, value)
            if first { carriedCount.withLock { $0 += 1 } }
            return kept
        }

        /// Forget the memos behind, once no load will read through these again.
        func leaveBehind() { behind = nil }

        /// How many entries the carried memos hold: all but the face sets.
        var count: Int { made.count + parts.count + poses.count + named.count + programs.count + templates.count + kept.count + keptCells.count + reads.count }

        /// How many entries were found behind and kept here.
        var carried: Int { carriedCount.withLock { $0 } }

        /// The `entry` of every key the made shapes and the parts are kept under, in no order; for tests.
        var entries: (made: [String], parts: [String]) { (made.keys.map(\.entry), parts.keys.map(\.entry)) }

        func made(_ key: MadeKey) -> (made: [Made], sources: [SourceEvent])? { look(made, behind?.made, key) }
        func keep(made: [Made], sources: [SourceEvent], for key: MadeKey) { self.made.keep(key, (made, sources)) }
        func part(_ key: MadeKey) -> (values: [String: Any], written: [String: Any], sources: [SourceEvent])? { look(parts, behind?.parts, key) }
        func keep(part values: [String: Any], written: [String: Any], sources: [SourceEvent], for key: MadeKey) {
            parts.keep(key, (values, written, sources))
        }
        func pose(_ key: MadeKey) -> [String: Any]? { look(poses, behind?.poses, key) }
        func keep(pose: [String: Any], for key: MadeKey) { poses.keep(key, pose) }
        func namedParams(_ entry: String) -> [String]? { look(named, behind?.named, HashedKey(entry)) }
        func keep(namedParams: [String], for entry: String) { named.keep(HashedKey(entry), namedParams) }
        func ownProgram(_ key: String) -> Bingo.Program? { look(programs, behind?.programs, HashedKey(key)) }
        func keep(ownProgram: Bingo.Program, for key: String) -> Bingo.Program { programs.keep(HashedKey(key), ownProgram) }
        func faceSet(_ name: String) -> FaceSet? { faceSets.get(HashedKey(name)) }
        func keep(faceSet: FaceSet, for name: String) -> FaceSet { faceSets.keep(HashedKey(name), faceSet) }
        /// A member's block read as a template, by the member and its beats' names: nil kept where it cannot be one.
        func template(_ key: String) -> Bingo.Template?? { look(templates, behind?.templates, HashedKey(key)) }
        func keep(template: Bingo.Template?, for key: String) -> Bingo.Template? { templates.keep(HashedKey(key), template) }
        /// The `let`s kept for a use (`Bingo.Scope.keepingLets()`), by the program's key (its key among the own
        /// programs, or the member's name and text id for a block that reads no param) and the beats' values, since
        /// two uses in two shots read one program with their own markers' times.
        /// The scope is kept whole, so the token of its time-reading `let`s (`FrameLets`) is shared with its table.
        /// Beside it, the keys of the cells its values came from and of the reads they were keyed by, which a load
        /// that takes the scope carries too.
        func kept(_ key: String) -> KeptScope? { look(kept, behind?.kept, HashedKey(key)) }
        func keep(kept: Bingo.Scope, cells: [String], reads: String?, for key: String) {
            self.kept.keep(HashedKey(key), KeptScope(scope: kept, cells: cells, reads: reads))
        }
        /// The cell of a kept `let`'s value every use whose inputs to it are the same shares (`Program.letReads`), by
        /// the member, the `let`, the holes it reads with their values, what the use's scope gives it
        /// (`Scope.keptInputs`) and the lists it reads; made empty by the first use to ask.
        func keptCell(_ key: String, disk: String? = nil) -> KeptCell {
            let k = HashedKey(key)
            if let cell = look(keptCells, behind?.keptCells, k) { return cell }
            return keptCells.keep(k, KeptCell(disk: disk))
        }
        /// What each `let` of a program reads (`Program.letReads`), by the key of where the program came from.
        func reads(_ key: String, _ make: () -> [String: Bingo.Program.LetReads]?) -> [String: Bingo.Program.LetReads]? {
            let k = HashedKey(key)
            if let known = look(reads, behind?.reads, k) { return known }
            guard let made = make() else { return nil }
            return reads.keep(k, made)
        }
    }

    /// A string key carrying its hash, worked out once when it is made, so a dictionary that holds it hashes an
    /// `Int` and never the text: some keys of the memos hold a whole filled `bingo` block.
    struct HashedKey: Hashable {
        let text: String
        let hash: Int

        init(_ text: String) {
            self.text = text
            hash = text.hashValue
        }

        static func == (a: HashedKey, b: HashedKey) -> Bool { a.hash == b.hash && a.text == b.text }
        func hash(into hasher: inout Hasher) { hasher.combine(hash) }
    }

    /// A dictionary in sixteen stripes, each under a lock of its own, the stripe chosen by the key's hash before any
    /// lock is taken. Its keys are meant to carry their hash (`MadeKey`, `HashedKey`), so nothing is hashed under a
    /// lock but an `Int`.
    final class Striped<K: Hashable, V>: @unchecked Sendable {
        private static var count: Int { 16 }
        private let stripes: [OSAllocatedUnfairLock<[K: V]>] = (0 ..< Striped.count).map { _ in OSAllocatedUnfairLock(initialState: [:]) }

        private func stripe(_ key: K) -> OSAllocatedUnfairLock<[K: V]> {
            stripes[Int(UInt(bitPattern: key.hashValue) % UInt(Striped.count))]
        }

        func get(_ key: K) -> V? {
            stripe(key).withLockUnchecked { $0[key] }
        }

        /// How many keys it holds, across its stripes.
        var count: Int { stripes.reduce(0) { sum, stripe in sum + stripe.withLockUnchecked { $0.count } } }

        /// Every key it holds, across its stripes, in no order.
        var keys: [K] { stripes.flatMap { stripe in stripe.withLockUnchecked { Array($0.keys) } } }

        /// `value` kept under `key`, in the place of any kept before.
        func set(_ key: K, _ value: V) {
            stripe(key).withLockUnchecked { $0[key] = value }
        }

        /// The value kept under `key`: `value`, unless another was kept first.
        @discardableResult
        func keep(_ key: K, _ value: V) -> V { keepFirst(key, value).value }

        /// The value kept under `key`, and whether it is `value`, kept by this call.
        func keepFirst(_ key: K, _ value: V) -> (value: V, first: Bool) {
            stripe(key).withLockUnchecked { table in
                if let kept = table[key] { return (kept, false) }
                table[key] = value
                return (value, true)
            }
        }
    }
    /// The key a made shape carries in place of its values where a `hide` formula left it out, holding the formula's
    /// place; no file can write it, since it begins with a space.
    static let leftOutKey = " left out"

    /// What one shape entry of a cast member makes in a use: itself, or each copy of its `each`.
    typealias Made = (index: Int?, place: String, values: [String: Any], written: [String: Any], copy: SceneLayout.Copy?)

    /// What a shape entry's work in a use hangs on: which entry of which member and form, the beats the use reads,
    /// and the value of each param the entry names. Two uses with one key make the same shapes from the entry.
    struct MadeKey: Hashable {
        let entry: String
        let beats: String
        let params: [String]
        /// The three fields' hash, worked out once when the key is made, so a memo hashes it under its lock as an
        /// `Int` alone.
        let hash: Int

        init(entry: String, beats: String, params: [String]) {
            self.entry = entry
            self.beats = beats
            self.params = params
            var hasher = Hasher()
            hasher.combine(entry)
            hasher.combine(beats)
            hasher.combine(params)
            hash = hasher.finalize()
        }

        static func == (a: MadeKey, b: MadeKey) -> Bool {
            a.hash == b.hash && a.entry == b.entry && a.beats == b.beats && a.params == b.params
        }
        func hash(into hasher: inout Hasher) { hasher.combine(hash) }

        /// Every run of name characters after a `$` in the strings of `any`, as the filler reads them: the names a
        /// fill of it could ask for. `$$` is a `$` and names nothing.
        static func runs(in any: Any) -> Set<String> {
            var out = Set<String>()
            func walk(_ any: Any) {
                if let d = any as? [String: Any] { return d.values.forEach(walk) }
                if let a = any as? [Any] { return a.forEach(walk) }
                guard let s = any as? String, s.contains("$") else { return }
                let chars = Array(s.unicodeScalars)
                var i = 0
                func starts(_ c: Unicode.Scalar) -> Bool { c == "_" || (c.isASCII && c.properties.isAlphabetic) }
                func runs(_ c: Unicode.Scalar) -> Bool { starts(c) || (c.isASCII && c.properties.numericType != nil) }
                while i < chars.count {
                    guard chars[i] == "$", i + 1 < chars.count else { i += 1; continue }
                    if chars[i + 1] == "$" { i += 2; continue }
                    var end = i + 1
                    while end < chars.count, runs(chars[end]) { end += 1 }
                    if end > i + 1, starts(chars[i + 1]) { out.insert(String(String.UnicodeScalarView(chars[(i + 1)..<end]))) }
                    i = max(end, i + 1)
                }
            }
            walk(any)
            return out
        }

        /// A value written so that two values with one mark are the same value of the same kind: a number by its
        /// bits, a text by its length and itself, a list in order and a table by its keys in order.
        static func mark(_ v: Any) -> String {
            switch v {
            case let b as Bool: return "b\(b)"
            case let n as Int: return "i\(n)"
            case let x as Double: return "d\(x.bitPattern)"
            case let s as String: return "s\(s.utf8.count):\(s)"
            case let a as [Any]: return "[" + a.map(mark).joined(separator: ",") + "]"
            case let d as [String: Any]: return "{" + d.keys.sorted().map { "\(mark($0))=\(mark(d[$0]!))" }.joined(separator: ",") + "}"
            default: return "?\(type(of: v)):\(v)"
            }
        }
    }

    /// The member's top-level keys its use carries unless it names its own in their place: `material`, what it is
    /// made of, which a part that names its own keeps either way, and `mm`, how many px a millimeter is at its written
    /// size, by which a material in millimeters is laid in the member's own space, so the use's scale scales it.
    static func carryMemberKeys(_ file: [String: Any], into groupValues: inout [String: Any]) {
        for key in ["material", "mm"] where groupValues[key] == nil {
            if let v = file[key] { groupValues[key] = v }
        }
    }

    /// How many times its written size a thing is drawn for the groups it is in: the product of the scales of the
    /// scene's groups up its `in` chain, as each is written, a two-number scale counting as the scale of the same
    /// area. A group sized by `fit`, or scaled by its acts, counts 1: only what the file says at rest is read.
    static func outerScale(of values: [String: Any], in groups: [String: [String: Any]]) -> Double {
        var k = 1.0, up = values["in"] as? String, seen: Set<String> = []
        while let name = up, let g = groups[name], seen.insert(name).inserted {
            if let one = Table.double(g["scale"]) {
                k *= abs(one)
            } else if let two = g["scale"] as? [Any], two.count == 2, let a = Table.double(two[0]), let b = Table.double(two[1]) {
                k *= abs(a * b).squareRoot()
            }
            up = g["in"] as? String
        }
        return k > 0 ? k : 1
    }

    /// The outermost group above a thing written with `values`, by its `in` through `groups`; nil for a thing in no
    /// group. In a movie with shots, a shot's thing's outermost group is the shot's own.
    static func outermost(of values: [String: Any], in groups: [String: [String: Any]]) -> String? {
        var up = values["in"] as? String, seen: Set<String> = [], last: String?
        while let name = up, seen.insert(name).inserted {
            last = name
            up = groups[name]?["in"] as? String
        }
        return last
    }

    /// The lowest point a shape of a cast member reaches at rest, in the cast member's space, from what it writes: a line's lower
    /// end, a path's lowest anchor or handle, and any other shape's box, each turned by its `tilt`. Nil for a shape
    /// that says too little to place, as one built by `op` does.
    static func lowest(_ s: [String: Any]) -> Double? {
        func pair(_ v: Any?) -> (Double, Double)? {
            guard let p = v as? [Any], p.count == 2, let a = Table.double(p[0]), let b = Table.double(p[1]) else { return nil }
            return (a, b)
        }
        let reach = (Table.double(s["stroke_width"]) ?? 0) / 2
        if let kind = s["kind"] as? String, TwoEndedKinds.names.contains(kind) {
            guard let from = pair(s["from"]), let to = pair(s["to"]) else { return nil }
            // A limb's round end reaches half its width past its point.
            let widths = (s["width"] as? [Any])?.compactMap(Table.double) ?? Table.double(s["width"]).map { [$0] } ?? []
            return max(from.1, to.1) + reach + (kind == "limb" ? (widths.max() ?? 0) / 2 : 0)
        }
        guard let (w, h) = pair(s["size"]) ?? Table.double(s["size"]).map({ ($0, $0) }) else { return nil }
        // `at` places the shape's pivot, the box's center where it names none, and its tilt turns the box about it.
        let pivot = Scene.pivotPoint(s["pivot"], w: w, h: h)
        let (px, py) = (Double(pivot.x), Double(pivot.y))
        let origin: (Double, Double)
        if let at = pair(s["at"]) { origin = at } else if let c = pair(s["corner"]) { origin = (c.0 + w / 2 + px, c.1 + h / 2 + py) } else { return nil }
        let r = (Table.double(s["tilt"]) ?? 0) * .pi / 180
        /// A point of the shape's box, about its center, in the cast member's space: how far down it stands.
        func down(_ x: Double, _ y: Double) -> Double { origin.1 + (x - px) * sin(r) + (y - py) * cos(r) }
        // A path's own points, mapped from its box to its size: the lowest a control or an end reaches.
        // A path written through points reads them as it reads another path's anchors.
        let through = (s["through"] as? [Any])?.compactMap(pair).map { CGPoint(x: $0.0, y: $0.1) }
        let anchors: PathData? = (s["d"] as? String).flatMap { try? PathData(parsing: $0) }
            ?? through.map { PathData(subpaths: [PathData.Subpath(start: $0.first ?? .zero, segments: $0.dropFirst().map { .line($0) })]) }
        if s["kind"] as? String == "path", let path = anchors {
            let (bw, bh) = pair(s["box"]) ?? (w, h)
            guard bw > 0, bh > 0 else { return nil }
            var low = -Double.infinity
            func take(_ p: CGPoint) { low = max(low, down((Double(p.x) - bw / 2) * w / bw, (Double(p.y) - bh / 2) * h / bh)) }
            for sub in path.subpaths {
                take(sub.start)
                for seg in sub.segments {
                    switch seg {
                    case .line(let p): take(p)
                    case .quad(let c, let p): take(c); take(p)
                    case .cubic(let c1, let c2, let p): take(c1); take(c2); take(p)
                    }
                }
            }
            if low.isFinite { return low }
        }
        return [(-1.0, -1.0), (1, -1), (1, 1), (-1, 1)].map { down($0.0 * w / 2, $0.1 * h / 2) }.max()
    }

    /// A use's label: the cast member's word set, tracked and painted as the style's `[label]` says (by default in capitals,
    /// tracked wide, in `letter`), centered under the lowest point its shapes reach: a path's lowest point, and any
    /// other shape's box. Its type's height in the frame is read from `[label]`'s rows by the use's drawn height (by
    /// default 19 px at 240 px and up and 10 px at 96, read linearly between), stands its own height below that point,
    /// and is written in the cast member's space at `scale`, the scale the use is drawn at.
    static func label(_ word: String, drawn: Double?, scale: Double, below shapes: [[String: Any]], style: Style, group: String) -> [String: Any] {
        let rule = style.label
        let px = rule.type(at: drawn ?? 240)
        let tall = px / max(scale, 0.0001)
        var bottom = 0.0
        for s in shapes { bottom = max(bottom, CastMembers.lowest(s) ?? 0) }
        return ["kind": "text", "text": rule.set(word), "color": rule.color, "tracking": rule.tracking, "in": group,
                "at": [0, bottom + tall + tall / 2], "size": [tall * 24, tall], "label-of": true]
    }

    /// What list a param's default makes it the sample of: a non-empty list of rows, words or points. Nil for any
    /// other default, an array of numbers among them, which is a point or a size.
    static func listKind(_ sample: Any) -> DataList.Kind? {
        DataList.sample(sample)?.kind
    }

    /// A list's kind as a refusal says it: `rows`, or `a list of words`.
    static func said(_ kind: DataList.Kind, plain: Bool = false) -> String {
        kind == .rows || plain ? kind.rawValue : "a list of \(kind.rawValue)"
    }

    /// `$name` in `s` answered from `params`, each read as it is written (`Filler.Value.given`), through the one
    /// filler: the whole string being one `$name` gives the value itself, typed; otherwise each is replaced by its
    /// value as text, as `write` writes it. A move's params and a picture's path are filled this way.
    static func substitute(_ s: String, _ params: [String: Any], missing: (String) -> Error, write: (Any) -> String = CastMembers.written) throws -> Any {
        try Filler.fill(s, params.mapValues { Filler.Value.given($0, write: write) }, missing: missing, bare: { k, _ in missing(k) })
    }

    /// A param's value as it reads inside other text: a whole number without `.0`.
    static func written(_ value: Any) -> String {
        if let s = value as? String { return s }
        if let d = Table.double(value) { return d == d.rounded() && abs(d) < 1e15 ? String(Int(d)) : String(d) }
        if let b = value as? Bool { return b ? "true" : "false" }
        return "\(value)"
    }
}
