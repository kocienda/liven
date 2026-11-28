import LivenAppCore
import LivenKit
import XCTest

/// A scene whose style is found nowhere opens in the app in the fallback look, and its file keeps the name it wrote:
/// neither the open nor an edit elsewhere in it rewrites `style.name`, so the style comes back when it can be found.
final class MissingStyleSceneTests: XCTestCase {
    var folder: URL!
    var url: URL!
    let text = """
    size = [200, 200]
    fps = 30
    end = 1

    [style]
    name = "gone-style"

    [[shape]]
    kind = "rect"
    id = "marker-block"
    color = "blue"
    at = [100, 100]
    size = [120, 80]

    """

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-missing-scene-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appendingPathComponent("scene.liven")
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    var disk: String { (try? String(contentsOf: url, encoding: .utf8)) ?? "" }

    func testTheSceneOpensAndItsFileKeepsTheStyleItNames() throws {
        let loaded = try SceneLoad.open(url, with: OpenOptions()).get()
        XCTAssertEqual(loaded.drawing.env.style.name, Style.fallbackLook)
        XCTAssertEqual(loaded.drawing.env.style.missing, "gone-style")
        XCTAssertTrue(loaded.drawing.summary.contains { $0.contains("no style `gone-style`") })
        XCTAssertEqual(disk, text, "opening the scene writes nothing")

        let held = try XCTUnwrap(loaded.file)
        let move = Edit("Move", needs: ["shape[0]"]) { try $0.set([110, 90], at: "shape[0].at") }
        let check: (SceneFile) throws -> Void = { _ = try SceneLoad.draw($0, with: OpenOptions()).get() }
        guard case .saved = Editing.perform(move, on: held, check: check) else { return XCTFail("the edit was not saved") }
        XCTAssertEqual(disk, text.replacingOccurrences(of: "at = [100, 100]", with: "at = [110, 90]"), "only the edited value moved")
        XCTAssertTrue(disk.contains("name = \"gone-style\""))
        let again = try SceneLoad.open(url, with: OpenOptions()).get()
        XCTAssertEqual(again.drawing.env.style.missing, "gone-style")
    }
}
