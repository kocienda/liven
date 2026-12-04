// Save Selection as Cast Member: what is selected becomes a cast member file in `props/` beside the scene, and one edit replaces
// it in the scene with a use of that cast member, so the scene draws the same frames.
//
// - Loose shapes, each in no group: the cast member's origin is the center of their box at rest, in whole pixels. Each
//   is copied as written, its note included, with `at` or `corner`, a `fly`'s `from_at` and a `move`'s `to`
//   rewritten in the cast member's space; the use says `at`, that center. One placed `on` a part is written where it rests.
// - One group: its shapes become the cast member's as they stand, already in the group's space, and the group's own keys
//   become the use's. The `[group.<name>]` table goes, and the use takes the group's name as its `id`, so what was
//   placed by that name still is.
// - A cast member's times are the scene's, so each beat a saved shape names becomes a param of that name whose default is
//   the beat's seconds now, and the use hands the beat in (`with = { chirp = "chirp" }`).
// - A `[template.*]` a saved shape takes with `like` is copied into the cast member file, and stays in the scene.
// - A cast member's shape says no `id`, `in` or `on`, so those keys are left out of the copy.
// - A picture a saved shape names beside the scene is copied to the same place beside the cast member, where a cast member's
//   pictures are read from.
// - The use stands in the place of the last selected entry. Where entries that are not selected stood between the
//   selected ones the draw order changes, and `notice` says so.

import Foundation
import LivenKit

public struct CastMemberSaving {
    /// Why a selection cannot be saved as a cast member, or a name cannot be a cast member's.
    public struct Refusal: Error, Equatable, CustomStringConvertible {
        public let message: String
        public var description: String { message }
    }

    public let name: String
    /// Where the cast member file is written: `props/<name>.toml` beside the scene.
    public let file: URL
    /// The cast member file's text.
    public let text: String
    /// The pictures copied beside the cast member, and the ones left with why.
    public let pictures: [CastMemberCopy.File]
    public let left: [String]
    /// The one edit that removes what was selected and writes the use, to be made once the file is written.
    public let edit: Edit
    /// Where the use stands after the edit.
    public let use: SceneFile.Address
    /// What a toast says once it is done; nil where there is nothing to say.
    public let notice: String?

    /// True where a different file is already there under the name, which a caller asks about first.
    public var replaces: Bool {
        guard let there = try? String(contentsOf: file, encoding: .utf8) else { return false }
        return there != text
    }

    /// Writes the cast member file and its pictures. The scene is not touched: `edit` does that.
    public func write() throws {
        try CastMemberCopy.write(pictures)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file, options: .atomic)
    }

    /// A cast member's name as typed, or the reason it is none: a file's name with no dot and no slash.
    public static func name(_ typed: String) throws -> String {
        let name = typed.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, !name.contains("."), !name.contains("/") else {
            throw Refusal(message: "A cast member's name is its file's name without `.toml`: some letters, with no dot and no slash.")
        }
        return name
    }

    static let groupKeys = ["at", "tilt", "skew", "scale", "opacity", "in", "on", "fit", "fly", "appear", "enter", "move", "accent", "exit", "leave", "blink", "clock"]
    /// Each act and the key of it that is a time.
    static let times = [("fly", "land"), ("appear", "at"), ("move", "at"), ("accent", "at"), ("exit", "at"), ("enter", "at"), ("leave", "at"), ("blink", "at"), ("type", "at")]

    /// The cast member named `name` made of `selection` (addresses such as `shape[3]`, or one `group.<name>`) in `file`,
    /// which `scene` is the drawing of. It writes nothing, and throws a `Refusal` for what cannot be saved.
    public init(named typed: String, of selection: [SceneFile.Address], in file: SceneFile, drawn scene: Scene) throws {
        let name = try CastMemberSaving.name(typed)
        guard let url = file.url else { throw Refusal(message: "The movie has no file, so there is no `props/` beside it to save into.") }
        let values = file.values
        // The selection is of one list, the scene's own or a shot's, whose shapes and groups it is saved from.
        let lists = Set(selection.compactMap(ShapeList.list(of:)))
        guard lists.count <= 1 else { throw Refusal(message: Arranging.acrossShots) }
        let list = lists.first ?? .root
        let shapes = list.shapes(in: file)
        let templates = values["template"] as? [String: Any] ?? [:]
        let groups = Dictionary(uniqueKeysWithValues: list.groups(in: file).map { ($0, file.value(at: list.group($0)) as Any) })
        let beats = values["beats"] as? [String: Any] ?? [:]
        func merged(_ i: Int) -> [String: Any] {
            guard let like = shapes[i]["like"] as? String, let base = templates[like] as? [String: Any] else { return shapes[i] }
            return deepMerge(base, shapes[i])
        }
        func address(_ i: Int) -> SceneFile.Address { list.entry(i) }

        // What is selected: shapes in no group, or one group.
        var picked: [Int] = [], group: String?
        for a in selection {
            if let (_, i) = ShapeList.of(a), shapes.indices.contains(i) {
                if !picked.contains(i) { picked.append(i) }
            } else if let (_, g) = ShapeList.groupName(a), groups[g] != nil, group == nil {
                group = g
            } else {
                throw Refusal(message: "A cast member is saved from shapes that are in no group, or from one group by itself.")
            }
        }
        var members: [Int]
        if let group {
            guard picked.isEmpty else { throw Refusal(message: "A cast member is saved from shapes that are in no group, or from one group by itself.") }
            if groups.contains(where: { ($0.value as? [String: Any])?["in"] as? String == group }) {
                throw Refusal(message: "The group `\(group)` has a group inside it, and a cast member's file holds no group.")
            }
            members = shapes.indices.filter { merged($0)["in"] as? String == group }
            guard !members.isEmpty else { throw Refusal(message: "The group `\(group)` has no shapes to save.") }
        } else {
            members = picked.sorted()
            guard !members.isEmpty else { throw Refusal(message: "Nothing is selected to save as a cast member.") }
            if let i = members.first(where: { merged($0)["in"] != nil }) {
                throw Refusal(message: "`\(address(i))` is in the group `\(merged(i)["in"] as? String ?? "")`. Select the group to save it whole.")
            }
        }

        // What a cast member file cannot hold.
        func dollar(_ any: Any) -> String? {
            if let d = any as? [String: Any] { return d.keys.sorted().compactMap { dollar(d[$0]!) }.first }
            if let a = any as? [Any] { return a.compactMap(dollar).first }
            guard let s = any as? String, let at = s.firstIndex(of: "$"), let next = s[s.index(after: at)...].first, next == "_" || (next.isASCII && next.isLetter) else { return nil }
            return s
        }
        var ids: [String] = []
        for i in members {
            let shape = merged(i)
            if shape["cast-member"] != nil { throw Refusal(message: "`\(address(i))` is a sprite of a cast member, and a cast member's file holds no other.") }
            if shape["tuck"] != nil { throw Refusal(message: "`\(address(i))` has a `tuck`, which goes to a cell of the movie's picture and cannot be in a cast member.") }
            if let text = dollar(shape) { throw Refusal(message: "`\(address(i))` says \"\(text)\", and in a cast member a `$` before a letter names a param.") }
            if let id = shape["id"] as? String { ids.append(id) }
        }
        func placed(_ on: Any?) -> String? {
            guard let on = on as? String else { return nil }
            return ids.first { on == $0 || on.hasPrefix($0 + ".") }
        }
        for i in shapes.indices where !members.contains(i) {
            if let id = placed(merged(i)["on"]) { throw Refusal(message: "`\(address(i))` is placed on `\(id)`, which is not selected with it, and a cast member's shape has no `id` to be placed on.") }
        }
        for g in groups.keys.sorted() {
            if let id = placed((groups[g] as? [String: Any])?["on"]) { throw Refusal(message: "The group `\(g)` is placed on `\(id)`, and a cast member's shape has no `id` to be placed on.") }
        }

        // The cast member's origin, for loose shapes: the center of their box at rest, in whole pixels.
        var center = (x: 0.0, y: 0.0)
        var rests: [Int: SceneLayout.Outline] = [:]
        if group == nil {
            var lo = (x: Double.infinity, y: Double.infinity), hi = (x: -Double.infinity, y: -Double.infinity)
            for i in members {
                guard let rest = scene.rest(at: address(i)) else { throw Refusal(message: "`\(address(i))` is not drawn, so there is nowhere to measure it from.") }
                rests[i] = rest
                for c in rest.corners {
                    lo = (min(lo.x, c.x), min(lo.y, c.y))
                    hi = (max(hi.x, c.x), max(hi.y, c.y))
                }
            }
            center = (((lo.x + hi.x) / 2).rounded(), ((lo.y + hi.y) / 2).rounded())
        }

        // The templates the shapes take, in the order they first do.
        var likes: [String] = []
        for i in members {
            if let like = shapes[i]["like"] as? String, templates[like] != nil, !likes.contains(like) { likes.append(like) }
        }

        // The beats named, by the saved shapes and by the templates they take.
        func beat(_ any: Any?) -> String? {
            guard let s = any as? String else { return nil }
            let t = s.trimmingCharacters(in: .whitespaces)
            var name = t
            if let cut = t.dropFirst().firstIndex(where: { $0 == "+" || $0 == "-" }) { name = String(t[..<cut]).trimmingCharacters(in: .whitespaces) }
            return beats[name] != nil ? name : nil
        }
        /// The times a table writes, each with the steps to it from the table.
        func timed(_ table: [String: Any]) -> [(steps: [SceneFile.Address.Step], value: Any)] {
            var out: [(steps: [SceneFile.Address.Step], value: Any)] = []
            for (act, key) in CastMemberSaving.times {
                if let one = table[act] as? [String: Any], let v = one[key] {
                    out.append(([.key(act), .key(key)], v))
                } else if let many = table[act] as? [Any] {
                    // A list may mix tables with named moves' names, which have no time to walk.
                    for (k, one) in many.enumerated() { if let v = (one as? [String: Any])?[key] { out.append(([.key(act), .index(k), .key(key)], v)) } }
                }
            }
            return out
        }
        var named: [String] = []
        for table in members.map({ shapes[$0] }) + likes.compactMap({ templates[$0] as? [String: Any] }) {
            for time in timed(table) {
                if let b = beat(time.value), !named.contains(b) { named.append(b) }
            }
        }
        named.sort()
        for b in named {
            guard let first = b.first, first == "_" || (first.isASCII && first.isLetter), b.allSatisfy({ $0 == "_" || ($0.isASCII && ($0.isLetter || $0.isNumber)) }) else {
                throw Refusal(message: "The marker `\(b)` cannot be a param's name, which is letters, digits and `_`. Rename the marker first.")
            }
        }

        // The cast member's text: the params, the templates, the shapes, each as written.
        var head = try SceneFile(text: "# \(name) — saved in Liven from \(url.lastPathComponent).\n")
        for b in named { try head.set(beats[b]!, at: SceneFile.Address([.key("params"), .key(b)])) }
        var chunks: [String] = []
        for like in likes {
            guard let text = file.written(at: SceneFile.Address([.key("template"), .key(like)])) else {
                throw Refusal(message: "The template `\(like)` is not written under a header of its own, so it cannot be copied. Write it as `[template.\(like)]`.")
            }
            chunks.append(text)
        }
        for i in members {
            guard let text = file.written(at: address(i)) else { throw Refusal(message: "`\(address(i))` is not written as a `[[shape]]` entry.") }
            chunks.append(text)
        }
        var castMember = try SceneFile(text: (head.text.hasSuffix("\n") ? head.text : head.text + "\n") + "\n" + chunks.joined(separator: "\n"))

        func number(_ any: Any) -> Double? { (any as? Double) ?? (any as? Int).map(Double.init) }
        func whole(_ x: Double) -> Any { x == x.rounded() && abs(x) < 1e15 ? Int(x) as Any : x as Any }
        func rewrite(_ table: [String: Any], at base: SceneFile.Address, rest: SceneLayout.Outline?) throws {
            func to(_ steps: [SceneFile.Address.Step]) -> SceneFile.Address { SceneFile.Address(base.steps + steps) }
            func shift(_ steps: [SceneFile.Address.Step], _ value: Any?) throws {
                guard let pair = value as? [Any], pair.count == 2, let x = number(pair[0]), let y = number(pair[1]) else { return }
                try castMember.set([whole(x - center.x), whole(y - center.y)], at: to(steps))
            }
            for time in timed(table) {
                if beat(time.value) != nil, let s = time.value as? String { try castMember.set("$" + s.trimmingCharacters(in: .whitespaces), at: to(time.steps)) }
            }
            if group == nil {
                if let rest {
                    // Placed `on` a part: written where it rests.
                    try castMember.set([whole(rest.x - center.x), whole(rest.y - center.y)], at: to([.key("at")]))
                } else {
                    try shift([.key("at")], table["at"])
                }
                try shift([.key("corner")], table["corner"])
                try shift([.key("fly"), .key("from_at")], (table["fly"] as? [String: Any])?["from_at"])
                if let one = table["move"] as? [String: Any] {
                    try shift([.key("move"), .key("to")], one["to"])
                } else if let many = table["move"] as? [[String: Any]] {
                    for (k, one) in many.enumerated() { try shift([.key("move"), .index(k), .key("to")], one["to"]) }
                }
            }
            for key in ["id", "in", "on"] where table[key] != nil { try castMember.remove(at: to([.key(key)])) }
        }
        for like in likes {
            try rewrite(templates[like] as? [String: Any] ?? [:], at: SceneFile.Address([.key("template"), .key(like)]), rest: nil)
        }
        for (k, i) in members.enumerated() {
            try rewrite(shapes[i], at: address(k), rest: merged(i)["on"] != nil ? rests[i] : nil)
        }
        // What was written must read as a cast member before the scene is told to use it.
        do { _ = try CastMemberFile(name: name, text: castMember.text) } catch { throw Refusal(message: "The selection does not make a cast member: \(error)") }

        // The pictures the saved shapes name beside the scene.
        var paths: [String] = []
        for i in members {
            let shape = merged(i)
            if shape["kind"] as? String == "picture", let path = shape["path"] as? String, !paths.contains(path) { paths.append(path) }
        }
        let folder = Library.propsFolder(of: url)
        let carried = CastMemberCopy.carry(paths, from: url.deletingLastPathComponent(), to: folder, whose: "the movie's")

        // The use, and the edit that puts it where the last selected entry stood.
        var pairs: [(String, Any)] = [("cast-member", name)]
        let with: [(String, Any)] = named.map { ($0, $0 as Any) }
        var note: String?
        if let group, let table = groups[group] as? [String: Any] {
            pairs.append(("id", group))
            if !with.isEmpty { pairs.append(("with", with)) }
            for key in CastMemberSaving.groupKeys + table.keys.filter({ !CastMemberSaving.groupKeys.contains($0) }).sorted() {
                if let v = table[key] { pairs.append((key, v)) }
            }
            note = file.note(at: list.group(group))
        } else {
            pairs.append(("at", [whole(center.x), whole(center.y)]))
            if !with.isEmpty { pairs.append(("with", with)) }
        }
        let count = shapes.count, last = members.max()!
        let gone = members
        let removed = group
        let made = pairs
        self.edit = Edit("Save Selection as Cast Member", needs: selection) { file in
            try file.append(made, to: list.address)
            try file.move(list.entry(count), to: last + 1)
            if let note { try file.setNote(note, at: list.entry(last + 1)) }
            for i in gone.sorted().reversed() { try file.delete(at: list.entry(i)) }
            if let removed { try CastMemberSaving.erase(list.group(removed), in: &file) }
        }
        self.use = address(last + 1 - members.count)
        self.notice = last - members.min()! + 1 == members.count ? nil
            : "Shapes that are not in the cast member stood between its shapes, so the draw order changed: its sprite draws where its last shape did."
        self.name = name
        self.file = folder.appendingPathComponent("\(name).toml")
        self.text = castMember.text
        self.pictures = carried.files
        self.left = carried.left
    }

    /// A table removed with everything in it: its keys one by one, the tables under it first, then its header.
    static func erase(_ address: SceneFile.Address, in file: inout SceneFile) throws {
        guard let table = file.value(at: address) as? [String: Any] else { return }
        for key in table.keys.sorted() {
            let at = SceneFile.Address(address.steps + [.key(key)])
            do { try file.remove(at: at) } catch {
                try erase(at, in: &file)
            }
        }
        if file.value(at: address) != nil { try file.remove(at: address) }
    }
}
