import LivenAppCore
import LivenKit
import XCTest

/// Which files a scene is watched by, what a reload does to the playhead, and a watch that sees a file changed in
/// place and replaced whole.
final class WatchingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-watch-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func testChirpIsWatchedByItsSceneAndItsCastMember() throws {
        let scene = package.appendingPathComponent("Examples/chirp.toml")
        let drawing = try SceneLoad.load(scene).get().drawing
        let watched = Reload.watched(scene: scene, sources: drawing.sources).map(\.standardizedFileURL.path)
        XCTAssertEqual(watched, [scene, package.appendingPathComponent("Examples/props/phone.toml")].map(\.standardizedFileURL.path))
    }

    func testAStyleFileIsWatchedToo() throws {
        let styles = scratch.appendingPathComponent("styles")
        try FileManager.default.createDirectory(at: styles, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Tests/LivenKitTests/Fixtures/vids/style-paper.toml"), to: styles.appendingPathComponent("paper.toml"))
        let scene = scratch.appendingPathComponent("s.toml")
        try Data("size = [100, 100]\nend = 1\n[style]\nname = \"paper\"\n[[shape]]\nkind = \"rect\"\nat = [50, 50]\nsize = [10, 10]\n".utf8).write(to: scene)
        let drawing = try SceneLoad.load(scene, styles: styles).get().drawing
        XCTAssertEqual(drawing.sources.map(\.lastPathComponent), ["s.toml", "paper.toml"])
    }

    func testASceneThatNeverOpenedIsWatchedByItself() {
        let scene = scratch.appendingPathComponent("broken.toml")
        XCTAssertEqual(Reload.watched(scene: scene, sources: nil), [scene])
    }

    func testAReloadKeepsThePlayheadsTimeAndWhetherItWasPlaying() {
        let old = Timeline(fps: 30, frames: 208)
        XCTAssertTrue(Reload.playhead(frame: 90, playing: true, from: old, to: old) == (90, true))
        XCTAssertTrue(Reload.playhead(frame: 90, playing: false, from: old, to: Timeline(fps: 30, frames: 300)) == (90, false))
        // A shorter scene: the time past its end goes to its end.
        XCTAssertTrue(Reload.playhead(frame: 200, playing: true, from: old, to: Timeline(fps: 30, frames: 120)) == (119, true))
        // A new rate: the time is kept, not the frame number.
        XCTAssertTrue(Reload.playhead(frame: 90, playing: false, from: old, to: Timeline(fps: 60, frames: 416)) == (180, false))
    }

    func testAReloadScrollsTheScriptOnlyWhereThePlayheadMoved() {
        let old = Timeline(fps: 30, frames: 208)
        func reveals(_ frame: Int, to new: Timeline) -> Bool {
            let f = Reload.playhead(frame: frame, playing: false, from: old, to: new).frame
            return Reload.revealsScript(from: old.time(of: frame), to: new.time(of: f), fps: new.fps)
        }
        // A save of an edit keeps the playhead's time: the Script stays where it was scrolled.
        XCTAssertFalse(reveals(90, to: old))
        XCTAssertFalse(reveals(90, to: Timeline(fps: 30, frames: 300)))
        // A new rate keeps the time too.
        XCTAssertFalse(reveals(90, to: Timeline(fps: 60, frames: 416)))
        XCTAssertFalse(reveals(91, to: Timeline(fps: 24, frames: 166)))
        // A movie cut short puts the playhead at its new end, which is a move.
        XCTAssertTrue(reveals(200, to: Timeline(fps: 30, frames: 120)))
        // Nothing was shown before: the first drawing shows its place.
        XCTAssertTrue(Reload.revealsScript(from: nil, to: 3, fps: 30))
    }

    func testAChangeIsReportedOnceItHasHeldForTwoReadings() {
        let a = scratch.appendingPathComponent("a")
        var d = ChangeDetector([a: nil])
        XCTAssertFalse(d.observe([a: nil]))
        let one = FileSignature(inode: 1, size: 10, modified: timespec(tv_sec: 1, tv_nsec: 0))
        let two = FileSignature(inode: 2, size: 10, modified: timespec(tv_sec: 1, tv_nsec: 0))
        XCTAssertFalse(d.observe([a: one]))
        XCTAssertTrue(d.observe([a: one]))
        XCTAssertFalse(d.observe([a: one]))
        // Caught mid-replace, gone for one reading and back new: one change, when it settles.
        XCTAssertFalse(d.observe([a: nil]))
        XCTAssertFalse(d.observe([a: two]))
        XCTAssertTrue(d.observe([a: two]))
    }

    func testTheWatchSeesAFileWrittenInPlaceAndOneReplacedWhole() throws {
        let file = scratch.appendingPathComponent("scene.toml")
        try Data("end = 1\n".utf8).write(to: file)
        var changes = 0
        let watcher = PathWatcher([file], interval: 0.05) { changes += 1 }
        defer { watcher.stop() }

        // In place: the same file, opened and written over.
        let handle = try FileHandle(forWritingTo: file)
        try handle.write(contentsOf: Data("end = 2\n".utf8))
        try handle.close()
        let inPlace = expectation(for: NSPredicate { _, _ in changes == 1 }, evaluatedWith: nil)
        wait(for: [inPlace], timeout: 5)

        // Replaced: a new file renamed over the path, as an editor's atomic save does.
        try Data("end = 3\n".utf8).write(to: file, options: .atomic)
        let replaced = expectation(for: NSPredicate { _, _ in changes == 2 }, evaluatedWith: nil)
        wait(for: [replaced], timeout: 5)
    }
}
