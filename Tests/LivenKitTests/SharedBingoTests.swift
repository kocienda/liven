import XCTest
@testable import LivenKit

/// The `let` and `fn` lines of `bingo/` folders, beside a scene and in a library, which every scene, cast member and file
/// under them may call below its own names.
final class SharedBingoTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-shared-bingo-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, _ path: String) throws {
        let url = scratch.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    let geometry = "# shared geometry\nfn ring(k) = [100 * k, 50]\nfn bad(k) = nope(k)\n"

    func scene(_ body: String, bingo: URL? = nil) throws -> Scene {
        let text = "size = [1000, 1000]\nfps = 30\n" + body
        try write(text, "scene.liven")
        guard let s = try loadDrawing(scene: scratch.appendingPathComponent("scene.liven"), bingo: bingo) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func disc(at: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 40\nat = \(at)\n"
    }

    func x(_ s: Scene, _ n: Int = 0) -> Double { s.restFrame(s.actors[n]).x }
    func y(_ s: Scene, _ n: Int = 0) -> Double { s.restFrame(s.actors[n]).y }

    func testASceneCallsAFunctionBesideIt() throws {
        try write(geometry, "bingo/geometry.bingo")
        let s = try scene(disc(at: "\"= [200, 200] + ring(1)\""))
        XCTAssertEqual(x(s), 300, accuracy: 1e-9)
        XCTAssertEqual(y(s), 250, accuracy: 1e-9)
        XCTAssertTrue(s.env.sources.contains { $0.lastPathComponent == "geometry.bingo" }, "a shared file is one the drawing is made from")
    }

    func testTheScenesOwnFunctionWins() throws {
        try write(geometry, "bingo/geometry.bingo")
        let s = try scene("bingo = \"fn ring(k) = [7, 7]\"\n" + disc(at: "\"= ring(1)\""))
        XCTAssertEqual(x(s), 7, accuracy: 1e-9)
    }

    func testALibraryFolderIsReadAfterTheOneBeside() throws {
        try write("fn ring(k) = [300, 0]\nlet far = 900\n", "library/bingo/library.bingo")
        let library = scratch.appendingPathComponent("library/bingo")
        let alone = try scene(disc(at: "\"= ring(1)\""), bingo: library)
        XCTAssertEqual(x(alone), 300, accuracy: 1e-9, "the library's where nothing beside has the name")

        try write(geometry, "bingo/geometry.bingo")
        let both = try scene(disc(at: "\"= ring(1) + [0, far]\""), bingo: library)
        XCTAssertEqual(x(both), 100, accuracy: 1e-9, "beside wins over the library")
        XCTAssertEqual(y(both), 950, accuracy: 1e-9, "a name only the library has is still there")
    }

    func testTwoFilesOfOneFolderDefiningANameAreRefused() throws {
        try write("fn ring(k) = [1, 1]\n", "bingo/a.bingo")
        try write("let ring = 2\n", "bingo/b.bingo")
        XCTAssertThrowsError(try scene(disc(at: "\"= ring(1)\""))) { error in
            XCTAssertTrue("\(error)".contains("`ring` is defined in both bingo/a.bingo and bingo/b.bingo"), "\(error)")
        }
    }

    func testABeatKeepsItsMeaning() throws {
        try write("let start = 5\n", "bingo/times.bingo")
        let s = try scene("[beats]\nstart = 1\n" + disc(at: "\"= [start * 100, 0]\""))
        XCTAssertEqual(x(s), 100, accuracy: 1e-9)
    }

    func testAFailureInsideASharedFunctionNamesItsFileAndLine() throws {
        try write(geometry, "bingo/geometry.bingo")
        XCTAssertThrowsError(try scene(disc(at: "\"= [bad(1), 0]\""))) { error in
            XCTAssertTrue("\(error)".contains("in `fn bad(k)` (bingo/geometry.bingo, line 3)"), "\(error)")
        }
    }

    func testAFileThatDoesNotReadNamesItself() throws {
        try write("ring = 3\n", "bingo/broken.bingo")
        XCTAssertThrowsError(try scene(disc(at: "\"= ring(1)\""))) { error in
            XCTAssertTrue("\(error)".contains("`bingo/broken.bingo`, line 1"), "\(error)")
        }
    }

    func testASceneWithNoBingoStillHasTheSharedNamesToEvaluate() throws {
        try write(geometry, "bingo/geometry.bingo")
        let s = try scene(disc(at: "[10, 10]"))
        XCTAssertEqual(try Bingo.evaluate("= ring(2)", in: s.scope).description, Bingo.Value.point(200, 50).description)
    }

    func testACastMemberCallsASharedFunctionInASceneAndAlone() throws {
        try write(geometry, "bingo/geometry.bingo")
        try write("[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = 20\nat = \"= ring(1)\"\n", "props/spot.toml")
        try write("[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = 20\nat = [100, 50]\n", "props/plain.toml")
        let used = try scene("\n[[shape]]\ncast-member = \"spot\"\nat = [400, 400]\n\n[[shape]]\ncast-member = \"plain\"\nat = [400, 400]\n")
        XCTAssertEqual(x(used, 0), x(used, 1), accuracy: 1e-9)
        XCTAssertEqual(y(used, 0), y(used, 1), accuracy: 1e-9)

        let host = scratch.appendingPathComponent("scene.liven")
        let spot = try loadDrawing(castMember: scratch.appendingPathComponent("props/spot.toml"), scene: host)
        let plain = try loadDrawing(castMember: scratch.appendingPathComponent("props/plain.toml"), scene: host)
        XCTAssertEqual(x(spot), x(plain), accuracy: 1e-9, "drawn alone in its scene, beside the scene's bingo/")

        // Drawn alone with no scene, the library's folder is the one it has.
        let library = scratch.appendingPathComponent("bingo")
        let lone = try loadDrawing(castMember: scratch.appendingPathComponent("props/spot.toml"), bingo: library)
        let lonePlain = try loadDrawing(castMember: scratch.appendingPathComponent("props/plain.toml"), bingo: library)
        XCTAssertEqual(x(lone), x(lonePlain), accuracy: 1e-9)
    }
}
