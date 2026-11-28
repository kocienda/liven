import LivenAppCore
import LivenKit
import XCTest

/// A prop file as a document: which file is one, how it is drawn, its params, a value a param holds, what Add Act
/// and Insert offer, and the scenes that use it. Over `Examples/props/phone.toml` and a copy of it.
final class PropDocumentTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    var example: URL { package.appendingPathComponent("Examples/props/phone.toml") }
    /// A project of its own: `chirp.toml` with `props/phone.toml` beside it.
    var chirp: URL { scratch.appendingPathComponent("chirp.toml") }
    var phone: URL { scratch.appendingPathComponent("props/phone.toml") }

    /// A prop whose one shape's place a param gives.
    let slider = """
    [params]
    x = 40

    [[shape]]
    kind = "rect"
    color = "blue"
    at = ["$x", 0]
    size = [80, 60]
    """

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-propdoc-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/chirp.toml"), to: chirp)
        try FileManager.default.copyItem(at: example, to: phone)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    @discardableResult
    func write(_ text: String, to name: String) throws -> URL {
        let url = scratch.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
        return url
    }

    /// The edit made on the prop file and saved, which must still read as a prop and draw.
    @discardableResult
    func perform(_ edit: Edit, on url: URL) throws -> SceneFile {
        switch Editing.perform(edit, on: try SceneFile(contentsOf: url)) {
        case .saved(let file, _):
            _ = try PropFile(contentsOf: url)
            _ = try PropDocument.open(url, in: PropDocument.Setting()).get()
            return file
        case .refused(let why): throw LivenError(why)
        default: throw LivenError("\(edit.name) was not saved")
        }
    }

    func refusal(_ edit: Edit, on url: URL) throws -> String {
        guard case .refused(let why) = Editing.perform(edit, on: try SceneFile(contentsOf: url)) else { return "not refused" }
        return why
    }

    func scene(_ url: URL, in setting: PropDocument.Setting = PropDocument.Setting()) throws -> Scene {
        try XCTUnwrap(try PropDocument.open(url, in: setting).get().drawing as? Scene)
    }

    // MARK: Which file is a prop

    func testAPropIsAFileOpenedAsOneOrInAPropsFolderOrWithParams() throws {
        XCTAssertTrue(PropDocument.isProp(example))
        let bare = try write("[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [0, 0]\nsize = [10, 10]\n", to: "loose/dot.toml")
        XCTAssertFalse(PropDocument.isProp(bare), "bare shapes opened from the Finder are a scene")
        XCTAssertTrue(PropDocument.isProp(bare, asProp: true))
        XCTAssertTrue(PropDocument.isProp(try write(slider, to: "loose/slider.toml")), "a file with [params]")
        XCTAssertTrue(PropDocument.isProp(try write("[[shape]]\nkind = \"rect\"\n", to: "other/props/bare.toml")), "a file in props/")
        XCTAssertFalse(PropDocument.isProp(chirp))
        XCTAssertFalse(PropDocument.isProp(try write("{}", to: "props/data.json")))
    }

    // MARK: Drawing

    func testAPropOpensAloneOrInTheSceneItWasOpenedFrom() throws {
        let alone = try PropDocument.open(phone, in: PropDocument.Setting()).get()
        XCTAssertEqual(alone.file?.url, phone)
        let fitted = try XCTUnwrap(alone.drawing as? Scene)
        XCTAssertEqual(fitted.layout(at: 0).items.map(\.address), (0...8).map { SceneFile.Address([.key("shape"), .index($0)]) })
        XCTAssertLessThan(fitted.env.width, 600)

        let inScene = try scene(phone, in: PropDocument.Setting(scene: chirp, use: "shape[13]"))
        XCTAssertEqual(inScene.env.width, 1920)
        XCTAssertEqual(inScene.until, 6.9)
        XCTAssertEqual(inScene.layout(at: 0).origin, SceneLayout.Origin(x: 960, y: 540, scale: 1, tilt: 0))
        XCTAssertNil(PropDocument.missingBeats(inScene))

        // A use that is no longer one: the scene's first use of the prop. A scene that is gone: nothing round it.
        XCTAssertEqual(try scene(phone, in: PropDocument.Setting(scene: chirp, use: "shape[0]")).env.width, 1920)
        XCTAssertEqual(try scene(phone, in: PropDocument.Setting(scene: scratch.appendingPathComponent("gone.toml"), use: "shape[13]")).env.width, fitted.env.width)

        // An edit in hand is drawn before it is saved.
        var edited = try SceneFile(contentsOf: phone)
        try edited.set([400, 680], at: "shape[0].size")
        let drawn = try XCTUnwrap(try PropDocument.draw(edited, in: PropDocument.Setting()).get().drawing as? Scene)
        XCTAssertEqual(drawn.rest(at: "shape[0]")?.w, 400)
    }

    func testATimeThatNamesABeatNothingSuppliesIsSaid() throws {
        let text = try String(contentsOf: phone, encoding: .utf8).replacingOccurrences(of: "\"$lit+0.3\"", with: "\"glow+0.3\"")
        let prop = try write(text, to: "props/phone.toml")
        XCTAssertEqual(PropDocument.missingBeats(try scene(prop)), "No marker named `glow` here: a time that names it reads as 0.")
    }

    // MARK: Places are the prop's own

    func testADragAndATypedPlaceAreWrittenInThePropsSpace() throws {
        for setting in [PropDocument.Setting(), PropDocument.Setting(scene: chirp, use: "shape[13]")] {
            let file = try SceneFile(contentsOf: phone)
            let layout = try scene(phone, in: setting).layout(at: 3)
            // The earpiece stands 288 above the prop's origin, wherever that is in the frame.
            XCTAssertEqual(Measuring.reading(of: "shape[2]", in: layout, file: file)?.y, -288)
            let edit = try Placing.edit(.move(dx: 10, dy: 5), of: ["shape[2]"], in: layout, file: file).get()
            var moved = file
            try edit.make(&moved)
            XCTAssertEqual(moved.value(at: "shape[2].at") as? [Int], [10, -283])
            var typed = file
            try Measuring.set(.x, to: 20, of: "shape[2]", in: layout).make(&typed)
            XCTAssertEqual(typed.value(at: "shape[2].at") as? [Int], [20, -288])
        }
    }

    // MARK: Params

    func testAParamIsAddedItsDefaultChangedAndRemovedOnlyOnceNothingUsesIt() throws {
        var file = try perform(PropDocument.addParam("glow", default: "0.5"), on: phone)
        XCTAssertEqual(file.value(at: "params.glow") as? Double, 0.5)
        XCTAssertEqual(Params.declared(in: file).map(\.name), ["fish", "glow", "lit", "water"])
        file = try perform(PropDocument.addParam(" label ", default: "Home"), on: phone)
        XCTAssertEqual(file.value(at: "params.label") as? String, "Home")
        file = try perform(PropDocument.addParam("count", default: ""), on: phone)
        XCTAssertEqual(file.value(at: "params.count") as? Int, 0)
        XCTAssertEqual(try refusal(PropDocument.addParam("lit", default: "1"), on: phone), "The cast member already has a param `lit`.")
        XCTAssertEqual(try refusal(PropDocument.addParam("2nd", default: "1"), on: phone), "A param's name is a letter or `_`, then letters, digits and `_`.")

        file = try perform(PropDocument.setDefault("lit", to: "1.5"), on: phone)
        XCTAssertEqual(file.value(at: "params.lit") as? Double, 1.5)
        guard case .unchanged = Editing.perform(PropDocument.setDefault("lit", to: " "), on: file) else { return XCTFail("an empty default wrote something") }

        XCTAssertEqual(PropDocument.uses(of: "lit", in: file), ["template.stripe.appear.at", "shape[5].appear.at", "shape[6].appear.at"])
        XCTAssertEqual(try refusal(PropDocument.removeParam("lit"), on: phone), "`$lit` is still used by `template.stripe.appear.at` and 2 more. Release those values first.")
        XCTAssertEqual(try refusal(PropDocument.removeParam("water"), on: phone), "`$water` is still used by `shape[5].color`. Release those values first.")
        file = try perform(PropDocument.removeParam("glow"), on: phone)
        XCTAssertNil(file.value(at: "params.glow"))

        // Released, the param can go; a prop's last param takes `[params]` with it.
        let small = try write(slider, to: "props/slider.toml")
        try perform(PropDocument.release("at", named: "Position", of: "shape[0]"), on: small)
        let emptied = try perform(PropDocument.removeParam("x"), on: small)
        XCTAssertNil(emptied.value(at: "params"))
        XCTAssertEqual(emptied.value(at: "shape[0].at") as? [Int], [40, 0])
    }

    // MARK: A value a param holds

    func testAValueWrittenWithADollarIsShownBoundAndReleased() throws {
        var file = try SceneFile(contentsOf: phone)
        XCTAssertEqual(PropDocument.param(holding: "color", of: "shape[5]", in: file), "water")
        XCTAssertNil(PropDocument.param(holding: "color", of: "shape[0]", in: file))
        XCTAssertEqual(PropDocument.param(holding: "at", of: "shape[6].appear", in: file), "lit")
        // A template's value is the shape's too.
        XCTAssertEqual(PropDocument.param(holding: "appear", of: "shape[7]", in: file), "lit")

        file = try perform(PropDocument.bind("color", named: "Color", to: "fish", of: "shape[0]"), on: phone)
        XCTAssertEqual(file.value(at: "shape[0].color") as? String, "$fish")
        XCTAssertEqual(try refusal(PropDocument.bind("color", named: "Color", to: "sky", of: "shape[0]"), on: phone), "The cast member has no param `sky`. Add it first.")

        // Released, a value is the param's default with its type; among other text it is written out.
        file = try perform(PropDocument.release("color", named: "Color", of: "shape[5]"), on: phone)
        XCTAssertEqual(file.value(at: "shape[5].color") as? String, "blue")
        file = try perform(PropDocument.release("at", named: "Appear At", of: "shape[5].appear"), on: phone)
        XCTAssertEqual(file.value(at: "shape[5].appear.at") as? Int, 0)
        file = try perform(PropDocument.release("at", named: "Appear At", of: "shape[6].appear"), on: phone)
        XCTAssertEqual(file.value(at: "shape[6].appear.at") as? String, "0+0.15")
    }

    func testADragOnAValueAParamHoldsIsRefusedWithTheParamsName() throws {
        let prop = try write(slider, to: "props/slider.toml")
        let file = try SceneFile(contentsOf: prop)
        let layout = try scene(prop).layout(at: 0)
        guard case .failure(let why) = Placing.edit(.move(dx: 10, dy: 0), of: ["shape[0]"], in: layout, file: file) else { return XCTFail("the drag was taken") }
        XCTAssertEqual(why.message, "`shape[0].at` is held by the param `$x`: change the param, or release the field to a plain value.")
        XCTAssertEqual(try refusal(Measuring.set(.y, to: 12, of: "shape[0]", in: layout), on: prop), why.message)
        // A size no param holds is still dragged.
        var sized = file
        try Measuring.set(.width, to: 90, of: "shape[0]", in: layout).make(&sized)
        XCTAssertEqual(sized.value(at: "shape[0].size") as? [Int], [90, 60])
    }

    // MARK: What is offered

    func testAddActAndInsertOfferOnlyWhatAPropsShapeMaySay() throws {
        let file = try SceneFile(contentsOf: phone)
        XCTAssertEqual(PropDocument.addable(to: "shape[0]", in: file), ["fly", "appear", "move", "accent", "draw", "exit", "blink"])
        XCTAssertFalse(PropDocument.insertsProps)

        // An act added to a prop in which nothing moved writes no `end`: that is the scene's.
        let still = try write("[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [0, 0]\nsize = [80, 60]\n", to: "props/box.toml")
        XCTAssertTrue(try scene(still).isStill)
        let acted = try perform(PropDocument.add("appear", to: "shape[0]", at: 0.5), on: still)
        XCTAssertEqual(acted.value(at: "shape[0].appear.at") as? Double, 0.5)
        XCTAssertNil(acted.value(at: "end"))
        XCTAssertFalse(try scene(still).isStill)

        // A new shape stands at the frame's center, written from the prop's origin.
        let inScene = try scene(phone, in: PropDocument.Setting(scene: chirp, use: "shape[13]")).layout(at: 0)
        let (edit, address) = try XCTUnwrap(PropDocument.insert("rect", in: file, layout: inScene))
        XCTAssertEqual(address, "shape[9]")
        XCTAssertEqual(edit.name, "Insert Rect")
        var inserted = file
        try edit.make(&inserted)
        XCTAssertEqual(inserted.value(at: "shape[9].at") as? [Int], [0, 0])
        XCTAssertNil(inserted.value(at: "end"))

        let alone = try scene(phone).layout(at: 0)
        let (fitted, _) = try XCTUnwrap(PropDocument.insert("disc", in: file, layout: alone))
        let saved = try perform(fitted, on: phone)
        let at = try XCTUnwrap(saved.value(at: "shape[9].at") as? [Int])
        XCTAssertEqual(Double(at[0]), (alone.width / 2 - alone.origin.x).rounded())
        XCTAssertEqual(Double(at[1]), (alone.height / 2 - alone.origin.y).rounded())
    }

    // MARK: How the canvas looks at it

    /// A built-in-shaped prop beside a scene: Tooled's folder, copied into `props/folder.toml`, a member whose small
    /// and mark forms are drawn at 48 and 24.
    func folderProp() throws -> URL {
        let tooled = try XCTUnwrap(StyleFolder.carried.first { $0.name == "tooled" }?.member("folder"))
        return try write(try String(contentsOf: tooled, encoding: .utf8), to: "props/folder.toml")
    }

    func height(_ result: Result<LoadedScene, LoadFailure>) throws -> Int {
        try XCTUnwrap(try result.get().drawing.image(at: 0, panels: [])).height
    }

    /// The forms a prop has are what the Form control enables; a form is drawn at the size that chooses it.
    func testAPropsFormsAreOfferedAndEachIsDrawnAtItsOwnSize() throws {
        let folder = try folderProp()
        let file = try SceneFile(contentsOf: folder)
        XCTAssertEqual(PropDocument.forms(in: file), ["full", "small", "mark"])
        XCTAssertEqual(PropDocument.forms(in: try SceneFile(contentsOf: phone)), ["full"])
        XCTAssertNil(PropDocument.size(of: "full", in: file))
        // Tooled's folder is written for the box every cast shares, so each smaller form is shown just under the
        // size that chooses it.
        XCTAssertEqual(PropDocument.size(of: "small", in: file), 72)
        XCTAssertEqual(PropDocument.size(of: "mark", in: file), 28.8)

        let alone = PropDocument.Setting()
        let full = try height(PropDocument.open(folder, in: alone))
        let small = try height(PropDocument.open(folder, in: alone, look: PropDocument.Look(form: "small")))
        let mark = try height(PropDocument.open(folder, in: alone, look: PropDocument.Look(form: "mark")))
        XCTAssertGreaterThan(full, small)
        XCTAssertGreaterThan(small, mark)

        // A form the prop does not have is not shown, and only the full form is edited on the canvas.
        let look = PropDocument.Look()
        XCTAssertEqual(PropDocument.showing("small", look, in: try SceneFile(contentsOf: phone)), look)
        XCTAssertEqual(PropDocument.showing("small", look, in: file).form, "small")
        XCTAssertTrue(look.editable)
        XCTAssertFalse(PropDocument.showing("small", look, in: file).editable)
    }

    /// Standing alone, a prop is drawn on the fallback manner's one ground, Default's, and there is no other ground
    /// to switch to.
    func testAPropAloneIsDrawnOnTheFallbacksOneGround() throws {
        let folder = try folderProp()
        let alone = PropDocument.Setting()
        let look = PropDocument.Look()
        XCTAssertNil(PropDocument.grounds(in: alone), "Default has one look")
        XCTAssertFalse(PropDocument.isNight(look, in: alone))
        XCTAssertEqual(PropDocument.style(look, in: alone), "default")
        XCTAssertEqual(PropDocument.switched(look, in: alone), look)
        XCTAssertEqual(PropDocument.style(PropDocument.Look(night: true), in: alone), "default", "a night asked for is the one ground")
        let scene = try XCTUnwrap(try PropDocument.open(folder, in: alone, look: look).get().drawing as? Scene)
        XCTAssertEqual(scene.env.style.name, "default")
        XCTAssertEqual(scene.env.style.ground.color, "#66524E")
    }

    /// Opened from a scene, the prop is drawn in the scene's style and switched to that style's twin, here a style
    /// folder's two looks; a scene whose style has no twin, `tug` or Tooled, has nothing to switch to.
    func testAPropFromASceneSwitchesBetweenTheScenesStyleAndItsTwin() throws {
        try folderProp()
        _ = try write("twin = \"ink-night\"\n[ground]\ncolor = \"#f0f0f0\"\n", to: "styles/ink/style.toml")
        _ = try write("twin = \"ink\"\n[ground]\ncolor = \"#101010\"\n", to: "styles/ink/style-night.toml")
        let styles = scratch.appendingPathComponent("styles")
        let scene = try write("size = [400, 300]\n\n[style]\nname = \"ink-night\"\n\n[[shape]]\nprop = \"folder\"\nat = [200, 150]\n", to: "night.liven")
        let setting = PropDocument.Setting(scene: scene, styles: styles)
        let look = PropDocument.Look()
        XCTAssertEqual(PropDocument.grounds(in: setting)?.day, "ink")
        XCTAssertTrue(PropDocument.isNight(look, in: setting))
        XCTAssertNil(PropDocument.style(look, in: setting), "the scene's own style, overrides and all")
        let day = PropDocument.switched(look, in: setting)
        XCTAssertFalse(PropDocument.isNight(day, in: setting))
        XCTAssertEqual(PropDocument.style(day, in: setting), "ink")
        XCTAssertNoThrow(try PropDocument.open(scratch.appendingPathComponent("props/folder.toml"), in: setting, look: day).get())

        let plain = PropDocument.Setting(scene: chirp)
        XCTAssertNil(PropDocument.grounds(in: plain))
        XCTAssertEqual(PropDocument.switched(look, in: plain), look)
        XCTAssertNil(PropDocument.style(PropDocument.Look(night: true), in: plain))
        let tooled = try write("size = [400, 300]\n\n[style]\nname = \"tooled\"\n", to: "tooled.liven")
        XCTAssertNil(PropDocument.grounds(in: PropDocument.Setting(scene: tooled)))
    }

    /// Neither the ground nor the form writes a byte of the prop file.
    func testNeitherSwitchChangesThePropFile() throws {
        let folder = try folderProp()
        let before = try Data(contentsOf: folder)
        for look in [PropDocument.Look(night: true), PropDocument.Look(form: "small"), PropDocument.Look(night: false, form: "mark")] {
            XCTAssertNoThrow(try PropDocument.open(folder, in: PropDocument.Setting(), look: look).get())
        }
        XCTAssertEqual(try Data(contentsOf: folder), before)
    }

    // MARK: Who uses it

    func testTheScenesOfAPropsFolderThatUseItAreCounted() throws {
        try write("size = [100, 100]\n", to: "plain.toml")
        try write("[ground]\ncolor = \"#000000\"\n", to: "look.toml")
        XCTAssertEqual(PropDocument.scenes(using: phone), [chirp])
        XCTAssertEqual(PropDocument.subtitle(for: phone), "Cast Member · placed in 1 scene of its folder")
        try write("size = [600, 900]\nend = 2\n\n[[shape]]\nprop = \"phone\"\nat = [300, 450]\n", to: "second.toml")
        XCTAssertEqual(PropDocument.subtitle(for: phone), "Cast Member · placed in 2 scenes of its folder")
        let other = try write(slider, to: "props/slider.toml")
        XCTAssertEqual(PropDocument.subtitle(for: other), "Cast Member · no scene of its folder places it")
    }
}
