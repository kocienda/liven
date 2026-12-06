import CoreGraphics
import Foundation

/// A style's face set: the face its people wear, drawn once. It is the file `face-set.toml` of a style folder, and
/// holds the eye, and for each of the lid, the brow and the mouth the keys its shapes are painted by and its named
/// states, each an outline, one of them the family's neutral. A state is shown by an amount from 0, the neutral, to
/// 1, the state as drawn, and the picture between is the blend of the two. A lid's and a brow's state draws the left
/// side, the right its mirror unless the state draws that too. An expression is a named setting of the parts, and
/// `rest` is the face the style's people wear when nothing is said.
///
/// The set's space is a box of 240 × 240 with the point between the two eyes at its center, x right and y down; an
/// outline is written in the box's coordinates, as a cast member's shape with a `box` is, so the center is
/// `[120, 120]`.
public struct FaceSet {
    /// The parts whose states a set draws, each a family of outlines or, for the eyes, of sizes.
    public enum Family: String, CaseIterable {
        case eyes, lid, brow, mouth

        /// The family as a refusal names it.
        var said: String {
            switch self {
            case .eyes: return "the eyes"
            case .lid: return "the lids"
            case .brow: return "the brows"
            case .mouth: return "the mouth"
            }
        }
    }

    public enum Side: Equatable { case left, right }

    /// One thing a setting names a state for: the eyes, one lid, one brow or the mouth.
    public enum Part: String, CaseIterable {
        case eyes
        case lidLeft = "lid-left", lidRight = "lid-right"
        case browLeft = "brow-left", browRight = "brow-right"
        case mouth

        public var family: Family {
            switch self {
            case .eyes: return .eyes
            case .lidLeft, .lidRight: return .lid
            case .browLeft, .browRight: return .brow
            case .mouth: return .mouth
            }
        }

        public var side: Side { self == .lidRight || self == .browRight ? .right : .left }
    }

    /// One state of the lid, the brow or the mouth as the set writes it.
    struct State {
        /// The left side's outline, or the mouth's.
        var d: PathData
        /// The right side's, where the set draws it; else it is the left's mirror.
        var right: PathData?
        /// The opacity of this side's eye at amount 1; 1 where not given. A lid's alone.
        var eye: Double = 1
    }

    /// The lid, the brow or the mouth: what paints its shapes, its neutral state and its states by name.
    struct Outlines {
        var keys: [String: Any]
        var neutral: String
        var states: [String: State]
    }

    /// What a face table changes: a state and an amount for each part it names, and a gaze where it gives one.
    public struct Change {
        public var parts: [Part: (state: String, amount: Double)] = [:]
        public var gaze: CGPoint?
    }

    /// The style folder the set belongs to.
    public let name: String
    public let about: String?
    /// The px the eyes travel at a gaze of length 1.
    public let reach: Double
    /// The order a staggered go moves the parts in: `brows`, `lids`, `eyes` and `mouth`, each once.
    public let order: [String]
    /// One eye's shape keys but its place and size.
    let eye: [String: Any]
    /// The eye's kind.
    let eyeKind: String
    /// The left eye's place from the point between the eyes; the right's is its mirror.
    let eyeAt: CGPoint
    /// The eye's size, one number or two.
    let eyeSize: [Double]
    /// The eyes' states by name, each a scale in x and y; `open`, the neutral, is 1 and is written nowhere.
    let eyeStates: [String: CGSize]
    let outlines: [Family: Outlines]
    /// The set's expressions by name, `rest` among them.
    let changes: [String: Change]
    /// What `liven check` says of the set and refuses nothing for: a state with another count of segments than its
    /// neutral, which blends by splitting.
    public let notes: [String]

    /// The side of the set's box, and the x its sides mirror about.
    static let box = 240.0
    static let center = box / 2

    /// The file's name in a style folder.
    static let file = "face-set.toml"
    /// The eyes' neutral.
    static let open = "open"

    /// The expression every set gives: its resting face.
    public static let rest = "rest"

    static let topKeys = ["about", "reach", "order", "eye", "eyes", "lid", "brow", "mouth", "expression"]
    static let parts = ["brows", "lids", "eyes", "mouth"]
    /// What paints a family's shapes, beside its `neutral`.
    static let paintKeys = Paint.keys + ["shadow", "radius", "opacity"]
    static let eyeKeys = ["kind", "at", "size"] + paintKeys
    /// A face table's keys: each part, `lids` and `brows` for both sides, and `gaze`.
    public static let faceKeys = ["eyes", "gaze", "lids", "lid-left", "lid-right", "brows", "brow-left", "brow-right", "mouth"]

    /// The set the file at `url` writes, named for the folder it is in.
    public init(contentsOf url: URL) throws {
        let text: String
        do { text = try String(contentsOf: url, encoding: .utf8) } catch { throw LivenError("cannot read the face set \(url.path)") }
        do { try self.init(text: text, name: url.deletingLastPathComponent().lastPathComponent) } catch let e as LivenError {
            throw LivenError("\(url.path): \(e.description)")
        }
    }

    /// The set `text` writes, as the style folder `name`'s.
    init(text: String, name: String) throws {
        self.name = name
        let t = Table(try TOML.parse(text), path: "")
        try t.only(Self.topKeys)
        about = try t.string("about")
        reach = try t.number("reach", or: 0)
        guard reach >= 0 else { throw LivenError("\(t.here("reach")) is the px the eyes travel at a gaze of length 1, a number of 0 or more") }
        if let o = t.values["order"] {
            guard let names = o as? [String], names.sorted() == Self.parts.sorted() else {
                throw LivenError("\(t.here("order")) is the order a go moves the parts in: \(Self.parts.joined(separator: ", ")), each once")
            }
            order = names
        } else {
            order = Self.parts
        }

        // The eye.
        let e = try t.require("eye", try t.table("eye"))
        try e.only(Self.eyeKeys)
        eyeKind = try e.string("kind") ?? "disc"
        let at = try e.require("at", try e.numbers("at", count: [2]))
        eyeAt = CGPoint(x: at[0], y: at[1])
        if let one = Table.double(e.values["size"]) { eyeSize = [one] } else { eyeSize = try e.require("size", try e.numbers("size", count: [2])) }
        guard eyeSize.allSatisfy({ $0 > 0 }) else { throw LivenError("\(e.here("size")) must be above 0") }
        var eyeShape = e.values
        eyeShape["at"] = nil
        eyeShape["size"] = nil
        eyeShape["kind"] = nil
        eye = eyeShape

        // The eyes' states.
        var scales: [String: CGSize] = [:]
        if let states = try t.table("eyes") {
            for name in states.values.keys.sorted() {
                try Self.checkName(name, at: states.here(name), what: "state")
                guard name != Self.open else { throw LivenError("\(states.here(name)) is the eyes' neutral, at scale 1, and takes no table") }
                let s = try states.require(name, try states.table(name))
                try s.only(["scale"])
                let scale: [Double]
                if let one = Table.double(s.values["scale"]) { scale = [one, one] } else { scale = try s.require("scale", try s.numbers("scale", count: [2])) }
                guard scale.allSatisfy({ $0 > 0 }) else { throw LivenError("\(s.here("scale")) must be above 0") }
                scales[name] = CGSize(width: scale[0], height: scale[1])
            }
        }
        eyeStates = scales

        // The lid, the brow and the mouth.
        var families: [Family: Outlines] = [:]
        var noted: [String] = []
        for family in [Family.lid, .brow, .mouth] {
            let f = try t.require(family.rawValue, try t.table(family.rawValue))
            var keys: [String: Any] = [:]
            var states: [String: State] = [:]
            for key in f.values.keys.sorted() where key != "neutral" {
                if Self.paintKeys.contains(key) { keys[key] = f.values[key]; continue }
                try Self.checkName(key, at: f.here(key), what: "state")
                let s = try f.require(key, try f.table(key))
                try s.only(family == .lid ? ["d", "d-right", "eye"] : family == .brow ? ["d", "d-right"] : ["d"])
                var state = State(d: try Self.outline(s, "d", required: true)!)
                state.right = try Self.outline(s, "d-right", required: false)
                if let eye = try s.number("eye") {
                    guard (0...1).contains(eye) else { throw LivenError("\(s.here("eye")) is the opacity of the eye under the lid, from 0 to 1") }
                    state.eye = eye
                }
                states[key] = state
            }
            guard let neutral = try f.string("neutral") else {
                throw LivenError("\(f.here("neutral")) is missing: it names the state \(family.said) take at amount 0")
            }
            guard let base = states[neutral] else {
                throw LivenError("\(f.here("neutral")) names `\(neutral)`, which is no state of \(family.said) (there are: \(Self.listed(Array(states.keys))))")
            }
            // Every state pairs with its neutral, each side with its own.
            for (name, state) in states.sorted(by: { $0.key < $1.key }) where name != neutral {
                for (key, a, b) in [("d", base.d, state.d), ("d-right", Self.right(base), Self.right(state))] where key == "d" || family != .mouth {
                    let at = "`\(family.rawValue).\(name).\(key)`"
                    do { _ = try PathData.paired(a, b) } catch PathData.Mismatch.subpaths(let from, let to) {
                        throw LivenError("\(at) has \(to) \(to == 1 ? "subpath" : "subpaths") where the neutral `\(neutral)` has \(from): a state is written as its neutral is")
                    } catch PathData.Mismatch.closed(let subpath, let from) {
                        throw LivenError("\(at) is \(from ? "open" : "closed") at subpath \(subpath) where the neutral `\(neutral)` is \(from ? "closed" : "open")")
                    }
                    let counts = (a.cubics().subpaths.map(\.segments.count), b.cubics().subpaths.map(\.segments.count))
                    if counts.0 != counts.1, key == "d" || state.right != nil || base.right != nil {
                        noted.append("\(at) has another count of segments than the neutral `\(neutral)`, so the two blend by splitting")
                    }
                }
            }
            families[family] = Outlines(keys: keys, neutral: neutral, states: states)
        }
        outlines = families
        notes = noted

        // The expressions, read once everything they name is known.
        var read: [String: Change] = [:]
        let known = (eyeStates: scales, outlines: families), setName = name
        if let expressions = try t.table("expression") {
            for name in expressions.values.keys.sorted() {
                try Self.checkName(name, at: expressions.here(name), what: "expression")
                let x = try expressions.require(name, try expressions.table(name))
                read[name] = try Self.change(x, set: setName, eyeStates: known.eyeStates, outlines: known.outlines)
            }
        }
        guard read[Self.rest] != nil else { throw LivenError("`expression.rest` is missing: it is the face the set's people wear at rest") }
        changes = read
    }

    /// A name of a state or an expression: lowercase letters, digits and hyphens, starting with a letter.
    static func checkName(_ name: String, at: String, what: String) throws {
        guard CastMembers.isRigName(name) else {
            throw LivenError("\(at) is no name for \(what == "expression" ? "an" : "a") \(what): lowercase letters, digits and hyphens, starting with a letter")
        }
    }

    static func outline(_ t: Table, _ key: String, required: Bool) throws -> PathData? {
        guard let text = try t.string(key) else {
            if required { throw LivenError("\(t.here(key)) is missing: the state's outline") }
            return nil
        }
        do { return try PathData(parsing: text) } catch let e as PathData.ParseError { throw LivenError("\(t.here(key)): \(e.description)") }
    }

    static func listed(_ names: [String]) -> String { names.sorted().joined(separator: ", ") }

    /// An outline mirrored left to right about the box's center, its commands in the order written.
    static func mirrored(_ d: PathData) -> PathData {
        func m(_ p: CGPoint) -> CGPoint { CGPoint(x: box - p.x, y: p.y) }
        return PathData(subpaths: d.subpaths.map { s in
            PathData.Subpath(start: m(s.start), segments: s.segments.map { seg in
                switch seg {
                case .line(let p): return .line(m(p))
                case .quad(let c, let p): return .quad(m(c), m(p))
                case .cubic(let c1, let c2, let p): return .cubic(m(c1), m(c2), m(p))
                }
            }, closed: s.closed)
        })
    }

    /// A state's right side: as the set draws it, else the left's mirror.
    static func right(_ state: State) -> PathData { state.right ?? mirrored(state.d) }

    // MARK: Listings

    /// The names of a family's states, its neutral among them, sorted.
    public func states(of family: Family) -> [String] {
        family == .eyes ? ([Self.open] + eyeStates.keys).sorted() : (outlines[family]?.states.keys.sorted() ?? [])
    }

    /// The name of a family's neutral state.
    public func neutral(of family: Family) -> String { family == .eyes ? Self.open : outlines[family]?.neutral ?? "" }

    /// The names of the set's expressions, sorted.
    public var expressions: [String] { changes.keys.sorted() }

    /// What the expression `name` sets; nil for a name the set does not have.
    public func expression(_ name: String) -> Change? { changes[name] }

    /// What paints a family's shapes: the keys its table writes.
    func keys(of family: Family) -> [String: Any] { family == .eyes ? eye : outlines[family]?.keys ?? [:] }

    // MARK: Pictures

    /// A lid's, a brow's or the mouth's outline in `state` at `amount`, in the set's box: the neutral as written at 0,
    /// the state as written at 1 and their blend between, the right side each one's own right. Nil for the eyes,
    /// which have no outline, and for a state the family lacks.
    public func picture(part: Family, side: Side = .left, state: String, amount: Double = 1) -> PathData? {
        guard let family = outlines[part], let to = family.states[state], let from = family.states[family.neutral] else { return nil }
        let right = side == .right && part != .mouth
        let a = right ? Self.right(from) : from.d, b = right ? Self.right(to) : to.d
        if amount == 0 || state == family.neutral { return a }
        if amount == 1 { return b }
        guard let (x, y) = try? PathData.paired(a, b) else { return nil }
        return PathData.blend(x, y, amount)
    }

    /// The scale of each eye in `state` at `amount`: 1 blended toward the state's. Nil for a state the eyes lack.
    public func eyeScale(state: String, amount: Double = 1) -> CGSize? {
        if state == Self.open { return CGSize(width: 1, height: 1) }
        guard let s = eyeStates[state] else { return nil }
        return CGSize(width: 1 + (s.width - 1) * amount, height: 1 + (s.height - 1) * amount)
    }

    /// The opacity of the eye under a lid in `state` at `amount`: 1 blended toward the state's `eye`.
    public func eyeOpacity(lid state: String, amount: Double = 1) -> Double {
        guard let eye = outlines[.lid]?.states[state]?.eye else { return 1 }
        return 1 + (eye - 1) * amount
    }

    // MARK: Face tables

    /// What the face table `t` changes, each state it names checked against this set.
    public func change(_ t: Table) throws -> Change {
        try Self.change(t, set: name, eyeStates: eyeStates, outlines: outlines)
    }

    /// Reads a face table: `lids` and `brows` set both sides, a side's own key winning over them whatever the order;
    /// a value is a state's name or `{ to = "<state>", amount = <0 to 1> }`; `gaze` is a direction of two numbers,
    /// its length held to 1.
    /// `own` is the parts a member draws as its own, which take the state `own` beside the set's.
    static func change(_ t: Table, set: String, eyeStates: [String: CGSize], outlines: [Family: Outlines], own: Set<Part> = []) throws -> Change {
        for k in t.values.keys.sorted() where !faceKeys.contains(k) {
            throw LivenError("\(t.here(k)) is not a part of a face (there are: \(faceKeys.joined(separator: ", ")))")
        }
        func value(_ key: String, _ family: Family, _ sides: [Part]) throws -> (state: String, amount: Double)? {
            guard let v = t.values[key] else { return nil }
            var state: String, amount = 1.0, at = t.here(key)
            if let s = v as? String { state = s } else {
                guard let x = try t.table(key) else { return nil }
                try x.only(["to", "amount"])
                state = try x.require("to", try x.string("to"))
                amount = try x.number("amount", or: 1)
                guard (0...1).contains(amount) else { throw LivenError("\(x.here("amount")) is how far toward the state the part goes, from 0 to 1") }
                at = x.here("to")
            }
            var names = family == .eyes ? [open] + eyeStates.keys : outlines[family].map { Array($0.states.keys) } ?? []
            if !sides.isEmpty, sides.allSatisfy(own.contains) { names.append(CastMembers.ownState) }
            guard names.contains(state) else {
                throw LivenError("\(at) names `\(state)`, which is no state of \(family.said) in the face set `\(set)` (there are: \(listed(names)))")
            }
            return (state, amount)
        }
        var out = Change()
        if let v = try value("eyes", .eyes, []) { out.parts[.eyes] = v }
        if let v = try value("mouth", .mouth, [.mouth]) { out.parts[.mouth] = v }
        for (both, family, sides) in [("lids", Family.lid, [Part.lidLeft, .lidRight]), ("brows", .brow, [.browLeft, .browRight])] {
            if let v = try value(both, family, sides) { for side in sides { out.parts[side] = v } }
            for side in sides { if let v = try value(side.rawValue, family, [side]) { out.parts[side] = v } }
        }
        if t.has("gaze") {
            guard let g = try? t.numbers("gaze", count: [2]) else {
                throw LivenError("\(t.here("gaze")) is the way the eyes look, two numbers `[x, y]`: `[0, 0]` straight ahead, a length of 1 as far as they go")
            }
            let length = hypot(g[0], g[1])
            out.gaze = length > 1 ? CGPoint(x: g[0] / length, y: g[1] / length) : CGPoint(x: g[0], y: g[1])
        }
        return out
    }

    // MARK: Finding a set

    /// The set a member wears: the one of the style folder `named`, looked for in the styles folder, then the movie's
    /// own style folder where it is the one named (a library's style read by path), and then among the carried
    /// folders; where the member names none, the set of the movie's style folder, else of the first
    /// folder of the fallback chain that has one. Refused, with where it looked, where there is none.
    public static func find(named: String?, style: Style?, styles: URL?) throws -> FaceSet {
        var looked: [String] = []
        func set(of folder: StyleFolder?) throws -> FaceSet? {
            guard let folder else { return nil }
            guard let url = folder.faceSet else { looked.append(folder.url.path); return nil }
            return try FaceSet(contentsOf: url)
        }
        if let named {
            let own = styles.flatMap { StyleFolder(url: $0.appendingPathComponent(named, isDirectory: true)) }
            let movies = style?.folder.flatMap { $0.name == named ? $0 : nil }
            if let found = try set(of: own) ?? set(of: movies) ?? set(of: StyleFolder.carried.first { $0.name == named }) { return found }
            throw LivenError("no face set `\(named)`: no style folder of that name holds a `\(file)`" + (looked.isEmpty ? "" : " (looked in \(looked.joined(separator: ", ")))"))
        }
        if let found = try set(of: style?.folder) { return found }
        for folder in StyleCast.chain { if let found = try set(of: folder) { return found } }
        throw LivenError("no face set found: no `\(file)`" + (looked.isEmpty ? " in any style folder" : " in \(looked.joined(separator: ", "))"))
    }

    /// The set a style folder's people wear: the folder's own, else that of the first folder of the fallback chain
    /// that has one; nil where none reads.
    public static func worn(in folder: StyleFolder?) -> FaceSet? {
        for candidate in [folder].compactMap({ $0 }) + StyleCast.chain {
            if let url = candidate.faceSet, let set = try? FaceSet(contentsOf: url) { return set }
        }
        return nil
    }
}

extension StyleFolder {
    /// The file of the style's face set, `face-set.toml`; nil where the folder has none.
    public var faceSet: URL? {
        let file = url.appendingPathComponent(FaceSet.file)
        return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }
}
