import LivenAppCore
import LivenKit
import XCTest

/// New Cast Member…: where it writes, the name it refuses, and the starter it writes, which draws on Tooled's
/// ground, from its preset, and on `tug`'s.
final class NewCastMemberTests: XCTestCase {
    var scratch: URL!
    /// Tooled's starter, `starter.toml` of its style folder in the preset it was retired to, the starter these tests
    /// hold to its oracle; named by its style, since the fallback manner is Neomod's.
    var starter: String { Manner.of(style: "tooled", styles: TooledPreset.styles)?.starter ?? "" }

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("NewCastMemberTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// In a scene drawn in `neomod`, New Cast Member… writes Neomod's starter, not Tooled's, and so does a cast member
    /// from no scene, since Neomod is the fallback manner.
    func testANeomodSceneWritesNeomodsStarter() throws {
        let scene = scratch.appendingPathComponent("panel.liven")
        try Data("size = [960, 540]\n[style]\nname = \"neomod\"\n".utf8).write(to: scene)
        let carried = try XCTUnwrap(StyleFolder.carried.first { $0.name == "neomod" })
        let neomods = try String(contentsOf: carried.url.appendingPathComponent("starter.toml"), encoding: .utf8)
        XCTAssertEqual(NewCastMember.starter(scene: scene, styles: nil), neomods)
        XCTAssertNotEqual(neomods, starter)
        XCTAssertEqual(NewCastMember.starter(scene: nil, styles: nil), neomods)
        let file = try NewCastMember.write(named: "lamp", in: Library.propsFolder(of: scene), starter: neomods)
        XCTAssertTrue(try String(contentsOf: file, encoding: .utf8).contains("label = \"lamp\""))
        XCTAssertNotNil(try loadDrawing(castMember: file, style: "neomod").image(at: 0, panels: []))
    }

    /// From the File menu it writes beside a saved scene, else into Shared, and nowhere with neither.
    func testTheFileMenuWritesBesideTheSceneElseIntoShared() {
        let scene = scratch.appendingPathComponent("show.liven")
        let library = Library(scratch.appendingPathComponent("library", isDirectory: true))
        XCTAssertEqual(NewCastMember.folder(scene: scene, library: library), Library.propsFolder(of: scene))
        XCTAssertEqual(NewCastMember.folder(scene: scene, library: nil), Library.propsFolder(of: scene))
        XCTAssertEqual(NewCastMember.folder(scene: nil, library: library), library.folder(.props))
        XCTAssertNil(NewCastMember.folder(scene: nil, library: nil))
    }

    /// A name that is no file's name, and one a cast member there already has, are refused, and nothing is written.
    func testItRefusesANameThatIsNoFileNameOrIsTaken() throws {
        let props = scratch.appendingPathComponent("props", isDirectory: true)
        for typed in ["", "  ", "lamp.toml", "a/b"] {
            XCTAssertThrowsError(try NewCastMember.write(named: typed, in: props, starter: starter), "`\(typed)`")
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: props.path))

        let lamp = try NewCastMember.write(named: " lamp ", in: props, starter: starter)
        XCTAssertEqual(lamp, props.appendingPathComponent("lamp.toml"))
        try Data("label = \"mine\"\n".utf8).write(to: lamp)
        XCTAssertThrowsError(try NewCastMember.write(named: "lamp", in: props, starter: starter)) { error in
            XCTAssertEqual("\(error)", "There is a cast member named `lamp` there already. Choose another name, or open that one with Edit Cast Member.")
        }
        XCTAssertEqual(try String(contentsOf: lamp, encoding: .utf8), "label = \"mine\"\n", "the one there is left as it was")
    }

    /// The starter Tooled's `starter.toml` writes is, byte for byte, the one New Cast Member… wrote before it
    /// was a file, for a plain name and for one that needs escaping.
    func testTheStarterFileWritesTodaysStarter() throws {
        XCTAssertFalse(starter.isEmpty, "Tooled has a starter")
        for name in ["lamp", "say \"hi\"", "back\\slash"] {
            XCTAssertEqual(NewCastMember.starter(named: name, from: starter), todaysStarter(named: name), name)
        }
    }

    /// The starter is a cast member: its label is the name, and it carries every way the manner draws.
    func testTheStarterIsACastMemberInTheMannersShape() throws {
        let text = NewCastMember.starter(named: "lamp", from: starter)
        let file = try SceneFile(text: text)
        XCTAssertEqual(file.values["label"] as? String, "lamp")
        XCTAssertEqual(file.values["height"] as? Double ?? (file.values["height"] as? Int).map(Double.init), 240)
        XCTAssertEqual(file.values["lines"] as? String, "scale")
        XCTAssertNotNil(file.values["about"] as? String)
        for way in ["edge = true", "color = \"hide\"", "color = \"cobalt\"", "fill = false", "core = ", "shed_below = ", "each = "] {
            XCTAssertTrue(text.contains(way), way)
        }
        XCTAssertEqual(try SceneFile(text: NewCastMember.starter(named: "say \"hi\"", from: starter)).values["label"] as? String, "say \"hi\"")
    }

    /// Read through `loadDrawing(castMember:)`, it draws on Tooled's ground, and in `tug`'s, and at 100 px its marks are
    /// shed.
    func testTheStarterDrawsAndShedsItsMarksSmall() throws {
        let file = try NewCastMember.write(named: "lamp", in: scratch.appendingPathComponent("props", isDirectory: true), starter: starter)
        for style in [TooledPreset.name, "tug"] {
            let s = try loadDrawing(castMember: file, style: style)
            XCTAssertNotNil(try s.image(at: 0, panels: []), style)
            let full = s.layout(at: 0).items.count
            let small = try loadDrawing(castMember: file, style: style, size: 100).layout(at: 0).items.count
            XCTAssertEqual(full - small, 7, "\(style): the seven marks are left out at 100 px")
        }
    }

    /// Today's starter, as `NewCastMember.starter(named:)` wrote it in Swift before the starter was a file of its style's
    /// folder: the oracle the file is held to.
    private func todaysStarter(named name: String) -> String {
        let label = name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return """
            # A starter in the Tooled manner (docs/tooled.md): a tag on a cord, one small thing drawn every way the
            # manner draws, to be drawn over. Keep the ways the member needs and cut the rest, and once the member is
            # drawn, rewrite this comment and those beside the shapes to say what it is. Draw the full form first,
            # check it on Tooled's ground at the size it is used, and add a `[form.small]` and a
            # `[form.mark]` only when the member is used that small, as the built-in members do.

            about = "\(label): a new member in the Tooled manner, a starter to draw over"
            label = "\(label)"
            height = 240               # its drawn height, in its own px: a use's `size` scales it from this
            lines = "scale"            # its lines follow the use's size, by the style's [drawing] table

            [params]

            [template.cut]             # an outline or a part: `color` paints it, "hide" leaves it bare
            kind = "path"
            box = [200, 240]
            stroke = "line"
            stroke_width = "line"
            at = [0, 0]
            size = [200, 240]

            [template.mark]            # one struck mark, repeated with `each` and set a little off with `rand`
            kind = "rect"
            radius = 2
            color = "cream"

            [[shape]]                  # the outer outline, bare hide, with the light edge drawn behind it
            like = "cut"
            d = "M 60 60 H 140 L 180 100 V 226 Q 180 240 166 240 H 34 Q 20 240 20 226 V 100 Z"
            color = "hide"
            edge = true

            [[shape]]                  # a part in one flat paint: the band across the foot
            like = "cut"
            d = "M 20 184 H 180 V 226 Q 180 240 166 240 H 34 Q 20 240 20 226 Z"
            color = "cobalt"

            [[shape]]                  # a part left bare: a plate of hide, its own outline cut round it
            like = "cut"
            d = "M 56 124 H 144 V 168 H 56 Z"
            color = "hide"
            stroke_width = "detail"

            [[shape]]                  # a cut line in `line`, a detail line inside the plate
            like = "cut"
            fill = false
            cap = "round"
            stroke_width = "detail"
            d = "M 72 146 H 128"

            [[shape]]                  # the hole the cord runs through
            like = "cut"
            d = "M 100 82 C 106 82 110 86 110 92 C 110 98 106 102 100 102 C 94 102 90 98 90 92 C 90 86 94 82 100 82 Z"
            color = "coal"
            stroke_width = "detail"

            [[shape]]                  # the cord: a tube, one stroke with a narrower line of paint down its core
            like = "cut"
            fill = false
            cap = "round"
            stroke_width = 12
            core = "sun"
            core_width = 5
            d = "M 100 92 C 64 52 72 8 100 8 C 128 8 136 52 100 92"

            [[shape]]                  # a row of struck marks on the band, left out below 120 px by `shed_below`
            like = "mark"
            each = 7
            shed_below = 120
            at = ["= -60 + i * 20", "= 92 + (rand(i, 1) - 0.5) * 4"]
            tilt = "= (rand(i, 2) - 0.5) * 22"
            size = [4, 16]

            """
    }
}
