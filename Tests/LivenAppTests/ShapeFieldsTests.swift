import LivenAppCore
import LivenKit
import XCTest

/// The inspector's table of each kind's fields, and what a field reads and writes, against real scene text.
final class ShapeFieldsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func hello() throws -> String {
        try String(contentsOf: package.appendingPathComponent("Examples/hello.toml"), encoding: .utf8)
    }

    private func made(_ edit: Edit, on text: String) throws -> String {
        try Editing.preview(edit, on: try SceneFile(text: text)).text
    }

    func testTheTableNamesEveryKeyOfEveryKindAndNoOther() {
        XCTAssertEqual(Set(ShapeFields.table.keys), Set(ShapeKinds.all.map(\.name)))
        for kind in ShapeKinds.all {
            let keys = ShapeFields.of(kind.name).map(\.key)
            XCTAssertEqual(keys.sorted(), kind.keys.sorted(), kind.name)
            XCTAssertEqual(keys.count, Set(keys).count, "\(kind.name) names a key twice")
        }
        XCTAssertTrue(ShapeFields.of("hexagon").isEmpty)
    }

    /// Each default is written here a second time, after the shape's `init`: a shape drawn with the key left out and
    /// with the key set to the table's default is the same picture. A `crop` needs a capture and a `picture` has no
    /// optional key, so neither is drawn.
    func testEveryDefaultIsTheOneTheEngineDrawsWith() throws {
        let needs = ["mark": "state = \"working\"\n", "symbol": "name = \"star.fill\"\n", "text": "text = \"A\"\n", "path": "d = \"M 0 0 L 20 10\"\n",
                     "polygon": "sides = 5\n", "star": "points = 5\n", "arc": "angles = [0, 180]\n", "line": "from = [100, 120]\nto = [300, 260]\n", "limb": "from = [100, 120]\nto = [300, 260]\nwidth = [60, 30]\n"]
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-fields-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        func frame(_ text: String) throws -> Data {
            let url = folder.appendingPathComponent("scene.toml")
            try text.write(to: url, atomically: true, encoding: .utf8)
            let image = try SceneLoad.load(url).get().drawing.image(at: 0.5, panels: [])
            return try XCTUnwrap(image.dataProvider?.data as Data?)
        }
        var drawn = 0
        for kind in ShapeKinds.all where kind.name != "crop" && kind.name != "picture" && !ShapeKinds.uninserted.contains(kind.name) {
            let size = kind.name == "wave" ? "200" : "[240, 200]"
            func scene(_ extra: String, needs need: String? = nil) -> String {
                // A line is placed by its two ends, and takes no `at` or `size`.
                let placed = TwoEndedKinds.names.contains(kind.name) ? "" : "at = [200, 200]\nsize = \(size)\n"
                return "size = [400, 400]\nend = 1\n\n[[shape]]\nkind = \"\(kind.name)\"\n\(need ?? needs[kind.name] ?? "")\(extra)\(placed)"
            }
            let plain = try frame(scene(""))
            // A path's `joins` and `closed` say how a path written through points passes them, so they are drawn on one.
            let through = "through = [[0, 0], [20, 0], [20, 20]]\n"
            let plainThrough = kind.name == "path" ? try frame(scene("", needs: through)) : plain
            for field in ShapeFields.of(kind.name) {
                guard let fallback = field.fallback else {
                    // A path's box is its size where none is given, a path with no color is a line in `ink`, and a
                    // stroke and a dash are nothing until given, and a path with no `op` and `of` is the one its `d`
                    // writes, and a text with no `case` reads as typed, and a core and its width are nothing until
                    // given, and a limb with no `swell` is straight-sided and with no `flat` round at both ends: none
                    // has a value to show as its default; nor a cast shade's `reach`, which it requires, nor a limb's
                    // `lit`, which is two tones only when given, and its `shade`, its color's shade by the light, nor its
                    // `far`, which takes its far tone only when given, nor a text's `wrap`, `bullet`, `hang` and `gap`, which
                    // set it as lines, start it with a dot, place the dot and stack it only when given.
                    let unsaid = field.control == .box || field.control == .lengths || field.control == .names || field.control == .points || ["stroke", "core", "core_width"].contains(field.key) || (kind.name == "path" && ["color", "op", "reach"].contains(field.key)) || (kind.name == "arc" && field.key == "color") || (kind.name == "text" && ["case", "wrap", "bullet", "hang", "gap"].contains(field.key)) || (kind.name == "limb" && ["swell", "flat", "lit", "shade", "far"].contains(field.key))
                    XCTAssertTrue(field.required || unsaid || field.control == .word || field.control == .font || field.control == .choice(["session", "commit"], none: true), "\(kind.name).\(field.key) has no default")
                    continue
                }
                let value: String
                switch field.control {
                case .number, .slider, .flag: value = fallback
                default: value = "\"\(fallback)\""
                }
                if kind.name == "path", ["joins", "closed"].contains(field.key) {
                    XCTAssertEqual(try frame(scene("\(field.key) = \(value)\n", needs: through)), plainThrough, "\(kind.name).\(field.key) = \(value)")
                } else {
                    XCTAssertEqual(try frame(scene("\(field.key) = \(value)\n")), plain, "\(kind.name).\(field.key) = \(value)")
                }
                drawn += 1
            }
        }
        XCTAssertEqual(drawn, 74)
        // And the crop's two, which are not drawn, are the ones its `init` gives.
        XCTAssertEqual(ShapeFields.of("crop").compactMap(\.fallback), ["16", "0"])
    }

    func testAFieldReadsTheShapeAndThenItsTemplate() throws {
        let file = try SceneFile(text: try hello())
        // The first block is `like = "block"`: its color is its own, its kind and radius the template's.
        XCTAssertEqual(FieldValue.kind(of: "shape[0]", in: file), "rect")
        XCTAssertEqual(FieldValue.template(of: "shape[0]", in: file), "block")
        XCTAssertEqual(FieldValue.written("color", of: "shape[0]", in: file) as? String, "blue")
        XCTAssertEqual(FieldValue.number(FieldValue.written("radius", of: "shape[0]", in: file)), 44)
        // The numeral says its kind itself, has no template, and leaves nothing to one.
        XCTAssertEqual(FieldValue.kind(of: "shape[3]", in: file), "text")
        XCTAssertNil(FieldValue.template(of: "shape[3]", in: file))
        XCTAssertEqual(FieldValue.text(FieldValue.written("text", of: "shape[3]", in: file)), "3")
        XCTAssertNil(FieldValue.written("weight", of: "shape[4]", in: file))
    }

    func testAFieldWritesOneValueOnTheShape() throws {
        let original = try hello()
        // A color the shape says: only that value changes.
        let amber = FieldValue.set("color", named: "Color", to: "teal", of: "shape[1]")
        XCTAssertEqual(amber.name, "Color")
        XCTAssertEqual(amber.needs, ["shape[1]"])
        XCTAssertEqual(try made(amber, on: original), original.replacingOccurrences(of: "color = \"amber\"", with: "color = \"teal\""))
        // A hex color is written as a string.
        XCTAssertEqual(try made(FieldValue.set("color", named: "Color", to: ColorText.hex(red: 1, green: 0.5, blue: 0), of: "shape[1]"), on: original),
                       original.replacingOccurrences(of: "color = \"amber\"", with: "color = \"#ff8000\""))
        // A value the template gives is written on the shape, and the template keeps its own.
        let radius = try made(FieldValue.set("radius", named: "Radius", to: 12.0, of: "shape[0]"), on: original)
        XCTAssertEqual(radius, original.replacingOccurrences(of: "fly = { land = 0.3, from = [-1000, -80] }\n", with: "fly = { land = 0.3, from = [-1000, -80] }\nradius = 12\n"))
        XCTAssertTrue(radius.contains("[template.block]\nkind = \"rect\"\nradius = 44\n"))
        // An optional key the file does not say is added when it is set, and taken away again when emptied.
        let weight = try made(FieldValue.set("weight", named: "Weight", to: "heavy", of: "shape[4]"), on: original)
        XCTAssertEqual(weight, original.replacingOccurrences(of: "exit = { at = \"out\", by = [0, -1600], dur = 0.5 }\n", with: "exit = { at = \"out\", by = [0, -1600], dur = 0.5 }\nweight = \"heavy\"\n")
                        .replacingOccurrences(of: "[template.block]\nkind = \"rect\"\nradius = 44\nsize = [760, 250]\nexit = { at = \"out\", by = [0, -1600], dur = 0.5 }\nweight = \"heavy\"\n", with: "[template.block]\nkind = \"rect\"\nradius = 44\nsize = [760, 250]\nexit = { at = \"out\", by = [0, -1600], dur = 0.5 }\n"))
        XCTAssertEqual(try made(FieldValue.set("weight", named: "Weight", to: nil, of: "shape[4]"), on: weight), original)
        // Emptying a key the shape does not have, though its template does, changes nothing.
        XCTAssertEqual(try made(FieldValue.set("radius", named: "Radius", to: nil, of: "shape[0]"), on: original), original)
        // A word is a string even when it is digits.
        XCTAssertEqual(try made(FieldValue.set("text", named: "Text", to: FieldValue.word("12"), of: "shape[3]"), on: original),
                       original.replacingOccurrences(of: "text = \"3\"", with: "text = \"12\""))
        XCTAssertNil(FieldValue.word(""))
    }

    func testAPairFieldReadsAndWritesTwoNumbers() {
        XCTAssertEqual(FieldValue.pair("-10, 20.5"), [-10, 20.5])
        XCTAssertEqual(FieldValue.pair("-10 20.5"), [-10, 20.5])
        XCTAssertNil(FieldValue.pair("3"))
        XCTAssertNil(FieldValue.pair("1, 2, 3"))
        XCTAssertNil(FieldValue.pair("800, 0", in: -720...720))
        XCTAssertEqual(FieldValue.boxText(FieldValue.written([390, 960.5])), "390, 960.5")
        XCTAssertTrue(FieldValue.written([390, 960])[0] is Int)
    }

    /// A mesh's `edge` is how a shell comes down to the mesh it lies on, one of three words, and not paint's flag,
    /// which a mesh refuses.
    func testAMeshsEdgeIsAShellsAndNoFlag() throws {
        let edge = try XCTUnwrap(ShapeFields.of("mesh").first { $0.key == "edge" })
        XCTAssertEqual(edge.control, .choice(["wall", "round", "taper"], none: true))
        XCTAssertNil(edge.fallback)
        XCTAssertEqual(ShapeFields.of("rect").first { $0.key == "edge" }?.control, .flag)
    }

    /// A shell's swells are typed one a semicolon, each where it stands, how much higher and how far it reaches.
    func testAShellsSwellsAreTypedAndShown() throws {
        let typed = "0 -68 6 40; 12 4 -2 10"
        let swells = try XCTUnwrap(try XCTUnwrap(FieldValue.swells(typed)))
        XCTAssertEqual(FieldValue.swellsText(swells), typed)
        let written = try XCTUnwrap(swells as? [[(String, Any)]])
        XCTAssertEqual(written.map { $0.map(\.0) }, [["at", "rise", "reach"], ["at", "rise", "reach"]])
        XCTAssertNil(FieldValue.swells("0 0 6") as Any?, "a swell is four numbers")
        XCTAssertNil(FieldValue.swells("0 0 6 0") as Any?, "a swell reaches more than 0")
        XCTAssertNil(FieldValue.swells(Array(repeating: "0 0 1 5", count: 9).joined(separator: "; ")) as Any?, "a shell takes at most eight")
        XCTAssertNotNil(FieldValue.swells("") as Any?, "nothing typed removes the key")
    }

    /// The rings a mesh lands are typed one a semicolon: the ring, each mesh's name and depth, and a reach.
    func testALandedRingIsTypedAndShown() throws {
        let typed = "first ball 0; last bone 6 brow 2.5 reach 0.5"
        let landings = try XCTUnwrap(try XCTUnwrap(FieldValue.landings(typed)))
        XCTAssertEqual(FieldValue.landingsText(landings), typed)
        let written = try XCTUnwrap(landings as? [[(String, Any)]])
        XCTAssertEqual(written.map { $0.map(\.0) }, [["ring", "on"], ["ring", "on", "reach"]])
        XCTAssertEqual(written.map { $0[0].1 as? String }, ["first", "last"])
        XCTAssertEqual((written[1][1].1 as? [[(String, Any)]])?.map { $0[0].1 as? String }, ["bone", "brow"])
        XCTAssertEqual(FieldValue.landingsText([["ring": "last", "on": [["mesh": "ball", "depth": 4]]]] as [Any]), "last ball 4", "a file's tables show as typed")
        XCTAssertEqual(FieldValue.landingsText([["ring": "last", "on": [["mesh": "ball", "depth": "$gap"]]]] as [Any]), "", "a depth the field cannot say")
        XCTAssertNil(FieldValue.landings("middle ball 4") as Any?, "an end ring")
        XCTAssertNil(FieldValue.landings("last") as Any?, "landed on one mesh or more")
        XCTAssertNil(FieldValue.landings("last ball") as Any?, "a mesh has a depth")
        XCTAssertNil(FieldValue.landings("last ball -1") as Any?, "a depth is 0 or more")
        XCTAssertNil(FieldValue.landings("last ball 4 reach 0") as Any?, "a reach is more than 0")
        XCTAssertNil(FieldValue.landings("last ball 4; last bone 2") as Any?, "a ring is landed once")
        XCTAssertNotNil(FieldValue.landings("") as Any?, "nothing typed removes the key")
    }

    /// The meshes a mesh wraps are typed one a semicolon, each a mesh's name and its depth.
    func testAWrapsSourcesAreTypedAndShown() throws {
        let typed = "upper 4; lower 0; jaw 2.5"
        let wraps = try XCTUnwrap(try XCTUnwrap(FieldValue.wraps(typed)))
        XCTAssertEqual(FieldValue.wrapsText(wraps), typed)
        let written = try XCTUnwrap(wraps as? [[(String, Any)]])
        XCTAssertEqual(written.map { $0.map(\.0) }, [["mesh", "depth"], ["mesh", "depth"], ["mesh", "depth"]])
        XCTAssertEqual(written.map { $0[0].1 as? String }, ["upper", "lower", "jaw"])
        XCTAssertEqual(FieldValue.wrapsText([["mesh": "upper", "depth": 4]] as [Any]), "upper 4", "a file's tables show as typed")
        XCTAssertNil(FieldValue.wraps("upper") as Any?, "a source is a name and a depth")
        XCTAssertNil(FieldValue.wraps("upper -1") as Any?, "a depth is 0 or more")
        XCTAssertNil(FieldValue.wraps("4 4") as Any?, "a source is named, not numbered")
        XCTAssertNil(FieldValue.wraps("upper 4 6") as Any?, "a source is two words")
        XCTAssertNotNil(FieldValue.wraps("") as Any?, "nothing typed removes the key")
    }

    /// A mesh's rings are typed one a semicolon, an ellipse by two measures and a ring of radii by three or more,
    /// each with an optional shift, and read back as typed.
    func testAMeshsRingsAreReadAndWrittenAsTyped() throws {
        let typed = "0 0 0; 0.5 100 120 + 2 1; 0.75 30 36 40; 1 0 0"
        let rings = try XCTUnwrap(try XCTUnwrap(FieldValue.rings(typed)))
        XCTAssertEqual(FieldValue.ringsText(rings), typed)
        let written = try XCTUnwrap(rings as? [[(String, Any)]])
        XCTAssertEqual(written[1].map(\.0), ["at", "size", "shift"])
        XCTAssertEqual(written[2].map(\.0), ["at", "radii"])
        XCTAssertTrue(written[0][1].1 is [Any])
        XCTAssertNil(FieldValue.rings("0 1 1") as Any?, "one ring is not a mesh")
        XCTAssertNil(FieldValue.rings("0 1; 1 1 1") as Any?, "a ring has its share and two or more measures")
        XCTAssertNil(FieldValue.rings("0 1 1 + 2; 1 1 1") as Any?, "a shift is two numbers")
        XCTAssertNotNil(FieldValue.rings("") as Any?, "nothing removes the key")
        XCTAssertEqual(FieldValue.ringsText([["at": 0, "size": [10, 20]], ["at": 1, "radii": [1, 2, 3], "shift": [4, 5]]]), "0 10 20; 1 1 2 3 + 4 5")
    }

    /// A mesh's pattern is typed `kind count color` and an optional turn, and shown as it is typed.
    func testAPatternIsTypedAsItsKindCountColorAndTurn() throws {
        let typed = try XCTUnwrap(FieldValue.pattern("stripes 4 red 45") as? [(String, Any)])
        XCTAssertEqual(typed.map(\.0), ["kind", "count", "color", "turn"])
        XCTAssertEqual(FieldValue.patternText(typed), "stripes 4 red 45")
        XCTAssertEqual(FieldValue.patternText(["kind": "bands", "count": 2, "color": "cream"]), "bands 2 cream")
        XCTAssertEqual((FieldValue.pattern("checks 1 cream") as? [(String, Any)])?.count, 3)
        XCTAssertNil(FieldValue.pattern("spots 4 red") as Any?, "a kind it does not draw")
        XCTAssertNil(FieldValue.pattern("bands 1.5 red") as Any?, "a count that is not whole")
        XCTAssertNil(FieldValue.pattern("bands 0 red") as Any?, "no bands")
        XCTAssertNil(FieldValue.pattern("bands 2") as Any?, "no color")
        XCTAssertNotNil(FieldValue.pattern("") as Any?, "nothing removes the key")
    }

    func testAMeshsEdgeLineIsTypedAsItsWidthAndWords() throws {
        let typed = try XCTUnwrap(FieldValue.edgeLine("0.35 ink always outline") as? [(String, Any)])
        XCTAssertEqual(typed.map(\.0), ["width", "color", "where", "outline"])
        XCTAssertEqual(FieldValue.edgeLineText(typed), "0.35 ink always outline")
        XCTAssertEqual(FieldValue.edgeLineText(["width": 2]), "2")
        XCTAssertEqual(FieldValue.edgeLineText(["width": 1.5, "where": "same-tone", "color": "#112233"]), "1.5 #112233")
        XCTAssertEqual((FieldValue.edgeLine("1 same-tone") as? [(String, Any)])?.count, 1, "the default rule is written as none")
        XCTAssertNil(FieldValue.edgeLine("0 ink") as Any?, "no width")
        XCTAssertNil(FieldValue.edgeLine("ink 1") as Any?, "the width comes first")
        XCTAssertNil(FieldValue.edgeLine("1 ink cream") as Any?, "two colors")
        XCTAssertNil(FieldValue.edgeLine("1 always same-tone") as Any?, "two rules")
        XCTAssertNotNil(FieldValue.edgeLine("") as Any?, "nothing removes the key")
    }

    func testNumbersCropsSpansAndPathsAreReadAndWrittenAsTheFileHasThem() {
        XCTAssertEqual(FieldValue.number(24), 24)
        XCTAssertEqual(FieldValue.number(0.24), 0.24)
        XCTAssertNil(FieldValue.number(true))
        XCTAssertNil(FieldValue.number(nil))
        XCTAssertEqual(FieldValue.number(0.24, places: 2), "0.24")
        XCTAssertEqual(FieldValue.number(30, places: 0), "30")
        XCTAssertEqual(FieldValue.number(100, places: 2), "100")
        XCTAssertEqual(FieldValue.held(0.7, in: 0...0.6, places: 2), 0.6)
        XCTAssertEqual(FieldValue.held(0.123, in: 0...0.6, places: 2), 0.12)

        XCTAssertEqual(FieldValue.cropText("popup"), "popup")
        XCTAssertEqual(FieldValue.cropText([10, 20.5, 300, 400]), "10, 20.5, 300, 400")
        XCTAssertEqual(FieldValue.crop("popup") as? String, "popup")
        XCTAssertEqual(FieldValue.crop("10, 20.5 300,400") as? [Double], [10, 20.5, 300, 400])
        XCTAssertEqual(FieldValue.crop("10, 20") as? String, "10, 20")
        XCTAssertNil(FieldValue.crop("  "))

        XCTAssertEqual(FieldValue.span([0, 1.5]), [0, 1.5])
        XCTAssertNil(FieldValue.span([0]))
        XCTAssertNil(FieldValue.span("all"))

        let scene = URL(fileURLWithPath: "/tmp/scenes/a.toml")
        XCTAssertEqual(FieldValue.path(to: URL(fileURLWithPath: "/tmp/scenes/art/logo.png"), fromSceneAt: scene), "art/logo.png")
        XCTAssertEqual(FieldValue.path(to: URL(fileURLWithPath: "/tmp/scenes/logo.png"), fromSceneAt: scene), "logo.png")
        XCTAssertEqual(FieldValue.path(to: URL(fileURLWithPath: "/tmp/scenes-old/logo.png"), fromSceneAt: scene), "/tmp/scenes-old/logo.png")
        XCTAssertEqual(FieldValue.path(to: URL(fileURLWithPath: "/tmp/logo.png"), fromSceneAt: scene), "/tmp/logo.png")
    }

    func testAColorIsARoleInNameOrderOrSixHexDigits() throws {
        let style = try SceneLoad.load(package.appendingPathComponent("Examples/hello.toml")).get().drawing.env.style
        XCTAssertEqual(ColorText.roles(in: style), ["amber", "blue", "gray", "green", "ink", "orange", "pink", "red", "teal", "violet", "white", "yellow"])
        XCTAssertEqual(ColorText.hex(red: 0, green: 0, blue: 0), "#000000")
        XCTAssertEqual(ColorText.hex(red: 1, green: 1, blue: 1), "#ffffff")
        XCTAssertEqual(ColorText.hex(red: 0.2, green: 1.4, blue: -1), "#33ff00")
        XCTAssertTrue(ColorText.isHex("#3b82f6"))
        XCTAssertFalse(ColorText.isHex("blue"))
        XCTAssertEqual(ColorText.title("blue"), "Blue")
    }
}
