import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import LivenAppCore
import LivenKit
import XCTest

/// Save Selection as Cast Member: the cast member's text, the one edit beside it, and the frames before and after.
final class CastMemberSavingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!
    var scene: URL { scratch.appendingPathComponent("scene.toml") }
    var props: URL { scratch.appendingPathComponent("props", isDirectory: true) }

    let cards = """
    size = [400, 300]
    end = 3

    [beats]
    go = 1

    [template.card]
    kind = "rect"
    color = "blue"
    size = [100, 60]

    # the first card
    [[shape]]
    like = "card"
    id = "a"
    at = [100, 100]
    fly = { land = "go", from_at = [-100, 100] }

    [[shape]]                  # the second
    like = "card"
    corner = [200, 170]
    move = { at = "go+0.5", to = [300, 100] }

    """

    /// Three loose shapes written after `chirp`'s own: one that flies from a place and moves to another, one
    /// placed on the MacBook's screen, and one tilted, with a shape that is not saved after them.
    let loose = """

    [[shape]]                  # a card that flies in and then moves
    kind = "rect"
    color = "amber"
    corner = [200, 760]
    size = [240, 150]
    fly = { land = "plug", from_at = [-300, 900], flight = 0.6 }
    move = [{ at = "chirp+0.4", to = [420, 900] }, { at = "telnet+2", to = [300, 820], tilt = 8 }]

    [[shape]]                  # a dot on the MacBook's screen
    kind = "disc"
    color = "red"
    on = "mac.screen"
    at = [150, -90]
    size = 44
    appear = { at = "chirp" }

    [[shape]]
    kind = "pill"
    color = "green"
    word = "Hi"
    at = [900, 950]
    size = [260, 90]
    tilt = -6

    [[shape]]
    kind = "disc"
    color = "white"
    at = [1000, 960]
    size = 60

    """

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-propsaving-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    func write(_ text: String) throws { try Data(text.utf8).write(to: scene) }

    /// `Examples/chirp.toml` with its cast member beside it, and `more` written after it.
    func makeChirp(_ more: String = "") throws {
        try write(try SceneFile.upgraded(contentsOf: package.appendingPathComponent("Examples/chirp.toml")).file.text + more)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/props/phone.toml"), to: props.appendingPathComponent("phone.toml"))
    }

    func address(_ text: String) -> SceneFile.Address { SceneFile.Address(stringLiteral: text) }

    func saving(_ name: String, _ selection: [String]) throws -> CastMemberSaving {
        try CastMemberSaving(named: name, of: selection.map(address), in: try SceneFile(contentsOf: scene), drawn: try XCTUnwrap(try loadDrawing(scene: scene, lenient: false) as? Scene))
    }

    func refusal(_ name: String, _ selection: [String]) -> String {
        do {
            _ = try saving(name, selection)
            return "saved"
        } catch {
            return "\(error)"
        }
    }

    func pixels(_ drawing: Drawing, at t: Double) throws -> Data {
        try XCTUnwrap(try drawing.image(at: t, panels: []).dataProvider?.data) as Data
    }

    /// The selection saved as a cast member and the edit made, holding the frames before to the frames after.
    @discardableResult
    func saveHoldingFrames(_ name: String, _ selection: [String], file: StaticString = #filePath, line: UInt = #line) throws -> (saving: CastMemberSaving, file: SceneFile, step: UndoStep) {
        let before = try loadDrawing(scene: scene, lenient: false)
        let saving = try saving(name, selection)
        XCTAssertFalse(FileManager.default.fileExists(atPath: saving.file.path), "making it wrote the cast member", file: file, line: line)
        try saving.write()
        guard case .saved(let saved, let step) = Editing.perform(saving.edit, on: try SceneFile(contentsOf: scene)) else {
            throw LivenError("the edit was not saved")
        }
        let after = try loadDrawing(scene: scene, lenient: false)
        XCTAssertEqual(before.frames, after.frames, file: file, line: line)
        for k in 0...14 {
            let t = before.until * Double(k) / 14
            XCTAssertEqual(try pixels(before, at: t), try pixels(after, at: t), "the frames differ at \(t)", file: file, line: line)
        }
        XCTAssertEqual(saved.value(at: SceneFile.Address(saving.use.steps + [.key("cast-member")])) as? String, name, file: file, line: line)
        return (saving, saved, step)
    }

    // MARK: The text

    func testLooseShapesAreWrittenAboutTheCenterOfTheirBoxWithBeatsAsParams() throws {
        try write(cards)
        let done = try saveHoldingFrames("cards", ["shape[0]", "shape[1]"])
        XCTAssertEqual(done.saving.text, """
        # cards — saved in Liven from scene.toml.

        [params]
        go = 1

        [template.card]
        kind = "rect"
        color = "blue"
        size = [100, 60]

        # the first card
        [[shape]]
        like = "card"
        at = [-75, -50]
        fly = { land = "$go", from_at = [-275, -50] }

        [[shape]]                  # the second
        like = "card"
        corner = [25, 20]
        move = { at = "$go+0.5", to = [125, -50] }

        """)
        XCTAssertEqual(done.saving.file, props.appendingPathComponent("cards.toml"))
        XCTAssertNil(done.saving.notice)
        XCTAssertEqual(done.saving.use, "shape[0]")
        XCTAssertEqual(done.file.text, """
        size = [400, 300]
        end = 3

        [beats]
        go = 1

        [template.card]
        kind = "rect"
        color = "blue"
        size = [100, 60]

        [[shape]]
        cast-member = "cards"
        at = [175, 150]
        with = { go = "go" }

        """)
        // One edit: undo puts the scene back, and the cast member file stays.
        XCTAssertEqual(done.step.before, cards)
        XCTAssertEqual(done.step.name, "Save Selection as Cast Member")
        XCTAssertFalse(done.saving.replaces)
        try Data("other".utf8).write(to: done.saving.file)
        XCTAssertTrue(done.saving.replaces)
    }

    // MARK: Equal frames on chirp

    func testAGroupOfAdjacentEntriesSavedAsACastMemberDrawsTheSameFrames() throws {
        try makeChirp()
        let done = try saveHoldingFrames("cable", ["group.cable"])
        let castMember = try SceneFile(contentsOf: done.saving.file)
        XCTAssertEqual((castMember.value(at: "shape") as? [Any])?.count, 6)
        XCTAssertNil(castMember.value(at: "template.cable.in"))
        XCTAssertNil(castMember.value(at: "params"))
        XCTAssertEqual(castMember.note(at: "shape[0]"), "the USB plug in the MacBook's right side (its inner end is behind the deck)")
        // The group's keys are the use's, under the group's name, where the last of its shapes stood.
        XCTAssertNil(done.file.value(at: "group.cable"))
        XCTAssertEqual(done.saving.use, "shape[0]")
        XCTAssertEqual(done.file.value(at: "shape[0].id") as? String, "cable")
        XCTAssertEqual(done.file.value(at: "shape[0].at") as? [Int], [1400, 862])
        XCTAssertEqual(done.file.value(at: "shape[0].fly.land") as? String, "plug")
        XCTAssertNil(done.saving.notice)
    }

    func testAGroupPlacedOnAPartKeepsItsPlaceAndHandsItsBeatsIn() throws {
        try makeChirp()
        let done = try saveHoldingFrames("terminal", ["group.terminal"])
        let castMember = try SceneFile(contentsOf: done.saving.file)
        XCTAssertEqual(castMember.value(at: "params.telnet") as? Double, 2.1)
        XCTAssertEqual(castMember.value(at: "shape[0].appear.at") as? String, "$telnet")
        XCTAssertEqual(castMember.value(at: "shape[2].type.at") as? String, "$telnet+0.5")
        // A `$` before a space is a `$`, in a cast member as in a scene.
        XCTAssertEqual(castMember.value(at: "shape[2].text") as? String, "$ telnet iphone")
        XCTAssertNil(castMember.value(at: "template.line.in"))
        XCTAssertNil(castMember.value(at: "shape[0].in"))
        let use = done.saving.use
        XCTAssertEqual(done.file.value(at: SceneFile.Address(use.steps + [.key("on")])) as? String, "mac.screen")
        XCTAssertEqual(done.file.value(at: SceneFile.Address(use.steps + [.key("with"), .key("telnet")])) as? String, "telnet")
        XCTAssertEqual(done.file.value(at: SceneFile.Address(use.steps + [.key("id")])) as? String, "terminal")
        // The phone's use, written after it, is still the last entry.
        XCTAssertEqual(done.file.value(at: "shape[8].cast-member") as? String, "phone")
    }

    func testLooseShapesSavedAsACastMemberDrawTheSameFrames() throws {
        try makeChirp(loose)
        let count = try XCTUnwrap(try SceneFile(contentsOf: scene).value(at: "shape") as? [Any]).count
        let picked = ["shape[\(count - 4)]", "shape[\(count - 3)]", "shape[\(count - 2)]"]
        let done = try saveHoldingFrames("extras", picked)
        let castMember = try SceneFile(contentsOf: done.saving.file)
        XCTAssertEqual(Set((castMember.value(at: "params") as? [String: Any] ?? [:]).keys), ["chirp", "plug", "telnet"])
        // The one placed on the screen is written where it rests, with no `on`.
        XCTAssertNil(castMember.value(at: "shape[1].on"))
        XCTAssertNotNil(castMember.value(at: "shape[1].at"))
        XCTAssertEqual(castMember.value(at: "shape[0].move[1].at") as? String, "$telnet+2")
        XCTAssertNil(done.saving.notice)
        XCTAssertEqual(done.saving.use, address("shape[\(count - 4)]"))
        XCTAssertEqual((done.file.value(at: "shape") as? [Any])?.count, count - 2)
    }

    func testShapesWithOthersBetweenThemAreSavedWithANoticeOfTheDrawOrder() throws {
        try makeChirp(loose)
        let count = try XCTUnwrap(try SceneFile(contentsOf: scene).value(at: "shape") as? [Any]).count
        let saving = try saving("pair", ["shape[\(count - 2)]", "shape[\(count - 4)]"])
        XCTAssertEqual(saving.notice, "Shapes that are not in the cast member stood between its shapes, so the draw order changed: its sprite draws where its last shape did.")
        XCTAssertEqual(saving.use, address("shape[\(count - 3)]"))
        try saving.write()
        guard case .saved(let saved, _) = Editing.perform(saving.edit, on: try SceneFile(contentsOf: scene)) else { return XCTFail("not saved") }
        XCTAssertNoThrow(try loadDrawing(scene: scene, lenient: false))
        XCTAssertEqual(saved.value(at: address("shape[\(count - 3)].cast-member")) as? String, "pair")
        XCTAssertEqual(saved.value(at: address("shape[\(count - 4)].kind")) as? String, "disc")
    }

    // MARK: Refusals

    func testWhatACastMemberFileCannotHoldIsRefusedWithItsReason() throws {
        try makeChirp(loose + "\n[group.inner]\nin = \"terminal\"\nat = [0, 0]\n\n[[shape]]\nkind = \"text\"\ntext = \"costs $price\"\ncolor = \"white\"\nat = [100, 100]\nsize = [200, 40]\n")
        let count = try XCTUnwrap(try SceneFile(contentsOf: scene).value(at: "shape") as? [Any]).count
        XCTAssertEqual(refusal("a.b", ["shape[6]"]), "A cast member's name is its file's name without `.toml`: some letters, with no dot and no slash.")
        XCTAssertEqual(refusal("x", []), "Nothing is selected to save as a cast member.")
        // The MacBook is what the dot and the terminal are placed on.
        XCTAssertEqual(refusal("x", ["shape[6]"]), "`shape[15]` is placed on `mac`, which is not selected with it, and a cast member's shape has no `id` to be placed on.")
        XCTAssertEqual(refusal("x", ["shape[13]"]), "`shape[13]` is a sprite of a cast member, and a cast member's file holds no other.")
        XCTAssertEqual(refusal("x", ["shape[0]"]), "`shape[0]` is in the group `cable`. Select the group to save it whole.")
        XCTAssertEqual(refusal("x", ["group.cable", "shape[\(count - 2)]"]), "A cast member is saved from shapes that are in no group, or from one group by itself.")
        XCTAssertEqual(refusal("x", ["group.cable", "group.terminal"]), "A cast member is saved from shapes that are in no group, or from one group by itself.")
        XCTAssertEqual(refusal("x", ["group.terminal"]), "The group `terminal` has a group inside it, and a cast member's file holds no group.")
        XCTAssertEqual(refusal("x", ["shape[\(count - 1)]"]), "`shape[\(count - 1)]` says \"costs $price\", and in a cast member a `$` before a letter names a param.")
        // The MacBook saved with the dot placed on it still leaves the terminal outside.
        XCTAssertEqual(refusal("x", ["shape[6]", "shape[15]"]), "The group `terminal` is placed on `mac`, and a cast member's shape has no `id` to be placed on.")
    }

    func testAShapeWithATuckIsRefused() throws {
        try write("size = [400, 300]\n\n[cells]\na = [10, 10, 50, 50]\n\n[beats]\nsnap = 1\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [100, 100]\nsize = [80, 80]\ntuck = { cell = \"a\" }\n")
        let file = try SceneFile(contentsOf: scene)
        let drawn = try XCTUnwrap(try loadDrawing(text: file.text, at: scene, lenient: true) as? Scene)
        XCTAssertThrowsError(try CastMemberSaving(named: "x", of: ["shape[0]"], in: file, drawn: drawn)) {
            XCTAssertEqual("\($0)", "`shape[0]` has a `tuck`, which goes to a cell of the movie's picture and cannot be in a cast member.")
        }
    }

    func testAPictureASavedShapeNamesGoesBesideTheCastMember() throws {
        // A picture 60 pixels wide beside the scene.
        let art = scratch.appendingPathComponent("art/logo.png")
        try FileManager.default.createDirectory(at: art.deletingLastPathComponent(), withIntermediateDirectories: true)
        let context = try XCTUnwrap(CGContext(data: nil, width: 60, height: 40, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 60, height: 40))
        let out = try XCTUnwrap(CGImageDestinationCreateWithURL(art as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(out, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(out))

        try write("size = [400, 300]\n\n[[shape]]\nkind = \"picture\"\npath = \"art/logo.png\"\nat = [100, 100]\nsize = 120\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [250, 180]\nsize = [80, 80]\n")
        let done = try saveHoldingFrames("my-badge", ["shape[0]", "shape[1]"])
        XCTAssertEqual(done.saving.pictures.map(\.to), [props.appendingPathComponent("art/logo.png")])
        XCTAssertEqual(done.saving.left, [])
        XCTAssertTrue(FileManager.default.contentsEqual(atPath: art.path, andPath: props.appendingPathComponent("art/logo.png").path))
    }
}
