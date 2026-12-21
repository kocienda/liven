import XCTest
@testable import LivenKit

/// A `let` that reads the time and the thing's own material is that thing's own at each moment: two uses of one member
/// in two materials never share it, whether the `let` is the member's own or a behavior's.
final class OwnMaterialMomentTests: XCTestCase {
    func folder() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("own-material-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root.appendingPathComponent("props"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("behaviors"), withIntermediateDirectories: true)
        try Data("""
        summary = "Sinks by its weight."
        family = "relation"
        bingo = '''
        let drop = t * 100 * material('weight')
        '''

        [frame]
        at = "= pose + [0, drop]"

        """.utf8).write(to: root.appendingPathComponent("behaviors/sink.toml"))
        try Data("""
        about = "a chip a behavior sinks"
        category = "things"

        [[shape]]
        id = "face"
        kind = "disc"
        at = [0, 0]
        size = 40
        color = "red"
        behave = "sink"

        """.utf8).write(to: root.appendingPathComponent("props/behaved.toml"))
        try Data("""
        about = "a chip that sinks itself"
        category = "things"
        bingo = '''
        let drop = t * 100 * material('weight')
        '''

        [[shape]]
        id = "face"
        kind = "disc"
        at = [0, 0]
        size = 40
        color = "red"
        frame.at = "= pose + [0, drop]"

        """.utf8).write(to: root.appendingPathComponent("props/own.toml"))
        return root
    }

    func movie(_ member: String, _ uses: [(String, String)], in root: URL) throws -> URL {
        var text = "size = [800, 400]\nfps = 30\nend = 2\n\n[style]\nname = \"neomod\"\n"
        for (i, (id, material)) in uses.enumerated() {
            text += "\n[[shape]]\ncast-member = \"\(member)\"\nid = \"\(id)\"\nat = [\(200 + 400 * i), 100]\nmaterial = \"\(material)\"\n"
        }
        let url = root.appendingPathComponent("\(member)-\(uses.map(\.0).joined()).liven")
        try Data(text.utf8).write(to: url)
        return url
    }

    func y(_ drawing: Drawing, _ id: String, at t: Double) throws -> Double {
        let run = try XCTUnwrap(drawing.run(of: .named("\(id)/face"), key: "at"), id)
        guard case .point(_, let y)? = run.value(at: t) else { XCTFail("\(id): no point at \(t)"); return .nan }
        return y
    }

    func testTwoMaterialsKeepTheirOwnMoment() throws {
        let root = try folder()
        defer { try? FileManager.default.removeItem(at: root) }
        for member in ["behaved", "own"] {
            let both = try loadDrawing(scene: try movie(member, [("a", "metal"), ("b", "cloth")], in: root))
            let alone = try loadDrawing(scene: try movie(member, [("b", "cloth")], in: root))
            for t in [0.5, 1, 1.5] {
                let shared = try y(both, "b", at: t), own = try y(alone, "b", at: t)
                XCTAssertEqual(shared, own, accuracy: 1e-9, "\(member): cloth beside metal at \(t)")
                XCTAssertNotEqual(try y(both, "a", at: t), shared, "\(member): metal and cloth at \(t)")
            }
        }
    }
}
