import XCTest
import LivenEngine
@testable import LivenKit

/// A wrapped mesh in a movie: its sources found in its own use and placed by the skeleton at rest, what it refuses
/// to wrap, and the reliefs, regions and locks made on it as on any loft.
final class WrapLoadTests: XCTestCase {
    /// Two balls 80 across and 80 tall, `upper` in the part `body` and `lower` in `jaw`, hinged 60 below, so they
    /// overlap by 20 px; and `skin`, a wrap of both 4 px off them, its axis from the lower ball's foot to the upper's
    /// crown, each 4 px out.
    let sources = """
        [group.body]
        joint = [0, 0, 0]

        [group.jaw]
        in = "body"
        joint = [0, -60, 0]

        [[shape]]
        in = "body"
        id = "upper"
        kind = "mesh"
        axis = [[0, -40, 0], [0, 40, 0]]
        rings = [{ at = 0, size = [0, 0] }, { at = 0.5, size = [80, 80] }, { at = 1, size = [0, 0] }]
        color = "#cc2222"

        [[shape]]
        in = "jaw"
        id = "lower"
        kind = "mesh"
        axis = [[0, -40, 0], [0, 40, 0]]
        rings = [{ at = 0, size = [0, 0] }, { at = 0.5, size = [80, 80] }, { at = 1, size = [0, 0] }]
        color = "#2222cc"

        """

    func skin(wrapping names: [String] = ["upper", "lower"], id: String = "skin") -> String {
        """

        [[shape]]
        in = "body"
        id = "\(id)"
        kind = "mesh"
        axis = [[0, -104, 0], [0, 44, 0]]
        wrap = [\(names.map { "{ mesh = \"\($0)\", depth = 4 }" }.joined(separator: ", "))]
        stations = 16
        around = 32
        color = "#cc8866"

        """
    }

    func scene(member: String) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("wrap-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/wrapped.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("wrapped.liven")
        try "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"wrapped\"\nid = \"it\"\nat = [150, 300]\n"
            .write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    func assertRefused(_ member: String, says words: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(member: member), file: file, line: line) { error in
            for w in words { XCTAssertTrue("\(error)".contains(w), "says \(w): \(error)", file: file, line: line) }
        }
    }

    /// The wrap is made from its two sources, the lower placed by its part's joint: had it not been, the axis's foot
    /// would stand off its pole and the load would be refused.
    func testAWrapIsMadeFromItsSourcesAtRest() throws {
        let s = try scene(member: sources + skin())
        let skin = try index(s, "it/skin")
        XCTAssertEqual(s.wrapSources[skin], [try index(s, "it/upper"), try index(s, "it/lower")])
        let rooted = try XCTUnwrap(s.rootedMeshes[skin])
        XCTAssertEqual(rooted.loft.spec.stations.count, 16)
        // The middle of the upper ball, 4 px out.
        let side = rooted.loft.point(at: SurfaceAddress(104.0 / 148.0, 90))
        XCTAssertEqual(side.y, 0, accuracy: 3)
        XCTAssertGreaterThan(abs(side.x), 40)
    }

    /// A relief, a region and a lock over the wrap are made on it, after it.
    func testWhatGrowsOnAWrapIsMadeOnIt() throws {
        let grown = """

            [[shape]]
            in = "body"
            id = "ridge"
            kind = "relief"
            over = "skin"
            address = [0.5, 0]
            d = "M -10 0 L 10 0"
            width = 6
            rise = 3

            [[shape]]
            in = "body"
            id = "chin"
            kind = "region"
            over = "skin"
            address = [0.2, 0]
            d = "M -10 -10 L 10 -10 L 10 10 L -10 10 Z"
            lip = 4
            carrier = "jaw"

            [[shape]]
            in = "body"
            id = "horn"
            kind = "mesh"
            over = "skin"
            address = [0.5, 90]
            axis = [[0, 0, 0], [0, 0, 20]]
            rings = [{ at = 0, size = [6, 6] }, { at = 1, size = [2, 2] }]
            color = "#eeeeee"

            """
        let s = try scene(member: sources + skin() + grown)
        let skin = try index(s, "it/skin"), horn = try index(s, "it/horn")
        let rooted = try XCTUnwrap(s.rootedMeshes[skin])
        XCTAssertEqual(rooted.loft.spec.reliefs.count, 1, "the ridge is laid on the wrap")
        XCTAssertEqual(rooted.loft.spec.carried.count, 1, "the chin is carried on the wrap")
        let lock = try XCTUnwrap(s.rootedMeshes[horn], "the horn is grown from the wrap")
        let foot = rooted.loft.point(at: SurfaceAddress(0.5, 90))
        XCTAssertLessThan(lock.loft.spec.axis[0].distance(to: foot), 1, "the horn stands on the wrap's surface")
    }

    func testANameNoMeshHoldsIsRefused() {
        assertRefused(sources + skin(wrapping: ["upper", "nothing"]), says: ["wrap[1].mesh", "`nothing`", "no mesh's `id` in this member"])
    }

    func testAWrapIsNotMadeOfItselfAnotherWrapOrWhatGrowsFromOne() {
        assertRefused(sources + skin(wrapping: ["upper", "skin"]), says: ["wrap[1].mesh", "`skin`", "the wrap itself"])
        assertRefused(sources + skin() + skin(wrapping: ["skin"], id: "coat"), says: ["wrap[0].mesh", "`skin`", "a mesh that wraps others"])
        let horn = """

            [[shape]]
            in = "body"
            id = "horn"
            kind = "mesh"
            over = "skin"
            address = [0.5, 90]
            axis = [[0, 0, 0], [0, 0, 20]]
            rings = [{ at = 0, size = [6, 6] }, { at = 1, size = [2, 2] }]
            color = "#eeeeee"

            """
        assertRefused(sources + skin() + horn + skin(wrapping: ["horn"], id: "coat"), says: ["wrap[0].mesh", "`horn`", "grown from a mesh that wraps others"])
    }

    func testAReliefIsNamedByItsHost() {
        let ridge = """

            [[shape]]
            in = "body"
            id = "ridge"
            kind = "relief"
            over = "upper"
            address = [0.5, 0]
            d = "M -10 0 L 10 0"
            width = 6
            rise = 3

            """
        assertRefused(sources + ridge + skin(wrapping: ["upper", "ridge"]), says: ["wrap[1].mesh", "`ridge`", "a relief", "name its host"])
    }

    func testAMeshLeftOutIsRefused() {
        let hidden = sources.replacingOccurrences(of: "id = \"upper\"", with: "id = \"upper\"\nhide = \"= 1\"")
        assertRefused(hidden + skin(), says: ["wrap[0].mesh", "`upper`", "left out"])
    }

    func testAMeshIsNotShadedIntoAWrap() {
        let crossing = """

            [[shape]]
            in = "body"
            id = "brow"
            kind = "mesh"
            axis = [[-50, 20, 0], [50, 20, 0]]
            rings = [{ at = 0, size = [10, 10] }, { at = 1, size = [10, 10] }]
            into = "skin"
            meld = 4
            color = "#eeeeee"

            """
        assertRefused(sources + skin() + crossing, says: ["into", "`skin`", "not shaded into a wrapped mesh"])
    }
}
