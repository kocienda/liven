import XCTest
@testable import LivenKit

/// The upgrade's face rule: a member that draws its face as Liven's people once did, an `eyes` part and shapes named
/// `lids`, `brows` and `mouth`, is read as the same member wearing its style's face set. The fixtures under
/// `Fixtures/faces/` are people of the built-in cast as their files stood before the rule, and are never edited.
final class UpgradeFacesTests: XCTestCase {
    static let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/faces")
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    static let people = [("neomod", "adult"), ("neomod", "boy"), ("neomod", "bust"), ("neomod", "elder"),
                         ("tooled", "adult"), ("tooled", "lady"), ("tooled", "grandma"), ("tooled", "grandpa")]

    override func setUpWithError() throws {
        try requireCarried("neomod")
        try requireCarried("tooled")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-upgrade-faces-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func fixture(_ style: String, _ name: String) throws -> String {
        try String(contentsOf: Self.fixtures.appendingPathComponent("\(style)/\(name).toml"), encoding: .utf8)
    }

    /// The `[face]` the rule gives a file's text.
    func face(_ text: String) throws -> NSDictionary {
        try XCTUnwrap(try Upgrade.values(try SceneFile(text: text).values)["face"] as? NSDictionary)
    }

    /// A member in the shape of a user's own: the adult's outlines under a template that sets them six px down, the
    /// eye placed by one formula that gives a point, a pose that changes the mouth, and a crown drawn over the face.
    func king(eyeAt: String = "\"= [-12 + i * 24, -70]\"", mouth: String = "", skull: String = "id = \"skull\"\n", crown: String = "id = \"crown\"\n") -> String {
        """
        # A king, drawn from the adult.
        about = "a king"
        height = 240

        [params]
        skin = "skin"
        gap = 24

        [template.cut]             # the adult's outlines, six px down
        kind = "path"
        shadow = false
        box = [240, 240]
        at = [0, 6]
        size = [240, 240]

        [group.head]
        joint = [0, -40]

        [group.eyes]               # the eyes, which a blink puts out
        joint = [0, -70]
        in = "head"

        [pose.wave]
        head = { tilt = -7 }
        mouth = { d = "M 110 59 Q 120 66 132 55 L 134 56 Q 122 70 110 62 Z" }

        [gesture.blink]
        eyes = { at = 0, dur = 0.16, fade = 1 }

        # ---- the head

        [[shape]]
        \(skull)in = "head"
        kind = "rect"
        radius = 28
        color = "$skin"
        at = [0, -76]
        size = [56, 64]

        [[shape]]                  # the eyes
        id = "eye"
        in = "eyes"
        kind = "disc"
        shadow = false
        each = 2
        color = "black"
        at = \(eyeAt)
        size = 9

        [[shape]]
        id = "lids"
        like = "cut"
        in = "head"
        d = "M 102.5 44 H 113.5 V 39 H 102.5 Z M 126.5 44 H 137.5 V 39 H 126.5 Z"
        color = "$skin"

        [[shape]]
        id = "brows"
        like = "cut"
        in = "head"
        d = "M 101 37 L 115 36 L 115 33 L 101 34 Z M 125 33 L 139 30 L 139 27 L 125 30 Z"
        color = "black"

        [[shape]]
        id = "mouth"
        like = "cut"
        in = "head"
        d = "M 110 59 H 126 Q 130 59 132 55 L 134 56 Q 132 62 126 62 H 110 Z"
        color = "black"
        \(mouth)
        [[shape]]                  # the crown, over the brows
        \(crown)in = "head"
        kind = "rect"
        shadow = false
        color = "gold"
        at = [0, -112]
        size = [50, 14]

        """
    }

    func testEachPersonGetsItsFace() throws {
        XCTAssertEqual(try face(try fixture("neomod", "adult")), ["set": "neomod", "at": [0, -76], "in": "head"])
        // A shape drawn between two features is still drawn between them: each run of features has its place.
        XCTAssertEqual(try face(try fixture("neomod", "boy")), ["set": "neomod", "at": [0, -36], "in": "head", "after": ["eyes": "cowlick", "lids": "freckles"]])
        // A face written larger in a template of its own is the set's at that scale.
        XCTAssertEqual(try face(try fixture("neomod", "bust")), ["set": "neomod", "at": [0, -31.3], "scale": 1.45, "in": "head"])
        // What differs from the set's resting face is kept: an outline as the member's own, a paint laid over.
        XCTAssertEqual(try face(try fixture("neomod", "elder")), [
            "set": "neomod", "at": [0, -76], "in": "head", "after": ["eyes": "hair", "brows": "spectacles"],
            "own": ["brow-left": "M 101 108 L 115 107 L 115 104 L 101 105 Z", "brow-right": "M 125 104 L 139 101 L 139 98 L 125 101 Z"],
            "paint": ["brows": "cream"],
        ])
        XCTAssertEqual(try face(try fixture("tooled", "adult")), ["set": "tooled", "at": [1, -139], "in": "head", "before": ["brows": "nose"]])
        // A face that is the set's mirrored whole is flipped, its own brows written as they are before the flip.
        let lady = try face(try fixture("tooled", "lady"))
        XCTAssertEqual(lady["flip"] as? Bool, true)
        XCTAssertEqual(lady["at"] as? [Double], [-1, -139])
        XCTAssertEqual((lady["own"] as? [String: String])?.keys.sorted(), ["brow-left", "brow-right"])
        // A mouth alone mirrored is a mouth of her own, and no flip.
        let grandma = try face(try fixture("tooled", "grandma"))
        XCTAssertNil(grandma["flip"])
        XCTAssertEqual((grandma["own"] as? [String: String])?["mouth"], "M 135 153 L 113 153 Q 104 153 100 144")
        // A member with no mouth lacks one.
        let grandpa = try face(try fixture("tooled", "grandpa"))
        XCTAssertEqual(grandpa["lacks"] as? [String], ["mouth"])
        XCTAssertEqual((grandpa["own"] as? [String: String])?.keys.sorted(), ["brow-left", "brow-right", "lid-left", "lid-right"])
    }

    func testTheFeaturesTheEyesPartAndThePosesEntriesAreTakenOut() throws {
        for (style, name) in Self.people {
            let values = try Upgrade.values(try SceneFile(text: try fixture(style, name)).values)
            let shapes = try XCTUnwrap(values["shape"] as? [[String: Any]])
            XCTAssertFalse(shapes.contains { ["lids", "brows", "mouth"].contains($0["id"] as? String ?? "") || $0["in"] as? String == "eyes" }, "\(style) \(name)")
            XCTAssertNil((values["group"] as? [String: Any])?["eyes"], "\(style) \(name)")
            for (pose, entries) in values["pose"] as? [String: [String: Any]] ?? [:] {
                XCTAssertTrue(Set(entries.keys).isDisjoint(with: ["lids", "brows", "mouth"]), "\(style) \(name) \(pose)")
            }
            // The member still has its `eyes` part, which the face gives it.
            XCTAssertTrue(try CastMemberFile(name: name, text: try fixture(style, name)).parts.contains("eyes"), "\(style) \(name)")
        }
    }

    func testAMembersOwnTemplateAndFormulaAreReadAsPlaced() throws {
        XCTAssertEqual(try face(king()), ["set": "neomod", "at": [0, -70], "in": "head", "after": "skull"])
        XCTAssertEqual(try Upgrade.report(try SceneFile(text: king()).values), Upgrade.Report(renamed: [
            .init(address: "shape[1]", old: "id = \"eye\"", new: "[face]"),
            .init(address: "shape[2]", old: "id = \"lids\"", new: "[face]"),
            .init(address: "shape[3]", old: "id = \"brows\"", new: "[face]"),
            .init(address: "shape[4]", old: "id = \"mouth\"", new: "[face]"),
        ]))
    }

    func testAFileItCannotCarryIsLeftAsWrittenAndNothingIsSaid() throws {
        let left = [
            "a mouth with a tilt": king(mouth: "tilt = 5\n"),
            "an eye placed by a param": king(eyeAt: "[\"= -12 + i * $gap\", -70]"),
            "a face between two shapes with no id": king(skull: "", crown: ""),
            "a gesture that plays on the eye by its id": king().replacingOccurrences(of: "eyes = { at = 0, dur = 0.16, fade = 1 }", with: "eye = { at = 0, dur = 0.16, fade = 1 }"),
            "a face of its own drawing": try String(contentsOf: package.appendingPathComponent("Sources/LivenKit/Styles/tooled/props/robot.toml"), encoding: .utf8),
        ]
        for (what, text) in left {
            var file = try SceneFile(text: text)
            XCTAssertTrue(try Upgrade.report(file.values).isEmpty, what)
            XCTAssertEqual(try Upgrade.values(file.values) as NSDictionary, file.values as NSDictionary, what)
            XCTAssertTrue(try Upgrade.apply(&file).isEmpty, what)
            XCTAssertEqual(file.text, text, what)
        }
    }

    func testTheWrittenFileKeepsEveryLineTheRuleDoesNotName() throws {
        let old = king()
        var file = try SceneFile(text: old)
        _ = try Upgrade.apply(&file)
        let before = old.components(separatedBy: "\n"), after = file.text.components(separatedBy: "\n")
        XCTAssertEqual(after.filter { !before.contains($0) }, ["[face]", "set = \"neomod\"", "at = [0, -70]", "after = \"skull\""])
        for comment in ["# A king, drawn from the adult.", "[template.cut]             # the adult's outlines, six px down", "# ---- the head", "[[shape]]                  # the crown, over the brows"] {
            XCTAssertTrue(after.contains(comment), comment)
        }
        XCTAssertFalse(file.text.contains("[group.eyes]"))
        XCTAssertTrue(file.text.contains("[pose.wave]\nhead = { tilt = -7 }\n\n[gesture.blink]"), "the pose keeps what is not the face's")
    }

    func testTheTwoPathsAgreeAndAnUpgradedFileIsCurrent() throws {
        for text in try Self.people.map({ try fixture($0.0, $0.1) }) + [king()] {
            var file = try SceneFile(text: text)
            let read = try Upgrade.values(file.values)
            let said = try Upgrade.report(file.values)
            XCTAssertEqual(try Upgrade.apply(&file), said)
            XCTAssertEqual(file.values as NSDictionary, read as NSDictionary)
            XCTAssertTrue(try Upgrade.report(file.values).isEmpty)
        }
    }

    /// `member` drawn at rest as one sprite, 480 px tall, on a fixed frame in `style`.
    func picture(_ member: String, style: String) throws -> Data {
        let name = "m\(UUID().uuidString.prefix(8).lowercased())"
        try Data(member.utf8).write(to: scratch.appendingPathComponent("props/\(name).toml"))
        let movie = scratch.appendingPathComponent("\(name).liven")
        try Data("size = [720, 720]\nfps = 30\n\n[style]\nname = \"\(style)\"\n\n[[shape]]\ncast-member = \"\(name)\"\nat = [360, 360]\nsize = 480\n".utf8).write(to: movie)
        return try XCTUnwrap(try loadDrawing(scene: movie).image(at: 0, panels: []).dataProvider?.data as Data?)
    }

    /// A member's text with its features named otherwise, so the rule leaves it and it draws by its own shapes.
    func unruled(_ text: String) throws -> String {
        var out = text
        for id in ["lids", "brows", "mouth"] { out = out.replacingOccurrences(of: "\nid = \"\(id)\"\n", with: "\nid = \"\(id)-x\"\n") }
        let entries = try NSRegularExpression(pattern: "^(lids|brows|mouth) = ", options: .anchorsMatchLines)
        out = entries.stringByReplacingMatches(in: out, range: NSRange(out.startIndex..., in: out), withTemplate: "$1-x = ")
        XCTAssertNil(Upgrade.Faces.plan(try SceneFile(text: out).values))
        return out
    }

    func testAnUpgradedPersonIsDrawnAsItsOwnShapesDrewIt() throws {
        // The face is the member's own, shape for shape, but that each lid and each brow is now a shape of its own
        // where the two were one path: a few pixels where the two meet may differ, by a few levels where the GPU
        // covers the seam between two shapes otherwise than the one path's edge.
        for (style, name) in Self.people {
            let old = try fixture(style, name)
            var file = try SceneFile(text: old)
            XCTAssertFalse(try Upgrade.apply(&file).isEmpty, "\(style) \(name)")
            let was = try picture(try unruled(old), style: style), now = try picture(file.text, style: style)
            XCTAssertEqual(was.count, now.count, "\(style) \(name)")
            var differing = 0, most = 0
            for (a, b) in zip(was, now) where a != b {
                differing += 1
                most = max(most, abs(Int(a) - Int(b)))
            }
            XCTAssertLessThanOrEqual(differing, 16, "\(style) \(name)")
            XCTAssertLessThanOrEqual(most, 16, "\(style) \(name)")
        }
    }

    func testTheBuiltInPeopleAllWearAFace() throws {
        for style in ["neomod", "tooled"] {
            let props = package.appendingPathComponent("Sources/LivenKit/Styles/\(style)/props")
            for url in try FileManager.default.contentsOfDirectory(at: props, includingPropertiesForKeys: nil) where url.pathExtension == "toml" {
                let text = try String(contentsOf: url, encoding: .utf8)
                guard text.contains("\ncategory = \"people\"\n") else { continue }
                let name = url.deletingPathExtension().lastPathComponent
                let values = try SceneFile(text: text).values
                XCTAssertTrue(try Upgrade.report(values).isEmpty, "\(style) \(name) is written in today's shape")
                // A hand alone has no face.
                XCTAssertEqual(values["face"] != nil, !["thumbs-up", "waving-hand"].contains(name), "\(style) \(name)")
            }
        }
    }
}
