import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// A shell's and a relief's region written `through` points, each a formula of the member's params, and the outline
/// of the one piece of art `of` names (`Fixtures/relief-through/`): a use's params move the hairline and the brow, a
/// load makes the regions its params give, and a warm load after an edit makes the edited ones.
final class ReliefThroughTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/relief-through")

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    /// The hair's region on its host as the load made it.
    func hair(_ s: Scene, _ use: String) throws -> CGPath {
        try XCTUnwrap(s.rootedMeshes[try index(s, "\(use)/hair")]?.shell?.spec.path, use)
    }

    /// How far the egg of `use`, with its reliefs, stands from the bare egg at `y` px down from `address` along it.
    func off(_ s: Scene, _ use: String, _ address: SurfaceAddress, down y: Double = 0) throws -> Double {
        let egg = try index(s, "\(use)/egg")
        let bare = try XCTUnwrap((s.actors[egg].shape as? MeshShape)?.loft)
        let relieved = try XCTUnwrap(XCTUnwrap(s.rootedMeshes[egg]).loft)
        let a = SurfaceAddress(address.along - y / bare.tangents(at: address).perShare, address.around)
        return simd_dot(relieved.point(at: a).vector - bare.point(at: a).vector, bare.normal(at: a).vector)
    }

    func testEachUsesParamsGiveItsOwnHairlineAndBrow() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent("two.liven")) as? Scene)
        XCTAssertEqual(s.planeNotes, [])
        // The hairline's peak is 10 px below its temples, at 40 px down for the member's own and 60 for the lower;
        // the round at the peak takes it in a little, and both alike.
        let high = try hair(s, "high").boundingBoxOfPath, low = try hair(s, "low").boundingBoxOfPath
        XCTAssertEqual(high.minY, -40, accuracy: 0.01, "the crown edge is written as a number")
        XCTAssertEqual(low.minY, -40, accuracy: 0.01)
        XCTAssertEqual(low.maxY - high.maxY, 20, accuracy: 0.01, "the lower use's hairline is 20 px lower")
        XCTAssertGreaterThan(high.maxY, 36)
        XCTAssertLessThan(high.maxY, 40)
        // The brow's middle stands its rise over its line, 2 px above its address for the member's own and 10 above
        // for the lower use, whose ridge is a line the higher one's does not reach.
        let brow = SurfaceAddress(0.66, 0)
        XCTAssertEqual(try off(s, "high", brow, down: -2), 4, accuracy: 0.05)
        XCTAssertEqual(try off(s, "low", brow, down: -10), 4, accuracy: 0.05)
        XCTAssertLessThan(try off(s, "low", brow, down: -2), 3, "8 px from the lower use's line, its ridge is down")
        // The mole is the one piece of art's outline, raised its rise.
        XCTAssertEqual(try off(s, "high", SurfaceAddress(0.45, 40)), 3, accuracy: 0.05)
        XCTAssertEqual(try off(s, "high", SurfaceAddress(0.3, 180)), 0, accuracy: 1e-9, "the back is the bare egg")
    }

    func testAWarmLoadAfterAnEditMakesTheEditedHairline() throws {
        let url = folder.appendingPathComponent("one.liven")
        let movie = "size = [300, 300]\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"hairline\"\nid = \"one\"\nat = [150, 150]\n"
        let memory = LoadMemory()
        let first = try XCTUnwrap(try loadDrawing(text: movie, at: url, memory: memory) as? Scene)
        let edited = movie + "with = { hairline = 50 }\n"
        let warm = try XCTUnwrap(try loadDrawing(text: edited, at: url, memory: memory) as? Scene)
        let cold = try XCTUnwrap(try loadDrawing(text: edited, at: url) as? Scene)
        let before = try hair(first, "one").boundingBoxOfPath.maxY
        XCTAssertEqual(try hair(warm, "one").boundingBoxOfPath.maxY - before, 20, accuracy: 0.01, "the warm load moved the hairline")
        XCTAssertEqual(try hair(warm, "one").boundingBoxOfPath, try hair(cold, "one").boundingBoxOfPath, "and moved it as a cold load does")
    }

    // MARK: Refusals

    /// The hairline member with `extra` appended, used once in a movie of its own, loaded.
    func loadWith(_ extra: String) throws -> Scene {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("relief-through-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let member = try String(contentsOf: folder.appendingPathComponent("props/hairline.toml"), encoding: .utf8)
        try (member + "\n" + extra).write(to: dir.appendingPathComponent("props/hairline.toml"), atomically: true, encoding: .utf8)
        let movie = "size = [300, 300]\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"hairline\"\nid = \"one\"\nat = [150, 150]\n"
        try movie.write(to: dir.appendingPathComponent("movie.liven"), atomically: true, encoding: .utf8)
        return try loadDrawing(scene: dir.appendingPathComponent("movie.liven")) as! Scene
    }

    func refusal(_ extra: String, _ words: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try loadWith(extra), file: file, line: line) { error in
            XCTAssertTrue("\(error)".contains(words), "\(error)", file: file, line: line)
        }
    }

    func shape(_ kind: String, _ keys: String) -> String { "[[shape]]\nin = \"head\"\nkind = \"\(kind)\"\nover = \"egg\"\naddress = [0.4, 0]\n\(keys)\n" }

    func testAShellTakesTheOutlineOfOnePieceOfArt() throws {
        let s = try loadWith("[[shape]]\nin = \"head\"\nid = \"spot\"\nkind = \"mesh\"\nover = \"egg\"\naddress = [0.45, 40]\nof = \"mole-mark\"\nrise = 2\ncolor = \"red\"\n")
        let region = try XCTUnwrap(s.rootedMeshes[try index(s, "one/spot")]?.shell?.spec.path).boundingBoxOfPath
        XCTAssertEqual(region.width, 14, accuracy: 0.01, "the disc's outline")
        XCTAssertEqual(region.midX, 0, accuracy: 0.01)
    }

    func testWhatARegionThroughPointsMayNotBeIsRefused() throws {
        _ = try loadWith("")
        let square = "through = [[-5, -5], [5, -5], [5, 5], [-5, 5]]"
        refusal(shape("relief", "\(square)\nd = \"M 0 0 L 4 0 L 4 4 Z\"\nrise = 2"), "one of the three")
        refusal(shape("relief", "\(square)\nclosed = false\nrise = 2"), "takes `width`")
        refusal(shape("mesh", "\(square)\nclosed = false\nrise = 2\ncolor = \"red\""), "a line by `width` is a relief's")
        refusal(shape("relief", "d = \"M -5 -5 L 5 -5 L 5 5 Z\"\njoins = \"smooth\"\nrise = 2"), "writes none")
        refusal(shape("relief", "through = [[-5, -5]]\nrise = 2"), "2 to 256 points")
        refusal(shape("relief", "of = \"mole-mark\"\nop = \"union\"\nrise = 2"), "`op` combines two or more")
        refusal(shape("relief", "of = [\"mole-mark\", \"egg\"]\nrise = 2"), "needs `op`")
        refusal(shape("relief", "of = \"mole-mark\"\nrule = \"evenodd\"\nrise = 2"), "takes no `rule`")
        refusal(shape("relief", "rise = 2"), "needs its region")
        refusal(shape("relief", "of = \"nothing\"\nrise = 2"), "which no shape's `id` is")
        refusal("[[shape]]\nin = \"head\"\nkind = \"mesh\"\nd = \"M 0 0 L 20 0 L 20 10 Z\"\n\(square)\nthick = 4\ncolor = \"red\"\n", "writes a shell's region")
        refusal("[[shape]]\nin = \"head\"\nkind = \"mesh\"\naxis = [[0, 0, 0], [0, 10, 0]]\nrings = [{ at = 0, size = [4, 4] }, { at = 1, size = [4, 4] }]\njoins = \"smooth\"\ncolor = \"red\"\n", "writes a shell's region")
    }
}
