import CoreGraphics
import Foundation

/// A sprite's face as it is set: a state and an amount for each part, and where the eyes look.
struct FaceSetting {
    var parts: [FaceSet.Part: (state: String, amount: Double)] = [:]
    /// The way the eyes look, its length from 0, straight ahead, to 1, as far as they go.
    var gaze = CGPoint.zero

    /// Every part at its family's neutral, the eyes straight ahead.
    static func neutral(of set: FaceSet) -> FaceSetting {
        var out = FaceSetting()
        for part in FaceSet.Part.allCases { out.parts[part] = (set.neutral(of: part.family), 1) }
        return out
    }

    /// The setting with `change` laid over it: each part it names, and its gaze where it gives one.
    func applying(_ change: FaceSet.Change) -> FaceSetting {
        var out = self
        for (part, value) in change.parts { out.parts[part] = value }
        if let gaze = change.gaze { out.gaze = gaze }
        return out
    }

    /// The setting a sprite or a go asks of `member`'s face over this one: an `expression` replaces it whole, each
    /// part it does not name at its neutral and the eyes straight ahead (`rest` the member's own resting face), and
    /// `face` then changes the parts it names. An expression is the movie's of that name, else the set's. `expression`
    /// carries where it is written, for a refusal; a part the member lacks is refused in `face` and left out of an
    /// expression.
    func applying(expression: (name: String, here: String)?, face table: Table?, of member: CastMembers.Face,
                  movie: [String: Table], castMember: String) throws -> FaceSetting {
        var out = self
        if let expression {
            let set = member.set
            if expression.name == FaceSet.rest {
                out = member.rest
            } else if let written = movie[expression.name] {
                out = FaceSetting.neutral(of: set).applying(try member.change(written))
            } else if let change = set.expression(expression.name) {
                out = FaceSetting.neutral(of: set).applying(change)
            } else {
                let names = Set(movie.keys).union(set.expressions)
                throw LivenError("\(expression.here) names `\(expression.name)`, which is no expression of the movie or of the face set `\(set.name)` (there are: \(FaceSet.listed(Array(names))))")
            }
        }
        if let table {
            for key in table.values.keys.sorted() {
                guard let family = CastMembers.faceFamily(of: key), member.lacks.contains(family) else { continue }
                throw LivenError("\(table.here(key)): the cast member `\(castMember)` lacks its \(family) (`lacks` in its `[face]`)")
            }
            out = out.applying(try member.change(table))
        }
        return out
    }
}

/// A sprite's face as the app and `liven check` list it: the set it wears, each part's states and the expressions it
/// may take, and what the sprite writes of its face and head.
public struct FaceListing {
    /// The sprite's group.
    public let sprite: String
    public let castMember: String
    /// The face set's name.
    public let set: String
    /// The form the sprite is drawn in; nil for the full form, the one a face is shown in.
    public let form: String?
    /// Each part the member wears, `eyes`, `lid-left`, `lid-right`, `brow-left`, `brow-right` and `mouth`, with its
    /// states sorted, `own` among them where the member draws one.
    public let states: [(part: String, states: [String])]
    /// Each part's neutral, by the part's name: the state it takes at amount 0, from which an amount blends toward
    /// another, so the neutral itself looks the same at every amount.
    public let neutrals: [String: String]
    /// The expressions it may take: the movie's and the set's, sorted.
    public let expressions: [String]
    /// What the sprite writes: its `expression`, its `face` table and its `head`.
    public let expression: String?
    public let face: [String: Any]?
    public let head: (tilt: Double, by: [Double])?
    /// The movie's own expressions, sorted, which win over the set's of the same name.
    public let movieExpressions: [String]
    /// The face the sprite rests in, its `expression` and `face` worked out: each part it wears with its state and
    /// amount, and where its eyes look.
    public let setting: Given

    /// A face as an expression or a sprite gives it: a state and an amount for each part the member wears, by the
    /// part's name, and the gaze, `[x, y]`.
    public struct Given {
        public let parts: [String: (state: String, amount: Double)]
        public let gaze: [Double]

        init(_ setting: FaceSetting, wears: (FaceSet.Part) -> Bool) {
            var parts: [String: (state: String, amount: Double)] = [:]
            for (part, value) in setting.parts where wears(part) { parts[part.rawValue] = value }
            self.parts = parts
            gaze = [Double(setting.gaze.x), Double(setting.gaze.y)]
        }
    }

    private let member: CastMembers.Face
    private let movie: [String: Table]

    init(_ use: CastMembers.UseFace) {
        let face = use.face
        sprite = use.use
        castMember = use.castMember
        set = face.set.name
        form = use.form
        states = FaceSet.Part.allCases.filter(face.wears).map { ($0.rawValue, face.states(of: $0)) }
        neutrals = Dictionary(uniqueKeysWithValues: FaceSet.Part.allCases.filter(face.wears).map { ($0.rawValue, face.set.neutral(of: $0.family)) })
        expressions = Array(Set(face.set.expressions + use.movie.keys)).sorted()
        expression = use.expression
        self.face = use.written
        head = use.headWritten.map { ($0.tilt, $0.by) }
        movieExpressions = use.movie.keys.sorted()
        setting = Given(use.rest, wears: face.wears)
        member = face
        movie = use.movie
    }

    /// The face `expression` gives this sprite with no `face` beside it, each part it does not name at its neutral;
    /// nil, or `rest`, is the member's own resting face. Nil for a name that is no expression.
    public func given(by expression: String?) -> Given? {
        guard let setting = try? member.rest.applying(expression: (expression ?? FaceSet.rest, ""), face: nil, of: member,
                                                       movie: movie, castMember: castMember) else { return nil }
        return Given(setting, wears: member.wears)
    }

    /// The line `liven check` prints of a member's face after its `rig:` line: each family's states, a side's own
    /// among them, and the expressions, each list sorted.
    public var line: String {
        var families: [String] = []
        for (family, parts) in [("eyes", ["eyes"]), ("lids", ["lid-left", "lid-right"]), ("brows", ["brow-left", "brow-right"]), ("mouth", ["mouth"])] {
            let names = Set(states.filter { parts.contains($0.part) }.flatMap(\.states))
            if !names.isEmpty { families.append("\(family) \(names.sorted().joined(separator: ", "))") }
        }
        return "face: " + (families + ["expressions " + expressions.joined(separator: ", ")]).joined(separator: "; ")
    }
}

/// How a sprite's head is set apart from its pose: a tilt in degrees and a shift in the member's own px, each added to
/// what the pose gives the part `head`.
struct HeadSetting: Equatable {
    var tilt = 0.0
    var by = [0.0, 0.0]

    /// `head = { tilt = <degrees>, by = [dx, dy] }`, either key optional.
    init(tilt: Double = 0, by: [Double] = [0, 0]) {
        self.tilt = tilt
        self.by = by
    }

    init(_ t: Table) throws {
        for k in t.values.keys.sorted() where !["tilt", "by"].contains(k) {
            throw LivenError("\(t.here(k)) is not a key of a head's setting (there are: by, tilt)")
        }
        guard t.values["tilt"] == nil || Table.double(t.values["tilt"]) != nil else {
            throw LivenError("\(t.here("tilt")) is the degrees the head turns, added to its pose's, a number")
        }
        tilt = try t.number("tilt", or: 0)
        if t.has("by") {
            guard let by = try? t.numbers("by", count: [2]) else {
                throw LivenError("\(t.here("by")) is how far the head moves, `[dx, dy]` in the cast member's own px")
            }
            self.by = by
        }
    }
}

/// A cast member's face: where the style's face set sits on it. The member's file says it in `[face]`, and each
/// sprite of the member is given the set's shapes there as its own, nothing added at run time: the group
/// `<use>/eyes` holding `eye-left` and `eye-right`, then `lid-left`, `lid-right`, `brow-left`, `brow-right` and
/// `mouth`, each a shape with the outline its part's setting gives at rest.
extension CastMembers {
    /// The names a face gives its sprite: the group and the seven shapes, in their draw order.
    static let faceThings = ["eyes", "eye-left", "eye-right", "lid-left", "lid-right", "brow-left", "brow-right", "mouth"]
    /// The names a member with a face keeps for it: its things, and `lids` and `brows`, which name both sides.
    static let faceNames = faceThings + ["lids", "brows"]
    /// The things `lids` and `brows` stand for.
    static let faceSides = ["lids": ["lid-left", "lid-right"], "brows": ["brow-left", "brow-right"]]
    /// What `[face]` may say.
    static let faceKeys = ["set", "at", "scale", "in", "after", "before", "skin", "flip", "lacks", "own", "paint"]
    /// The parts a member may lack, and what `[face.paint]` paints by.
    static let faceFamilies = ["eyes", "lids", "brows", "mouth"]
    /// The family a key of a face table sets, as `lacks` names it: `gaze` is the eyes'; nil for a key that is none.
    static func faceFamily(of key: String) -> String? {
        switch key {
        case "eyes", "gaze": return "eyes"
        case "lids", "lid-left", "lid-right": return "lids"
        case "brows", "brow-left", "brow-right": return "brows"
        case "mouth": return "mouth"
        default: return nil
        }
    }
    /// The parts a member may draw as its own in `[face.own]`.
    static let ownParts: [FaceSet.Part] = [.lidLeft, .lidRight, .browLeft, .browRight, .mouth]
    /// The state a part a member draws as its own is in at rest.
    static let ownState = "own"
    /// A shape's keys that only the expansion writes, which no file may: the name a face's lid, brow or mouth bends
    /// by, and an eye's rank in its group, so a face moves under the hand its member's own features had; and the mark
    /// a use's label carries, which a contact shadow's box leaves out.
    static let internalShapeKeys = ["wobble-seed", "wobble-rank", "label-of", "surface-grid", "soften-grid", "cast-offset-grid"]

    /// Whether a shape of the expanded movie is one a face made: a member's, though no file writes it.
    static func isFaceShape(_ shape: Table) -> Bool { shape.has("wobble-seed") || shape.has("wobble-rank") }

    /// A member's `[face]` as read.
    struct Face {
        var set: FaceSet
        /// The point between the eyes, in the member's own space.
        var at: [Double]
        /// The set's px to the member's.
        var scale: Double
        /// The part the face is in; nil for the sprite itself.
        var part: String?
        /// Where the face is drawn among the member's shapes: each place a shape's `id` and the part drawn just
        /// after it, or just before. With none, the whole face is drawn after the full form's last shape.
        var places: [Place]
        /// The paint the set's `$skin` takes, as the member writes it.
        var skin: Any?
        /// The whole face mirrored left to right.
        var flip: Bool
        /// The families the member does not wear.
        var lacks: Set<String>
        /// The member's own resting outlines, in the set's space, as written before any flip.
        var own: [FaceSet.Part: PathData]
        /// Paint laid over the set's, by family.
        var paint: [String: [String: Any]]
        var table: Table

        /// One place a member gives its face among its shapes: the part of `eyes`, `lids`, `brows` and `mouth`
        /// drawn just `after` the shape `id`, or just before it.
        struct Place: Equatable {
            var family: String
            var after: Bool
            var id: String
        }

        /// The families the member wears, in the order a face is drawn.
        var worn: [String] { CastMembers.faceFamilies.filter { !lacks.contains($0) } }

        /// The face as runs of parts drawn together, each with its place: `after` a shape, before one, or, with no
        /// id, after the full form's last. A part drawn `after` a shape starts a run that the parts with no place of
        /// their own follow; a part drawn before one ends a run of the parts with none before it; and what is left
        /// is drawn last.
        var runs: [(families: [String], after: Bool, id: String?)] {
            Face.runs(worn: worn, places: places)
        }

        static func runs(worn: [String], places: [Place]) -> [(families: [String], after: Bool, id: String?)] {
            var out: [(families: [String], after: Bool, id: String?)] = []
            var pending: [String] = [], following = false
            for family in worn {
                if let place = places.first(where: { $0.family == family }) {
                    if place.after {
                        if !pending.isEmpty { out.append((pending, true, nil)) }
                        pending = []
                        out.append(([family], true, place.id))
                        following = true
                    } else {
                        out.append((pending + [family], false, place.id))
                        pending = []
                        following = false
                    }
                } else if following {
                    out[out.count - 1].families.append(family)
                } else {
                    pending.append(family)
                }
            }
            if !pending.isEmpty { out.append((pending, true, nil)) }
            return out
        }

        func wears(_ part: FaceSet.Part) -> Bool {
            switch part.family {
            case .eyes: return !lacks.contains("eyes")
            case .lid: return !lacks.contains("lids")
            case .brow: return !lacks.contains("brows")
            case .mouth: return !lacks.contains("mouth")
            }
        }

        /// The member's resting face: the set's `rest`, with each part the member draws as its own at `own`.
        var rest: FaceSetting {
            var out = FaceSetting.neutral(of: set).applying(set.expression(FaceSet.rest) ?? FaceSet.Change())
            for part in own.keys { out.parts[part] = (CastMembers.ownState, 1) }
            return out
        }

        /// The names of a part's states for this member: its family's, and `own` where the member draws one.
        func states(of part: FaceSet.Part) -> [String] {
            (set.states(of: part.family) + (own[part] != nil ? [CastMembers.ownState] : [])).sorted()
        }

        /// What the face table `t` changes on this member: each state it names checked against the set, `own`
        /// among a part's states where the member draws one of its own.
        func change(_ t: Table) throws -> FaceSet.Change {
            try FaceSet.change(t, set: set.name, eyeStates: set.eyeStates, outlines: set.outlines, own: Set(own.keys))
        }

        /// The scale of each eye in `setting`, about its own center.
        func eyeScale(_ setting: FaceSetting) -> CGSize {
            let eyes = setting.parts[.eyes] ?? (FaceSet.open, 1)
            return set.eyeScale(state: eyes.state, amount: eyes.amount) ?? CGSize(width: 1, height: 1)
        }

        /// How much of one side's eye shows in `setting`, under that side's lid: 1 where the lid hides none of it.
        func eyeShowing(_ setting: FaceSetting, side: FaceSet.Side) -> Double {
            setting.parts[side == .left ? .lidLeft : .lidRight].map { set.eyeOpacity(lid: $0.state, amount: $0.amount) } ?? 1
        }

        /// The opacity an eye is painted at with nothing of it hidden.
        var eyeOpacity: Double {
            Table.double(paint["eyes"]?["opacity"]) ?? Table.double(set.keys(of: .eyes)["opacity"]) ?? 1
        }

        /// A lid's, a brow's or the mouth's outline in `state` at `amount`, in the set's box, mirrored whole for a
        /// flipped member; nil for the eyes and for a state the part lacks.
        func outline(_ part: FaceSet.Part, state: String, amount: Double) -> PathData? {
            var d: PathData?
            if state == CastMembers.ownState, let mine = own[part] {
                if amount == 1 { d = mine } else if let from = set.picture(part: part.family, side: part.side, state: set.neutral(of: part.family)),
                                                    let (x, y) = try? PathData.paired(from, mine) {
                    d = amount == 0 ? from : PathData.blend(x, y, amount)
                }
            } else {
                d = set.picture(part: part.family, side: part.side, state: state, amount: amount)
            }
            return flip ? d.map(FaceSet.mirrored) : d
        }
    }

    /// One sprite's face: whose it is, the form it is drawn in, and its setting at rest.
    struct UseFace {
        /// The sprite's group.
        var use: String
        var castMember: String
        /// The form the sprite is drawn in; nil for the full form. A smaller form rests and shows no face of the set.
        var form: String?
        var face: Face
        /// The setting the sprite's shapes are written in.
        var rest: FaceSetting
        /// The head's setting the sprite's part `head` is written in.
        var head: HeadSetting
        /// What the sprite writes: its `expression`, its `face` table's values and its `head`.
        var expression: String?
        var written: [String: Any]?
        var headWritten: HeadSetting?
        /// The movie's own expressions.
        var movie: [String: Table]
    }

    /// One sprite's head: whose it is, the form it is drawn in, and the setting its part `head` is written in, for a
    /// sprite whose member has that part.
    struct UseHead {
        var use: String
        var castMember: String
        var form: String?
        var head: HeadSetting
    }

    /// A member's `[face]`, read and checked against the rest of its file; nil for a member with none. `parts`,
    /// `slots` and `ids` are the member's other names, and `params` its params' names. `find` gives the set a name,
    /// or none, stands for.
    static func face(of file: Table, name: String, parts: [String], slots: [String], ids: Set<String>, params: [String],
                     find: (String?) throws -> FaceSet) throws -> Face? {
        guard let t = try file.table("face") else { return nil }
        try t.only(faceKeys)
        for taken in faceNames where parts.contains(taken) || slots.contains(taken) || ids.contains(taken) {
            let what = parts.contains(taken) ? "a part" : slots.contains(taken) ? "a slot" : "a shape's `id`"
            throw LivenError("`\(t.path)`: the cast member `\(name)` has \(what) named `\(taken)`, a name its face keeps (\(faceNames.joined(separator: ", ")))")
        }
        let set: FaceSet
        do { set = try find(try t.string("set")) } catch { throw LivenError("`\(t.path)`: \(error)") }
        let at = try t.require("at", try t.numbers("at", count: [2]))
        let scale = try t.number("scale", or: 1)
        guard scale > 0 else { throw LivenError("\(t.here("scale")) is the face set's px to the member's, a number above 0") }
        let part = try t.string("in") ?? (parts.contains("head") ? "head" : nil)
        if let part, !parts.contains(part) {
            throw LivenError("\(t.here("in")) names `\(part)`, which is no part of the cast member `\(name)` (\(parts.isEmpty ? "it has none" : "its parts: \(parts.joined(separator: ", "))"))")
        }
        var lacks: Set<String> = []
        if let l = t.values["lacks"] {
            guard let names = l as? [String], names.allSatisfy(faceFamilies.contains) else {
                throw LivenError("\(t.here("lacks")) lists the parts the member does not wear, of \(faceFamilies.joined(separator: ", "))")
            }
            lacks = Set(names)
        }
        // Its place among the member's shapes: one shape's `id` for the whole face, or a part's own where the
        // member draws other shapes between its features.
        let worn = faceFamilies.filter { !lacks.contains($0) }
        var places: [Face.Place] = []
        if t.values["after"] is String, t.values["before"] is String {
            throw LivenError("`\(t.path)` is drawn `after` one shape or `before` one, not both")
        }
        for key in ["after", "before"] where t.has(key) {
            var named: [(family: String, id: String, here: String)] = []
            if let id = t.values[key] as? String {
                // One shape places the whole face: its first part after it, or its last before it.
                if let family = key == "after" ? worn.first : worn.last { named.append((family, id, t.here(key))) }
            } else {
                let by = try t.require(key, try t.table(key))
                for family in by.values.keys.sorted() {
                    guard faceFamilies.contains(family) else {
                        throw LivenError("\(by.here(family)) is not a part of the face to place (there are: \(faceFamilies.joined(separator: ", ")))")
                    }
                    guard worn.contains(family) else { throw LivenError("\(by.here(family)): the member lacks that part (`lacks`), so it has no place") }
                    named.append((family, try by.require(family, try by.string(family)), by.here(family)))
                }
            }
            for place in named {
                guard ids.contains(place.id) else {
                    throw LivenError("\(place.here) names `\(place.id)`, which is no shape's `id` of the cast member `\(name)` (\(ids.isEmpty ? "it has none" : "there are: \(ids.sorted().joined(separator: ", "))"))")
                }
                if places.contains(where: { $0.family == place.family }) {
                    throw LivenError("\(place.here): the face's \(place.family) are drawn `after` one shape or `before` one, not both")
                }
                places.append(Face.Place(family: place.family, after: key == "after", id: place.id))
            }
        }
        var skin: Any? = t.values["skin"]
        if skin == nil, params.contains("skin") { skin = "$skin" }
        let asks = ([FaceSet.Family.eyes, .lid, .brow, .mouth].filter { f in
            !lacks.contains(f == .lid ? "lids" : f == .brow ? "brows" : f.rawValue)
        }).contains { set.keys(of: $0).values.contains { $0 as? String == "$skin" } }
        if asks, skin == nil {
            throw LivenError("\(t.here("skin")) is missing: the face set `\(set.name)` paints with the wearer's skin, and the cast member `\(name)` has no `skin` param to give it")
        }
        var face = Face(set: set, at: at, scale: scale, part: part, places: places, skin: skin, flip: try t.bool("flip"),
                        lacks: lacks, own: [:], paint: [:], table: t)
        if let own = try t.table("own") {
            for key in own.values.keys.sorted() {
                guard let part = ownParts.first(where: { $0.rawValue == key }) else {
                    throw LivenError("\(own.here(key)) is not a part a member draws as its own (there are: \(ownParts.map(\.rawValue).joined(separator: ", ")))")
                }
                guard face.wears(part) else { throw LivenError("\(own.here(key)): the member lacks that part (`lacks`), so it has none of its own") }
                let d = try FaceSet.outline(own, key, required: true)!
                // Its own outline is a state of the part, so it pairs with the part's neutral as a set's state does.
                let neutral = set.neutral(of: part.family)
                if let from = set.picture(part: part.family, side: part.side, state: neutral) {
                    do { _ = try PathData.paired(from, d) } catch PathData.Mismatch.subpaths(let a, let b) {
                        throw LivenError("\(own.here(key)) has \(b) \(b == 1 ? "subpath" : "subpaths") where the face set `\(set.name)`'s `\(neutral)` has \(a): an outline of its own is written as the set's are")
                    } catch PathData.Mismatch.closed(_, let a) {
                        throw LivenError("\(own.here(key)) is \(a ? "open" : "closed") where the face set `\(set.name)`'s `\(neutral)` is \(a ? "closed" : "open")")
                    }
                }
                face.own[part] = d
            }
        }
        if let paint = try t.table("paint") {
            for key in paint.values.keys.sorted() {
                guard faceFamilies.contains(key) else {
                    throw LivenError("\(paint.here(key)) is not a part of the face to paint (there are: \(faceFamilies.joined(separator: ", ")))")
                }
                if let color = paint.values[key] as? String {
                    // A color alone paints what the set paints the part with: its line where it is a line, else its fill.
                    let family: FaceSet.Family = key == "lids" ? .lid : key == "brows" ? .brow : key == "eyes" ? .eyes : .mouth
                    let keys = set.keys(of: family)
                    face.paint[key] = [keys["fill"] as? Bool == false && keys["stroke"] != nil ? "stroke" : "color": color]
                } else {
                    let p = try paint.require(key, try paint.table(key))
                    try p.only(Paint.keys)
                    face.paint[key] = p.values
                }
            }
        }
        return face
    }

    /// The place a face part's shape or its entry is named at in a refusal.
    static func facePlace(_ name: String, _ thing: String) -> String { "cast member \(name):.face.\(thing)" }

    /// The group `<use>/eyes` of a face, as a part's is written: at the point between the eyes, moved by the gaze,
    /// in the space of the part the face is in, whose joint is `joint`.
    static func eyesGroup(_ face: Face, setting: FaceSetting, joint: [Double]) -> [String: Any] {
        let reach = face.set.reach * face.scale
        return ["at": [face.at[0] + Double(setting.gaze.x) * reach - joint[0], face.at[1] + Double(setting.gaze.y) * reach - joint[1]]]
    }

    /// The shapes of a face in `setting`, in their draw order, written in the member's own space as its file's
    /// shapes are: each eye `in` the part `eyes`, the rest `in` the face's part. A part the member lacks is left
    /// out. `use` is the sprite's group, by whose name a part's bend is seeded. Each is given with the family it
    /// is of, by which the member places it.
    static func faceShapes(_ face: Face, setting: FaceSetting, use: String) -> [(thing: String, family: String, values: [String: Any])] {
        let set = face.set, s = face.scale
        func painted(_ family: FaceSet.Family, _ name: String) -> [String: Any] {
            var keys = set.keys(of: family).mapValues { v -> Any in v as? String == "$skin" ? (face.skin ?? v) : v }
            for (k, v) in face.paint[name] ?? [:] { keys[k] = v }
            return keys
        }
        var out: [(String, String, [String: Any])] = []
        if face.wears(.eyes) {
            let scale = face.eyeScale(setting)
            for (rank, side) in [(1, FaceSet.Side.left), (2, .right)] {
                var eye = painted(.eyes, "eyes")
                // The left eye stands at the set's place and the right at its mirror; a flipped face swaps them.
                let sign = (side == .left) != face.flip ? 1.0 : -1.0
                eye["kind"] = set.eyeKind
                eye["id"] = side == .left ? "eye-left" : "eye-right"
                eye["in"] = "eyes"
                eye["at"] = [face.at[0] + sign * Double(set.eyeAt.x) * s, face.at[1] + Double(set.eyeAt.y) * s]
                let wide = Double(scale.width), tall = Double(scale.height)
                if set.eyeSize.count == 1, wide == tall {
                    eye["size"] = set.eyeSize[0] * s * wide
                } else {
                    let w = set.eyeSize[0], h = set.eyeSize.count > 1 ? set.eyeSize[1] : set.eyeSize[0]
                    eye["size"] = [w * s * wide, h * s * tall]
                }
                let opacity = face.eyeShowing(setting, side: side)
                if opacity != 1 { eye["opacity"] = (Table.double(eye["opacity"]) ?? 1) * opacity }
                eye["wobble-rank"] = Double(rank)
                out.append((eye["id"] as! String, "eyes", eye))
            }
        }
        // The names the member's own features had, which each side still bends by.
        let seeds: [FaceSet.Family: String] = [.lid: "lids", .brow: "brows", .mouth: "mouth"]
        for part in [FaceSet.Part.lidLeft, .lidRight, .browLeft, .browRight, .mouth] where face.wears(part) {
            let now = setting.parts[part] ?? (set.neutral(of: part.family), 1)
            guard let d = face.outline(part, state: now.state, amount: now.amount) else { continue }
            let both = seeds[part.family]!
            var shape = painted(part.family, part.family == .mouth ? "mouth" : both)
            shape["kind"] = "path"
            shape["id"] = part.rawValue
            if let within = face.part { shape["in"] = within }
            shape["box"] = [FaceSet.box, FaceSet.box]
            shape["at"] = face.at
            shape["size"] = [FaceSet.box * s, FaceSet.box * s]
            shape["d"] = d.text
            shape["wobble-seed"] = scoped(both, in: use)
            out.append((part.rawValue, part.family == .mouth ? "mouth" : both, shape))
        }
        return out
    }
}

extension PathData {
    /// The outline as path data that reads back as the same numbers: `M`, then `L`, `Q` and `C` with every point
    /// absolute, and `Z` where a subpath is closed.
    var text: String {
        func n(_ v: Double) -> String { v == v.rounded() && abs(v) < 1e15 ? String(Int(v)) : "\(v)" }
        func p(_ q: CGPoint) -> String { "\(n(q.x)) \(n(q.y))" }
        var out: [String] = []
        for s in subpaths {
            out.append("M \(p(s.start))")
            for seg in s.segments {
                switch seg {
                case .line(let q): out.append("L \(p(q))")
                case .quad(let c, let q): out.append("Q \(p(c)) \(p(q))")
                case .cubic(let c1, let c2, let q): out.append("C \(p(c1)) \(p(c2)) \(p(q))")
                }
            }
            if s.closed { out.append("Z") }
        }
        return out.joined(separator: " ")
    }
}
