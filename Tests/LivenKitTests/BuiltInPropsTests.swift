import XCTest
@testable import LivenKit

/// The props Liven carries: found by name after the scene's own, drawn in Carved's colors in any look, and their
/// name drawn under a use that asks for it.
final class BuiltInPropsTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-builtin-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    private func message(_ body: () throws -> Void) -> String {
        do { try body(); return "" } catch { return "\(error)" }
    }

    /// A scene in `style` using the flamingo at `size` px, with `extra` keys on the use, beside `scratch`.
    private func scene(style: String = "liven", size: Double = 320, use extra: String = "", more: String = "") throws -> Scene {
        let text = "size = [960, 540]\nend = 1\n[style]\nname = \"\(style)\"\n\(more)\n[[shape]]\nprop = \"flamingo\"\nat = [480, 270]\nsize = \(size)\n\(extra)"
        return try XCTUnwrap(try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.liven")) as? Scene)
    }

    private func words(_ s: Scene) -> [String] {
        s.actors.compactMap { ($0.shape as? Word)?.text }
    }

    /// No built-in redraws an outline by morphing its `d`: a moving thing is redrawn by the style's wobble.
    func testNoBuiltInFakesAWobbleByMorphing() throws {
        func movesSettingD(_ v: Any, _ path: String) -> [String] {
            if let t = v as? [String: Any] {
                var out: [String] = []
                if let move = t["move"] {
                    let acts = (move as? [[String: Any]]) ?? [(move as? [String: Any]) ?? [:]]
                    if acts.contains(where: { $0["d"] != nil }) { out.append(path) }
                }
                for (k, sub) in t where k != "move" { out += movesSettingD(sub, "\(path).\(k)") }
                return out
            }
            if let a = v as? [Any] { return a.enumerated().flatMap { movesSettingD($0.element, "\(path)[\($0.offset)]") } }
            return []
        }
        // The walk finds a morph where one is written, in a list of acts or a lone one.
        let faked = try SceneFile(text: "[template.body]\nkind = \"path\"\nmove = [{ at = 0, dur = 0.1, d = \"M 0 0 L 1 1\" }]\n\n[[shape]]\nkind = \"path\"\nmove = { at = 0, dur = 1, d = \"M 0 0 L 2 2\" }\n")
        XCTAssertEqual(movesSettingD(try XCTUnwrap(faked.value(at: try SceneFile.Address(parsing: "template"))), "template"), ["template.body"])
        XCTAssertEqual(movesSettingD(try XCTUnwrap(faked.value(at: try SceneFile.Address(parsing: "shape"))), "shape"), ["shape[0]"])
        var checked = 0
        for name in BuiltInProps.names {
            let file = try SceneFile(text: try XCTUnwrap(BuiltInProps.text(name)))
            for key in ["shape", "template", "form", "group"] {
                guard let v = file.value(at: try SceneFile.Address(parsing: key)) else { continue }
                XCTAssertEqual(movesSettingD(v, key), [], name)
                checked += 1
            }
        }
        XCTAssertGreaterThan(checked, BuiltInProps.names.count, "every built-in's shapes and templates were read")
    }

    func testABuiltInIsFoundFromASceneWithNoPropsFolder() throws {
        XCTAssertFalse(FileManager.default.fileExists(atPath: scratch.appendingPathComponent("props").path))
        let s = try scene()
        XCTAssertEqual(s.actors.filter { $0.shape != nil }.count, 12, "the flamingo's twelve shapes, its feathers among them at 320 px")
        // Every built-in reads as a prop file and loads in each built-in look.
        for name in BuiltInProps.names {
            let prop = try PropFile(name: name, text: try XCTUnwrap(BuiltInProps.text(name)))
            XCTAssertNotNil(prop.about, name)
            XCTAssertNotNil(prop.label, name)
            for look in Style.builtIn {
                let text = "size = [400, 400]\nend = 1\n[style]\nname = \"\(look)\"\n[[shape]]\nprop = \"\(name)\"\nat = [200, 200]\nlabel = true\n"
                XCTAssertNoThrow(try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.liven")), "\(name) in \(look)")
            }
        }
    }

    func testTheScenesOwnPropOfTheNameWins() throws {
        let props = scratch.appendingPathComponent("props")
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        try "height = 100\n[params]\n[[shape]]\nkind = \"disc\"\ncolor = \"#00ff00\"\nat = [0, 0]\nsize = 100\n"
            .write(to: props.appendingPathComponent("flamingo.toml"), atomically: true, encoding: .utf8)
        let s = try scene(size: 100)
        XCTAssertEqual(s.actors.filter { $0.shape != nil }.count, 1)
        XCTAssertNil(s.env.style.borrowed["hide"], "the scene's own prop brings no colors")
    }

    func testAMissNamesBothPlaces() {
        let text = "size = [400, 400]\nend = 1\n[[shape]]\nprop = \"unicorn\"\nat = [200, 200]\n"
        let said = message { _ = try loadDrawing(text: text, at: self.scratch.appendingPathComponent("scene.liven")) }
        XCTAssertTrue(said.contains("no prop `unicorn`"), said)
        XCTAssertTrue(said.contains(scratch.appendingPathComponent("props/unicorn.toml").path), said)
        XCTAssertTrue(said.contains("among the built-in props: " + BuiltInProps.names.joined(separator: ", ")), said)
        XCTAssertTrue(said.contains("flamingo, folder, heart, kid, laptop, lock"), said)
    }

    /// In a look without Carved's colors, a built-in takes them; a style's own color wins.
    func testABuiltInBorrowsCarvedsColorsAndTheStylesOwnWin() throws {
        for look in ["liven", "tug"] {
            let s = try scene(style: look)
            XCTAssertEqual(try s.env.style.hex("hide"), "#d39a55", look)
            XCTAssertEqual(try s.env.style.hex("peony"), "#e79ab8", look)
            // On a dark ground the borrowed letters are the night's cream, and the light edge the night's.
            XCTAssertEqual(try s.env.style.hex("edge"), "#9a7448", look)
            XCTAssertEqual(try s.env.style.hex("letter"), "#f6efe0", look)
            // The look's own roles are not touched.
            XCTAssertEqual(try s.env.style.hex("blue"), try Style.load(name: look, dir: nil, overrides: [:]).hex("blue"), look)
            XCTAssertNil(s.env.style.palette["hide"], "a borrowed color is not the palette's")
        }
        let own = try scene(more: "[style.palette]\npeony = \"#00ff00\"\n")
        XCTAssertEqual(try own.env.style.hex("peony"), "#00ff00")
        // In Carved itself there is nothing to borrow.
        XCTAssertTrue(try scene(style: "carved").env.style.borrowed.isEmpty)
    }

    func testAUserPropsMissingColorIsStillRefused() throws {
        let props = scratch.appendingPathComponent("props")
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        try "[params]\n[[shape]]\nkind = \"disc\"\ncolor = \"hide\"\nat = [0, 0]\nsize = 40\n"
            .write(to: props.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        let text = "size = [400, 400]\nend = 1\n[style]\nname = \"liven\"\n[[shape]]\nprop = \"spot\"\nat = [200, 200]\n"
        let said = message { _ = try loadDrawing(text: text, at: self.scratch.appendingPathComponent("scene.liven")) }
        XCTAssertTrue(said.contains("no color or gradient `hide` in style `liven`"), said)
    }

    /// The name is drawn under a use that asks for it at 96 px and up, in capitals, in `letter`, and never below.
    func testTheNameIsDrawnOnRequestAt96PxAndUp() throws {
        XCTAssertEqual(words(try scene()), [], "no label unless the use asks")
        XCTAssertEqual(words(try scene(use: "label = true")), ["FLAMINGO"])
        XCTAssertEqual(words(try scene(size: 96, use: "label = true")), ["FLAMINGO"])
        XCTAssertEqual(words(try scene(size: 95, use: "label = true")), [])
        XCTAssertEqual(words(try scene(size: 48, use: "label = true")), [])
        // It stands under the flamingo's foot, not over it: the foot is 150 px below the prop's origin at 320 px.
        let s = try scene(use: "label = true")
        let label = try XCTUnwrap(s.actors.first { $0.shape is Word })
        XCTAssertGreaterThan(label.y, 150)
        XCTAssertLessThan(label.y, 200)
        // A prop that carries no word cannot be asked for one.
        let props = scratch.appendingPathComponent("props")
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        try "[params]\n[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = 40\n".write(to: props.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        let text = "size = [400, 400]\nend = 1\n[[shape]]\nprop = \"spot\"\nat = [200, 200]\nlabel = true\n"
        XCTAssertTrue(message { _ = try loadDrawing(text: text, at: self.scratch.appendingPathComponent("scene.liven")) }.contains("carries no `label`"))
    }

    /// Every member loads at 96, 48 and 24 px in each built-in look, and its size picks the form the manner names:
    /// the full form at 96, the small form (48 px tall in its own pixels) under 80 and the mark form (24) under 32.
    func testEveryMemberLoadsAtEverySizeInEveryLookAndPicksItsForm() throws {
        for name in BuiltInProps.names {
            let text = try XCTUnwrap(BuiltInProps.text(name))
            let full = try XCTUnwrap(text.split(separator: "\n").first { $0.hasPrefix("height = ") }.flatMap { Double($0.dropFirst(9).prefix { $0.isNumber || $0 == "." }) }, name)
            for look in ["tug", "liven", "carved", "carved-night"] {
                for (size, height) in [(96.0, full), (48.0, 48.0), (24.0, 24.0)] {
                    let scene = "size = [960, 540]\nend = 1\n[style]\nname = \"\(look)\"\n[[shape]]\nprop = \"\(name)\"\nat = [480, 270]\nsize = \(size)\n"
                    let s = try XCTUnwrap(try loadDrawing(text: scene, at: scratch.appendingPathComponent("scene.liven")) as? Scene, "\(name) at \(size) in \(look)")
                    XCTAssertEqual(s.groups.compactMap { $0.lines?.height }, [height], "\(name) at \(size) in \(look)")
                    XCTAssertFalse(s.actors.filter { $0.shape != nil }.isEmpty, "\(name) at \(size) in \(look) draws nothing")
                }
            }
        }
    }

    /// Drawn alone, as `liven still flamingo` draws it, a built-in brings its colors too.
    func testABuiltInDrawnAloneBorrowsItsColors() throws {
        let s = try loadDrawing(prop: scratch.appendingPathComponent("flamingo.toml"), text: BuiltInProps.text("flamingo"), style: "tug")
        XCTAssertEqual(try s.env.style.hex("hide"), "#d39a55")
    }
}
