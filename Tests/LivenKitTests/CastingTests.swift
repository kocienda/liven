import XCTest
@testable import LivenKit

/// A template that carries a cast use: `[template.<name>] cast-member = …`, put on the Stage with `like`, so a person is
/// cast once and placed in each scene.
final class CastingTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-casting-\(UUID().uuidString)").standardizedFileURL
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        // Two discs whose sizes are the params, so what the use was given can be read off the actors.
        try write("[params]\na = 10\nb = 10\n\n[[shape]]\nid = \"one\"\nkind = \"disc\"\ncolor = \"red\"\nsize = \"$a\"\nat = [0, 0]\n\n[[shape]]\nid = \"two\"\nkind = \"disc\"\ncolor = \"blue\"\nsize = \"$b\"\nat = [0, 0]\n", "props/pair.toml")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    @discardableResult
    func write(_ text: String, _ path: String) throws -> URL {
        let url = scratch.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func load(_ path: String) throws -> Scene {
        guard let s = try loadDrawing(scene: scratch.appendingPathComponent(path)) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    let casting = "[template.duo]\ncast-member = \"pair\"\nwith = { a = 20, b = 30 }\n"

    /// The sizes the pair's two discs were drawn at.
    func sizes(_ s: Scene) -> [Double] { s.actors.filter { $0.castMember == nil && $0.kind == "disc" }.map(\.w) }

    func testACastingDrawsTheMemberWithItsParams() throws {
        try write("size = [1080, 1920]\n[template.maya]\ncast-member = \"neighbor-woman\"\nsize = 480\nwith = { skin = \"skin-gray\" }\n\n[[shape]]\nlike = \"maya\"\nat = [540, 960]\n", "a.liven")
        let s = try load("a.liven")
        let group = try XCTUnwrap(s.groups.first { $0.castMember == "neighbor-woman" })
        XCTAssertEqual(abs(group.w), 480.0 / 240.0, accuracy: 1e-9)
        XCTAssertEqual(group.x, 540, accuracy: 1e-9)
    }

    func testTheUsesOwnWithIsMergedOverTheCastings() throws {
        try write("size = [400, 400]\n" + casting + "\n[[shape]]\nlike = \"duo\"\nat = [200, 200]\nwith = { b = 50 }\n", "a.liven")
        XCTAssertEqual(sizes(try load("a.liven")), [20, 50])
    }

    func testACastingWorksInASceneThatUsesBingo() throws {
        try write("size = [400, 400]\nbingo = \"let x = 200\"\n" + casting + "\n[[shape]]\nlike = \"duo\"\nat = \"= [x, x]\"\nwith = { b = 50 }\n", "a.liven")
        let s = try load("a.liven")
        XCTAssertEqual(sizes(s), [20, 50])
        XCTAssertEqual(try XCTUnwrap(s.groups.first { $0.castMember == "pair" }).x, 200, accuracy: 1e-9)
    }

    func testACastingThroughReferIsTheSame() throws {
        try write("size = [400, 400]\n" + casting, "show.liven")
        try write("refer = \"show.liven\"\n\n[[shape]]\nlike = \"duo\"\nat = [200, 200]\nwith = { b = 50 }\n", "a.liven")
        let s = try load("a.liven")
        XCTAssertEqual(sizes(s), [20, 50])
        XCTAssertEqual(s.env.referral?.castings.map(\.name), ["duo"])
    }

    func testATemplateCastingHoldsOnlyWhatAUseHolds() throws {
        try write("size = [400, 400]\n[template.duo]\ncast-member = \"pair\"\nkind = \"disc\"\n\n[[shape]]\nlike = \"duo\"\nat = [200, 200]\n", "a.liven")
        XCTAssertThrowsError(try load("a.liven")) { error in
            XCTAssertTrue("\(error)".contains("shape[0]"), "\(error)")
            XCTAssertTrue("\(error)".contains("kind"), "\(error)")
        }
    }

    func testALikeThatNamesNoTemplateIsRefused() throws {
        try write("size = [400, 400]\n\n[[shape]]\nlike = \"nobody\"\ncast-member = \"pair\"\nat = [200, 200]\n", "a.liven")
        XCTAssertThrowsError(try load("a.liven")) { error in
            XCTAssertEqual("\(error)", "`shape[0].like` names the template `nobody`, which `[template]` does not have")
        }
    }

    func testALikeThatNamesNoTemplateIsRefusedInASceneThatUsesBingo() throws {
        try write("size = [400, 400]\nbingo = \"let gap = 4\"\n\n[[shape]]\nlike = \"nobody\"\ncast-member = \"pair\"\nat = [200, 200]\n", "a.liven")
        XCTAssertThrowsError(try load("a.liven")) { error in
            XCTAssertEqual("\(error)", "`shape[0].like` names the template `nobody`, which `[template]` does not have")
        }
    }

    func testAShapeLikeANonCastingTemplateReadsAsBefore() throws {
        try write("size = [400, 400]\n[template.dot]\nkind = \"disc\"\ncolor = \"red\"\nsize = 30\n\n[[shape]]\nlike = \"dot\"\nat = [100, 100]\n", "a.liven")
        let s = try load("a.liven")
        XCTAssertEqual(s.actors.count, 1)
        XCTAssertEqual(s.actors[0].w, 30, accuracy: 1e-9)
        XCTAssertEqual(s.actors[0].address, SceneFile.Address([.key("shape"), .index(0)]))
    }

    func testACastMemberDocumentBesideASceneFindsItsCastingUse() throws {
        try write("size = [400, 400]\n" + casting + "\n[[shape]]\nlike = \"duo\"\nat = [200, 200]\nwith = { b = 50 }\n", "a.liven")
        let drawn = try loadDrawing(castMember: scratch.appendingPathComponent("props/pair.toml"), scene: scratch.appendingPathComponent("a.liven"))
        XCTAssertEqual(sizes(drawn).sorted(), [20, 50], "the use's `with`, the casting's laid under it")
    }
}
