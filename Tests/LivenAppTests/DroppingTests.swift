import CoreGraphics
import ImageIO
import LivenAppCore
import UniformTypeIdentifiers
import LivenKit
import XCTest

/// What a drop writes, a picture's on the canvas and on the Cast panel among them, Embed Style, and a template's copy
/// in each direction.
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

    // MARK: A dropped cast member

    func testADroppedCastMemberIsOneUseAppendedLastWhereItWasDropped() throws {
        try write("size = [600, 400]\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [300, 200]\nsize = [100, 100]\n", to: scene)
        try write(dot, to: Library.propsFolder(of: scene).appendingPathComponent("dot.toml"))
        let castMember = Library.propsFolder(of: scene).appendingPathComponent("dot.toml")
        XCTAssertNil(try Dropping.motion(of: castMember, in: scene, styles: nil))

        let held = try SceneFile(contentsOf: scene)
        let (edit, address) = Dropping.use(of: "dot", at: (x: 120.4, y: 310.6), in: held, until: 0, frames: 1, still: true, motion: nil)
        XCTAssertEqual(edit.name, "Insert Cast Member")
        XCTAssertEqual(address, "shape[1]")
        let saved = try perform(edit)
        XCTAssertEqual(saved.file.text, held.text + "\n[[shape]]\ncast-member = \"dot\"\nat = [120, 311]\n")
        // A still the cast member leaves a still is given no `end`.
        XCTAssertNil(saved.file.value(at: "end"))
        XCTAssertEqual(saved.step.before, held.text)
    }

    func testADroppedCastMemberThatMovesGivesAStillAnEndLongEnoughForIt() throws {
        try write("size = [600, 400]\n", to: scene)
        let castMember = Library.propsFolder(of: scene).appendingPathComponent("flier.toml")
        try write(flier, to: castMember)
        let motion = try XCTUnwrap(try Dropping.motion(of: castMember, in: scene, styles: nil))
        XCTAssertEqual(motion, 6, accuracy: 0.001)

        let (edit, _) = Dropping.use(of: "flier", at: (x: 300, y: 200), in: try SceneFile(contentsOf: scene), until: 0, frames: 1, still: true, motion: motion)
        let saved = try perform(edit)
        XCTAssertEqual(saved.file.value(at: "end") as? Int, 6)

        // A cast member in which something stands and moves for less is given Insert's 4 seconds.
        let (short, _) = Dropping.use(of: "flier", at: (x: 300, y: 200), in: try SceneFile(text: "size = [600, 400]\n"), until: 0, frames: 1, still: true, motion: 0.5)
        var file = try SceneFile(text: "size = [600, 400]\n")
        try short.make(&file)
        XCTAssertEqual(file.value(at: "end") as? Int, 4)
    }

    func testADroppedCastMemberInASceneThatMovesWritesTheScenesLengthWhereItHasNoEnd() throws {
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

    func testADroppedFileIsACastMemberAStyleOrRefused() throws {
        let style = library.folder(.styles).appendingPathComponent("paper.toml")
        try write(paper, to: style)
        XCTAssertEqual(Dropping.read(style, library: library), .style(style))
        XCTAssertEqual(Dropping.read(phone, library: library), .castMember(phone))

        // Bare shapes are a cast member wherever they are; a file in a `props` folder that is none says why.
        let bare = scratch.appendingPathComponent("loose/dot.toml")
        try write(dot, to: bare)
        XCTAssertEqual(Dropping.read(bare, library: nil), .castMember(bare))
        let wrong = scratch.appendingPathComponent("props/wrong.toml")
        try write("size = [10, 10]\n", to: wrong)
        guard case .refused(let why) = Dropping.read(wrong, library: nil) else { return XCTFail("a scene in props/ read as a cast member") }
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
        // An image is a picture, which the canvas takes (the Cast's pictures); any other file that is not a `.toml` is refused.
        XCTAssertEqual(Dropping.read(picture, library: library), .picture(picture))
        let notes = scratch.appendingPathComponent("notes.txt")
        try write("notes", to: notes)
        XCTAssertEqual(Dropping.read(notes, library: library), .refused("notes.txt is not a cast member or a style: each is a `.toml` file."))
        let empty = scratch.appendingPathComponent("empty.toml")
        try write("", to: empty)
        XCTAssertEqual(Dropping.read(empty, library: library), .castMember(empty))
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

    /// A library with the `paper` style, the example phone as the cast member `pager` (a name no built-in member has, so a
    /// template without it misses it), a cast member with a picture, and a template that uses them all.
    func makeTemplate() throws -> URL {
        try write(paper, to: library.folder(.styles).appendingPathComponent("paper.toml"))
        try FileManager.default.createDirectory(at: library.folder(.props), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: phone, to: library.folder(.props).appendingPathComponent("pager.toml"))
        try write(dot, to: library.folder(.props).appendingPathComponent("dot.toml"))
        let template = library.folder(.templates).appendingPathComponent("card.toml")
        try write(styled + "\n[[shape]]\ncast-member = \"pager\"\nat = [200, 150]\n\n[[shape]]\ncast-member = \"dot\"\nat = [40, 40]\n\n[[shape]]\ncast-member = \"dot\"\nat = [360, 40]\n", to: template)
        return template
    }

    func testASceneMadeFromATemplateDrawsWhatTheTemplateDraws() throws {
        let template = try makeTemplate()
        let styles = library.folder(.styles)
        let copy = try library.newScene(from: template, at: scene)
        XCTAssertEqual(copy.scene, scene)
        XCTAssertNil(copy.text)
        XCTAssertEqual(copy.files.map(\.to.lastPathComponent), ["pager.toml", "dot.toml"])
        XCTAssertEqual(copy.differing, [])
        XCTAssertEqual(copy.left, [])
        XCTAssertFalse(exists(scene), "making the copy wrote something")
        try copy.perform()

        XCTAssertEqual(try read(scene), try read(template))
        XCTAssertTrue(exists(Library.propsFolder(of: scene).appendingPathComponent("pager.toml")))
        // The template draws from the library alone; the scene from its own folder and the style it names.
        let drawn = try loadDrawing(scene: template, styles: styles, props: library.folder(.props), lenient: false)
        try assertSameFrames(drawn, try loadDrawing(scene: scene, styles: styles, lenient: false))
    }

    func testNewFromTemplateSaysWhatItWouldReplaceAndWhatIsNotThere() throws {
        let template = try makeTemplate()
        try FileManager.default.removeItem(at: library.folder(.props).appendingPathComponent("pager.toml"))
        let own = Library.propsFolder(of: scene).appendingPathComponent("dot.toml")
        try write(flier, to: own)
        try write("size = [10, 10]\n", to: scene)
        let copy = try library.newScene(from: template, at: scene)
        XCTAssertEqual(copy.differing, [scene, own])
        XCTAssertEqual(copy.left.count, 1)
        XCTAssertTrue(copy.left[0].hasPrefix("the cast member `pager` is not there"), copy.left[0])

        // What is no scene is refused.
        XCTAssertThrowsError(try library.newScene(from: library.folder(.styles).appendingPathComponent("paper.toml"), at: scene)) {
            XCTAssertTrue("\($0)".contains("is no scene"), "\($0)")
        }
    }

    func testSaveAsTemplateTakesTheSceneItsCastMembersAndAPathNamedStyleIntoTheLibrary() throws {
        // A project that stands alone: its style beside it, named by a path; a cast member with a picture; a picture of its own.
        let project = scene.deletingLastPathComponent()
        try write(paper, to: project.appendingPathComponent("looks/paper.toml"))
        try write(styled.replacingOccurrences(of: "name = \"paper\"", with: "name = \"looks/paper.toml\"") + "\n[[shape]]\ncast-member = \"dot\"\nat = [40, 40]\n", to: scene)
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
        XCTAssertEqual(library.styles.map(\.name), ["default", "neomod", "tooled", "paper"])
        let drawn = try loadDrawing(scene: template, styles: library.folder(.styles), props: library.folder(.props), lenient: false)
        try assertSameFrames(before, drawn)

        // Saved again it replaces nothing that differs; a different cast member of the name in the library is asked about.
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

    // MARK: A dropped picture

    /// A small image of one shade, 4 pixels wide and 3 high, in the format its extension names.
    @discardableResult
    func image(_ url: URL, gray: CGFloat = 0.5) throws -> URL {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let context = try XCTUnwrap(CGContext(data: nil, width: 4, height: 3, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(gray: gray, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 4, height: 3))
        let type = try XCTUnwrap(UTType(filenameExtension: url.pathExtension))
        let out = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(out, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(out))
        return url
    }

    func testAnImageOfAnyFormatReadsAsAPicture() throws {
        for name in ["logo.png", "photo.jpg", "shot.heic"] {
            let file = scratch.appendingPathComponent(name)
            XCTAssertEqual(Dropping.read(file, library: library), .picture(file), name)
        }
        guard case .refused = Dropping.read(scratch.appendingPathComponent("notes.txt"), library: library) else {
            return XCTFail("a text file is not a picture")
        }
    }

    func testAnImageFromOutsideIsCopiedIntoPicturesAndUsedWhereItWasDropped() throws {
        try write("size = [600, 400]\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [300, 200]\nsize = [100, 100]\n", to: scene)
        let outside = try image(scratch.appendingPathComponent("downloads/logo.png"))
        try write("about = \"the logo\"\n", to: scratch.appendingPathComponent("downloads/logo.toml"))

        let taking = try Dropping.take(picture: outside, into: scene)
        guard case .copy(let copy) = taking else { return XCTFail("an image from outside is copied") }
        let into = Cast.picturesFolder(of: scene).appendingPathComponent("logo.png")
        XCTAssertEqual(taking.file, into)
        XCTAssertEqual(copy.differing, [])
        try copy.perform()
        XCTAssertTrue(exists(into))
        // The note goes with it.
        XCTAssertEqual(try read(Cast.picturesFolder(of: scene).appendingPathComponent("logo.toml")), "about = \"the logo\"\n")

        let held = try SceneFile(contentsOf: scene)
        let (edit, address) = try XCTUnwrap(Dropping.use(ofPicture: taking.file, pixels: 4, at: (x: 120.4, y: 310.6), in: held, scene: scene,
                                                         width: 600, height: 400, until: 0, frames: 1, still: true))
        XCTAssertEqual(edit.name, "Insert Picture")
        XCTAssertEqual(address, "shape[1]")
        let saved = try perform(edit)
        // Last in the file, so on top, where it fell, at its own pixels; a still stays one, with no `end`.
        XCTAssertEqual(saved.file.text, held.text + "\n[[shape]]\nkind = \"picture\"\npath = \"pictures/logo.png\"\nat = [120, 311]\nsize = 4\n")
        XCTAssertNil(saved.file.value(at: "end"))
        XCTAssertEqual(Cast.pictures(of: scene).map(\.name), ["logo"])
    }

    func testAPictureIntoAMovingSceneTakesTheScenesLengthWhereItHasNoEnd() throws {
        try write("size = [600, 400]\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [300, 200]\nsize = [100, 100]\nfly = { land = 1.5, from = [-400, 0] }\n", to: scene)
        let own = try image(Cast.picturesFolder(of: scene).appendingPathComponent("wide.png"))
        let held = try SceneFile(contentsOf: scene)
        let (edit, _) = try XCTUnwrap(Dropping.use(ofPicture: own, pixels: 2000, at: (x: 300, y: 200), in: held, scene: scene,
                                                   width: 600, height: 400, until: 2, frames: 60, still: false))
        let saved = try perform(edit)
        XCTAssertEqual(saved.file.value(at: "end") as? Int, 2)
        // An image wider than six tenths of the frame is written at six tenths.
        XCTAssertEqual(saved.file.value(at: "shape[1].size") as? Int, 360)
    }

    func testAPictureInTheScenesFolderIsUsedAsItIs() throws {
        try write("size = [600, 400]\n", to: scene)
        let own = try image(Cast.picturesFolder(of: scene).appendingPathComponent("logo.png"))
        let loose = try image(scene.deletingLastPathComponent().appendingPathComponent("art/loose.png"))
        XCTAssertEqual(try Dropping.take(picture: own, into: scene), .own(own, notice: ""))
        XCTAssertEqual(try Dropping.take(picture: loose, into: scene), .own(loose, notice: ""))
        let held = try SceneFile(contentsOf: scene)
        let (edit, _) = try XCTUnwrap(Dropping.use(ofPicture: loose, pixels: 4, at: (x: 10, y: 10), in: held, scene: scene,
                                                   width: 600, height: 400, until: 0, frames: 1, still: true))
        XCTAssertEqual(try perform(edit).file.value(at: "shape[0].path") as? String, "art/loose.png")
    }

    func testASharedPictureWhoseNameTheSceneHasIsTheScenesOwn() throws {
        try write("size = [600, 400]\n", to: scene)
        let own = try image(Cast.picturesFolder(of: scene).appendingPathComponent("logo.png"), gray: 0.2)
        let same = try image(library.folder(.pictures).appendingPathComponent("logo.png"), gray: 0.2)
        XCTAssertEqual(try Dropping.take(picture: same, into: scene), .own(own, notice: ""))
        // A shared picture of the name that differs: the scene's is used, and the line says so.
        try image(same, gray: 0.9)
        guard case .own(let used, let notice) = try Dropping.take(picture: same, into: scene) else { return XCTFail("the scene's own is used") }
        XCTAssertEqual(used, own)
        XCTAssertTrue(notice.contains("Update from Shared"), notice)
        // A shared picture the scene has none of is copied beside it.
        let other = try image(library.folder(.pictures).appendingPathComponent("badge.jpg"))
        guard case .copy(let copy) = try Dropping.take(picture: other, into: scene) else { return XCTFail("a new one is copied") }
        XCTAssertEqual(copy.destination, Cast.picturesFolder(of: scene).appendingPathComponent("badge.jpg"))
    }

    func testAnImageDroppedOnAPartOfThePanelJoinsItsPictures() throws {
        let outside = try image(scratch.appendingPathComponent("downloads/logo.png"))
        let shared = library.folder(.pictures)
        guard case .copy(let copy) = Dropping.onPanel(outside, into: shared, part: Cast.externalPart) else { return XCTFail("an image is copied in") }
        XCTAssertEqual(copy.destination, shared.appendingPathComponent("logo.png"))
        try copy.perform()
        XCTAssertEqual(library.members.map(\.name), ["logo"])
        // Dropped again, or dropped from the part itself, there is nothing to do.
        XCTAssertEqual(Dropping.onPanel(outside, into: shared, part: Cast.externalPart), .nothing("`logo` is in the External Cast already."))
        XCTAssertEqual(Dropping.onPanel(copy.destination, into: shared, part: Cast.externalPart), .nothing("`logo` is in the External Cast already."))
        // A different image of the name says which file it would replace.
        try image(outside, gray: 0.9)
        guard case .copy(let replacing) = Dropping.onPanel(outside, into: shared, part: Cast.externalPart) else { return XCTFail("it is copied over") }
        XCTAssertEqual(replacing.differing, [copy.destination])
        // A file that is not an image is not taken.
        guard case .nothing(let why) = Dropping.onPanel(phone, into: shared, part: Cast.externalPart) else { return XCTFail("a cast member is not a picture") }
        XCTAssertTrue(why.contains("is not a picture"), why)
    }

    // MARK: SVG drawings

    let badge = """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">
      <defs><clipPath id="left"><rect width="50" height="100"/></clipPath></defs>
      <rect x="10" y="10" width="30" height="30" fill="#ff0000"/>
      <circle cx="75" cy="25" r="15" fill="blue" clip-path="url(#left)"/>
      <text x="10" y="90">hi</text>
    </svg>
    """

    func testAnSVGIsADrawingAndNotAPicture() throws {
        let svg = scratch.appendingPathComponent("Badge Icon.svg")
        try write(badge, to: svg)
        XCTAssertEqual(Dropping.read(svg, library: nil), .drawing(svg))
        XCTAssertTrue(Cast.isImage(svg), "an SVG is an image to the system, so the drawing is told apart first")
        XCTAssertEqual(Dropping.name(forDrawing: svg, taken: []), "badge-icon")
        XCTAssertEqual(Dropping.name(forDrawing: svg, taken: ["badge-icon", "badge-icon-2"]), "badge-icon-3")
        XCTAssertEqual(Dropping.name(forDrawing: scratch.appendingPathComponent("§.svg"), taken: []), "drawing")
    }

    /// On the canvas a drawing is one group of its shapes where it fell, its clip renamed after the group, written
    /// as one edit that the scene draws.
    func testOnTheCanvasADrawingLandsAsOneGroupWhereItFell() throws {
        let svg = scratch.appendingPathComponent("badge.svg")
        try write(badge, to: svg)
        try write("size = [400, 300]\n\n[group.badge]\nat = [0, 0]\n\n[[shape]]\nkind = \"rect\"\nat = [20, 20]\nsize = [10, 10]\n", to: scene)
        let file = try SceneFile(contentsOf: scene)
        let (edit, address, report) = try Dropping.use(ofDrawing: svg, at: (x: 200.4, y: 150), in: file, until: 0, frames: 1, still: true)
        XCTAssertEqual(edit.name, "Import SVG")
        XCTAssertEqual(address, try SceneFile.Address(parsing: "group.badge-2"), "the name the scene had already is not taken")
        XCTAssertEqual(report, "Imported badge.svg as the group `badge-2`: 3 shapes in a box of 100 × 100; not carried: text ×1.")
        let after = try SceneFile(text: try Editing.preview(edit, on: file).text)
        XCTAssertEqual(after.value(at: "group.badge-2.at") as? [Int], [200, 150])
        let shapes = try XCTUnwrap(after.value(at: "shape") as? [[String: Any]])
        XCTAssertEqual(shapes.count, 4)
        XCTAssertEqual(shapes.dropFirst().map { $0["in"] as? String }, ["badge-2", "badge-2", "badge-2"])
        XCTAssertEqual(shapes[1]["at"] as? [Int], [-25, -25])
        XCTAssertEqual(shapes[2]["id"] as? String, "badge-2-clip-1")
        XCTAssertEqual(shapes[3]["clip"] as? String, "badge-2-clip-1")
        XCTAssertNil(after.value(at: "end"), "a still stays one")
        let drawn = try loadDrawing(text: after.text, at: scene)
        XCTAssertEqual((drawn as? Scene)?.layout(at: 0).items.filter { $0.address?.description.hasPrefix("shape") == true }.count, 4)
        // A scene that moves is given its length, as Insert gives it.
        let moving = try Editing.preview(try Dropping.use(ofDrawing: svg, at: (x: 0, y: 0), in: file, until: 3, frames: 90, still: false).0, on: file).text
        XCTAssertEqual(try SceneFile(text: moving).value(at: "end") as? Int, 3)
        // What does not read as SVG is said, and nothing is written.
        let broken = scratch.appendingPathComponent("broken.svg")
        try write("<html/>", to: broken)
        XCTAssertThrowsError(try Dropping.use(ofDrawing: broken, at: (x: 0, y: 0), in: file, until: 0, frames: 1, still: true))
    }

    /// A clipping outline's `id` is made from the group's name, so a scene that has that `id` already moves the
    /// group's name on rather than meeting it.
    func testADrawingsClipIdMeetsNoNameTheSceneHas() throws {
        let svg = scratch.appendingPathComponent("badge.svg")
        try write(badge, to: svg)
        try write("size = [400, 300]\n\n[[shape]]\nkind = \"rect\"\nid = \"badge-clip-1\"\nat = [20, 20]\nsize = [10, 10]\n", to: scene)
        let file = try SceneFile(contentsOf: scene)
        let (edit, address, _) = try Dropping.use(ofDrawing: svg, at: (x: 200, y: 150), in: file, until: 0, frames: 1, still: true)
        XCTAssertEqual(address, try SceneFile.Address(parsing: "group.badge-2"))
        let after = try Editing.preview(edit, on: file).text
        XCTAssertNoThrow(try loadDrawing(text: after, at: scene))
    }

    /// On the Cast panel a drawing is a cast member in that part's `props/`, beside the cast members it has.
    func testOnTheCastPanelADrawingIsACastMemberOfThatPart() throws {
        let svg = scratch.appendingPathComponent("badge.svg")
        try write(badge, to: svg)
        let props = library.folder(.props)
        try write(dot, to: props.appendingPathComponent("badge.toml"))
        guard case .castMember(let text, let file, let report) = Dropping.onPanel(drawing: svg, intoProps: props, part: Cast.externalPart) else {
            return XCTFail("the drawing was not taken")
        }
        XCTAssertEqual(file, props.appendingPathComponent("badge-2.toml"), "the part's own cast member of that name is not replaced")
        XCTAssertEqual(report, "Imported badge.svg as the cast member `badge-2` in the External Cast: 3 shapes in a box of 100 × 100; not carried: text ×1.")
        try write(text, to: file)
        XCTAssertEqual(try CastMemberFile(contentsOf: file).about, "Imported from badge.svg")
        XCTAssertNoThrow(try loadDrawing(castMember: file))
        let broken = scratch.appendingPathComponent("broken.svg")
        try write("not xml", to: broken)
        guard case .nothing(let why) = Dropping.onPanel(drawing: broken, intoProps: props, part: Cast.externalPart) else { return XCTFail("a broken drawing was taken") }
        XCTAssertTrue(why.contains("is not an SVG drawing that can be read"), why)
    }
}
