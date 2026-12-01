import LivenAppCore
import LivenKit
import XCTest

/// The canvas sizes the app offers, and the text File ▸ New and Format ▸ Canvas Size write.
final class CanvasSizesTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func testEachStandardSizeIsFollowedByItsHalfWidth() {
        XCTAssertEqual(CanvasSizes.all.map(\.label), [
            "4K UHD · 3840 × 2160", "4K UHD, half width · 1920 × 2160",
            "HD · 1920 × 1080", "HD, half width · 960 × 1080",
            "720p · 1280 × 720", "720p, half width · 640 × 720",
            "Vertical 4K · 2160 × 3840", "Vertical 4K, half width · 1080 × 3840",
            "Vertical HD · 1080 × 1920", "Vertical HD, half width · 540 × 1920",
            "Square · 1080 × 1080", "Square, half width · 540 × 1080",
        ])
        // Two halves side by side are the whole, with nothing to trim.
        for pair in stride(from: 0, to: CanvasSizes.all.count, by: 2) {
            let full = CanvasSizes.all[pair], half = CanvasSizes.all[pair + 1]
            XCTAssertEqual(half.width * 2, full.width)
            XCTAssertEqual(half.height, full.height)
        }
        XCTAssertEqual(CanvasSizes.standard.label, "Vertical HD · 1080 × 1920")
    }

    func testASizeIsNamedFromTheTableOrIsCustom() {
        XCTAssertEqual(CanvasSizes.named(width: 960, height: 1080)?.label, "HD, half width · 960 × 1080")
        XCTAssertNil(CanvasSizes.named(width: 1000, height: 1000))
        XCTAssertNil(CanvasSizes.refusal(width: 1000, height: 1000))
        XCTAssertNil(CanvasSizes.refusal(width: 1, height: CanvasSizes.largest))
        XCTAssertEqual(CanvasSizes.refusal(width: 0, height: 100), "The width is a whole number of pixels from 1 to 16384.")
        XCTAssertEqual(CanvasSizes.refusal(width: 100, height: 16385), "The height is a whole number of pixels from 1 to 16384.")
    }

    func testANewSceneIsItsSizeAndRateAndOpensAsItsGround() throws {
        let text = SceneText.new(width: 960, height: 1080)
        XCTAssertEqual(text, "size = [960, 1080]\nfps = 30\n")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-new-\(UUID().uuidString).toml")
        try text.write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        let loaded = try SceneLoad.load(url).get()
        XCTAssertEqual(loaded.drawing.env.width, 960)
        XCTAssertEqual(loaded.drawing.env.height, 1080)
        XCTAssertEqual(loaded.drawing.env.fps, 30)
        XCTAssertEqual(loaded.drawing.frames, 1)
        let image = try loaded.drawing.image(at: 0, panels: [])
        XCTAssertEqual(image.width, 960)
        XCTAssertEqual(image.height, 1080)
    }

    func testNewScenesStartOnVerticalHDAt30InLivenUntilSettingsSaysOtherwise() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "new-scene-\(UUID().uuidString)"))
        let settings = Settings(defaults)
        XCTAssertEqual(settings.newSceneSize, CanvasSizes.standard)
        XCTAssertEqual(settings.newSceneRate, FrameRates.thirty)
        XCTAssertEqual(settings.newSceneStyle, "neomod")
        XCTAssertEqual(SceneText.new(width: 1080, height: 1920, settings: settings), "size = [1080, 1920]\nfps = 30\n\n[style]\nname = \"neomod\"\n")

        // A size and rate chosen are what New starts on and writes; NTSC's rate as its decimal.
        settings.newSceneSize = try XCTUnwrap(CanvasSizes.named(width: 1920, height: 1080))
        settings.newSceneRate = try XCTUnwrap(FrameRates.standard.first { $0.title == "29.97 fps" })
        XCTAssertEqual(Settings(defaults).newSceneSize.label, "HD · 1920 × 1080")
        XCTAssertEqual(SceneText.new(width: 1920, height: 1080, settings: Settings(defaults)), "size = [1920, 1080]\nfps = 29.97\n\n[style]\nname = \"neomod\"\n")
        settings.newSceneRate = try XCTUnwrap(FrameRates.standard.first { $0.title == "24 fps" })
        settings.newSceneStyle = "paper"
        XCTAssertEqual(SceneText.new(width: 960, height: 1080, settings: settings), "size = [960, 1080]\nfps = 24\n\n[style]\nname = \"paper\"\n")
        // A look's name is written as a TOML string, quotes and all.
        XCTAssertEqual(SceneText.new(width: 10, height: 10, style: "a \"b\""), "size = [10, 10]\nfps = 30\n\n[style]\nname = \"a \\\"b\\\"\"\n")
        XCTAssertEqual(try SceneFile(text: SceneText.new(width: 10, height: 10, style: "a \"b\"")).value(at: "style.name") as? String, "a \"b\"")

        // What the defaults hold that is no size of the table or no standard rate reads as the default.
        defaults.set(1000, forKey: "NewSceneWidth")
        defaults.set(17.0, forKey: "NewSceneRate")
        defaults.set("", forKey: "NewSceneStyle")
        XCTAssertEqual(settings.newSceneSize, CanvasSizes.standard)
        XCTAssertEqual(settings.newSceneRate, FrameRates.thirty)
        XCTAssertEqual(settings.newSceneStyle, "neomod")
    }

    func testAStoredLivenOrDefaultReadsAsTheFallback() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "new-scene-\(UUID().uuidString)"))
        defaults.set("liven", forKey: "NewSceneStyle")
        let settings = Settings(defaults)
        XCTAssertEqual(settings.newSceneStyle, "neomod", "New never writes `liven`, the old look, so a stored one reads as the fallback")
        defaults.set("default", forKey: "NewSceneStyle")
        XCTAssertEqual(settings.newSceneStyle, "neomod", "Default was dropped, so a stored `default` reads as the fallback")
        XCTAssertEqual(SceneText.new(width: 100, height: 100, settings: settings), "size = [100, 100]\nfps = 30\n\n[style]\nname = \"neomod\"\n")
    }

    func testCanvasSizeChangesOnlyTheSizeOfAScene() throws {
        let original = try String(contentsOf: package.appendingPathComponent("Examples/chirp.toml"), encoding: .utf8)
        var file = try SceneFile(text: original)
        try SceneText.setSize(&file, width: 960, height: 1080)
        XCTAssertEqual(file.text, original.replacingOccurrences(of: "size = [1920, 1080]\nend = 6.9", with: "size = [960, 1080]\nend = 6.9"))
        XCTAssertNotEqual(file.text, original)

        // The size it already has changes nothing.
        var same = try SceneFile(text: original)
        try SceneText.setSize(&same, width: 1920, height: 1080)
        XCTAssertEqual(same.text, original)
    }

    func testCanvasSizeAddsTheKeyToASceneThatReliedOnTheDefault() throws {
        let original = """
        # a scene at the default size
        end = 2

        [[shape]]
        kind = "rect"
        color = "blue"
        at = [540, 960]
        size = [200, 200]

        """
        var file = try SceneFile(text: original)
        try SceneText.setSize(&file, width: 1920, height: 1080)
        XCTAssertEqual(file.text, original.replacingOccurrences(of: "end = 2\n", with: "end = 2\nsize = [1920, 1080]\n"))

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("liven-size-\(UUID().uuidString).toml")
        try file.text.write(to: url, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: url) }
        let loaded = try SceneLoad.load(url).get()
        XCTAssertEqual(loaded.drawing.env.width, 1920)
        XCTAssertEqual(loaded.drawing.env.height, 1080)
    }
}
