import LivenAppCore
import LivenKit
import XCTest

/// A cast member file as a document: which file is one, how it is drawn, its params, a value a param holds, what Add Act
/// and Insert offer, and the scenes that use it. Over `Examples/props/phone.toml` and a copy of it.
final class CastMemberDocumentTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    var example: URL { package.appendingPathComponent("Examples/props/phone.toml") }
    /// A project of its own: `chirp.toml` with `props/phone.toml` beside it.
    var chirp: URL { scratch.appendingPathComponent("chirp.toml") }
    var phone: URL { scratch.appendingPathComponent("props/phone.toml") }

    /// A cast member whose one shape's place a param gives.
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

    /// The edit made on the cast member file and saved, which must still read as a cast member and draw.
    @discardableResult
    func perform(_ edit: Edit, on url: URL) throws -> SceneFile {
        switch Editing.perform(edit, on: try SceneFile(contentsOf: url)) {
        case .saved(let file, _):
            _ = try CastMemberFile(contentsOf: url)
            _ = try CastMemberDocument.open(url, in: CastMemberDocument.Setting()).get()
            return file
        case .refused(let why): throw LivenError(why)
        default: throw LivenError("\(edit.name) was not saved")
        }
    }

    func refusal(_ edit: Edit, on url: URL) throws -> String {
        guard case .refused(let why) = Editing.perform(edit, on: try SceneFile(contentsOf: url)) else { return "not refused" }
        return why
    }

    func scene(_ url: URL, in setting: CastMemberDocument.Setting = CastMemberDocument.Setting()) throws -> Scene {
        try XCTUnwrap(try CastMemberDocument.open(url, in: setting).get().drawing as? Scene)
    }

    // MARK: Which file is a cast member

    func testACastMemberIsAFileOpenedAsOneOrInAPropsFolderOrWithParams() throws {
        XCTAssertTrue(CastMemberDocument.isCastMember(example))
        let bare = try write("[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [0, 0]\nsize = [10, 10]\n", to: "loose/dot.toml")
        XCTAssertFalse(CastMemberDocument.isCastMember(bare), "bare shapes opened from the Finder are a scene")
        XCTAssertTrue(CastMemberDocument.isCastMember(bare, asCastMember: true))
        XCTAssertTrue(CastMemberDocument.isCastMember(try write(slider, to: "loose/slider.toml")), "a file with [params]")
        XCTAssertTrue(CastMemberDocument.isCastMember(try write("[[shape]]\nkind = \"rect\"\n", to: "other/props/bare.toml")), "a file in props/")
        XCTAssertFalse(CastMemberDocument.isCastMember(chirp))
        XCTAssertFalse(CastMemberDocument.isCastMember(try write("{}", to: "props/data.json")))
    }

    // MARK: Drawing

    func testACastMemberOpensAloneOrInTheSceneItWasOpenedFrom() throws {
        let alone = try CastMemberDocument.open(phone, in: CastMemberDocument.Setting()).get()
        XCTAssertEqual(alone.file?.url, phone)
        let fitted = try XCTUnwrap(alone.drawing as? Scene)
        XCTAssertEqual(fitted.layout(at: 0).items.map(\.address), (0...8).map { SceneFile.Address([.key("shape"), .index($0)]) })
        XCTAssertLessThan(fitted.env.width, 600)

        let inScene = try scene(phone, in: CastMemberDocument.Setting(scene: chirp, use: "shape[13]"))
        XCTAssertEqual(inScene.env.width, 1920)
        XCTAssertEqual(inScene.until, 6.9)
        XCTAssertEqual(inScene.layout(at: 0).origin, SceneLayout.Origin(x: 960, y: 540, scale: 1, tilt: 0))
        XCTAssertNil(CastMemberDocument.missingBeats(inScene))

        // A use that is no longer one: the scene's first use of the cast member. A scene that is gone: nothing round it.
        XCTAssertEqual(try scene(phone, in: CastMemberDocument.Setting(scene: chirp, use: "shape[0]")).env.width, 1920)
        XCTAssertEqual(try scene(phone, in: CastMemberDocument.Setting(scene: scratch.appendingPathComponent("gone.toml"), use: "shape[13]")).env.width, fitted.env.width)

        // An edit in hand is drawn before it is saved.
        var edited = try SceneFile(contentsOf: phone)
        try edited.set([400, 680], at: "shape[0].size")
        let drawn = try XCTUnwrap(try CastMemberDocument.draw(edited, in: CastMemberDocument.Setting()).get().drawing as? Scene)
        XCTAssertEqual(drawn.rest(at: "shape[0]")?.w, 400)
    }

    func testATimeThatNamesABeatNothingSuppliesIsSaid() throws {
        let text = try String(contentsOf: phone, encoding: .utf8).replacingOccurrences(of: "\"$lit+0.3\"", with: "\"glow+0.3\"")
        let castMember = try write(text, to: "props/phone.toml")
        XCTAssertEqual(CastMemberDocument.missingBeats(try scene(castMember)), "No marker named `glow` here: a time that names it reads as 0.")
    }

    // MARK: Places are the cast member's own

    func testADragAndATypedPlaceAreWrittenInTheCastMembersSpace() throws {
        for setting in [CastMemberDocument.Setting(), CastMemberDocument.Setting(scene: chirp, use: "shape[13]")] {
            let file = try SceneFile(contentsOf: phone)
            let layout = try scene(phone, in: setting).layout(at: 3)
            // The earpiece stands 288 above the cast member's origin, wherever that is in the frame.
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
        var file = try perform(CastMemberDocument.addParam("glow", default: "0.5"), on: phone)
        XCTAssertEqual(file.value(at: "params.glow") as? Double, 0.5)
        XCTAssertEqual(Params.declared(in: file).map(\.name), ["fish", "glow", "lit", "water"])
        file = try perform(CastMemberDocument.addParam(" label ", default: "Home"), on: phone)
        XCTAssertEqual(file.value(at: "params.label") as? String, "Home")
        file = try perform(CastMemberDocument.addParam("count", default: ""), on: phone)
        XCTAssertEqual(file.value(at: "params.count") as? Int, 0)
        XCTAssertEqual(try refusal(CastMemberDocument.addParam("lit", default: "1"), on: phone), "The cast member already has a param `lit`.")
        XCTAssertEqual(try refusal(CastMemberDocument.addParam("2nd", default: "1"), on: phone), "A param's name is a letter or `_`, then letters, digits and `_`.")

        file = try perform(CastMemberDocument.setDefault("lit", to: "1.5"), on: phone)
        XCTAssertEqual(file.value(at: "params.lit") as? Double, 1.5)
        guard case .unchanged = Editing.perform(CastMemberDocument.setDefault("lit", to: " "), on: file) else { return XCTFail("an empty default wrote something") }

        XCTAssertEqual(CastMemberDocument.uses(of: "lit", in: file), ["template.stripe.appear.at", "shape[5].appear.at", "shape[6].appear.at"])
        XCTAssertEqual(try refusal(CastMemberDocument.removeParam("lit"), on: phone), "`$lit` is still used by `template.stripe.appear.at` and 2 more. Release those values first.")
        XCTAssertEqual(try refusal(CastMemberDocument.removeParam("water"), on: phone), "`$water` is still used by `shape[5].color`. Release those values first.")
        file = try perform(CastMemberDocument.removeParam("glow"), on: phone)
        XCTAssertNil(file.value(at: "params.glow"))

        // Released, the param can go; a cast member's last param takes `[params]` with it.
        let small = try write(slider, to: "props/slider.toml")
        try perform(CastMemberDocument.release("at", named: "Position", of: "shape[0]"), on: small)
        let emptied = try perform(CastMemberDocument.removeParam("x"), on: small)
        XCTAssertNil(emptied.value(at: "params"))
        XCTAssertEqual(emptied.value(at: "shape[0].at") as? [Int], [40, 0])
    }

    // MARK: A value a param holds

    func testAValueWrittenWithADollarIsShownBoundAndReleased() throws {
        var file = try SceneFile(contentsOf: phone)
        XCTAssertEqual(CastMemberDocument.param(holding: "color", of: "shape[5]", in: file), "water")
        XCTAssertNil(CastMemberDocument.param(holding: "color", of: "shape[0]", in: file))
        XCTAssertEqual(CastMemberDocument.param(holding: "at", of: "shape[6].appear", in: file), "lit")
        // A template's value is the shape's too.
        XCTAssertEqual(CastMemberDocument.param(holding: "appear", of: "shape[7]", in: file), "lit")

        file = try perform(CastMemberDocument.bind("color", named: "Color", to: "fish", of: "shape[0]"), on: phone)
        XCTAssertEqual(file.value(at: "shape[0].color") as? String, "$fish")
        XCTAssertEqual(try refusal(CastMemberDocument.bind("color", named: "Color", to: "sky", of: "shape[0]"), on: phone), "The cast member has no param `sky`. Add it first.")

        // Released, a value is the param's default with its type; among other text it is written out.
        file = try perform(CastMemberDocument.release("color", named: "Color", of: "shape[5]"), on: phone)
        XCTAssertEqual(file.value(at: "shape[5].color") as? String, "blue")
        file = try perform(CastMemberDocument.release("at", named: "Appear At", of: "shape[5].appear"), on: phone)
        XCTAssertEqual(file.value(at: "shape[5].appear.at") as? Int, 0)
        file = try perform(CastMemberDocument.release("at", named: "Appear At", of: "shape[6].appear"), on: phone)
        XCTAssertEqual(file.value(at: "shape[6].appear.at") as? String, "0+0.15")
    }

    func testADragOnAValueAParamHoldsIsRefusedWithTheParamsName() throws {
        let castMember = try write(slider, to: "props/slider.toml")
        let file = try SceneFile(contentsOf: castMember)
        let layout = try scene(castMember).layout(at: 0)
        guard case .failure(let why) = Placing.edit(.move(dx: 10, dy: 0), of: ["shape[0]"], in: layout, file: file) else { return XCTFail("the drag was taken") }
        XCTAssertEqual(why.message, "`shape[0].at` is held by the param `$x`: change the param, or release the field to a plain value.")
        XCTAssertEqual(try refusal(Measuring.set(.y, to: 12, of: "shape[0]", in: layout), on: castMember), why.message)
        // A size no param holds is still dragged.
        var sized = file
        try Measuring.set(.width, to: 90, of: "shape[0]", in: layout).make(&sized)
        XCTAssertEqual(sized.value(at: "shape[0].size") as? [Int], [90, 60])
    }

    // MARK: What is offered

    func testAddActAndInsertOfferOnlyWhatACastMembersShapeMaySay() throws {
        let file = try SceneFile(contentsOf: phone)
        XCTAssertEqual(CastMemberDocument.addable(to: "shape[0]", in: file), ["fly", "appear", "move", "accent", "draw", "exit", "blink"])
        XCTAssertFalse(CastMemberDocument.insertsCastMembers)

        // An act added to a cast member in which nothing moved writes no `end`: that is the scene's.
        let still = try write("[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [0, 0]\nsize = [80, 60]\n", to: "props/box.toml")
        XCTAssertTrue(try scene(still).isStill)
        let acted = try perform(CastMemberDocument.add("appear", to: "shape[0]", at: 0.5), on: still)
        XCTAssertEqual(acted.value(at: "shape[0].appear.at") as? Double, 0.5)
        XCTAssertNil(acted.value(at: "end"))
        XCTAssertFalse(try scene(still).isStill)

        // A new shape stands at the frame's center, written from the cast member's origin.
        let inScene = try scene(phone, in: CastMemberDocument.Setting(scene: chirp, use: "shape[13]")).layout(at: 0)
        let (edit, address) = try XCTUnwrap(CastMemberDocument.insert("rect", in: file, layout: inScene))
        XCTAssertEqual(address, "shape[9]")
        XCTAssertEqual(edit.name, "Insert Rect")
        var inserted = file
        try edit.make(&inserted)
        XCTAssertEqual(inserted.value(at: "shape[9].at") as? [Int], [0, 0])
        XCTAssertNil(inserted.value(at: "end"))

        let alone = try scene(phone).layout(at: 0)
        let (fitted, _) = try XCTUnwrap(CastMemberDocument.insert("disc", in: file, layout: alone))
        let saved = try perform(fitted, on: phone)
        let at = try XCTUnwrap(saved.value(at: "shape[9].at") as? [Int])
        XCTAssertEqual(Double(at[0]), (alone.width / 2 - alone.origin.x).rounded())
        XCTAssertEqual(Double(at[1]), (alone.height / 2 - alone.origin.y).rounded())
    }

    // MARK: How the canvas looks at it

    /// A built-in-shaped cast member beside a scene: Tooled's folder, copied into `props/folder.toml`, a member whose small
    /// and mark forms are drawn at 48 and 24.
    func folderCastMember() throws -> URL {
        let tooled = try XCTUnwrap(StyleFolder.carried.first { $0.name == "tooled" }?.member("folder"))
        return try write(try String(contentsOf: tooled, encoding: .utf8), to: "props/folder.toml")
    }

    func height(_ result: Result<LoadedScene, LoadFailure>) throws -> Int {
        try XCTUnwrap(try result.get().drawing.image(at: 0, panels: [])).height
    }

    /// The forms a cast member has are what the Form control enables; a form is drawn at the size that chooses it.
    func testACastMembersFormsAreOfferedAndEachIsDrawnAtItsOwnSize() throws {
        let folder = try folderCastMember()
        let file = try SceneFile(contentsOf: folder)
        XCTAssertEqual(CastMemberDocument.forms(in: file), ["full", "small", "mark"])
        XCTAssertEqual(CastMemberDocument.forms(in: try SceneFile(contentsOf: phone)), ["full"])
        XCTAssertNil(CastMemberDocument.size(of: "full", in: file))
        // Tooled's folder is written for the box every cast shares, so each smaller form is shown just under the
        // size that chooses it.
        XCTAssertEqual(CastMemberDocument.size(of: "small", in: file), 72)
        XCTAssertEqual(CastMemberDocument.size(of: "mark", in: file), 28.8)

        let alone = CastMemberDocument.Setting()
        let full = try height(CastMemberDocument.open(folder, in: alone))
        let small = try height(CastMemberDocument.open(folder, in: alone, look: CastMemberDocument.Look(form: "small")))
        let mark = try height(CastMemberDocument.open(folder, in: alone, look: CastMemberDocument.Look(form: "mark")))
        XCTAssertGreaterThan(full, small)
        XCTAssertGreaterThan(small, mark)

        // A form the cast member does not have is not shown, and only the full form is edited on the canvas.
        let look = CastMemberDocument.Look()
        XCTAssertEqual(CastMemberDocument.showing("small", look, in: try SceneFile(contentsOf: phone)), look)
        XCTAssertEqual(CastMemberDocument.showing("small", look, in: file).form, "small")
        XCTAssertTrue(look.editable)
        XCTAssertFalse(CastMemberDocument.showing("small", look, in: file).editable)
    }

    /// Standing alone, a cast member is drawn on the fallback manner's one ground, Neomod's, and there is no other ground
    /// to switch to.
    func testACastMemberAloneIsDrawnOnTheFallbacksOneGround() throws {
        let folder = try folderCastMember()
        let alone = CastMemberDocument.Setting()
        let look = CastMemberDocument.Look()
        XCTAssertNil(CastMemberDocument.grounds(in: alone), "Neomod has one look")
        XCTAssertFalse(CastMemberDocument.isNight(look, in: alone))
        XCTAssertEqual(CastMemberDocument.style(look, in: alone), "neomod")
        XCTAssertEqual(CastMemberDocument.switched(look, in: alone), look)
        XCTAssertEqual(CastMemberDocument.style(CastMemberDocument.Look(night: true), in: alone), "neomod", "a night asked for is the one ground")
        let scene = try XCTUnwrap(try CastMemberDocument.open(folder, in: alone, look: look).get().drawing as? Scene)
        XCTAssertEqual(scene.env.style.name, "neomod")
        XCTAssertEqual(scene.env.style.ground.color.lowercased(), "#2f4f5a")
    }

    /// Opened from a scene, the cast member is drawn in the scene's style and switched to that style's twin, here a style
    /// folder's two looks; a scene whose style has no twin, `tug` or Tooled, has nothing to switch to.
    func testACastMemberFromASceneSwitchesBetweenTheScenesStyleAndItsTwin() throws {
        _ = try folderCastMember()
        _ = try write("twin = \"ink-night\"\n[ground]\ncolor = \"#f0f0f0\"\n", to: "styles/ink/style.toml")
        _ = try write("twin = \"ink\"\n[ground]\ncolor = \"#101010\"\n", to: "styles/ink/style-night.toml")
        let styles = scratch.appendingPathComponent("styles")
        let scene = try write("size = [400, 300]\n\n[style]\nname = \"ink-night\"\n\n[[shape]]\nprop = \"folder\"\nat = [200, 150]\n", to: "night.liven")
        let setting = CastMemberDocument.Setting(scene: scene, styles: styles)
        let look = CastMemberDocument.Look()
        XCTAssertEqual(CastMemberDocument.grounds(in: setting)?.day, "ink")
        XCTAssertTrue(CastMemberDocument.isNight(look, in: setting))
        XCTAssertNil(CastMemberDocument.style(look, in: setting), "the scene's own style, overrides and all")
        let day = CastMemberDocument.switched(look, in: setting)
        XCTAssertFalse(CastMemberDocument.isNight(day, in: setting))
        XCTAssertEqual(CastMemberDocument.style(day, in: setting), "ink")
        XCTAssertNoThrow(try CastMemberDocument.open(scratch.appendingPathComponent("props/folder.toml"), in: setting, look: day).get())

        let plain = CastMemberDocument.Setting(scene: chirp)
        XCTAssertNil(CastMemberDocument.grounds(in: plain))
        XCTAssertEqual(CastMemberDocument.switched(look, in: plain), look)
        XCTAssertNil(CastMemberDocument.style(CastMemberDocument.Look(night: true), in: plain))
        let tooled = try write("size = [400, 300]\n\n[style]\nname = \"tooled\"\n", to: "tooled.liven")
        XCTAssertNil(CastMemberDocument.grounds(in: CastMemberDocument.Setting(scene: tooled)))
    }

    /// Neither the ground nor the form writes a byte of the cast member file.
    func testNeitherSwitchChangesTheCastMemberFile() throws {
        let folder = try folderCastMember()
        let before = try Data(contentsOf: folder)
        for look in [CastMemberDocument.Look(night: true), CastMemberDocument.Look(form: "small"), CastMemberDocument.Look(night: false, form: "mark")] {
            XCTAssertNoThrow(try CastMemberDocument.open(folder, in: CastMemberDocument.Setting(), look: look).get())
        }
        XCTAssertEqual(try Data(contentsOf: folder), before)
    }

    // MARK: Who uses it

    func testTheScenesOfAPropsFolderThatUseItAreCounted() throws {
        try write("size = [100, 100]\n", to: "plain.toml")
        try write("[ground]\ncolor = \"#000000\"\n", to: "look.toml")
        XCTAssertEqual(CastMemberDocument.scenes(using: phone), [chirp])
        XCTAssertEqual(CastMemberDocument.subtitle(for: phone), "Cast Member · placed in 1 movie of its folder")
        try write("size = [600, 900]\nend = 2\n\n[[shape]]\nprop = \"phone\"\nat = [300, 450]\n", to: "second.toml")
        XCTAssertEqual(CastMemberDocument.subtitle(for: phone), "Cast Member · placed in 2 movies of its folder")
        let other = try write(slider, to: "props/slider.toml")
        XCTAssertEqual(CastMemberDocument.subtitle(for: other), "Cast Member · no movie of its folder places it")
    }
}
