import XCTest
@testable import LivenKit

/// The built-in cast's contract: a member of one name in every carried style, today `neomod` alone, carries the same label,
/// params, parts, slots, poses and gestures, the names its contract in `Fixtures/cast/` gives, so one scene that
/// moves the cast by name loads in any of them.
final class CastRigTests: XCTestCase {
    struct Row {
        let name: String
        let kind: String
        let parts: [String]
        let slots: [String]
        let poses: [String]
        let gestures: [String]
        let params: [String]
        /// The parts no kind's list names, the member's own words.
        let ownWords: [String]
        /// The gaits that carry the member along the ground, each stating its `stride` in every style.
        var strides: [String] = []
        /// The poses a style's member adds beside the contract's, by style: Neomod's cat and dog rest standing and
        /// carry their sitting drawing as `sit`, which no scene written for the other styles names.
        var ownPoses: [String: [String]] = [:]
        /// What the member is made of, and the materials its parts name in its place, by part.
        var material: String? = nil
        var partMaterials: [String: String] = [:]
    }

    /// A person of the five pairs, a man and a woman of each age: the boy and the girl, the dude and the gal, the gent
    /// and the lady, the grandpa and the grandma, and the neighbors, or of the five drawn as neither, one at each age:
    /// the kid, the adult, the relative, the elder and the neighbor. Each wears one color, its clothes' param, and
    /// takes its skin by `skin`.
    static func human(_ clothes: String) -> [String: [String]] {
        ["parts": person, "poses": ["wave", "hips"], "gestures": ["blink", "nod", "wave", "walk"], "params": [clothes, "skin"]]
    }

    /// The parts of a person, each of the fifteen people and the robot: each arm bends at the shoulder, the elbow and the
    /// wrist, each leg at the hip, the knee and the ankle.
    static let person = ["head", "eyes", "arm-left", "forearm-left", "hand-left", "arm-right", "forearm-right", "hand-right",
                         "leg-left", "shin-left", "foot-left", "leg-right", "shin-right", "foot-right"]

    /// The parts of a bird that flies and sings: `body` holding every other part, so a gesture lifts the whole bird;
    /// two wings, `wing` the near one and `wing-far` behind the body; the beak's lower half, `mouth`, hinged at the
    /// gape; and two legs, each bending at its joint mid-leg.
    static let bird = ["body", "head", "eyes", "mouth", "tail", "wing", "wing-far", "leg-near", "shin-near", "leg-far", "shin-far"]

    /// A bird's poses beyond `alert`: `perch`, standing with its wings folded, which is its `rest`, and `flight`,
    /// wings spread, legs tucked and the body laid along its line of travel. The hummingbird is the one bird the other
    /// way round: it rests in `flight`, the hover it is drawn in, and `perch` folds its wings and sets it on its feet.
    static let flight = ["perch", "flight"]

    /// A bird's gestures of flight: `fly`, one wingbeat played in `flight`; `take-off`, a crouch and a push at the turn
    /// to `flight`; and `land`, the wings braking and the legs reaching at the turn back.
    static let flying = ["fly", "take-off", "land"]

    /// What a kind fills in for a member whose contract does not say: a Sign is its `mark` and pulses and shakes, a
    /// Person is the fourteen parts of `person` and blinks and nods, an Animal rests `alert` and blinks and nods, and a
    /// Plant sways and grows. A Device and a Container fill in nothing.
    static let kindFills: [String: [String: [String]]] = [
        "Sign": ["parts": ["mark"], "gestures": ["pulse", "shake"]],
        "Person": ["parts": person, "gestures": ["blink", "nod"]],
        "Animal": ["poses": ["alert"], "gestures": ["blink", "nod"]],
        "Plant": ["gestures": ["sway", "grow"]],
    ]

    /// What a named set fills in over its kind's: `human`, one of the fifteen people, its clothes named by the
    /// contract's `clothes`; and `bird`, a bird that flies and sings and walks.
    static func setFills(_ set: String, clothes: String?) -> [String: [String]]? {
        switch set {
        case "human":
            return clothes.map(human)
        case "bird":
            return ["parts": bird, "poses": ["alert"] + flight, "gestures": ["blink", "nod", "flap", "walk", "sing"] + flying, "strides": ["walk"]]
        default:
            return nil
        }
    }

    /// The lists a contract may give. Each, given, is the member's whole list; `more_<list>` is added after what its
    /// kind and its set fill in; and neither leaves the filled-in list as it is.
    static let lists = ["parts", "slots", "poses", "gestures", "params", "own_words", "strides"]

    /// The cast's contracts: `Fixtures/cast/<name>.toml`, one a member, each its `kind`, its `set` (and the `set`'s
    /// `clothes`) where it has one, the lists it gives or adds to, and `[own_poses]`, the poses a style's member adds
    /// by style. A batch of new members writes one file a member here and no line of Swift.
    static let contracts = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/cast")

    /// One member's contract as a row, or what is wrong with it.
    static func contract(_ name: String, _ values: [String: Any]) throws -> Row {
        struct Wrong: Error, CustomStringConvertible { let description: String }
        let known = Set(["kind", "set", "clothes", "own_poses", "material", "part_materials"] + lists + lists.map { "more_\($0)" })
        if let stray = values.keys.sorted().first(where: { !known.contains($0) }) { throw Wrong(description: "`\(stray)` is no key of a contract") }
        guard let kind = values["kind"] as? String, kinds[kind] != nil else { throw Wrong(description: "no kind, or one that is not a kind") }
        var fills = kindFills[kind] ?? [:]
        let clothes = values["clothes"] as? String
        if let set = values["set"] {
            guard let set = set as? String, let more = setFills(set, clothes: clothes) else { throw Wrong(description: "the set `\(set)` is none, or wants its `clothes`") }
            fills.merge(more) { $1 }
        } else if clothes != nil {
            throw Wrong(description: "`clothes` is a set's, and there is no set")
        }
        func words(_ key: String) throws -> [String]? {
            guard let value = values[key] else { return nil }
            guard let list = value as? [Any], let words = list as? [String] else { throw Wrong(description: "`\(key)` is not a list of words") }
            return words
        }
        var given: [String: [String]] = [:]
        for key in lists {
            let whole = try words(key), more = try words("more_\(key)")
            if whole != nil && more != nil { throw Wrong(description: "`\(key)` and `more_\(key)` both") }
            given[key] = whole ?? (fills[key, default: []] + (more ?? []))
        }
        var ownPoses: [String: [String]] = [:]
        if let table = values["own_poses"] {
            guard let table = table as? [String: Any] else { throw Wrong(description: "`own_poses` is not a table") }
            for (style, poses) in table {
                guard let poses = poses as? [Any], let words = poses as? [String] else { throw Wrong(description: "`own_poses.\(style)` is not a list of words") }
                ownPoses[style] = words
            }
        }
        guard values["material"] == nil || values["material"] is String else { throw Wrong(description: "`material` is not a word") }
        var partMaterials: [String: String] = [:]
        if let table = values["part_materials"] {
            guard let table = table as? [String: Any] else { throw Wrong(description: "`part_materials` is not a table") }
            for (part, material) in table {
                guard let material = material as? String else { throw Wrong(description: "`part_materials.\(part)` is not a word") }
                partMaterials[part] = material
            }
        }
        return Row(name: name, kind: kind, parts: given["parts"]!, slots: given["slots"]!, poses: given["poses"]!,
                   gestures: given["gestures"]!, params: given["params"]!, ownWords: given["own_words"]!,
                   strides: given["strides"]!, ownPoses: ownPoses, material: values["material"] as? String,
                   partMaterials: partMaterials)
    }

    /// Every contract read, by name, and what was wrong with those that could not be.
    static let read: (rows: [Row], wrong: [String]) = {
        let files = (try? FileManager.default.contentsOfDirectory(at: contracts, includingPropertiesForKeys: nil)) ?? []
        var rows: [Row] = [], wrong: [String] = []
        for url in files.filter({ $0.pathExtension == "toml" }).sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let name = url.deletingPathExtension().lastPathComponent
            do { rows.append(try contract(name, try SceneFile(contentsOf: url).values)) } catch { wrong.append("\(name): \(error)") }
        }
        return (rows, wrong)
    }()

    /// The whole cast's contracts, by name.
    static var rows: [Row] { read.rows }

    /// The variable that narrows the drawing tests to a batch's members: names split by commas or spaces, unset or
    /// empty meaning the whole cast. A batch runs `LIVEN_CAST_MEMBERS="owl,crow" swift test --filter CastRigTests`; the
    /// tests that draw nothing always run over the whole cast.
    static let membersVariable = "LIVEN_CAST_MEMBERS"

    /// The names the variable gives, or nil for the whole cast.
    static let asked: Set<String>? = {
        let names = (ProcessInfo.processInfo.environment[membersVariable] ?? "")
            .split(whereSeparator: { $0 == "," || $0 == " " }).map(String.init)
        return names.isEmpty ? nil : Set(names)
    }()

    /// The members the drawing tests draw: those the variable names, or the whole cast.
    static var drawn: [Row] { asked.map { names in rows.filter { names.contains($0.name) } } ?? rows }

    /// The standard names by kind: parts (sockets among them) and slots. A plant's part may be numbered where the
    /// member has several, `leaf-1` and `leaf-2` both the kind's `leaf`.
    static let kinds: [String: (parts: [String], slots: [String])] = [
        "Person": (["head", "eyes", "brows", "lids", "mouth", "arm-left", "forearm-left", "arm-right", "forearm-right", "leg-left", "shin-left", "foot-left", "leg-right", "shin-right", "foot-right", "hand-left", "hand-right"], []),
        "Device": (["base", "keys", "lid", "case", "back"], ["screen"]),
        "Container": (["back", "tab", "flap"], ["inside"]),
        "Sign": (["board", "mark", "stand"], ["face"]),
        "Animal": (["body", "head", "eyes", "lids", "mouth", "ears", "tail", "wing", "wing-far", "fin", "leg-near", "leg-far", "shin-near", "shin-far", "leg-front-near", "leg-front-far", "leg-back-near", "leg-back-far", "shin-front-near", "shin-front-far", "shin-back-near", "shin-back-far"], []),
        "Plant": (["stem", "crown", "branch", "leaf", "bloom", "fruit", "root", "perch"], []),
    ]

    /// The styles whose casts carry the contract: every carried folder with a cast, read from the folders.
    static let styles = StyleFolder.carried.filter { $0.props != nil }.map(\.name)

    /// The styles whose casts are the whole built-in cast: the fallback chain's, those carried.
    static let whole = StyleCast.fallback.folders.map(\.name)

    /// The people whose skin is the `skin` param.
    static let skinned = rows.filter { $0.params.contains("skin") }.map(\.name)

    private func folder(_ name: String) throws -> StyleFolder {
        try XCTUnwrap(StyleFolder.carried.first { $0.name == name }, "the carried `\(name)` folder")
    }

    private func file(_ member: String, in style: String) throws -> URL {
        try XCTUnwrap(try folder(style).member(member), "`\(style)` holds `\(member)`")
    }

    /// Every contract reads: a stray key, a kind that is none, a set without its clothes or a list given twice is red
    /// here, by the member's name.
    func testEveryContractReads() {
        XCTAssertEqual(Self.read.wrong, [])
        XCTAssertFalse(Self.rows.isEmpty, "the contracts are at \(Self.contracts.path)")
    }

    /// The contracts are the cast: Neomod's cast and the built-in cast each hold exactly the
    /// names the contract folder does, so a member with no contract, or a contract with no member, is red, and a scene
    /// in `neomod` draws none of the built-in names from the fallback chain.
    func testTheContractsAreTheCast() throws {
        let names = Self.rows.map(\.name).sorted()
        for style in Self.whole {
            XCTAssertEqual(try folder(style).members.sorted(), names, "`\(style)`'s cast is the contracts'")
        }
        XCTAssertEqual(BuiltInCastMembers.names.sorted(), names)
        try requireCarried("neomod")
        XCTAssertEqual(try folder("neomod").members.sorted(), names, "`neomod`'s cast is the contracts'")
    }

    /// Each name the variable asks for is a member, so a batch that misspells one draws nothing for it unawares.
    func testTheMembersAskedAreTheCasts() {
        let names = Set(Self.rows.map(\.name))
        for name in (Self.asked ?? []).sorted() { XCTAssertTrue(names.contains(name), "`\(Self.membersVariable)` asks for `\(name)`, which is no member") }
    }

    /// Each of Neomod's members that takes a skin, the fifteen people and the hands, paints its skin with `$skin`
    /// alone, never a skin role or a color written in, so a use's `with` or a scene's `skin` role changes all of it.
    func testNeomodsPeopleTakeTheirSkinByParam() throws {
        try requireCarried("neomod")
        // The people and hands of the first cast; a member a batch adds with a `skin` param joins them by its contract.
        XCTAssertTrue(Set(Self.skinned).isSuperset(of: ["adult", "boy", "bust", "crowd", "desk-worker", "dude", "elder", "gal", "gent", "girl", "grandma", "grandpa", "kid", "lady", "neighbor", "neighbor-man", "neighbor-woman", "pointing-hand", "relative", "thumbs-up", "waving-hand"]))
        for name in Self.skinned {
            let url = try file(name, in: "neomod")
            let lines = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            XCTAssertTrue(lines.contains("color = \"$skin\""), "\(name) paints its skin by the param")
            for line in lines where line.hasPrefix("color = ") {
                for literal in ["\"skin\"", "\"skin-gray\"", "\"skin-yellow\"", "#d99a6c"] {
                    XCTAssertFalse(line.contains(literal), "\(name) paints `\(line)` in place of `$skin`")
                }
            }
        }
    }

    func testEachMemberCarriesItsContractInEveryStyle() throws {
        for style in Self.styles {
            for row in Self.rows {
                let castMember = try CastMemberFile(contentsOf: try file(row.name, in: style))
                let here = "\(row.name) in \(style)"
                XCTAssertEqual(castMember.label, row.name, here)
                XCTAssertEqual(castMember.params.sorted(), row.params.sorted(), here)
                XCTAssertEqual(castMember.parts.sorted(), row.parts.sorted(), here)
                XCTAssertEqual(castMember.slots.map(\.name).sorted(), row.slots.sorted(), here)
                XCTAssertEqual(castMember.poses.sorted(), (row.poses + row.ownPoses[style, default: []]).sorted(), here)
                XCTAssertEqual(castMember.gestures.sorted(), row.gestures.sorted(), here)
                XCTAssertEqual(castMember.strides.keys.sorted(), row.strides.sorted(), "\(here): the gaits that state a stride")
                XCTAssertEqual(castMember.material, row.material, "\(here): what it is made of")
                XCTAssertEqual(castMember.partMaterials, row.partMaterials, "\(here): what its parts are made of")
            }
        }
    }

    /// Every member of the cast is made of something, and each part that names a material in its place is a part of
    /// it, made of a material the style knows: a member with no material is red.
    func testEveryMemberNamesItsMaterial() throws {
        for style in Self.styles {
            let known = try Style.load(name: style, dir: nil, overrides: [:])
            for row in Self.rows {
                let here = "\(row.name) in \(style)"
                XCTAssertNotNil(row.material, "\(row.name)'s contract names no material")
                let castMember = try CastMemberFile(contentsOf: try file(row.name, in: style))
                let material = try XCTUnwrap(castMember.material, "\(here) names no material")
                XCTAssertNotNil(known.material(material), "\(here): `\(material)` is no material of the style")
                for (part, made) in castMember.partMaterials {
                    XCTAssertTrue(castMember.parts.contains(part), "\(here): `\(part)` is no part")
                    XCTAssertNotNil(known.material(made), "\(here): `\(part)`'s `\(made)` is no material of the style")
                    XCTAssertNotEqual(made, material, "\(here): `\(part)` names the member's own material again")
                }
            }
        }
    }

    func testEveryPartIsItsKindsOrItsOwnWord() throws {
        for row in Self.rows {
            let kind = try XCTUnwrap(Self.kinds[row.kind], row.kind)
            for part in row.parts {
                XCTAssertTrue(Self.isKinds(part, row.kind) || row.ownWords.contains(part), "\(row.name)'s part `\(part)` is no \(row.kind)'s and none of its own words")
            }
            for word in row.ownWords { XCTAssertFalse(Self.isKinds(word, row.kind), "\(row.name)'s `\(word)` is its kind's, not its own") }
            for slot in row.slots { XCTAssertTrue(kind.slots.contains(slot), "\(row.name)'s slot `\(slot)` is no \(row.kind)'s") }
        }
    }

    /// Whether `part` is one of `kind`'s standard names, or, for a plant, one numbered: `branch-2` is a `branch`.
    static func isKinds(_ part: String, _ kind: String) -> Bool {
        guard let names = kinds[kind]?.parts else { return false }
        if names.contains(part) { return true }
        guard kind == "Plant", let dash = part.lastIndex(of: "-"), !part[part.index(after: dash)...].isEmpty,
              part[part.index(after: dash)...].allSatisfy(\.isNumber) else { return false }
        return names.contains(String(part[..<dash]))
    }

    /// The Plant kind's numbered parts are its own: a numbered name is a plant's, and no other kind's.
    func testAPlantsPartsMayBeNumbered() {
        XCTAssertTrue(Self.isKinds("leaf-2", "Plant"))
        XCTAssertTrue(Self.isKinds("perch", "Plant"))
        XCTAssertFalse(Self.isKinds("leaf-", "Plant"))
        XCTAssertFalse(Self.isKinds("petal-1", "Plant"))
        XCTAssertFalse(Self.isKinds("mark-1", "Sign"))
    }

    /// The plants that stand on the foot line by a pot.
    static let potted: Set<String> = ["potted-plant"]

    /// Every plant stands at its foot on one line in every style: the part that holds the rest, the first of its row,
    /// is jointed at y = 114 of the 240 px box, so a row of plants at one size is set on the ground by one number. A
    /// plant in a pot stands on the line by its pot, which never moves and is in no part, and the plant above it is
    /// jointed at the pot's mouth, so it sways and grows there with the pot standing.
    func testEveryPlantStandsOnTheFootLine() throws {
        for style in Self.styles {
            for row in Self.rows where row.kind == "Plant" {
                let url = try file(row.name, in: style)
                let height = try XCTUnwrap(try CastMemberFile(contentsOf: url).height)
                let groups = try XCTUnwrap(try SceneFile(contentsOf: url).values["group"] as? [String: Any])
                let root = try XCTUnwrap(groups[row.parts[0]] as? [String: Any], "\(row.name) in \(style)")
                let joint = try XCTUnwrap(root["joint"] as? [Any]).compactMap { ($0 as? NSNumber)?.doubleValue }
                XCTAssertEqual(joint.count, 2, "\(row.name) in \(style)")
                if Self.potted.contains(row.name) {
                    // A plant in a pot is jointed at the pot's mouth, above the line its pot stands on in no part.
                    XCTAssertLessThan(joint[1] * 240 / height, 114, "\(row.name) in \(style): its pot's mouth")
                } else {
                    XCTAssertEqual(joint[1] * 240 / height, 114, accuracy: 1e-9, "\(row.name) in \(style): its foot")
                }
            }
        }
    }

    /// What the Stage selects a member by is the box about its shapes' boxes, and the frame a member is drawn alone
    /// on, its picture in the Cast among them, is fitted to the same. So every member's shapes' boxes hold what it
    /// draws, to within a line's reach and a shadow's: a path written in a box of 1 by 1 draws well and is selected
    /// as a point, which is how the plants first stood.
    func testEveryMembersBoxesHoldWhatItDraws() throws {
        for style in Self.styles {
            for row in Self.drawn {
                let here = "\(row.name) in \(style)"
                let url = try file(row.name, in: style)
                let s = try loadDrawing(castMember: url, style: style, size: 240)
                let layout = s.layout(at: 0)
                var lo = (x: Double.infinity, y: Double.infinity), hi = (x: -Double.infinity, y: -Double.infinity)
                for item in layout.items where item.drawn {
                    for p in try XCTUnwrap(item.outline, here).corners {
                        lo = (min(lo.x, p.x), min(lo.y, p.y))
                        hi = (max(hi.x, p.x), max(hi.y, p.y))
                    }
                }
                let image = try s.image(at: 0, scale: 1, ground: false)
                let w = image.width, h = image.height
                var bytes = [UInt8](repeating: 0, count: w * h * 4)
                let ctx = try XCTUnwrap(CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
                var ink = (x0: w, y0: h, x1: -1, y1: -1)
                for y in 0..<h { for x in 0..<w where bytes[(y * w + x) * 4 + 3] > 32 {
                    ink = (min(ink.x0, x), min(ink.y0, y), max(ink.x1, x), max(ink.y1, y))
                } }
                XCTAssertGreaterThan(ink.x1, ink.x0, here)
                let reach = 16.0
                XCTAssertGreaterThanOrEqual(Double(ink.x0), lo.x - reach, "\(here): drawn past its boxes' left")
                XCTAssertLessThanOrEqual(Double(ink.x1 + 1), hi.x + reach, "\(here): drawn past its boxes' right")
                XCTAssertGreaterThanOrEqual(Double(ink.y0), lo.y - reach, "\(here): drawn past its boxes' top")
                XCTAssertLessThanOrEqual(Double(ink.y1 + 1), hi.y + reach, "\(here): drawn past its boxes' bottom")
            }
        }
    }

    // MARK: Faces

    /// The expressions every style's face set writes: the rows of `notes/ccm/face-expressions.md`, and `rest`.
    static let expressions = [
        "adore", "angry", "anguish", "asleep", "beam", "blank", "confounded", "confused", "eyeroll", "fear", "furious",
        "grimace", "grin", "happy", "huff", "kiss", "laugh", "neutral", "pensive", "pleading", "queasy", "relieved",
        "rest", "sad", "shocked", "sigh", "skeptical", "smile", "smooch", "smug", "stunned", "surprised", "tired",
        "unamused", "weary", "wicked", "wink", "woozy", "worried", "yawn", "yum", "zany",
    ]

    /// The states every style's face set draws, its neutrals among them.
    static let states: [(family: FaceSet.Family, names: [String])] = [
        (.eyes, ["narrow", "open", "wide"]),
        (.lid, ["half", "happy", "open", "shut"]),
        (.brow, ["cocked", "knit", "level", "raised", "sad"]),
        (.mouth, ["flat", "frown", "grin", "grit", "open", "pucker", "smile", "smirk", "wail", "wavy", "wry"]),
    ]

    /// The styles whose face set is complete.
    static let faced = ["neomod"]

    func testAFaceSetWritesTheWholeVocabulary() throws {
        XCTAssertEqual(Self.expressions.count, 42)
        for style in Self.faced {
            let set = try FaceSet.find(named: style, style: nil, styles: nil)
            XCTAssertEqual(set.expressions, Self.expressions, style)
            for (family, names) in Self.states {
                // A style may add states its own rest needs; it lacks none of the vocabulary's.
                XCTAssertEqual(names.filter { !set.states(of: family).contains($0) }, [], "\(style)'s \(family.rawValue)")
            }
        }
    }

    func testTheFaceSetsNameTheSameStatesAndExpressions() throws {
        let sets = try Self.faced.map { try FaceSet.find(named: $0, style: nil, styles: nil) }
        let first = try XCTUnwrap(sets.first)
        for set in sets.dropFirst() {
            XCTAssertEqual(set.expressions, first.expressions, set.name)
            for family in [FaceSet.Family.eyes, .lid, .brow, .mouth] {
                XCTAssertEqual(set.states(of: family), first.states(of: family), "\(set.name)'s \(family.rawValue)")
            }
        }
    }

    /// A person wearing an expression bends as the person at rest does: the face's shapes keep the seeds the
    /// member's own features had, whatever state each is in.
    func testAMovingTooledPersonsFaceKeepsItsSeeds() throws {
        func seeds(_ more: String) throws -> [Double] {
            let s = try load("size = [600, 600]\nfps = 30\nend = 2\n[style]\nname = \"\(TooledPreset.name)\"\n\n[[shape]]\ncast-member = \"adult\"\nid = \"ann\"\nat = [300, 560]\nsize = 480\n\(more)fly = { from = [-200, 0], land = 1 }\n")
            return s.actors.indices.map { s.wobbleSeed[$0] ?? -1 }
        }
        let rest = try seeds("")
        XCTAssertFalse(rest.contains(-1))
        XCTAssertEqual(try seeds("expression = \"worried\"\n"), rest)
        XCTAssertEqual(try seeds("expression = \"laugh\"\nface = { gaze = [1, 0] }\n"), rest)
    }

    func testEveryStateOfAFaceSetPairsWithItsNeutralWithNoSplit() throws {
        for style in Self.faced {
            let set = try FaceSet.find(named: style, style: nil, styles: nil)
            XCTAssertEqual(set.notes, [], style)
            for family in [FaceSet.Family.lid, .brow, .mouth] {
                for side in family == .mouth ? [FaceSet.Side.left] : [.left, .right] {
                    let neutral = try XCTUnwrap(set.picture(part: family, side: side, state: set.neutral(of: family)))
                    let counts = neutral.cubics().subpaths.map(\.segments.count)
                    for state in set.states(of: family) {
                        let d = try XCTUnwrap(set.picture(part: family, side: side, state: state))
                        XCTAssertEqual(d.cubics().subpaths.map(\.segments.count), counts, "\(style)'s \(family.rawValue) `\(state)`")
                        XCTAssertEqual(d.subpaths.map(\.closed), neutral.subpaths.map(\.closed), "\(style)'s \(family.rawValue) `\(state)`")
                        // Half way there is an outline too, with the same count: the blend splits nothing.
                        let half = try XCTUnwrap(set.picture(part: family, side: side, state: state, amount: 0.5))
                        XCTAssertEqual(half.cubics().subpaths.map(\.segments.count), counts, "\(style)'s \(family.rawValue) `\(state)` half way")
                    }
                }
            }
        }
    }

    func testEveryPersonTakesEveryExpression() throws {
        for style in Self.faced {
            let cast = StyleCast(style: try Style.load(name: style, dir: nil, overrides: [:]))
            var people: [String] = []
            for name in cast.names.sorted() {
                let url = try XCTUnwrap(cast.file(named: name))
                let text = try String(contentsOf: url, encoding: .utf8)
                guard text.contains("\n[face]") else { continue }
                people.append(name)
                var movie = "size = [1920, 1080]\nfps = 30\nend = 1\n[style]\nname = \"\(style)\"\n"
                for (i, expression) in Self.expressions.enumerated() {
                    movie += "\n[[shape]]\ncast-member = \"\(name)\"\nid = \"p\(i)\"\nat = [\(100 + (i % 9) * 200), \(120 + (i / 9) * 200)]\nsize = 160\nexpression = \"\(expression)\"\n"
                }
                XCTAssertNoThrow(try load(movie).image(at: 0, panels: []), "\(name) in \(style)")
            }
            XCTAssertGreaterThanOrEqual(people.count, 16, "the people and the emoji face of \(style): \(people)")
            XCTAssertTrue(people.contains("face") && people.contains("adult") && people.contains("crowd"), "\(people)")
        }
    }

    func testEveryPoseDrawsAlone() throws {
        for style in Self.styles {
            for row in Self.drawn {
                let url = try file(row.name, in: style)
                let height = try XCTUnwrap(try CastMemberFile(contentsOf: url).height)
                for pose in ["rest"] + row.poses {
                    let here = "\(row.name) in \(style) at \(pose)"
                    let s = try loadDrawing(castMember: url, style: style, size: height, pose: pose)
                    XCTAssertNotNil(try s.image(at: 0, panels: []), here)
                }
            }
        }
    }

    /// One scene: every member of `rows` used at `size`, each slot filled with a word, each going to each of its
    /// poses and back and playing each of its gestures, in `style`.
    private func scene(_ style: String, size: Double, rows: [Row]) -> String {
        var text = "size = [1920, 1080]\nfps = 30\nend = 8\n[style]\nname = \"\(style)\"\n"
        for (i, row) in rows.enumerated() {
            let at = [160 + Double(i % 6) * 300, 220 + Double(i / 6) * 300]
            let plays = row.gestures.enumerated().map { "{ gesture = \"\($1)\", at = \(4.0 + Double($0) * 0.8) }" }
            text += "\n[[shape]]\ncast-member = \"\(row.name)\"\nid = \"\(row.name)-use\"\nat = [\(at[0]), \(at[1])]\nsize = \(size)\n"
            if !plays.isEmpty { text += "play = [\(plays.joined(separator: ", "))]\n" }
            // Each slot is filled, as a scene fills a bubble's face or an envelope's inside.
            for slot in row.slots {
                text += "\n[[shape]]\nkind = \"text\"\nin = \"\(row.name)-use/\(slot)\"\ntext = \"Hi\"\nat = [0, 0]\nsize = 40\n"
            }
            for (j, pose) in row.poses.enumerated() {
                let t = 0.2 + Double(j) * 1.6
                text += "\n[[go]]\nuse = \"\(row.name)-use\"\nto = \"\(pose)\"\nat = \(t)\ndur = 0.5\n"
                text += "\n[[go]]\nuse = \"\(row.name)-use\"\nto = \"rest\"\nat = \(t + 0.8)\ndur = 0.5\n"
            }
        }
        return text
    }

    private func load(_ text: String) throws -> Scene {
        let at = FileManager.default.temporaryDirectory.appendingPathComponent("cast-rig-\(UUID().uuidString)/scene.liven")
        return try XCTUnwrap(try loadDrawing(text: text, at: at) as? Scene)
    }

    func testEveryGesturePlaysAndEveryPoseIsGoneTo() throws {
        for style in Self.styles {
            let s = try load(scene(style, size: 240, rows: Self.drawn))
            XCTAssertEqual(s.rigNotes, [], style)
            XCTAssertNotNil(try s.image(at: 4.2, panels: []), style)
        }
        // The one text, its style name alone changed, loads in a style with no cast, which draws the fallback chain's.
        let text = scene("neomod", size: 240, rows: Self.drawn)
        let other = text.replacingOccurrences(of: "name = \"neomod\"", with: "name = \"tug\"")
        XCTAssertNotEqual(text, other)
        XCTAssertEqual(try load(other).rigNotes, [])
        // And in Tooled, from the preset, whose cast was rigged to the same contract when it was retired.
        XCTAssertEqual(try load(text.replacingOccurrences(of: "name = \"neomod\"", with: "name = \"\(TooledPreset.name)\"")).rigNotes, [])
    }

    /// The shapes of a drawing that show at its start: those whose opacity there is above 0.
    private func showing(_ s: Scene) throws -> Int {
        try s.actors.filter { try XCTUnwrap(s.pose($0, 0)).0.opacity > 0 }.count
    }

    /// A member whose slot is mostly what it is for draws a stand-in there, which `stand_in = 0` hides at its full
    /// form; its smaller forms keep the stand-in whatever the param says.
    func testAStandInHidesByItsParam() throws {
        for (member, style) in Self.drawn.filter({ $0.params.contains("stand_in") }).map(\.name).flatMap({ m in Self.styles.map { (m, $0) } }) {
            let url = try file(member, in: style)
            let height = try XCTUnwrap(try CastMemberFile(contentsOf: url).height)
            let full = try showing(loadDrawing(castMember: url, style: style, size: height))
            let blank = try showing(loadDrawing(castMember: url, style: style, size: height, with: ["stand_in": 0]))
            XCTAssertGreaterThan(blank, 0, "\(member) in \(style)")
            XCTAssertLessThan(blank, full, "\(member) in \(style): `stand_in = 0` hides the stand-in at the full form")
            let small = try showing(loadDrawing(castMember: url, style: style, size: 48))
            let smallBlank = try showing(loadDrawing(castMember: url, style: style, size: 48, with: ["stand_in": 0]))
            XCTAssertEqual(smallBlank, small, "\(member) in \(style): the small form keeps its stand-in")
        }
        // A scene that fills the face hides the stand-in by the param.
        let text = """
        size = [640, 480]
        fps = 30
        end = 1
        [style]
        name = "neomod"

        [[shape]]
        cast-member = "document"
        id = "doc"
        at = [320, 240]
        size = 240
        with = { stand_in = 0 }

        [[shape]]
        kind = "text"
        in = "doc/face"
        text = "Dear Sam"
        at = [0, 0]
        size = 24
        """
        for style in Self.styles {
            let s = try load(text.replacingOccurrences(of: "name = \"neomod\"", with: "name = \"\(style)\""))
            XCTAssertEqual(s.rigNotes, [], style)
            XCTAssertNotNil(try s.image(at: 0.5, panels: []), style)
        }
    }

    /// A person holds a thing at its hand's socket: a disc held at the boy's `hand-right` rises with the hand when
    /// the boy goes to `wave`, in each style.
    func testAPersonHoldsAThingAtItsHand() throws {
        for style in Self.styles {
            let text = """
            size = [900, 900]
            fps = 30
            end = 2
            [style]
            name = "\(style)"

            [[shape]]
            cast-member = "boy"
            id = "kid-a"
            at = [450, 450]
            size = 436

            [[shape]]
            kind = "disc"
            id = "lolly"
            at = [0, 0]
            frame = { at = "= at('kid-a/hand-right')" }
            size = 20

            [[go]]
            use = "kid-a"
            to = "wave"
            at = 0.5
            dur = 0.5
            """
            let s = try load(text)
            XCTAssertEqual(s.rigNotes, [], style)
            let lolly = try XCTUnwrap(s.run(of: .named("lolly"), key: "at"), style)
            guard case .point(_, let before)? = lolly.value(at: 0.2), case .point(_, let raised)? = lolly.value(at: 1.5) else {
                return XCTFail("no place for the lolly in \(style)")
            }
            XCTAssertLessThan(raised, before - 60, "\(style): the hand, and the lolly with it, rose")
        }
    }

    func testTheSmallFormsRest() throws {
        for style in Self.styles {
            let rows = Self.drawn
            let asked = rows.reduce(0) { $0 + $1.gestures.count + $1.poses.count * 2 }
            for size in [48.0, 24.0] {
                let s = try load(scene(style, size: size, rows: rows))
                XCTAssertEqual(s.rigNotes.count, asked, "\(style) at \(size): one note for each go and each play")
                for row in rows where !row.poses.isEmpty || !row.gestures.isEmpty {
                    XCTAssertTrue(s.rigNotes.contains { $0.contains("`\(row.name)-use`") }, "\(row.name) in \(style) at \(size)")
                }
            }
        }
    }
}
