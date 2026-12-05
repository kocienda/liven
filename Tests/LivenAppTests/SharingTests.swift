import LivenAppCore
import LivenKit
import XCTest

/// What a cast member's param field writes, and what a shared field writes across several things, over `Examples/chirp.toml`:
/// six cable rects (`shape[0]` to `shape[5]`, like `cable`), the laptop (`shape[6]`), the window (`shape[7]`), the
/// terminal's page (`shape[8]`) and the phone's use (`shape[13]`).
final class SharingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/chirp.toml") }
    /// The example as the app holds it once opened: in today's names.
    var original: String { (try? SceneFile.upgraded(contentsOf: url).file.text) ?? "" }

    func layout(_ text: String, at t: Double = 3) throws -> SceneLayout {
        try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene).layout(at: t)
    }

    func made(_ edit: Edit, on text: String) throws -> String {
        try Editing.preview(edit, on: try SceneFile(text: text)).text
    }

    /// The lines of `b` that are not in `a`, and the lines of `a` that are not in `b`.
    func diff(_ a: String, _ b: String) -> (added: [String], gone: [String]) {
        let x = a.components(separatedBy: "\n"), y = b.components(separatedBy: "\n")
        return (y.filter { !x.contains($0) }, x.filter { !y.contains($0) })
    }

    // MARK: a cast member's use

    func testAMovingParamReadsItsValue() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-reading-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try Data("[params]\nyaw = 0\nreach = [0, 0]\nsteady = 3\n\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [20, 10]\nframe = { tilt = \"= $yaw\", at = \"= $reach\" }\n".utf8)
            .write(to: folder.appendingPathComponent("props/arm.toml"))
        let text = "size = [400, 300]\nend = 4\n\n[[shape]]\ncast-member = \"arm\"\nat = [200, 150]\nwith = { yaw = \"= t * 10\", reach = \"= [t, 2 * t]\" }\n"
        let url = folder.appendingPathComponent("arm-movie.toml")
        let drawing = try loadDrawing(text: text, at: url)
        let file = try SceneFile(text: text)
        let use = try XCTUnwrap(Params.useName(of: "shape[0]", in: file))
        XCTAssertEqual(use, "arm#1")
        XCTAssertEqual(Params.reading("yaw", of: use, drawing: drawing, at: 1), Framing.text(.number(10)))
        XCTAssertEqual(Params.reading("yaw", of: use, drawing: drawing, at: 2.5), Framing.text(.number(25)))
        XCTAssertEqual(Params.reading("reach", of: use, drawing: drawing, at: 2), Framing.text(.point(2, 4)))
        // A param written as a constant, or left at its default, does not move, so shows nothing.
        XCTAssertNil(Params.reading("steady", of: use, drawing: drawing, at: 1))
        XCTAssertNil(Params.reading("yaw", of: "nobody", drawing: drawing, at: 1))
        // A use copied by `each`, and a use numbered after one, are groups the file alone cannot name: no reading.
        let copied = try SceneFile(text: "[[shape]]\ncast-member = \"arm\"\neach = 2\n\n[[shape]]\ncast-member = \"arm\"\n\n[[shape]]\ncast-member = \"arm\"\nid = \"named\"\n")
        XCTAssertNil(Params.useName(of: "shape[0]", in: copied))
        XCTAssertNil(Params.useName(of: "shape[1]", in: copied))
        XCTAssertEqual(Params.useName(of: "shape[2]", in: copied), "named")
    }

    func testACastMembersParamsAreTheNamesItsFileDeclares() throws {
        let file = try SceneFile(text: original)
        XCTAssertEqual(Params.castMember(of: "shape[13]", in: file), "phone")
        XCTAssertNil(Params.castMember(of: "shape[6]", in: file))
        let at = Params.file(of: "phone", sceneAt: url)
        XCTAssertEqual(at.path, package.appendingPathComponent("Examples/props/phone.toml").path)
        XCTAssertEqual(Params.file(of: "phone", sceneAt: url, props: URL(fileURLWithPath: "/p")).path, "/p/phone.toml")
        let declared = Params.declared(in: try SceneFile(contentsOf: at))
        XCTAssertEqual(declared.map(\.name), ["fish", "lit", "water"])
        XCTAssertEqual(declared.map(\.fallback), ["orange", "0", "blue"])
        XCTAssertEqual(Params.text("lit", of: "shape[13]", in: file), "chirp")
        XCTAssertEqual(Params.text("water", of: "shape[13]", in: file), "")
    }

    func testAListParamShowsItsSampleBySizeAndAPointOrSizeAsItIs() throws {
        let castMember = try SceneFile(text: """
        [params]
        rows = [{ name = "A", score = 1 }, { name = "B", score = 2 }]
        names = ["Ann"]
        spots = [[0, 0], [10, 10], [20, 0]]
        at = [0, 0]
        box = [24, 48]

        """)
        let shown = Dictionary(uniqueKeysWithValues: Params.declared(in: castMember).map { ($0.name, $0.fallback) })
        XCTAssertEqual(shown["rows"], "2 rows")
        XCTAssertEqual(shown["names"], "1 word")
        XCTAssertEqual(shown["spots"], "3 points")
        XCTAssertNotEqual(shown["at"], "2 points")
        XCTAssertEqual(shown["box"], Params.declared(in: try SceneFile(text: "[params]\nbox = [24, 48]\n")).first?.fallback)
        XCTAssertFalse(shown["box"]?.contains("point") ?? true)
    }

    /// A color param is chosen from a pop-up: a skin from the three skins, any other color from the style's roles less
    /// the skins and the dark tones. A param whose default is no color is typed.
    func testAColorParamIsChosenFromTheStylesColorsAndASkinFromTheSkins() throws {
        for name in ["neomod", "tooled"] {
            let style = try Style.load(name: name, dir: nil, overrides: [:])
            let param = { (n: String, d: String) in Params.Param(name: n, fallback: d) }
            XCTAssertEqual(Params.colors(for: param("skin", "skin"), in: style), ["skin", "skin-yellow", "skin-gray"], name)
            XCTAssertEqual(Params.colors(for: param("face", "skin-gray"), in: style), Params.skins, name)
            let jacket = try XCTUnwrap(Params.colors(for: param("jacket", "red"), in: style), name)
            XCTAssertTrue(jacket.contains("red") && jacket.contains("yellow"), name)
            XCTAssertFalse(jacket.contains { Params.skins.contains($0) || $0.hasSuffix("-dark") }, name)
            XCTAssertNotNil(Params.colors(for: param("paint", "#ff8800"), in: style), name)
            XCTAssertNil(Params.colors(for: param("title", "Hello"), in: style), name)
            XCTAssertNil(Params.colors(for: param("count", "3"), in: style), name)
        }
        XCTAssertNil(Params.colors(for: Params.Param(name: "skin", fallback: "skin"), in: nil))
    }

    func testAParamIsWrittenAsANumberWhenItReadsAsOne() throws {
        XCTAssertEqual(Params.value("12") as? Int, 12)
        XCTAssertEqual(Params.value(" 2.5 ") as? Double, 2.5)
        XCTAssertEqual(Params.value("-3") as? Int, -3)
        XCTAssertEqual(Params.value("chirp") as? String, "chirp")
        XCTAssertEqual(Params.value("0+0.15") as? String, "0+0.15")
        XCTAssertEqual(Params.value("inf") as? String, "inf")
        XCTAssertNil(Params.value("  "))

        let with = "with = { lit = \"chirp\" }"
        XCTAssertEqual(Params.set("water", to: "teal", of: "shape[13]").name, "Water")
        let water = try made(Params.set("water", to: "teal", of: "shape[13]"), on: original)
        XCTAssertEqual(water, original.replacingOccurrences(of: with, with: "with = { lit = \"chirp\", water = \"teal\" }"))
        let lit = try made(Params.set("lit", to: "2.5", of: "shape[13]"), on: original)
        XCTAssertEqual(lit, original.replacingOccurrences(of: with, with: "with = { lit = 2.5 }"))
        XCTAssertNoThrow(try loadDrawing(text: lit, at: url))
        // Emptied, the param goes, and the `with` it leaves empty goes with it; one set then adds a `with`.
        let none = try made(Params.set("lit", to: "", of: "shape[13]"), on: original)
        XCTAssertEqual(none, original.replacingOccurrences(of: with + "\n", with: ""))
        XCTAssertEqual(try made(Params.set("water", to: "", of: "shape[13]"), on: none), none)
        let again = try made(Params.set("fish", to: "red", of: "shape[13]"), on: none)
        let (added, gone) = diff(none, again)
        XCTAssertEqual(added, ["with = { fish = \"red\" }"])
        XCTAssertEqual(gone, [])
        XCTAssertNoThrow(try loadDrawing(text: again, at: url))
    }

    func testACastMembersUseTakesAGroupsActs() throws {
        let file = try SceneFile(text: original)
        XCTAssertTrue(Acting.isGroup("shape[13]", in: file))
        XCTAssertFalse(Acting.isGroup("shape[6]", in: file))
        XCTAssertEqual(Acting.rows(of: "shape[13]", in: file).map { Acting.head($0, in: file) }, ["fly · 0.5"])
        XCTAssertEqual(Acting.addable(to: "shape[13]", in: file, cells: ["a"]), ["move", "accent", "exit", "leave", "blink"])
        let exit = try made(Acting.add("exit", to: "shape[13]", at: 6, cells: []), on: original)
        XCTAssertEqual(diff(original, exit).added, ["exit = { at = 6 }"])
        XCTAssertNoThrow(try loadDrawing(text: exit, at: url))
    }

    // MARK: several things

    func testThingsShareTheFieldsTheyAllHaveByKeyAndControl() throws {
        let file = try SceneFile(text: original)
        XCTAssertEqual(Sharing.fields(of: ["shape[0]", "shape[8]"], in: file).map(\.key), ["color", "radius", "fill", "stroke", "stroke_width", "cap", "join", "dash", "edge", "core", "core_width"])
        XCTAssertEqual(Sharing.fields(of: ["shape[8]", "shape[7]"], in: file).map(\.key), ["color", "radius"])
        // A rect's paint and a window's color are shared as a color; two rects share a paint.
        XCTAssertEqual(Sharing.fields(of: ["shape[0]", "shape[7]"], in: file).first { $0.key == "color" }?.control, .color)
        XCTAssertEqual(Sharing.fields(of: ["shape[0]", "shape[8]"], in: file).first { $0.key == "color" }?.control, .paint)
        XCTAssertEqual(Sharing.fields(of: ["shape[7]", "shape[6]", "shape[0]"], in: file).map(\.key), ["color"])
        // A group and a cast member's use have no fields of a kind, so nothing is shared with one.
        XCTAssertEqual(Sharing.fields(of: ["shape[0]", "shape[13]"], in: file).map(\.key), [])
        XCTAssertEqual(Sharing.fields(of: ["shape[0]", "group.cable"], in: file).map(\.key), [])

        // Two cables say the template's white; the laptop says gray.
        let cables = Sharing.written("color", of: ["shape[0]", "shape[1]"], in: file)
        XCTAssertEqual(cables.value as? String, "white")
        XCTAssertFalse(cables.multiple)
        let mixed = Sharing.written("color", of: ["shape[0]", "shape[6]"], in: file)
        XCTAssertNil(mixed.value)
        XCTAssertTrue(mixed.multiple)
        // A key none of them says is no value, and not several.
        let unsaid = Sharing.written("numeral", of: ["shape[7]", "shape[7]"], in: file)
        XCTAssertNil(unsaid.value)
        XCTAssertFalse(unsaid.multiple)
    }

    func testASharedFieldIsSetOnEveryOneAsOneEdit() throws {
        let color = try XCTUnwrap(ShapeFields.of("rect").first { $0.key == "color" })
        let edit = Sharing.set(color, to: "red", of: ["shape[0]", "shape[6]", "shape[8]"])
        XCTAssertEqual(edit.name, "Color")
        XCTAssertEqual(edit.needs, ["shape[0]", "shape[6]", "shape[8]"])
        let text = try made(edit, on: original)
        let file = try SceneFile(text: text)
        for thing in ["shape[0]", "shape[6]", "shape[8]"] as [SceneFile.Address] {
            XCTAssertEqual(file.value(at: SceneFile.Address(thing.steps + [.key("color")])) as? String, "red")
        }
        // The cable had its template's color and gains a line; the other two had their own, which change.
        XCTAssertEqual(text.components(separatedBy: "\n").count, original.components(separatedBy: "\n").count + 1)
        XCTAssertEqual(file.value(at: "template.cable.color") as? String, "white")
        XCTAssertEqual(file.value(at: "shape[1].color") as? String, nil)
        XCTAssertNoThrow(try loadDrawing(text: text, at: url))
        let after = Sharing.written("color", of: ["shape[0]", "shape[6]", "shape[8]"], in: file)
        XCTAssertEqual(after.value as? String, "red")

        // Nil takes the key from each that has it, and leaves the template's.
        let radius = try XCTUnwrap(ShapeFields.of("rect").first { $0.key == "radius" })
        let cleared = try made(Sharing.set(radius, to: nil, of: ["shape[0]", "shape[8]"]), on: original)
        XCTAssertNil(try SceneFile(text: cleared).value(at: "shape[8].radius"))
        XCTAssertNil(try SceneFile(text: cleared).value(at: "shape[0].radius"))
        XCTAssertEqual(try SceneFile(text: cleared).value(at: "template.cable.radius") as? Int, 8)
        XCTAssertEqual(cleared.components(separatedBy: "\n").count, original.components(separatedBy: "\n").count - 2)
    }

    func testArrangeIsSharedWhereEveryOneStandsAtRest() throws {
        let file = try SceneFile(text: original)
        let at3 = try layout(original)
        let things: [SceneFile.Address] = ["shape[6]", "shape[8]"]
        let each = try things.map { try XCTUnwrap(Measuring.reading(of: $0, in: at3, file: file)) }
        let m = try XCTUnwrap(Sharing.measures(of: things, in: at3, file: file))
        XCTAssertEqual(m.x, each[0].x == each[1].x ? .same(each[0].x) : .multiple)
        XCTAssertEqual(m.width, .multiple)
        XCTAssertEqual(m.angle, .same(0))
        let alone = try XCTUnwrap(Sharing.measures(of: ["shape[6]"], in: at3, file: file))
        XCTAssertEqual(alone.x, .same(560))
        XCTAssertEqual(alone.height, .same(600))
        // A cast member's use has a scale and no width, so a size is not shared with one.
        let withUse = try XCTUnwrap(Sharing.measures(of: ["shape[6]", "shape[13]"], in: at3, file: file))
        XCTAssertEqual(withUse.width, .none)
        XCTAssertEqual(withUse.height, .none)
        XCTAssertEqual(withUse.y, .multiple)

        // An angle typed turns every one, as one edit.
        let edit = Sharing.set(.angle, to: 5.2, of: things, in: at3)
        XCTAssertEqual(edit.name, "Rotate")
        let turned = try SceneFile(text: try made(edit, on: original))
        XCTAssertEqual(turned.value(at: "shape[6].tilt") as? Int, 5)
        XCTAssertEqual(turned.value(at: "shape[8].tilt") as? Int, 5)
        let moved = try SceneFile(text: try made(Sharing.set(.x, to: 100, of: things, in: at3), on: original))
        XCTAssertEqual((moved.value(at: "shape[6].at") as? [Int])?.first, 100)
        XCTAssertEqual((moved.value(at: "shape[8].at") as? [Int])?.first, 100)

        // While the phone flies in, the two write nothing together.
        let early = try layout(original, at: 0.25)
        XCTAssertNil(Sharing.measures(of: ["shape[6]", "shape[13]"], in: early, file: file))
        XCTAssertThrowsError(try made(Sharing.set(.x, to: 100, of: ["shape[6]", "shape[13]"], in: early), on: original))
    }
}
