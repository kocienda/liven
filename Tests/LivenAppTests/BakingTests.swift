import XCTest
import LivenKit
@testable import LivenAppCore

/// The app's bake: which bake counts, the bar's words, when a drawing may be shown, which previews bake, and what
/// a scene opened with its bake left for later still has to do.
final class BakingTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-baking-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// Two balls that fall and collide, `end` seconds long, written as `name` in the scratch folder.
    func balls(_ name: String = "balls.liven", end: Double = 3) throws -> URL {
        let text = """
        size = [1000, 1000]
        fps = 30
        end = \(end)

        [physics]
        gravity = [0, 1000]
        walls = true

        [[shape]]
        kind = "disc"
        id = "one"
        color = "red"
        at = [400, 200]
        size = 40
        physics = { from = 0, collide = true }

        [[shape]]
        kind = "disc"
        id = "two"
        color = "blue"
        at = [420, 500]
        size = 40
        physics = { from = 0, mass = 2, collide = true }
        """
        let url = scratch.appendingPathComponent(name)
        try Data(text.utf8).write(to: url)
        return url
    }

    func testAStaleGenerationIsDropped() {
        var baking = Baking()
        let old = baking.start()
        baking.progress(0.5, generation: old)
        XCTAssertEqual(baking.share, 0.5)
        let new = baking.start()
        XCTAssertEqual(baking.share, 0, "a new bake starts from nothing")
        baking.progress(0.9, generation: old)
        XCTAssertEqual(baking.share, 0, "an older bake's progress changes nothing")
        XCTAssertFalse(baking.finished(generation: old), "nor does its end")
        XCTAssertTrue(baking.running)
        XCTAssertFalse(baking.failed("refused", generation: old), "nor its failure")
        XCTAssertNil(baking.failure)
        baking.progress(0.25, generation: new)
        XCTAssertEqual(baking.share, 0.25)
        XCTAssertTrue(baking.finished(generation: new))
        XCTAssertFalse(baking.running)
        XCTAssertNil(baking.text)

        // A cancel makes the bake under way stale too.
        let last = baking.start()
        baking.playWaits = true
        baking.cancel()
        XCTAssertFalse(baking.finished(generation: last))
        XCTAssertFalse(baking.running)
        XCTAssertFalse(baking.playWaits)
    }

    func testTheText() throws {
        var baking = Baking()
        let g = baking.start()
        XCTAssertEqual(baking.text, "Working out the physics… 0%")
        baking.progress(0.42, generation: g)
        XCTAssertEqual(baking.text, "Working out the physics… 42%")
        baking.progress(0.999, generation: g)
        XCTAssertEqual(baking.text, "Working out the physics… 99%", "it never says 100% before it is in")

        // A failure's text is the engine's own.
        let url = scratch.appendingPathComponent("hot.liven")
        try Data("""
        size = [1000, 1000]
        fps = 30
        end = 3

        [[shape]]
        kind = "disc"
        color = "red"
        at = [400, 200]
        size = 40
        physics = { from = 0, state = { heat = 1 }, step = { heat = "= heat / (1 - t)" } }
        """.utf8).write(to: url)
        let loaded = try SceneLoad.open(url, with: OpenOptions(), bake: .later).get()
        var engine = ""
        do { try loaded.drawing.bake(through: nil, progress: nil) } catch { engine = "\(error)" }
        XCTAssertFalse(engine.isEmpty, "the bake fails where the step divides by 0")
        let f = baking.start()
        XCTAssertTrue(baking.failed(engine, generation: f))
        XCTAssertEqual(baking.failure, engine)
        XCTAssertNil(baking.text)
    }

    func testInstallWaitsForTheBake() throws {
        let simulated = try SceneLoad.open(try balls(), with: OpenOptions(), bake: .later).get().drawing
        XCTAssertFalse(Baking.shouldInstall(simulated), "a simulated scene read for later is not shown")
        try simulated.bake(through: nil, progress: nil)
        XCTAssertTrue(Baking.shouldInstall(simulated), "it is once it is baked")

        let plain = scratch.appendingPathComponent("plain.liven")
        try Data("size = [1000, 1000]\nfps = 30\nend = 2\n\n[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nat = [400, 200]\nsize = 40\n".utf8).write(to: plain)
        let unsimulated = try SceneLoad.open(plain, with: OpenOptions(), bake: .later).get().drawing
        XCTAssertTrue(Baking.shouldInstall(unsimulated), "a scene with nothing simulated is shown at once")
    }

    func testPreviewBakesOnlySmallSimulations() throws {
        // Two things for 3 s at 120 steps a second: 722 thing-steps.
        let small = try SceneLoad.open(try balls(), with: OpenOptions(), bake: .later).get().drawing
        XCTAssertLessThanOrEqual(small.bakeSize, Baking.previewLimit)
        XCTAssertTrue(Baking.previewBakes(small))
        // Two things for 1,000 s: 240,002 thing-steps.
        let large = try SceneLoad.open(try balls("long.liven", end: 1000), with: OpenOptions(), bake: .later).get().drawing
        XCTAssertGreaterThan(large.bakeSize, Baking.previewLimit)
        XCTAssertFalse(Baking.previewBakes(large))
    }

    func testOpenLaterLeavesTheBake() throws {
        let url = try balls()
        let later = try SceneLoad.open(url, with: OpenOptions(), bake: .later).get()
        XCTAssertTrue(later.drawing.needsBake)
        let whole = try SceneLoad.open(url, with: OpenOptions()).get()
        XCTAssertFalse(whole.drawing.needsBake)
        // An edited file drawn for later is the same.
        let drawn = try SceneLoad.draw(try XCTUnwrap(later.file), with: OpenOptions(), bake: .later).get()
        XCTAssertTrue(drawn.drawing.needsBake)
    }
}
