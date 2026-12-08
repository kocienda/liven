// A cast member file as a document. It is drawn standing alone (`loadDrawing(castMember:)`), in the scene it was opened from or
// with nothing round it, and edited through `SceneFile` and the one edit path as a scene is: its shapes have their
// own addresses there, and a place is measured from the layout's `origin`. What is the cast member's own is here:
//
// - **Which file is a cast member:** one opened as a cast member (Edit Cast Member, or from the library panel), one in a folder named
//   `props`, or one with `[params]`. A file of bare `[[shape]]` entries opened from the Finder is a scene, which it
//   also is.
// - **Params:** each name with its default. One is added with a default, its default is changed, and it is removed
//   only once no `$name` uses it. Rename… rewrites the cast member and every use that sets the param, as one change across
//   files (`ParamRename`): `$old` becomes `$new` wherever the cast member uses it, and the `with` key is renamed in each
//   use in the scenes of the cast member's folder. Scenes elsewhere hold their
//   own copy of the cast member and are not changed.
// - **A value written with a `$`** is the param's, not a plain value: a field shows the param's name, can be bound
//   to a param or released to the param's default, and a drag on it is refused, saying which param holds it.
// - **What a cast member's shape may not say is not offered:** no `tuck` in Add Act, no Cast Member in Insert, and neither
//   writes an `end`, which is the scene's.
// - **Who uses it:** the scenes of the cast member's folder that have a use of it.

import Foundation
import LivenKit

public enum CastMemberDocument {
    /// Whether the file at `url` is opened as a cast member. `asCastMember` is true when it was opened by Edit Cast Member or from the
    /// library panel.
    public static func isCastMember(_ url: URL, asCastMember: Bool = false) -> Bool {
        guard url.pathExtension.lowercased() == "toml" else { return false }
        return asCastMember || CastMemberFile.isCastMember(url)
    }

    /// What stands round a cast member while it is drawn: the scene it was opened from and which use of it there, or
    /// nothing, where styles are looked up, and the library's behaviors and shared programs.
    public struct Setting: Equatable {
        public var scene: URL?
        public var use: SceneFile.Address?
        public var styles: URL?
        public var behaviors: URL?
        public var bingo: URL?

        public init(scene: URL? = nil, use: SceneFile.Address? = nil, styles: URL? = nil, behaviors: URL? = nil, bingo: URL? = nil) {
            self.scene = scene
            self.use = use
            self.styles = styles
            self.behaviors = behaviors
            self.bingo = bingo
        }

        /// The files besides the cast member's own that a change to should draw it again.
        public var watched: [URL] { scene.map { [$0] } ?? [] }
    }

    /// The cast member at `url` read and drawn, on the ground and in the form `look` says.
    public static func open(_ url: URL, in setting: Setting, look: Look = Look(), bake: BakeExtent = .whole) -> Result<LoadedScene, LoadFailure> {
        do {
            // Read through the upgrade step, as a scene is: the file in today's names, with what was renamed.
            var file = try SceneFile(contentsOf: url)
            let asRead = file.text
            let report = try Upgrade.apply(&file)
            return draw(file, in: setting, look: look, bake: bake).map { $0.upgraded(report, asRead: asRead) }
        }
        catch { return .failure(LoadFailure("\(error)")) }
    }

    /// A cast member file in hand, edited and perhaps not yet saved, drawn from its own place. Where the scene it was
    /// opened from no longer has the use it was opened by, it is drawn with that scene's first use of it; where
    /// the scene no longer reads, with nothing round it. `look` chooses the ground and the form, and writes nothing.
    public static func draw(_ file: SceneFile, in setting: Setting, look: Look = Look(), bake: BakeExtent = .whole) -> Result<LoadedScene, LoadFailure> {
        guard let url = file.url else { return .failure(LoadFailure("the cast member has no file to be drawn from")) }
        return draw(file, at: url, in: setting, look: look, bake: bake)
    }

    /// A cast member's text, bytes that need not be on disk, drawn as the file at `url` would draw holding them: read
    /// through the upgrade step as a file is. A text that does not read is refused with what `liven check` says.
    public static func draw(text: String, at url: URL, in setting: Setting, look: Look = Look(), bake: BakeExtent = .whole) -> Result<LoadedScene, LoadFailure> {
        do {
            var file = try SceneFile(text: text)
            let report = try Upgrade.apply(&file)
            return draw(file, at: url, in: setting, look: look, bake: bake).map { $0.upgraded(report, asRead: text) }
        } catch { return .failure(LoadFailure("\(error)")) }
    }

    static func draw(_ file: SceneFile, at url: URL, in setting: Setting, look: Look, bake: BakeExtent) -> Result<LoadedScene, LoadFailure> {
        let size = look.size ?? size(of: look.form, in: file)
        func drawn(scene: URL?, use: SceneFile.Address?) throws -> LoadedScene {
            let style = look.style ?? style(look, in: Setting(scene: scene, use: use, styles: setting.styles))
            return LoadedScene(file: file, drawing: try loadDrawing(castMember: url, text: file.text, scene: scene, use: use, style: style, styles: setting.styles,
                                                                    behaviors: setting.behaviors, bingo: setting.bingo, size: size, pose: look.pose,
                                                                    play: look.play, visit: look.visit, wearing: look.wear.keys, steady: look.steady, bake: bake))
        }
        do {
            if let scene = setting.scene {
                if setting.use != nil, let loaded = try? drawn(scene: scene, use: setting.use) { return .success(loaded) }
                if FolderExport.notAScene(scene) == nil { return .success(try drawn(scene: scene, use: nil)) }
            }
            return .success(try drawn(scene: nil, use: nil))
        } catch {
            return .failure(LoadFailure("\(error)"))
        }
    }

    /// The line under the canvas for the beats a drawing's times name and nothing supplies; nil where there are none.
    public static func missingBeats(_ drawing: Drawing) -> String? {
        let missing = (drawing as? Scene)?.env.missingBeats.sorted() ?? []
        if missing.isEmpty { return nil }
        let names = missing.map { "`\($0)`" }.joined(separator: ", ")
        return missing.count == 1 ? "No marker named \(names) here: a time that names it reads as 0." : "No markers named \(names) here: a time that names one reads as 0."
    }

    // MARK: How the canvas looks at it

    /// How a cast member document's canvas looks at the cast member, which writes nothing to the cast member file: the ground it is drawn
    /// on, the form it is drawn in and the face it wears, kept by the document for the session.
    public struct Look: Equatable {
        /// True for the night ground and false for the day; nil for the ground the setting draws on, which is the
        /// scene's own style, or the fallback manner's day for a cast member standing alone.
        public var night: Bool?
        /// The form drawn: `full`, the cast member at its own height, or the name of one of its `[form.<name>]` tables.
        public var form: String
        /// The use's size it is drawn at, choosing its form as a use that size would; nil for the size `form` gives.
        public var size: Double?
        /// The pose it stands in; nil for rest.
        public var pose: String?
        /// The gesture it plays once from the start; nil for none.
        public var play: String?
        /// The pose it goes to from rest and back again; nil for none.
        public var visit: String?
        /// The look it is drawn on, by name, in the place of the one `night` and the setting choose; nil for that one.
        public var style: String?
        /// The face it is drawn wearing, its own resting face where nothing is set.
        public var wear: FaceWear
        /// True to draw it alone in its steady frame, the one frame that holds it at rest, in each pose and through each
        /// gesture (`loadDrawing(castMember:steady:)`), so it is the same size still and moving; false for the frame
        /// fitted to what this drawing shows. Beside a movie the frame is the movie's either way.
        public var steady: Bool

        public init(night: Bool? = nil, form: String = CastMemberDocument.full, size: Double? = nil, pose: String? = nil, play: String? = nil,
                    visit: String? = nil, style: String? = nil, wear: FaceWear = FaceWear(), steady: Bool = false) {
            self.night = night
            self.form = form
            self.size = size
            self.pose = pose
            self.play = play
            self.visit = visit
            self.style = style
            self.wear = wear
            self.steady = steady
        }

        /// Whether the canvas may be edited: only the full form is, since a smaller form's shapes are its own.
        public var editable: Bool { form == CastMemberDocument.full }
    }

    /// The full form's name: the cast member's own shapes at its own height.
    public static let full = "full"
    /// The forms the Form control offers, in its order, each enabled where the cast member has it.
    public static let formChoices = [full, "small", "mark"]

    /// The forms the cast member has: `full`, then each `[form.<name>]` by name, from the largest to the smallest.
    public static func forms(in file: SceneFile) -> [String] {
        [full] + ((try? CastMemberFile(name: "member", text: file.text).forms) ?? []).sorted { $0.height > $1.height }.map(\.name)
    }

    /// The use's size a form is drawn at: the size at which the cast member chooses it and draws it at its own height.
    /// Nil for the full form, which a use of no size draws, and for a form the cast member does not have.
    public static func size(of form: String, in file: SceneFile) -> Double? {
        guard form != full else { return nil }
        return ((try? CastMemberFile(name: "member", text: file.text).forms) ?? []).first { $0.name == form }?.shown
    }

    /// The ground's two halves: the fallback manner's day and night for a cast member standing alone (`Manner.fallback`), or
    /// the style of the scene it was opened from and that style's twin. Nil for a scene whose style names no twin
    /// that can be found, and for a cast member standing alone where no manner is found or the manner has one look, as
    /// Neomod's has: there the cast member is drawn on that look's one ground, with nothing to switch to.
    public static func grounds(in setting: Setting) -> Styling.Twins? {
        guard let scene = setting.scene, FolderExport.notAScene(scene) == nil else {
            guard let manner = Manner.fallback, manner.twoGrounds else { return nil }
            return Styling.Twins(current: manner.day, twin: manner.night, currentIsDay: true)
        }
        guard let file = try? SceneFile(contentsOf: scene) else { return nil }
        return Styling.twins(in: file, styles: setting.styles)
    }

    /// Whether the canvas shows the night ground.
    public static func isNight(_ look: Look, in setting: Setting) -> Bool {
        if let night = look.night { return night }
        return grounds(in: setting).map { !$0.currentIsDay } ?? false
    }

    /// The look switched to the other ground; as it was where there is no other ground to switch to.
    public static func switched(_ look: Look, in setting: Setting) -> Look {
        guard grounds(in: setting) != nil else { return look }
        var next = look
        next.night = !isNight(look, in: setting)
        return next
    }

    /// The look showing `form`; as it was for a form the cast member does not have.
    public static func showing(_ form: String, _ look: Look, in file: SceneFile) -> Look {
        guard forms(in: file).contains(form) else { return look }
        var next = look
        next.form = form
        return next
    }

    /// The style the cast member is drawn in for `look`: nil for the scene's own, its twin's name where the night or the
    /// day asked for is the other half, and the fallback manner's day or night for a cast member standing alone. A twin the scene names
    /// by a path is given from the scene's folder, since the drawing then reads it by that name alone.
    public static func style(_ look: Look, in setting: Setting) -> String? {
        guard let scene = setting.scene, FolderExport.notAScene(scene) == nil else {
            return Manner.fallback.map { isNight(look, in: setting) ? $0.night : $0.day }
        }
        guard let pair = grounds(in: setting), isNight(look, in: setting) == pair.currentIsDay else { return nil }
        guard pair.twin.hasSuffix(".toml") else { return pair.twin }
        return URL(fileURLWithPath: pair.twin, relativeTo: scene.deletingLastPathComponent()).standardizedFileURL.path
    }

    // MARK: Params

    /// A param's name as typed, or nil where it is none: a letter or `_`, then letters, digits and `_`.
    public static func paramName(_ typed: String) -> String? {
        let s = typed.trimmingCharacters(in: .whitespaces)
        guard let first = s.first, first == "_" || (first.isASCII && first.isLetter),
              s.allSatisfy({ $0 == "_" || ($0.isASCII && ($0.isLetter || $0.isNumber)) }) else { return nil }
        return s
    }

    /// The names a cast member file declares.
    static func names(in file: SceneFile) -> [String] {
        ((file.value(at: "params") as? [String: Any]) ?? [:]).keys.sorted()
    }

    /// The params a string names, as the engine reads it: after a `$`, the longest declared name the run of name
    /// characters starts with.
    static func params(in s: String, declared: [String]) -> [String] {
        func starts(_ c: Character) -> Bool { c == "_" || (c.isASCII && c.isLetter) }
        func runs(_ c: Character) -> Bool { starts(c) || (c.isASCII && c.isNumber) }
        var out: [String] = []
        var i = s.startIndex
        while i < s.endIndex {
            let next = s.index(after: i)
            guard s[i] == "$", next < s.endIndex, starts(s[next]) else {
                i = next
                continue
            }
            var end = next
            while end < s.endIndex, runs(s[end]) { end = s.index(after: end) }
            let run = String(s[next..<end])
            if let name = declared.filter({ run.hasPrefix($0) }).max(by: { $0.count < $1.count }) {
                out.append(name)
                i = s.index(next, offsetBy: name.count)
            } else {
                // No param of that name: the engine refuses it, and here it is said as written.
                out.append(run)
                i = end
            }
        }
        return out
    }

    static func params(in value: Any?, declared: [String]) -> [String] {
        if let s = value as? String { return params(in: s, declared: declared) }
        if let a = value as? [Any] { return a.flatMap { params(in: $0, declared: declared) } }
        if let d = value as? [String: Any] { return d.keys.sorted().flatMap { params(in: d[$0], declared: declared) } }
        return []
    }

    /// Where a cast member file's templates and shapes use the param `name`: each place as the file addresses it
    /// (`shape[5].appear.at`).
    public static func uses(of name: String, in file: SceneFile) -> [String] {
        let declared = names(in: file)
        var out: [String] = []
        func walk(_ value: Any?, _ place: String) {
            if let d = value as? [String: Any] {
                for k in d.keys.sorted() { walk(d[k], place.isEmpty ? k : "\(place).\(k)") }
            } else if let a = value as? [Any] {
                for (i, v) in a.enumerated() { walk(v, "\(place)[\(i)]") }
            } else if let s = value as? String, params(in: s, declared: declared).contains(name) {
                out.append(place)
            }
        }
        walk(file.value(at: "template"), "template")
        walk(file.value(at: "shape"), "shape")
        return out
    }

    /// Add: a param with its default, a number where what is typed reads as one, text otherwise, and 0 where
    /// nothing is typed. Refused for a name that is none, or one the cast member already has.
    public static func addParam(_ typed: String, default value: String) -> Edit {
        Edit("Add Param") { file in
            guard let name = paramName(typed) else { throw Placing.Refusal(message: "A param's name is a letter or `_`, then letters, digits and `_`.") }
            if names(in: file).contains(name) { throw Placing.Refusal(message: "The cast member already has a param `\(name)`.") }
            try file.set(Params.value(value) ?? 0, at: SceneFile.Address([.key("params"), .key(name)]))
        }
    }

    /// A param's default changed; an empty field changes nothing, since a param has a default.
    public static func setDefault(_ name: String, to typed: String) -> Edit {
        Edit(name.prefix(1).uppercased() + name.dropFirst()) { file in
            guard names(in: file).contains(name), let value = Params.value(typed) else { return }
            try file.set(value, at: SceneFile.Address([.key("params"), .key(name)]))
        }
    }

    /// Remove: refused while a `$name` still uses the param, saying where; the `[params]` table goes with its last.
    public static func removeParam(_ name: String) -> Edit {
        Edit("Remove Param") { file in
            guard names(in: file).contains(name) else { return }
            let used = uses(of: name, in: file)
            if let first = used.first {
                let more = used.count > 1 ? " and \(used.count - 1) more" : ""
                throw Placing.Refusal(message: "`$\(name)` is still used by `\(first)`\(more). Release those values first.")
            }
            try file.remove(at: SceneFile.Address([.key("params"), .key(name)]))
            if names(in: file).isEmpty, file.value(at: "params") != nil { try file.remove(at: "params") }
        }
    }

    // MARK: A value written with a `$`

    /// The param that holds a key of a thing, its own or its template's: the first its value names. Nil for a
    /// plain value.
    public static func param(holding key: String, of thing: SceneFile.Address, in file: SceneFile) -> String? {
        params(in: FieldValue.written(key, of: thing, in: file), declared: names(in: file)).first
    }

    /// A field bound to a param: the key written as `"$name"` on the thing. Refused for a name the cast member does not
    /// declare.
    public static func bind(_ key: String, named label: String, to name: String, of thing: SceneFile.Address) -> Edit {
        Edit(label, needs: [thing]) { file in
            guard names(in: file).contains(name) else { throw Placing.Refusal(message: "The cast member has no param `\(name)`. Add it first.") }
            try file.set("$" + name, at: thing + key)
        }
    }

    /// A field released: the key written as the plain value it has with the params' defaults, on the thing.
    public static func release(_ key: String, named label: String, of thing: SceneFile.Address) -> Edit {
        Edit(label, needs: [thing]) { file in
            let defaults = (file.value(at: "params") as? [String: Any]) ?? [:]
            guard let written = FieldValue.written(key, of: thing, in: file) else { return }
            try file.set(plain(written, defaults), at: thing + key)
        }
    }

    /// A value with each `$name` answered by its default, as the engine does it: a string that is one `$name`
    /// becomes the default itself, with its type, and one among other text is written out.
    static func plain(_ value: Any, _ defaults: [String: Any]) -> Any {
        if let a = value as? [Any] { return a.map { plain($0, defaults) } }
        if let d = value as? [String: Any] { return d.mapValues { plain($0, defaults) } }
        guard let s = value as? String, s.contains("$") else { return value }
        let declared = Array(defaults.keys)
        let named = params(in: s, declared: declared)
        if named.count == 1, s == "$" + named[0], let whole = defaults[named[0]] { return whole }
        var out = s
        for name in Set(named).sorted(by: { $0.count > $1.count }) {
            guard let v = defaults[name] else { continue }
            out = out.replacingOccurrences(of: "$" + name, with: Params.text(v))
        }
        return out
    }

    // MARK: What is offered

    /// The acts a cast member's shape may be given and does not have: a shape's, without `tuck`, which goes to a cell of
    /// a scene's picture.
    public static func addable(to shape: SceneFile.Address, in file: SceneFile) -> [String] {
        // A cast member's uses of named moves are written in its text: a move from a library would not travel with it.
        Acting.addable(to: shape, in: file, cells: []).filter { $0 != "enter" && $0 != "leave" && $0 != "travel" }
    }

    /// Add Act in a cast member: the act at a time, and no `end`, which is the scene's to say.
    public static func add(_ act: String, to shape: SceneFile.Address, at time: Double) -> Edit {
        Acting.add(act, to: shape, at: time, cells: [], end: nil)
    }

    /// Insert offers every kind of shape in a cast member, and no Cast Member: a cast member file holds no other.
    public static let insertsCastMembers = false

    /// Insert in a cast member: a new shape of `kind`, appended last, standing at the frame's center as the cast member is drawn
    /// now, which it writes in the cast member's space; no `end`. Nil where `Inserting.keys` gives none.
    public static func insert(_ kind: String, in file: SceneFile, layout: SceneLayout, given: Inserting.Given = Inserting.Given()) -> (Edit, SceneFile.Address)? {
        guard var keys = Inserting.keys(of: kind, width: layout.width, height: layout.height, given: given) else { return nil }
        let o = layout.origin
        let v = Handle.turned(layout.width / 2 - o.x, layout.height / 2 - o.y, by: -o.tilt)
        let scale = o.scale == 0 ? 1 : o.scale
        if let i = keys.firstIndex(where: { $0.0 == "at" }) {
            keys[i] = ("at", [Placing.whole(v.x / scale), Placing.whole(v.y / scale)])
        }
        let count = (file.value(at: "shape") as? [Any])?.count ?? 0
        let made = keys
        let edit = Edit("Insert \(Inserting.title(kind))") { try $0.append(made, to: "shape") }
        return (edit, SceneFile.Address([.key("shape"), .index(count)]))
    }

    // MARK: Who uses it

    /// The scenes of a cast member's folder that use it: for a cast member in a folder named `props`, the scenes beside that
    /// folder, which is where the engine finds it; for any other, the scenes beside the cast member itself.
    public static func scenes(using castMember: URL) -> [URL] {
        let name = castMember.deletingPathExtension().lastPathComponent
        let own = castMember.deletingLastPathComponent()
        let folder = own.lastPathComponent == "props" ? own.deletingLastPathComponent() : own
        return Library.files(in: folder, extensions: Set(SceneFiles.extensions)).filter { file in
            guard file.standardizedFileURL != castMember.standardizedFileURL, FolderExport.notAScene(file) == nil else { return false }
            let values: [String: Any]?
            if file.pathExtension == "json" {
                values = ((try? JSONSerialization.jsonObject(with: Data(contentsOf: file))) as? [String: Any]).map(Upgrading.values)
            } else {
                values = (try? SceneFile(contentsOf: file)).map(Upgrading.values(of:))
            }
            return ((values?["shape"] as? [[String: Any]]) ?? []).contains { $0["cast-member"] as? String == name }
        }
    }

    /// The window's subtitle: that it is a cast member, and how many scenes of its folder use it.
    public static func subtitle(for castMember: URL) -> String {
        let count = scenes(using: castMember).count
        switch count {
        case 0: return "Cast Member · no movie of its folder places it"
        case 1: return "Cast Member · placed in 1 movie of its folder"
        default: return "Cast Member · placed in \(count) movies of its folder"
        }
    }
}
