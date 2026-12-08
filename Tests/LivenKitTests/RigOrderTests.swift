import XCTest
@testable import LivenKit

/// A go along the rig: `order = "rig"` starts each part by its joints from the part that leads, and `settle` ends
/// each part's trip as what it is made of.
final class RigOrderTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-rig-order-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// A plant three parts deep, `stem`, `bough` in it and `twig` in that, with a shape in the twig, and a second
    /// root, `urn`: the stem of metal, the twig of leaf and the urn of nothing.
    let plant = """
    [group.stem]
    joint = [0, 40]
    material = "metal"

    [group.bough]
    joint = [0, 0]
    in = "stem"

    [group.twig]
    joint = [0, -40]
    in = "bough"
    material = "leaf"

    [group.urn]
    joint = [0, 60]

    [pose.lean]
    stem = { tilt = 10 }
    bough = { tilt = 20 }
    twig = { tilt = 30 }
    urn = { tilt = -5 }
    leaf = { at = [10, -70] }

    [[shape]]
    kind = "rect"
    size = [10, 80]
    at = [0, 0]
    in = "stem"

    [[shape]]
    kind = "rect"
    size = [8, 40]
    at = [0, -20]
    in = "bough"

    [[shape]]
    id = "leaf"
    kind = "disc"
    size = 20
    at = [0, -60]
    in = "twig"

    [[shape]]
    kind = "rect"
    size = [40, 20]
    at = [0, 70]
    in = "urn"
    """

    func scene(go: String, use: String = "", head: String = "size = [400, 300]\nfps = 30\nend = 3\njaunt = 1\n") throws -> Scene {
        try Data(plant.utf8).write(to: scratch.appendingPathComponent("props/plant.toml"))
        let text = head + """

        [[shape]]
        cast-member = "plant"
        id = "p"
        at = [200, 150]
        \(use)

        [[go]]
        at = 0.5
        dur = 1
        \(go)
        """
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ go: String, line: UInt = #line) -> String {
        do {
            _ = try scene(go: go)
            XCTFail("not refused", line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    /// The one move a go made of the thing a scene knows by `name`.
    func made(_ s: Scene, _ name: String) throws -> Scene.Move {
        let moves: [Scene.Move]
        switch try XCTUnwrap(s.named[name], name) {
        case .group(let i): moves = s.groups[i].moves
        case .shape(let n): moves = s.actors[n].moves
        }
        return try XCTUnwrap(moves.first { $0.state != nil }, name)
    }

    func starts(_ s: Scene) throws -> [String: Double] {
        var out: [String: Double] = [:]
        for name in ["stem", "bough", "twig", "urn", "leaf"] { out[name] = (try made(s, "p/\(name)").at * 1000).rounded() / 1000 }
        return out
    }

    func testAGoAlongTheRigStartsEachPartByItsJointsFromTheRoot() throws {
        let s = try scene(go: "use = \"p\"\nto = \"lean\"\nstagger = 0.1\norder = \"rig\"")
        XCTAssertEqual(try starts(s), ["stem": 0.5, "bough": 0.6, "twig": 0.7, "leaf": 0.7, "urn": 0.6],
                       "the first root in name order leads; a shape starts with its part; another root is one joint off")
    }

    func testALeadInTheMiddleStartsTheRigBothWaysFromIt() throws {
        let s = try scene(go: "use = \"p\"\nto = \"lean\"\nstagger = 0.1\norder = \"rig\"\nlead = \"bough\"")
        XCTAssertEqual(try starts(s), ["bough": 0.5, "stem": 0.6, "twig": 0.6, "leaf": 0.6, "urn": 0.7])
    }

    func testAGoWithNeitherKeyStartsItsThingsOneAfterAnotherByItsEase() throws {
        let s = try scene(go: "use = \"p\"\nto = \"lean\"\nstagger = 0.1\nease = \"out-cubic\"")
        let all = try starts(s)
        XCTAssertEqual(all.values.sorted(), [0.5, 0.6, 0.7, 0.8, 0.9], "each thing a stagger after the one before")
        for name in ["stem", "bough", "twig", "urn", "leaf"] {
            XCTAssertEqual(try made(s, "p/\(name)").ease, .power(.cubic, .out), name)
        }
    }

    func testSettleGivesEachPartACurveByWhatItIsMadeOf() throws {
        let s = try scene(go: "use = \"p\"\nto = \"lean\"\nease = \"out-cubic\"\nsettle = true")
        let base = Curve.power(.cubic, .out)
        XCTAssertEqual(try made(s, "p/stem").ease, base, "metal gives nothing, so it moves by the go's ease")
        XCTAssertEqual(try made(s, "p/bough").ease, base, "a part is made of what the part above it is")
        XCTAssertEqual(try made(s, "p/urn").ease, base, "a part of no material moves by the go's ease")
        let leaf = try XCTUnwrap(Style.underlayMaterials["leaf"])
        let twig = try XCTUnwrap(try made(s, "p/twig").ease)
        XCTAssertEqual(twig, .settled(base: base, pass: leaf.give, swings: 1 + leaf.ring * Squash.crossings))
        XCTAssertEqual(try made(s, "p/leaf").ease, twig, "a shape is made of what its part is")
        let values = (0...1000).map { twig.value(Double($0) / 1000) }
        XCTAssertGreaterThan(values.max()!, 1.02, "a soft part passes its mark")
        XCTAssertLessThanOrEqual(values.max()!, 1 + leaf.give + 1e-9, "by no more than its pass")
        XCTAssertEqual(twig.value(1), 1, "and ends on it, inside the go's own time")
        XCTAssertEqual(twig.value(0), 0)
        XCTAssertEqual(try made(s, "p/twig").dur, 1, "no part ends later than it did")
        XCTAssertEqual(twig.strikes, [], "a settled curve ends at rest")
    }

    func testSettleWithNoEaseSettlesFromTheMovesOwnCurveAndLeavesARigidPartsEaseUnwritten() throws {
        let s = try scene(go: "use = \"p\"\nto = \"lean\"\nsettle = true")
        XCTAssertNil(try made(s, "p/stem").ease)
        guard case .settled(let base, _, _)? = try made(s, "p/twig").ease else { return XCTFail("not settled") }
        XCTAssertEqual(base, .power(.cubic, .inOut))
    }

    func testAtJauntZeroEveryPartMovesByTheGosEase() throws {
        let s = try scene(go: "use = \"p\"\nto = \"lean\"\nease = \"out-cubic\"\nsettle = true", use: "jaunt = 0")
        XCTAssertEqual(try made(s, "p/twig").ease, .power(.cubic, .out))
    }

    func testASettleCrossesTrueAsItsMaterialRings() {
        func crossings(ring: Double) -> Int {
            guard case .settled(_, _, let swings)? = Settle.curve(base: .linear, give: 0.2, ring: ring, jaunt: 1) else { return -1 }
            // The swing the curve lays over its base's end, from when it begins to the go's end.
            let v = (1..<2000).map { Settle.swing(Double($0) / 2000, swings: swings) }
            return zip(v, v.dropFirst()).filter { ($0 > 0) != ($1 > 0) }.count
        }
        XCTAssertEqual(crossings(ring: 0), 0, "a dead material passes and comes back once")
        XCTAssertEqual(crossings(ring: 1), 4, "a ringing one crosses true four times")
        XCTAssertNil(Settle.curve(base: .linear, give: 0, ring: 1, jaunt: 1))
        XCTAssertNil(Settle.curve(base: .linear, give: 0.2, ring: 1, jaunt: 0))
        XCTAssertEqual(Settle.curve(base: .linear, give: 0.25, ring: 0, jaunt: 2), .settled(base: .linear, pass: Settle.cap, swings: 1))
    }

    func testTheKeysAreRefusedWhereTheySayNothing() {
        var said = refusal("to = \"rest\"\norder = \"rig\"")
        XCTAssertTrue(said.contains("go[0].order`") && said.contains("with `use`"), said)
        said = refusal("to = \"rest\"\nsettle = true")
        XCTAssertTrue(said.contains("go[0].settle`") && said.contains("with `use`"), said)
        said = refusal("to = \"rest\"\nlead = \"stem\"")
        XCTAssertTrue(said.contains("go[0].lead`") && said.contains("with `use`"), said)
        said = refusal("use = \"p\"\nto = \"lean\"\norder = \"file\"")
        XCTAssertTrue(said.contains("go[0].order`") && said.contains("\"rig\"") && said.contains("file"), said)
        said = refusal("use = \"p\"\nto = \"lean\"\norder = \"rig\"\nlead = \"root\"")
        XCTAssertTrue(said.contains("go[0].lead`") && said.contains("no part") && said.contains("bough, stem, twig, urn"), said)
        said = refusal("use = \"p\"\nto = \"lean\"\nlead = \"stem\"")
        XCTAssertTrue(said.contains("go[0].lead`") && said.contains("order"), said)
        said = refusal("use = \"p\"\nto = \"lean\"\nsettle = 1")
        XCTAssertTrue(said.contains("go[0].settle`") && said.contains("true or false"), said)
    }
}
