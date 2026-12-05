import LivenAppCore
import LivenKit
import XCTest

/// How the app opens a scene: what it holds for one that reads, and the engine's words for one that does not.
final class SceneLoadTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func testAScenesOpensWithItsFileBesideItsDrawing() throws {
        let url = package.appendingPathComponent("Examples/chirp.toml")
        let loaded = try SceneLoad.load(url).get()
        XCTAssertEqual(loaded.file?.url, url)
        // The file is held in today's names; where the upgrade step renamed anything, its text as read is kept.
        XCTAssertEqual(loaded.asRead ?? loaded.file?.text, try String(contentsOf: url, encoding: .utf8))
        XCTAssertEqual(loaded.file?.text, try SceneFile.upgraded(contentsOf: url).file.text)
        XCTAssertEqual(loaded.drawing.frames, 208)
        XCTAssertEqual(loaded.drawing.env.width, 1920)
        XCTAssertEqual(loaded.drawing.env.height, 1080)
    }

    /// A movie with shots whose cut is broken from outside opens and draws, its broken shot holding no time, and every export
    /// refuses it with that shot's reason; the example as written is not refused.
    func testAnExportRefusesABrokenCutTheStageDraws() throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-broken-cut-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        for name in ["shots.liven", "shots.txt", "shots.words.json"] {
            try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/\(name)"), to: scratch.appendingPathComponent(name))
        }
        let url = scratch.appendingPathComponent("shots.liven")
        let options = OpenOptions()
        // As written, the drawing an export writes is the drawing.
        let whole = try SceneLoad.draw(try SceneFile(contentsOf: url), with: options).get().drawing
        XCTAssertNil(whole.shots?.shots.first { $0.broken != nil })
        XCTAssertNoThrow(try SceneLoad.exportable(whole))
        // The quiet shot's cue edited to words the narration never says.
        let text = try String(contentsOf: url, encoding: .utf8)
        XCTAssertTrue(text.contains("cue = \"a thought worth stopping\""))
        try text.replacingOccurrences(of: "cue = \"a thought worth stopping\"", with: "cue = \"a thought nobody says\"").write(to: url, atomically: true, encoding: .utf8)
        let drawing = try SceneLoad.draw(try SceneFile(contentsOf: url), with: options).get().drawing
        let quiet = try XCTUnwrap(drawing.shots?.shots.first { $0.name == "quiet" })
        let reason = try XCTUnwrap(quiet.broken)
        XCTAssertEqual(quiet.start, quiet.end)
        XCTAssertGreaterThan(drawing.frames, 0)
        XCTAssertThrowsError(try SceneLoad.exportable(drawing)) { XCTAssertEqual("\($0)", reason) }
        XCTAssertTrue(reason.contains("shot.quiet"), reason)
        XCTAssertTrue(reason.contains("a thought nobody says"), reason)
    }

    func testCardsDrawTheCamerasShotsAndLeaveTheOthersAsTheyAre() throws {
        let url = package.appendingPathComponent("Examples/shots.liven")
        let options = OpenOptions()
        let plain = try SceneLoad.open(url, with: options).get().drawing
        let carded = try SceneLoad.open(url, with: options, cards: true).get().drawing
        let shots = try XCTUnwrap(plain.shots)
        func pixels(_ drawing: Drawing, _ t: Double) throws -> Data {
            try XCTUnwrap(try drawing.image(at: t, scale: 0.25, ground: true).dataProvider?.data as Data?)
        }
        // A second into `hello`, a camera shot: the card is drawn only where it is asked for.
        let hello = shots.shots[1]
        XCTAssertEqual(hello.kind, .camera)
        XCTAssertNotEqual(try pixels(plain, hello.start + 1), try pixels(carded, hello.start + 1))
        // A second into `open`, a scene shot, which has no camera to stand in for.
        XCTAssertEqual(shots.shots[0].kind, .graphic)
        XCTAssertEqual(try pixels(plain, 1), try pixels(carded, 1))
        // The file in hand drawn again answers the same way, and without the word it draws none.
        let file = try SceneFile(contentsOf: url)
        XCTAssertEqual(try pixels(try SceneLoad.draw(file, with: options, cards: true).get().drawing, hello.start + 1), try pixels(carded, hello.start + 1))
        XCTAssertEqual(try pixels(try SceneLoad.draw(file, with: options).get().drawing, hello.start + 1), try pixels(plain, hello.start + 1))
        XCTAssertEqual(try pixels(try SceneLoad.load(url).get().drawing, hello.start + 1), try pixels(plain, hello.start + 1))
    }

    func testAJSONSceneOpensWithNoSceneFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-app-\(UUID().uuidString).json")
        try Data(#"{"size": [200, 100], "end": 1, "shape": [{"kind": "rect", "color": "blue", "at": [100, 50], "size": [40, 40]}]}"#.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let loaded = try SceneLoad.load(url).get()
        XCTAssertNil(loaded.file)
        XCTAssertEqual(loaded.drawing.env.width, 200)
    }

    func testACastMemberOrStyleOpenedAsASceneIsRefusedInTheEnginesWords() {
        for (path, key) in [("Examples/props/phone.toml", "params"), ("Tests/LivenKitTests/Fixtures/vids/style-tug.toml", "ground")] {
            switch SceneLoad.load(package.appendingPathComponent(path)) {
            case .success: XCTFail("\(path) opened as a scene")
            case .failure(let failure): XCTAssertTrue(failure.description.hasPrefix("`\(key)` is not a key here"), failure.description)
            }
        }
    }

    func testDrawingACastMemberFile() throws {
        let phone = package.appendingPathComponent("Examples/props/phone.toml")
        let drawn = try SceneLoad.draw(try SceneFile(contentsOf: phone), with: OpenOptions()).get()
        XCTAssertEqual(drawn.drawing.env.width, 476)
        XCTAssertEqual(drawn.drawing.env.height, 816)
        // A cast member has no states to draw a picture of.
        guard case .failure(let stateless) = SceneLoad.draw(try SceneFile(contentsOf: phone), with: OpenOptions(), picture: "rest") else { return XCTFail("a cast member drew a state") }
        XCTAssertEqual(stateless.description, "a cast member has no states")
        // A cast member with a key it does not hold fails in the engine's words.
        var broken = try SceneFile(contentsOf: phone)
        try broken.set(3, at: "wobble")
        guard case .failure(let refused) = SceneLoad.draw(broken, with: OpenOptions()) else { return XCTFail("a broken cast member drew") }
        XCTAssertTrue(refused.description.contains("`wobble` is not a key here"), refused.description)
    }

    func testAFileThatDoesNotParseSaysItsLine() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-app-\(UUID().uuidString).toml")
        try Data("size = [200, 100]\nend = \n".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        guard case .failure(let failure) = SceneLoad.load(url) else { return XCTFail("a broken file opened") }
        XCTAssertTrue(failure.description.hasPrefix("TOML, line 2:"), failure.description)
    }

    func testPainterSetting() throws {
        let name = "liven-painter-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = Settings(defaults)
        XCTAssertEqual(settings.painter, .coreGraphics, "a missing key")
        defaults.set("gpu", forKey: "Painter")
        XCTAssertEqual(settings.painter, .gpu)
        defaults.set("cg", forKey: "Painter")
        XCTAssertEqual(settings.painter, .coreGraphics)
        defaults.set("metal", forKey: "Painter")
        XCTAssertEqual(settings.painter, .coreGraphics, "a word that names no painter")
        settings.painter = .gpu
        XCTAssertEqual(defaults.string(forKey: "Painter"), "gpu")
    }
}
