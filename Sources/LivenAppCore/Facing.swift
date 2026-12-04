// The Property Inspector's Face section: what a selected sprite's face is set to and the edits that change it. A
// sprite writes its face in three keys, `expression`, a name; `face`, a table of the parts it changes over that
// expression; and `head`, a tilt. The listing reads the engine's `FaceListing` for what the face comes to, and each
// edit writes the fewest keys that say it: a part set to what the expression already gives is not written, `rest` is
// no `expression` at all, and a table left empty is taken out.
//
// The same edits set a face only to look at (`FaceWear`): a cast member's window and the Audition draw a member in a
// face written to no file, held as the one table a use would write it in.

import Foundation
import LivenKit

public enum Facing {
    /// A part's state and how far it is from its neutral toward it, 0 to 1.
    public struct Value: Equatable, Sendable {
        public var state: String
        public var amount: Double

        public init(_ state: String, amount: Double = 1) {
            self.state = state
            self.amount = amount
        }

        /// What a movie writes for it: the state's name at amount 1, else `{ to, amount }`.
        var written: Any {
            amount == 1 ? state : [("to", state as Any), ("amount", amount as Any)] as [(String, Any)]
        }

        /// The value a movie's `face` key holds; nil for one that is no state.
        init?(written: Any?) {
            if let name = written as? String {
                self.init(name)
            } else if let table = written as? [String: Any], let name = table["to"] as? String {
                self.init(name, amount: Facing.number(table["amount"]) ?? 1)
            } else {
                return nil
            }
        }
    }

    /// One side of a family, or the whole of one that has no sides: the `face` key that sets it, the states it may
    /// take, what it is set to, and its neutral, the state it takes at amount 0.
    public struct Side: Equatable, Sendable {
        public let key: String
        public let states: [String]
        public let value: Value
        public let neutral: String

        /// Whether its amount changes what is drawn: an amount blends from the neutral toward the state, so the
        /// neutral itself is the same at every amount.
        public var blends: Bool { value.state != neutral }
    }

    /// The eyes, the lids, the brows or the mouth.
    public struct Family: Equatable, Sendable {
        /// The `face` key that sets the whole family: `eyes`, `lids`, `brows` or `mouth`.
        public let key: String
        public let title: String
        /// One side for the eyes and the mouth; the left and the right for the lids and the brows.
        public let sides: [Side]
        /// Whether its two sides are set as one: the sprite writes neither side's own key and both come to the same.
        /// True for a family with no sides.
        public let linked: Bool
    }

    public struct Listing: Equatable, Sendable {
        /// The names the Expression pop-up offers: `rest`, the movie's own, then the set's.
        public let expressions: [String]
        /// How many of `expressions` after `rest` are the movie's own.
        public let movie: Int
        /// The expression the sprite wears; `rest` where it writes none.
        public let expression: String
        /// The families the member wears, in the order eyes, lids, brows, mouth.
        public let families: [Family]
        /// Where the eyes look, `[x, y]`, its length 0 to 1.
        public let gaze: [Double]
        /// The head's tilt the sprite adds, in degrees.
        public let tilt: Double
    }

    /// The name of the face a sprite wears with no expression.
    public static let rest = "rest"

    /// The families, each with its title and the parts the engine lists it by.
    static let families: [(key: String, title: String, parts: [String])] = [
        ("eyes", "Eyes", ["eyes"]), ("lids", "Lids", ["lid-left", "lid-right"]),
        ("brows", "Brows", ["brow-left", "brow-right"]), ("mouth", "Mouth", ["mouth"]),
    ]

    /// The family a `face` key sets a side of; nil for a family's own key.
    static func family(ofSide key: String) -> String? { families.first { $0.parts.count == 2 && $0.parts.contains(key) }?.key }

    /// The sprite `sprite`'s face in `drawing`; nil for a sprite with none.
    public static func face(of sprite: String, in drawing: Drawing?) -> FaceListing? {
        drawing?.faces.first { $0.sprite == sprite }
    }

    /// What the Face section shows for the sprite written at `use`.
    public static func listing(_ face: FaceListing, of use: SceneFile.Address, in file: SceneFile) -> Listing {
        let table = file.value(at: use + "face") as? [String: Any] ?? [:]
        let states = Dictionary(uniqueKeysWithValues: face.states.map { ($0.part, $0.states) })
        var out: [Family] = []
        for family in families {
            let sides = family.parts.compactMap { part -> Side? in
                guard let names = states[part], let value = face.setting.parts[part] else { return nil }
                return Side(key: part, states: names, value: Value(value.state, amount: value.amount), neutral: face.neutrals[part] ?? "")
            }
            guard !sides.isEmpty else { continue }
            let apart = sides.count == 2 && (family.parts.contains { table[$0] != nil } || sides[0].value != sides[1].value)
            out.append(Family(key: family.key, title: family.title, sides: sides, linked: !apart))
        }
        let movie = face.movieExpressions.filter { $0 != rest }
        let set = face.expressions.filter { $0 != rest && !movie.contains($0) }
        return Listing(expressions: [rest] + movie + set, movie: movie.count, expression: face.expression ?? rest, families: out,
                       gaze: face.setting.gaze, tilt: face.head?.tilt ?? 0)
    }

    // MARK: The edits

    /// What the Face section is built for: the member, its set, its parts' states and its expressions. A section built
    /// for one signature is built again for another; one that keeps it only reads its values again.
    public static func signature(_ owner: String, _ face: FaceListing) -> String {
        ([owner, face.set] + face.states.map { "\($0.part):\($0.states.joined(separator: ","))" } + [face.expressions.joined(separator: ",")])
            .joined(separator: "|")
    }

    /// Choose an expression: `expression` written, or taken out for `rest`, and every `face` key the choice now gives
    /// taken out with it.
    public static func choose(_ expression: String, of use: SceneFile.Address, face: FaceListing) -> Edit {
        Edit("Expression", needs: [use]) { file in
            if expression == rest {
                if file.value(at: use + "expression") != nil { try file.remove(at: use + "expression") }
            } else {
                try file.set(expression, at: use + "expression")
            }
            let written = (file.value(at: use + "face") as? [String: Any] ?? [:]).keys.sorted()
            // A family's key before its sides', since a side with no key of its own takes the family's.
            for key in written.filter({ family(ofSide: $0) == nil }) + written.filter({ family(ofSide: $0) != nil }) {
                if key == "gaze" {
                    if let gaze = points(file.value(at: use + "face" + key)), gaze == given(file, use, face)?.gaze { try drop(key, of: use, in: &file) }
                } else if let value = Value(written: file.value(at: use + "face" + key)), value == fallback(key, of: use, in: file, face: face) {
                    try drop(key, of: use, in: &file)
                }
            }
        }
    }

    /// Set a part: `key` is `eyes`, `mouth`, a family's key for both its sides, or one side's. A value the
    /// expression already gives is not written.
    public static func set(_ key: String, to value: Value, of use: SceneFile.Address, face: FaceListing) -> Edit {
        let value = Value(value.state, amount: rounded(min(max(value.amount, 0), 1)))
        return Edit(title(of: key), needs: [use]) { file in
            if value == fallback(key, of: use, in: file, face: face) {
                try drop(key, of: use, in: &file)
            } else {
                try put(value.written, key, of: use, in: &file)
            }
        }
    }

    /// Link a family's sides: both take what the left is set to, written as the family's one key.
    public static func link(_ family: String, of use: SceneFile.Address, face: FaceListing) -> Edit {
        Edit("Link \(title(of: family))", needs: [use]) { file in
            guard let parts = families.first(where: { $0.key == family })?.parts, parts.count == 2,
                  let left = current(parts[0], of: use, in: file, face: face) else { return }
            for part in parts { try drop(part, of: use, in: &file) }
            if left == fallback(family, of: use, in: file, face: face) {
                try drop(family, of: use, in: &file)
            } else {
                try put(left.written, family, of: use, in: &file)
            }
        }
    }

    /// Set a family's sides apart: each side's own key written with what it is set to, and the family's key taken out.
    public static func unlink(_ family: String, of use: SceneFile.Address, face: FaceListing) -> Edit {
        Edit("Unlink \(title(of: family))", needs: [use]) { file in
            guard let parts = families.first(where: { $0.key == family })?.parts, parts.count == 2 else { return }
            let values = parts.map { current($0, of: use, in: file, face: face) }
            try drop(family, of: use, in: &file)
            for (part, value) in zip(parts, values) {
                if let value { try put(value.written, part, of: use, in: &file) }
            }
        }
    }

    /// Where the eyes look: `[x, y]`, held to a length of 1. The expression's own gaze is not written.
    public static func gaze(_ to: [Double], of use: SceneFile.Address, face: FaceListing) -> Edit {
        var x = to.first ?? 0, y = to.count > 1 ? to[1] : 0
        let length = (x * x + y * y).squareRoot()
        if length > 1 { x /= length; y /= length }
        let gaze = [rounded(x), rounded(y)]
        return Edit("Gaze", needs: [use]) { file in
            if gaze == given(file, use, face)?.gaze.map(rounded) {
                try drop("gaze", of: use, in: &file)
            } else {
                try put(gaze, "gaze", of: use, in: &file)
            }
        }
    }

    /// The head's tilt, in degrees: 0 takes it out, and a `head` left empty with it.
    public static func tilt(_ degrees: Double, of use: SceneFile.Address) -> Edit {
        Edit("Head Tilt", needs: [use]) { file in
            let head = use + "head"
            if degrees == 0 {
                if file.value(at: head + "tilt") != nil { try file.remove(at: head + "tilt") }
                if (file.value(at: head) as? [String: Any])?.isEmpty == true { try file.remove(at: head) }
            } else if file.value(at: head) == nil {
                try file.set([("tilt", degrees as Any)] as [(String, Any)], at: head)
            } else {
                try file.set(degrees, at: head + "tilt")
            }
        }
    }

    // MARK: Reading and writing a key

    /// The title of an edit of `key`: Eyes, Lids, Left Brow.
    static func title(of key: String) -> String {
        if let family = families.first(where: { $0.key == key }) { return family.title }
        let words = key.split(separator: "-").map { $0.prefix(1).uppercased() + $0.dropFirst() }
        return words.reversed().joined(separator: " ")
    }

    static func number(_ any: Any?) -> Double? { (any as? Double) ?? (any as? Int).map(Double.init) }

    static func points(_ any: Any?) -> [Double]? {
        guard let list = any as? [Any] else { return nil }
        let numbers = list.compactMap(number)
        return numbers.count == list.count ? numbers : nil
    }

    static func rounded(_ x: Double) -> Double { (x * 100).rounded() / 100 }

    /// What the sprite's expression, as the file writes it, gives its face.
    static func given(_ file: SceneFile, _ use: SceneFile.Address, _ face: FaceListing) -> FaceListing.Given? {
        face.given(by: file.value(at: use + "expression") as? String)
    }

    /// What `key` comes to where the sprite's `face` does not write it: a side takes its family's key where that is
    /// written, and else what the expression gives; a family's key has one only where the expression gives both
    /// sides the same.
    static func fallback(_ key: String, of use: SceneFile.Address, in file: SceneFile, face: FaceListing) -> Value? {
        let given = given(file, use, face)
        func part(_ name: String) -> Value? { given?.parts[name].map { Value($0.state, amount: $0.amount) } }
        if let family = family(ofSide: key) {
            return Value(written: file.value(at: use + "face" + family)) ?? part(key)
        }
        guard let parts = families.first(where: { $0.key == key })?.parts else { return nil }
        let values = parts.map(part)
        return values.dropFirst().allSatisfy { $0 == values[0] } ? values[0] : nil
    }

    /// What a side is set to as the file stands: its own key, else its family's, else what the expression gives.
    static func current(_ key: String, of use: SceneFile.Address, in file: SceneFile, face: FaceListing) -> Value? {
        Value(written: file.value(at: use + "face" + key)) ?? fallback(key, of: use, in: file, face: face)
    }

    /// Takes `key` out of the sprite's `face`, and the table with its last key.
    static func drop(_ key: String, of use: SceneFile.Address, in file: inout SceneFile) throws {
        let table = use + "face"
        guard file.value(at: table + key) != nil else { return }
        try file.remove(at: table + key)
        if (file.value(at: table) as? [String: Any])?.isEmpty == true { try file.remove(at: table) }
    }

    /// Writes `key` into the sprite's `face`, the table made where there is none. A value that is a table, or laid
    /// over one, is written whole in the key's place.
    static func put(_ value: Any, _ key: String, of use: SceneFile.Address, in file: inout SceneFile) throws {
        let table = use + "face"
        guard file.value(at: table) != nil else { return try file.set([(key, value)] as [(String, Any)], at: table) }
        if file.value(at: table + key) is [String: Any], let pairs = value as? [(String, Any)] {
            // The same shape: its keys set one by one, so the text around them stays.
            for (name, inner) in pairs { try file.set(inner, at: table + key + name) }
            return
        }
        if file.value(at: table + key) is [String: Any] { try file.remove(at: table + key) }
        try file.set(value, at: table + key)
    }
}
