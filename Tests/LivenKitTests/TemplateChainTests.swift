import XCTest
@testable import LivenKit

/// A template that is `like` another: its chain merged under it, the nearer template winning key by key, in a scene
/// and in a cast member, and a chain that loops or names nothing refused with the chain named.
final class TemplateChainTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-template-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// `text` written as a `.liven` in the scratch folder beside `props/` holding `props`, and drawn.
    func scene(_ text: String, props: [String: String] = [:]) throws -> Scene {
        for (castMember, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(castMember).toml"))
        }
        let at = scratch.appendingPathComponent("s.liven")
        try Data(("size = [1080, 1080]\nfps = 30\nend = 2\n" + text).utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func refusal(_ text: String, props: [String: String] = [:], line: UInt = #line) -> String {
        do {
            _ = try scene(text, props: props)
            XCTFail("not refused", line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    /// A cut every part shares, and a flap like it with a size of its own.
    let templates = """
    [template.cut]
    kind = "rect"
    color = "#ff0000"
    size = [40, 40]
    tilt = 10

    [template.flap]
    like = "cut"
    size = [80, 20]

    """

    func testSceneShapeTakesTheWholeChain() throws {
        let s = try scene(templates + """
        [[shape]]
        id = "lid"
        like = "flap"
        at = [100, 100]
        """)
        let lid = s.actors[0]
        XCTAssertTrue(lid.shape is Block, "the kind comes from `cut`, two templates up")
        XCTAssertEqual(lid.w, 80, "the nearer template's size wins")
        XCTAssertEqual(lid.h, 20)
        XCTAssertEqual(lid.tilt, 10, "a key only the far template has is taken")
    }

    func testTheShapeStillWinsOverItsChain() throws {
        let s = try scene(templates + """
        [[shape]]
        id = "lid"
        like = "flap"
        at = [100, 100]
        tilt = 0
        """)
        XCTAssertEqual(s.actors[0].tilt, 0)
    }

    func testCastMemberShapeTakesTheWholeChain() throws {
        let s = try scene("""
        [[shape]]
        cast-member = "box"
        id = "b"
        at = [500, 500]
        """, props: ["box": templates + """
        [[shape]]
        id = "lid"
        like = "flap"
        at = [0, 0]
        """])
        let lid = try XCTUnwrap(s.actors.first { $0.shape != nil })
        XCTAssertTrue(lid.shape is Block)
        XCTAssertEqual(lid.w, 80)
        XCTAssertEqual(lid.tilt, 10)
    }

    func testCastMemberFileFindsAPictureThroughAChain() throws {
        let file = try CastMemberFile(name: "framed", text: """
        [template.pic]
        kind = "picture"
        path = "pictures/cat.png"

        [template.small]
        like = "pic"
        size = 20

        [[shape]]
        like = "small"
        at = [0, 0]
        """)
        XCTAssertEqual(file.pictures, ["pictures/cat.png"])
    }

    func testALoopIsRefusedWithItsChain() {
        let text = """
        [template.a]
        like = "b"
        kind = "disc"

        [template.b]
        like = "a"

        [[shape]]
        like = "a"
        at = [100, 100]
        size = 10
        """
        XCTAssertTrue(refusal(text).contains("`template.a` is like itself (a → b → a)"), refusal(text))
    }

    func testAMissingBaseIsRefusedByTheTemplateThatNamesIt() {
        let text = """
        [template.flap]
        like = "cut"
        size = 10

        [[shape]]
        like = "flap"
        at = [100, 100]
        """
        let said = refusal(text)
        XCTAssertTrue(said.contains("`template.flap.like` names the template `cut`, which `[template]` does not have"), said)
    }

    func testACastMemberLoopIsRefusedToo() {
        let said = refusal("""
        [[shape]]
        cast-member = "box"
        at = [500, 500]
        """, props: ["box": """
        [template.a]
        like = "a"
        kind = "disc"

        [[shape]]
        like = "a"
        size = 10
        """])
        XCTAssertTrue(said.contains("is like itself (a → a)"), said)
    }
}
