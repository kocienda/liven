import CoreGraphics
import LivenAppCore
import LivenKit
import XCTest

/// What a drop writes, Embed Style, and a template's copy in each direction.
final class DroppingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    var library: Library { Library(scratch.appendingPathComponent("library", isDirectory: true)) }
    var scene: URL { scratch.appendingPathComponent("project/scene.toml") }
    var phone: URL { package.appendingPathComponent("Examples/props/phone.toml") }

    let dot = """
    [[shape]]
    kind = "disc"
    color = "blue"
    at = [0, 0]
    size = [80, 80]
    """

    let flier = """
    [[shape]]
    kind = "rect"
    color = "amber"
    at = [0, 0]
    size = [120, 80]
    fly = { land = 5.5, from = [-400, 0] }
    """

    let paper = """
    [ground]
    color = "#f3efe6"
    to = "#d9d2c0"
    pattern = "dots"
    pitch = 36
    line = "#8a8576"

    [palette]
    blue = "#2255aa"
    brand = "#cc3355"
    brand-dark = "#771133"

    [shadow]
    dy = -4
    blur = 12
    alpha = 0.3

    [motion]
    flight = 0.7

    [type]
    font = "Helvetica-Bold"
    """

    /// A scene in the `paper` style that uses most of what a style says: the ground, a role of its own, the
    /// shadow, a flight and the type.
    let styled = """
    size = [400, 300]
    end = 2

    [style]
    name = "paper"

    [style.ground]
    pitch = 30

    [[shape]]
    kind = "rect"
    color = "brand"
    at = [140, 150]
    size = [160, 110]
    fly = { land = 0.9, from = [-300, 0] }

    [[shape]]
    kind = "pill"
    color = "blue"
    word = "Hi"
    at = [280, 150]
    size = [150, 60]
    """

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-dropping-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func read(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    /// A drawing's pixels at a time.
    func pixels(_ drawing: Drawing, at t: Double) throws -> Data {
        let image = try drawing.image(at: t, panels: [])
        return try XCTUnwrap(image.dataProvider?.data) as Data
    }

    /// Two drawings hold the same frames: the same length, and the same pixels at each of some times.
    func assertSameFrames(_ a: Drawing, _ b: Drawing, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(a.frames, b.frames, file: file, line: line)
        for k in 0...8 {
            let t = a.until * Double(k) / 8
            XCTAssertEqual(try pixels(a, at: t), try pixels(b, at: t), "the frames differ at \(t)", file: file, line: line)
        }
    }

    /// The edit made and saved, and the scene drawn from the file after it.
    @discardableResult
    func perform(_ edit: Edit, styles: URL? = nil) throws -> (file: SceneFile, step: UndoStep) {
        guard case .saved(let file, let step) = Editing.perform(edit, on: try SceneFile(contentsOf: scene)) else {
            throw LivenError("\(edit.name) was not saved")
        }
        _ = try loadDrawing(scene: scene, styles: styles, lenient: false)
        return (file, step)
    }

    // MARK: A dropped prop

    func testADroppedPropIsOneUseAppendedLastWhereItWasDropped() throws {
        try write("size = [600, 400]\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [300, 200]\nsize = [100, 100]\n", to: scene)
        try write(dot, to: Library.propsFolder(of: scene).appendingPathComponent("dot.toml"))
        let prop = Library.propsFolder(of: scene).appendingPathComponent("dot.toml")
        XCTAssertNil(try Dropping.motion(of: prop, in: scene, styles: nil))

        let held = try SceneFile(contentsOf: scene)
        let (edit, address) = Dropping.use(of: "dot", at: (x: 120.4, y: 310.6), in: held, until: 0, frames: 1, still: true, motion: nil)
        XCTAssertEqual(edit.name, "Insert Prop")
        XCTAssertEqual(address, "shape[1]")
        let saved = try perform(edit)
        XCTAssertEqual(saved.file.text, held.text + "\n[[shape]]\nprop = \"dot\"\nat = [120, 311]\n")
        // A still the prop leaves a still is given no `end`.
        XCTAssertNil(saved.file.value(at: "end"))
        XCTAssertEqual(saved.step.before, held.text)
    }

    func testADroppedPropThatMovesGivesAStillAnEndLongEnoughForIt() throws {
        try write("size = [600, 400]\n", to: scene)
        let prop = Library.propsFolder(of: scene).appendingPathComponent("flier.toml")
        try write(flier, to: prop)
        let motion = try XCTUnwrap(try Dropping.motion(of: prop, in: scene, styles: nil))
        XCTAssertEqual(motion, 6, accuracy: 0.001)

        let (edit, _) = Dropping.use(of: "flier", at: (x: 300, y: 200), in: try SceneFile(contentsOf: scene), until: 0, frames: 1, still: true, motion: motion)
        let saved = try perform(edit)
        XCTAssertEqual(saved.file.value(at: "end") as? Int, 6)

        // A prop in which something stands and moves for less is given Insert's 4 seconds.
        let (short, _) = Dropping.use(of: "flier", at: (x: 300, y: 200), in: try SceneFile(text: "size = [600, 400]\n"), until: 0, frames: 1, still: true, motion: 0.5)
        var file = try SceneFile(text: "size = [600, 400]\n")
        try short.make(&file)
        XCTAssertEqual(file.value(at: "end") as? Int, 4)
    }

    func testADroppedPropInASceneThatMovesWritesTheScenesLengthWhereItHasNoEnd() throws {
        // Every shape leaves, so the scene needs no `end`; a use that never leaves makes it need one.
        try write("size = [600, 400]\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [300, 200]\nsize = [100, 100]\nexit = { at = 2, by = [0, -600], dur = 0.5 }\n", to: scene)
        try write(dot, to: Library.propsFolder(of: scene).appendingPathComponent("dot.toml"))
        let drawing = try loadDrawing(scene: scene)
        XCTAssertFalse(drawing.isStill)
        let (edit, _) = Dropping.use(of: "dot", at: (x: 100, y: 100), in: try SceneFile(contentsOf: scene), until: drawing.until, frames: drawing.frames, still: false, motion: nil)
        let saved = try perform(edit)
        XCTAssertEqual(saved.file.value(at: "end") as? Double, (drawing.until * 1000).rounded() / 1000)
        XCTAssertEqual(try loadDrawing(scene: scene).frames, drawing.frames)

        // A written `end` is left as it is.
        let (again, _) = Dropping.use(of: "dot", at: (x: 200, y: 100), in: saved.file, until: 9, frames: 271, still: false, motion: nil)
        XCTAssertEqual(try perform(again).file.value(at: "end") as? Double, saved.file.value(at: "end") as? Double)
    }

    // MARK: What a dropped file is

    func testADroppedFileIsAPropAStyleOrRefused() throws {
        let style = library.folder(.styles).appendingPathComponent("paper.toml")
        try write(paper, to: style)
        XCTAssertEqual(Dropping.read(style, library: library), .style(style))
        XCTAssertEqual(Dropping.read(phone, library: library), .prop(phone))

        // Bare shapes are a prop wherever they are; a file in a `props` folder that is none says why.
        let bare = scratch.appendingPathComponent("loose/dot.toml")
        try write(dot, to: bare)
        XCTAssertEqual(Dropping.read(bare, library: nil), .prop(bare))
        let wrong = scratch.appendingPathComponent("props/wrong.toml")
        try write("size = [10, 10]\n", to: wrong)
        guard case .refused(let why) = Dropping.read(wrong, library: nil) else { return XCTFail("a scene in props/ read as a prop") }
        XCTAssertTrue(why.contains("`size` is not a key here"), why)

        // A template, and any other scene, points at New from Template.
        let template = library.folder(.templates).appendingPathComponent("card.toml")
        try write(dot, to: template)
        XCTAssertEqual(Dropping.read(template, library: library), .refused("A template starts a new scene and is not added to one: File ▸ New from Template…."))
        try write(styled, to: scene)
        guard case .refused(let scene) = Dropping.read(scene, library: library) else { return XCTFail("a scene was taken") }
        XCTAssertTrue(scene.hasPrefix("scene.toml is a scene") && scene.contains("New from Template"), scene)

        let picture = scratch.appendingPathComponent("art.png")
        try write("png", to: picture)
        XCTAssertEqual(Dropping.read(picture, library: library), .refused("art.png is not a prop or a style: each is a `.toml` file."))
        let empty = scratch.appendingPathComponent("empty.toml")
        try write("", to: empty)
        XCTAssertEqual(Dropping.read(empty, library: library), .prop(empty))
    }

    // MARK: A dropped style

    func testADroppedStyleIsTheStylePopUpsEditAndKeepsTheScenesOverrides() throws {
        let styles = library.folder(.styles)
        try write(paper, to: styles.appendingPathComponent("paper.toml"))
        try write("size = [400, 300]\n\n[style.shadow]\nblur = 2\n", to: scene)
        let saved = try perform(Dropping.style(styles.appendingPathComponent("paper.toml"), in: scene, styles: styles), styles: styles)
        XCTAssertEqual(saved.step.name, "Style")
        XCTAssertEqual(saved.file.value(at: "style.name") as? String, "paper")
        XCTAssertEqual(saved.file.value(at: "style.shadow.blur") as? Int, 2)

        // A style outside the styles folder is named by its path from the scene.
        let loose = scratch.appendingPathComponent("project/looks/ink.toml")
        try write(paper, to: loose)
        let named = try perform(Dropping.style(loose, in: scene, styles: styles), styles: styles)
        XCTAssertEqual(named.file.value(at: "style.name") as? String, "looks/ink.toml")
    }

    // MARK: Embed Style

    func testASceneWithItsStyleEmbeddedDrawsTheSameFramesWithNoStylesFolder() throws {
        let styles = library.folder(.styles)
        try write(paper, to: styles.appendingPathComponent("paper.toml"))
        try write(styled, to: scene)
        let before = try loadDrawing(scene: scene, styles: styles, lenient: false)
        XCTAssertThrowsError(try loadDrawing(scene: scene, lenient: false), "the scene drew with no styles folder before its style was embedded")

        let saved = try perform(Styling.embed(before.env.style))
        XCTAssertEqual(saved.step.name, "Embed Style")
        XCTAssertNil(saved.file.value(at: "style.name"))
        // The key the scene already overrode is the scene's still, and the style's own role came with it.
        XCTAssertEqual(saved.file.value(at: "style.ground.pitch") as? Int, 30)
        XCTAssertEqual(saved.file.value(at: "style.palette.brand") as? String, "#cc3355")
        XCTAssertEqual(saved.file.value(at: "style.palette.brand-dark") as? String, "#771133")
        XCTAssertEqual(saved.file.value(at: "style.type.font") as? String, "Helvetica-Bold")
        for field in Styling.fields {
            XCTAssertTrue(Styling.overridden(field.section, field.key, in: saved.file), "\(field.name) was not written")
        }

        try assertSameFrames(before, try loadDrawing(scene: scene, lenient: false))
        // It is one edit, so one undo puts the name back.
        XCTAssertEqual(saved.step.before, styled)

        // Embedding again changes nothing.
        guard case .unchanged = Editing.perform(Styling.embed(before.env.style), on: saved.file) else { return XCTFail("a second embed wrote something") }
    }

    func testEmbeddingTheBuiltInLookWritesItWhole() throws {
        try write("size = [400, 300]\n\n[[shape]]\nkind = \"rect\"\ncolor = \"teal\"\nat = [200, 150]\nsize = [100, 100]\n", to: scene)
        let before = try loadDrawing(scene: scene, lenient: false)
        let saved = try perform(Styling.embed(before.env.style))
        XCTAssertEqual(saved.file.value(at: "style.palette.teal") as? String, "#19d3a2")
        XCTAssertNil(saved.file.value(at: "style.ground.to"))
        try assertSameFrames(before, try loadDrawing(scene: scene, lenient: false))
    }

    // MARK: Templates

    /// A library with the `paper` style, the `phone` prop, a prop with a picture, and a template that uses them all.
    func makeTemplate() throws -> URL {
        try write(paper, to: library.folder(.styles).appendingPathComponent("paper.toml"))
        try FileManager.default.createDirectory(at: library.folder(.props), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: phone, to: library.folder(.props).appendingPathComponent("phone.toml"))
        try write(dot, to: library.folder(.props).appendingPathComponent("dot.toml"))
        let template = library.folder(.templates).appendingPathComponent("card.toml")
        try write(styled + "\n[[shape]]\nprop = \"phone\"\nat = [200, 150]\n\n[[shape]]\nprop = \"dot\"\nat = [40, 40]\n\n[[shape]]\nprop = \"dot\"\nat = [360, 40]\n", to: template)
        return template
    }

    func testASceneMadeFromATemplateDrawsWhatTheTemplateDraws() throws {
        let template = try makeTemplate()
        let styles = library.folder(.styles)
        let copy = try library.newScene(from: template, at: scene)
        XCTAssertEqual(copy.scene, scene)
        XCTAssertNil(copy.text)
        XCTAssertEqual(copy.files.map(\.to.lastPathComponent), ["phone.toml", "dot.toml"])
        XCTAssertEqual(copy.differing, [])
        XCTAssertEqual(copy.left, [])
        XCTAssertFalse(exists(scene), "making the copy wrote something")
        try copy.perform()

        XCTAssertEqual(try read(scene), try read(template))
        XCTAssertTrue(exists(Library.propsFolder(of: scene).appendingPathComponent("phone.toml")))
        // The template draws from the library alone; the scene from its own folder and the style it names.
        let drawn = try loadDrawing(scene: template, styles: styles, props: library.folder(.props), lenient: false)
        try assertSameFrames(drawn, try loadDrawing(scene: scene, styles: styles, lenient: false))
    }

    func testNewFromTemplateSaysWhatItWouldReplaceAndWhatIsNotThere() throws {
        let template = try makeTemplate()
        try FileManager.default.removeItem(at: library.folder(.props).appendingPathComponent("phone.toml"))
        let own = Library.propsFolder(of: scene).appendingPathComponent("dot.toml")
        try write(flier, to: own)
        try write("size = [10, 10]\n", to: scene)
        let copy = try library.newScene(from: template, at: scene)
        XCTAssertEqual(copy.differing, [scene, own])
        XCTAssertEqual(copy.left.count, 1)
        XCTAssertTrue(copy.left[0].hasPrefix("the prop `phone` is not there"), copy.left[0])

        // What is no scene is refused.
        XCTAssertThrowsError(try library.newScene(from: library.folder(.styles).appendingPathComponent("paper.toml"), at: scene)) {
            XCTAssertTrue("\($0)".contains("is no scene"), "\($0)")
        }
    }

    func testSaveAsTemplateTakesTheSceneItsPropsAndAPathNamedStyleIntoTheLibrary() throws {
        // A project that stands alone: its style beside it, named by a path; a prop with a picture; a picture of its own.
        let project = scene.deletingLastPathComponent()
        try write(paper, to: project.appendingPathComponent("looks/paper.toml"))
        try write(styled.replacingOccurrences(of: "name = \"paper\"", with: "name = \"looks/paper.toml\"") + "\n[[shape]]\nprop = \"dot\"\nat = [40, 40]\n", to: scene)
        try write(dot, to: project.appendingPathComponent("props/dot.toml"))
        let before = try loadDrawing(scene: scene, lenient: false)

        let copy = try library.saveTemplate(of: scene, named: "Card", styles: nil)
        // A template is saved as `.liven`, the scene's own extension, though the scene it was saved from is a `.toml`.
        let template = library.folder(.templates).appendingPathComponent("Card.liven")
        XCTAssertEqual(copy.scene, template)
        XCTAssertEqual(copy.files.map(\.to), [library.folder(.props).appendingPathComponent("dot.toml"), library.folder(.styles).appendingPathComponent("paper.toml")])
        XCTAssertEqual(copy.differing, [])
        XCTAssertEqual(copy.left, [])
        XCTAssertFalse(exists(library.folder), "making the copy wrote something")
        try copy.perform()

        // The template names the style by its bare name and is otherwise the scene as written; the scene is not touched.
        XCTAssertEqual(try read(template), try read(scene).replacingOccurrences(of: "looks/paper.toml", with: "paper"))
        XCTAssertEqual(library.templates.map(\.name), ["Card"])
        XCTAssertEqual(library.styles.map(\.name), ["liven", "tug", "paper"])
        let drawn = try loadDrawing(scene: template, styles: library.folder(.styles), props: library.folder(.props), lenient: false)
        try assertSameFrames(before, drawn)

        // Saved again it replaces nothing that differs; a different prop of the name in the library is asked about.
        XCTAssertEqual(try library.saveTemplate(of: scene, named: "Card", styles: nil).differing, [])
        try write(flier, to: library.folder(.props).appendingPathComponent("dot.toml"))
        XCTAssertEqual(try library.saveTemplate(of: scene, named: "Card", styles: nil).differing, [library.folder(.props).appendingPathComponent("dot.toml")])

        XCTAssertThrowsError(try library.saveTemplate(of: scene, named: "a/b", styles: nil))
        XCTAssertThrowsError(try library.saveTemplate(of: scene, named: " ", styles: nil))
    }

    func testSaveAsTemplateTakesABareNamedStyleFromAStylesFolderThatIsNotTheLibrarys() throws {
        let older = scratch.appendingPathComponent("older-styles", isDirectory: true)
        try write(paper, to: older.appendingPathComponent("paper.toml"))
        try write(styled, to: scene)
        let copy = try library.saveTemplate(of: scene, named: "card", styles: older)
        XCTAssertNil(copy.text)
        XCTAssertEqual(copy.files.map(\.to), [library.folder(.styles).appendingPathComponent("paper.toml")])
        try copy.perform()
        XCTAssertNoThrow(try loadDrawing(scene: copy.scene, styles: library.folder(.styles), lenient: false))

        // With the library's own styles folder there is nothing to take.
        XCTAssertEqual(try library.saveTemplate(of: scene, named: "card", styles: library.folder(.styles)).files.map(\.to), [])
    }

    func testATemplatesOwnPicturesGoWithItEachWay() throws {
        try write("size = [200, 200]\n\n[[shape]]\nkind = \"picture\"\npath = \"art/logo.png\"\nat = [100, 100]\nsize = 80\n\n[[shape]]\nkind = \"picture\"\npath = \"/tmp/whole.png\"\nat = [100, 100]\nsize = 80\n", to: scene)
        try write("logo", to: scene.deletingLastPathComponent().appendingPathComponent("art/logo.png"))
        let saved = try library.saveTemplate(of: scene, named: "logo", styles: nil)
        XCTAssertEqual(saved.files.map(\.to), [library.folder(.templates).appendingPathComponent("art/logo.png")])
        XCTAssertEqual(saved.left, ["/tmp/whole.png is named whole, and is the same file from anywhere"])
        try saved.perform()

        let made = scratch.appendingPathComponent("other/new.toml")
        let copy = try library.newScene(from: saved.scene, at: made)
        try copy.perform()
        XCTAssertEqual(try read(made.deletingLastPathComponent().appendingPathComponent("art/logo.png")), "logo")
    }

    func testATemplatesBindingsGoWithItEachWayAndTheSceneMadeDrawsItsRealRects() throws {
        try write("size = [200, 100]\nend = 1\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [0, 0]\nsize = [10, 10]\ntuck = { cell = \"row.a\", at = 0.5 }\n", to: scene)
        let cells = #"{"cells": {"row.a": [10, 20, 30, 40]}}"#
        try write(cells, to: scratch.appendingPathComponent("project/scene.bind.json"))

        // Save as Template: the bindings go beside the template, under the template's name.
        let saved = try library.saveTemplate(of: scene, named: "Row", styles: nil)
        let kept = library.folder(.templates).appendingPathComponent("Row.bind.json")
        XCTAssertEqual(saved.files.map(\.to), [kept])
        try saved.perform()
        XCTAssertEqual(try read(kept), cells)
        // The bindings file is not listed as a template of its own.
        XCTAssertEqual(library.templates.map(\.name), ["Row"])

        // New from Template: beside the new scene under its name, and the scene draws strictly with them.
        let made = scratch.appendingPathComponent("other/new.toml")
        let copy = try library.newScene(from: saved.scene, at: made)
        let beside = scratch.appendingPathComponent("other/new.bind.json")
        XCTAssertEqual(copy.files.map(\.to), [beside])
        XCTAssertEqual(copy.differing, [])
        try copy.perform()
        XCTAssertEqual(try read(beside), cells)
        XCTAssertEqual(try loadDrawing(scene: made, bindings: FolderExport.bindingsBeside(made), lenient: false).env.bindings.cells["row.a"], [10, 20, 30, 40])
        let opened = try SceneLoad.open(made, with: OpenOptions(bindings: SceneBindings.file(for: made))).get().drawing
        XCTAssertEqual(opened.env.bindings.cells["row.a"], [10, 20, 30, 40])

        // Bindings there already that differ are among what the copy would replace; the same ones are not.
        try write(#"{"cells": {"row.a": [1, 2, 3, 4]}}"#, to: beside)
        XCTAssertEqual(try library.newScene(from: saved.scene, at: made).differing, [beside])
        try write(cells, to: beside)
        XCTAssertEqual(try library.newScene(from: saved.scene, at: made).differing, [])
    }
}
