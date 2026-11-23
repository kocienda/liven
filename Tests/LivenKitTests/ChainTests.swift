import XCTest
@testable import LivenKit

/// A thing's `frame` formulas held as a chain per key, and `place`, where the thing stands, as a `frame` formula
/// reads it.
final class ChainTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/chain-scene.toml")
    let head = "size = [1000, 1000]\nfps = 30\nend = 2\n"

    func scene(_ text: String) throws -> Scene {
        guard let s = try loadDrawing(text: text, at: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func disc(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [300, 300]\nsize = 40\n\(keys)\n"
    }

    func kept(_ text: String) throws -> Bingo.Kept {
        try Bingo.Kept(text: text, scope: Bingo.Scope(), path: "test")
    }

    func testAChainReadsPoseOnlyWhenEveryLinkDoes() throws {
        let posed = try kept("= pose + [0, 1]"), fixed = try kept("= [1, 2]")
        XCTAssertTrue(Scene.chainReadsPose([posed]))
        XCTAssertFalse(Scene.chainReadsPose([fixed]))
        XCTAssertTrue(Scene.chainReadsPose([posed, posed]))
        XCTAssertFalse(Scene.chainReadsPose([fixed, posed]))
        XCTAssertFalse(Scene.chainReadsPose([]))
    }

    func testAFormulaIsAChainOfOne() throws {
        let s = try scene(head + disc("frame = { at = \"= pose + [0, 100]\" }"))
        XCTAssertEqual(s.actors[0].frame["at"]?.count, 1)
        XCTAssertEqual(s.actors[0].frame["at"]?.first?.path, "shape[0].frame.at")
    }

    func testATiltReadsThePlaceTheAtFormulaGave() throws {
        let s = try scene(head + disc("frame = { at = \"= pose + [0, 100]\", tilt = \"= angle([500, 300] - place)\" }"))
        let p = try XCTUnwrap(s.framePose(s.actors[0], 1)?.0)
        XCTAssertEqual(p.x, 300, accuracy: 1e-9)
        XCTAssertEqual(p.y, 400, accuracy: 1e-9)
        let want = try Bingo.evaluate("= angle([200, -100])", in: Bingo.Scope())
        guard case .number(let tilt) = want else { return XCTFail("angle is a number") }
        XCTAssertEqual(p.tilt, tilt, accuracy: 1e-9)
    }

    func testAnAtFormulasPlaceIsItsOwnPose() throws {
        let s = try scene(head + disc("frame = { at = \"= place + [10, 0]\" }"))
        XCTAssertEqual(try XCTUnwrap(s.framePose(s.actors[0], 1)?.0).x, 310, accuracy: 1e-9)
    }

    func testAFilesOwnPlaceKeepsItsMeaning() throws {
        let s = try scene(head + "bingo = \"let place = [1, 2]\"\n" + disc("frame = { at = \"= place\" }"))
        let p = try XCTUnwrap(s.framePose(s.actors[0], 1)?.0)
        XCTAssertEqual(p.x, 1, accuracy: 1e-9)
        XCTAssertEqual(p.y, 2, accuracy: 1e-9)
    }

    func testPlaceIsNotANameOutsideFrame() throws {
        XCTAssertThrowsError(try scene(head + disc("opacity = \"= place\""))) { error in
            XCTAssertTrue("\(error)".contains("`place` is not a name here"), "\(error)")
        }
    }

    func testAListTheFileWritesUnderFrameIsRefused() throws {
        XCTAssertThrowsError(try scene(head + disc("frame = { at = [\"= pose\", \"= pose\"] }"))) { error in
            XCTAssertTrue("\(error)".contains("a value under `frame` is a formula"), "\(error)")
        }
    }

    func testEvalGivesTheThingsPlace() throws {
        let s = try scene(head + disc("id = \"dot\"\nframe = { at = \"= pose + [0, 100]\" }"))
        XCTAssertEqual(try ValueText.eval("= place", scene: s, at: 1, thing: "dot", key: "tilt"), Bingo.Value.point(300, 400).description)
        XCTAssertEqual(try ValueText.eval("= place", scene: s, at: 1, thing: "dot", key: "at"), Bingo.Value.point(300, 300).description)
    }
}
