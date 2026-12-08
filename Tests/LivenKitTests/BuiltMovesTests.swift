import XCTest
@testable import LivenKit

/// The moves of a thing built, `build` and `take-apart`, and the one key they needed: `parts` on an `appear` and an
/// `exit`, the seconds between a part of a sprite's rig and the part it is in. Arriving, the parts come from the root
/// outward; leaving, from the tips back. Neither winds, arcs or strikes, and each part lands as what it is made of.
final class BuiltMovesTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/built-moves.toml")

    /// A movie of one built-in robot at `jaunt`, made of `material`, with `acts` on it.
    func movie(_ acts: String, jaunt: Double = 1, material: String = "metal") -> String {
        "size = [800, 600]\nfps = 30\nend = 6\njaunt = \(jaunt)\n\n[style]\nname = \"neomod\"\n\n[[shape]]\nid = \"bot\"\ncast-member = \"robot\"\nat = [400, 300]\nsize = 300\nmaterial = \"\(material)\"\n\(acts)\n"
    }

    func load(_ acts: String, jaunt: Double = 1, material: String = "metal") throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: movie(acts, jaunt: jaunt, material: material), at: url) as? Scene)
    }

    /// The sprite's group, and each part of its rig with its joints from the root.
    func rig(_ s: Scene) throws -> (use: Int, parts: [(group: Int, depth: Int)]) {
        let use = try XCTUnwrap(s.groups.firstIndex { $0.name == "bot" })
        var parts: [(group: Int, depth: Int)] = []
        for j in s.groups.indices where s.groups[j].rig.map({ $0.use == "bot" && !$0.isSlot }) ?? false {
            var depth = 0, up = s.groups[j].parent
            while let p = up, p != use { depth += 1; up = s.groups[p].parent }
            parts.append((j, depth))
        }
        return (use, parts)
    }

    func testBuildBringsEachPartABeatAfterThePartItIsIn() throws {
        let s = try load("enter = { move = \"build\", at = 0.5 }")
        let (use, parts) = try rig(s)
        // The robot's rig is more than one joint deep, or the test says nothing of order.
        XCTAssertGreaterThan(try XCTUnwrap(parts.map(\.depth).max()), 0)
        XCTAssertTrue(parts.contains { $0.depth == 0 })
        for (j, depth) in parts {
            guard case .appear(let e) = s.groups[j].enter else { return XCTFail("\(s.groups[j].name) has no appear") }
            XCTAssertEqual(e.at, 0.5 + Double(depth) * 0.12, accuracy: 1e-9, s.groups[j].name)
            XCTAssertEqual(e.dur, 0.35)
            XCTAssertEqual(e.scale, 0.6)
            XCTAssertEqual(e.named?.name, "build")
            XCTAssertNil(e.parts)
        }
        // The sprite itself only fades in, so nothing grows twice.
        guard case .appear(let whole) = s.groups[use].enter else { return XCTFail("the sprite has no appear") }
        XCTAssertEqual(whole.at, 0.5)
        XCTAssertEqual(whole.scale, 1)
        // A part further out is still nothing while its root is there.
        let root = try XCTUnwrap(parts.first { $0.depth == 0 }), tip = try XCTUnwrap(parts.max { $0.depth < $1.depth })
        let t = 0.5 + 0.35 * 0.3 + 0.05
        XCTAssertNotNil(s.pose(s.groups[root.group], t))
        XCTAssertNil(s.pose(s.groups[tip.group], t))
        XCTAssertNotNil(s.pose(s.groups[tip.group], 3))
    }

    func testTakeApartGoesFromTheTipsBackToTheRoot() throws {
        let s = try load("leave = { move = \"take-apart\", at = 2, beat = 0.2 }")
        let (use, parts) = try rig(s)
        let deepest = try XCTUnwrap(parts.map(\.depth).max())
        for (j, depth) in parts {
            let e = try XCTUnwrap(s.groups[j].exit, s.groups[j].name)
            XCTAssertEqual(e.at, 2 + Double(deepest - depth) * 0.2, accuracy: 1e-9, s.groups[j].name)
            XCTAssertEqual(e.scale, 0.6)
            XCTAssertEqual(e.named?.name, "take-apart")
        }
        // The sprite goes with its root, the last part to leave.
        let whole = try XCTUnwrap(s.groups[use].exit)
        XCTAssertEqual(whole.at, 2 + Double(deepest) * 0.2, accuracy: 1e-9)
        XCTAssertEqual(whole.scale, 1)
        XCTAssertNil(s.pose(s.groups[use], whole.at + 0.3))
    }

    func testAPartLandsAsWhatItIsMadeOf() throws {
        func curves(jaunt: Double, material: String) throws -> [Curve?] {
            let s = try load("enter = { move = \"build\", at = 0.5 }", jaunt: jaunt, material: material)
            return try rig(s).parts.map { part in
                guard case .appear(let e) = s.groups[part.group].enter else { return nil }
                return e.ease
            }
        }
        func settles(_ c: Curve?) -> Bool { if case .settled = c { return true } else { return false } }
        // Metal does not give, and at no jaunt nothing does: each part grows on the move's curve and stops true.
        XCTAssertFalse(try curves(jaunt: 1, material: "metal").contains(where: settles))
        XCTAssertFalse(try curves(jaunt: 0, material: "jelly").contains(where: settles))
        // A part that takes the sprite's jelly passes its size and comes back.
        XCTAssertTrue(try curves(jaunt: 1, material: "jelly").contains(where: settles))
    }

    func testAThingWithNoPartsIsBuiltWhole() throws {
        let text = "size = [400, 400]\nfps = 30\nend = 6\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [200, 200]\nsize = [100, 60]\nenter = \"build\"\nleave = { move = \"take-apart\", at = 3 }\n"
        let s = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        guard case .appear(let e) = s.actors[0].enter else { return XCTFail("no appear") }
        XCTAssertEqual(e.scale, 0.6)
        XCTAssertEqual(s.actors[0].exit?.at, 3)
        XCTAssertEqual(s.actors[0].exit?.scale, 0.6)
    }

    func testPartsIsNoNegativeTime() {
        XCTAssertThrowsError(try loadDrawing(text: movie("appear = { at = 0, dur = 1, parts = -0.1 }"), at: url)) { XCTAssertTrue("\($0)".contains("parts` is 0 or more"), "\($0)") }
    }
}
