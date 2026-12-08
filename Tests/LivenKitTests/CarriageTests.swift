import XCTest
@testable import LivenKit

/// The six behaviors of carriage, each by number on a disc, a group or a sprite moved by its acts: what each gives at
/// `jaunt` 0 and on `metal`, which way each turns or deforms as its thing speeds, slows, stops and lands, and that a
/// chain of them stirs only while its thing moves and for its settle after. The look of their numbers is the reel's.
final class CarriageTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-carriage-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func load(_ text: String) throws -> Drawing {
        try loadDrawing(text: text, at: scratch.appendingPathComponent("m-\(UUID().uuidString).liven"))
    }

    func head(jaunt: Double = 1, end: Double = 3) -> String {
        "size = [1400, 1000]\nfps = 30\nend = \(end)\njaunt = \(jaunt)\n[style]\nname = \"neomod\"\n"
    }

    /// 900 px right in 2 s, speeding up and then slowing down.
    let across = "move = { at = 0, dur = 2, to = [1300, 500], ease = \"in-out-cubic\" }"

    func disc(_ keys: String, at: String = "[400, 500]", size: Int = 40) -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"disc\"\ncolor = \"blue\"\nat = \(at)\nsize = \(size)\n\(keys)\n"
    }

    /// Every number a run gives, a point's two in turn, frame by frame.
    func numbers(_ d: Drawing, _ name: String, _ key: String, file: StaticString = #filePath, line: UInt = #line) throws -> [[Double]] {
        let run = try XCTUnwrap(d.run(of: .named(name), key: key), "\(name) \(key)", file: file, line: line)
        return run.values.map { v -> [Double] in
            switch v {
            case .number(let n)?: return [n]
            case .point(let x, let y)?: return [x, y]
            default: return []
            }
        }
    }

    func tilts(_ d: Drawing, _ name: String = "disc") throws -> [Double] {
        try numbers(d, name, "tilt").map { $0.first ?? .nan }
    }

    func time(_ k: Int) -> Double { Double(k) / 30 }

    // MARK: - At jaunt 0, and on metal

    func testAtJauntZeroEachGivesExactlyItsPose() throws {
        let writes = ["lean": ["tilt"], "stretch": ["scale", "skew"], "settle": ["skew"], "roll": ["tilt"], "face": ["tilt"]]
        let plain = try load(head(jaunt: 0) + disc(across + "\nmaterial = \"jelly\""))
        for (name, keys) in writes {
            let carried = try load(head(jaunt: 0) + disc(across + "\nmaterial = \"jelly\"\nbehave = \"\(name)\""))
            for key in keys {
                XCTAssertEqual(try numbers(carried, "disc", key), try numbers(plain, "disc", key), "\(name) \(key)")
            }
        }
        // Metal gives nothing, so it neither stretches nor carries on, at any jaunt.
        let metal = try load(head() + disc(across + "\nmaterial = \"metal\""))
        for (name, keys) in ["stretch": ["scale", "skew"], "settle": ["skew"]] {
            let carried = try load(head() + disc(across + "\nmaterial = \"metal\"\nbehave = \"\(name)\""))
            for key in keys {
                XCTAssertEqual(try numbers(carried, "disc", key), try numbers(metal, "disc", key), "\(name) \(key) on metal")
            }
        }
        // A sprite's parts at jaunt 0 stand as they would.
        let sprite = "\n[[shape]]\ncast-member = \"gal\"\nid = \"gal\"\nat = [400, 700]\nsize = 400\n" + across.replacingOccurrences(of: "500]", with: "700]")
        let still = try load(head(jaunt: 0) + sprite)
        let trailing = try load(head(jaunt: 0) + sprite + "\nbehave = \"trail\"\n")
        for part in ["head", "arm-left", "hand-right"] {
            XCTAssertEqual(try tilts(trailing, "gal/\(part)"), try tilts(still, "gal/\(part)"), part)
        }
    }

    // MARK: - lean

    func testLeanTipsTowardItsChangeOfSpeed() throws {
        let d = try load(head() + disc(across + "\nbehave = \"lean\""))
        let tilt = try tilts(d)
        XCTAssertTrue(tilt.allSatisfy { abs($0) <= 15 + 1e-9 })
        for k in 3...27 { XCTAssertGreaterThan(tilt[k], 0, "speeding up right at \(time(k)) s") }
        for k in 33...57 { XCTAssertLessThan(tilt[k], 0, "slowing down at \(time(k)) s") }
        XCTAssertEqual(tilt[80], 0, "at rest")
        // A heavier thing leans further.
        let metal = try tilts(try load(head() + disc(across + "\nmaterial = \"metal\"\nbehave = \"lean\"")))
        XCTAssertGreaterThan(metal[15], tilt[15])
    }

    // MARK: - stretch

    func testStretchLengthensAlongItsWayKeepingItsArea() throws {
        let d = try load(head() + disc(across + "\nmaterial = \"jelly\"\nbehave = \"stretch\""))
        let scale = try numbers(d, "disc", "scale"), skew = try numbers(d, "disc", "skew")
        let mid = 30
        XCTAssertGreaterThan(scale[mid][0], 1.01)
        XCTAssertLessThan(scale[mid][1], 1)
        XCTAssertEqual(scale[mid][0] * scale[mid][1], 1, accuracy: 1e-9)
        XCTAssertEqual(skew[mid][0], 0, accuracy: 1e-9)
        XCTAssertEqual(skew[mid][1], 0, accuracy: 1e-9)
        XCTAssertEqual(scale[80], [1, 1], "still, it stands as it is")
    }

    /// Moving down and right, the drawn deformation `K(skew) · S(scale)` is a stretch along that way: symmetric, its
    /// two diagonal entries equal, its area kept, longer along the diagonal than across it.
    func testStretchOnADiagonalIsAStretchAlongIt() throws {
        let d = try load(head() + disc("move = { at = 0, dur = 2, to = [1000, 900], ease = \"in-out-cubic\" }\nmaterial = \"jelly\"\nbehave = \"stretch\"", at: "[400, 300]"))
        let scale = try numbers(d, "disc", "scale")[30], skew = try numbers(d, "disc", "skew")[30]
        let m11 = scale[0], m22 = scale[1]
        let m12 = tan(skew[0] * .pi / 180) * m22, m21 = tan(skew[1] * .pi / 180) * m11
        XCTAssertEqual(m11, m22, accuracy: 1e-9)
        XCTAssertEqual(m12, m21, accuracy: 1e-9)
        XCTAssertEqual(m11 * m22 - m12 * m21, 1, accuracy: 1e-9)
        XCTAssertGreaterThan(m12, 0.01, "longer down and to the right")
    }

    func testStretchFlattensALandingAlongItsFall() throws {
        let d = try load(head() + disc("fly = { land = 1, from = [0, -600], flight = 0.5, ease = \"in-cubic\" }\nmaterial = \"jelly\"\nbehave = \"stretch\""))
        let landed = try numbers(d, "disc", "scale")[31]
        XCTAssertLessThan(landed[1], 1, "shorter along its fall")
        XCTAssertGreaterThan(landed[0], 1, "wider across it")
    }

    // MARK: - settle

    func testSettleCarriesOnPastAStopAndSwaysBack() throws {
        let d = try load(head() + disc("fly = { land = 1, from = [-600, 0], flight = 0.5, ease = \"in-cubic\" }\nmaterial = \"jelly\"\nbehave = \"settle\""))
        // Before its flight it is not drawn.
        let skew = try numbers(d, "disc", "skew").map { $0.first ?? .nan }
        XCTAssertGreaterThan(skew[27], 0, "speeding up, its top drags back")
        XCTAssertLessThan(skew[31], 0, "its top carries on to the right")
        XCTAssertTrue((31...54).contains { skew[$0] > 0 }, "and crosses back past true within 0.8 s")
        XCTAssertEqual(skew[80], 0, "and is true once settled")
    }

    // MARK: - trail

    func testTrailTurnsEachPartAgainstTheMotion() throws {
        let sprite = "\n[[shape]]\ncast-member = \"gal\"\nid = \"gal\"\nat = [400, 700]\nsize = 400\nmove = { at = 0, dur = 2, to = [1300, 700], ease = \"in-out-cubic\" }\n"
        let still = try load(head() + sprite)
        let trailing = try load(head() + sprite + "behave = \"trail\"\n")
        let k = 15
        XCTAssertLessThan(try tilts(trailing, "gal/head")[k], try tilts(still, "gal/head")[k], "its head, above its joint, lags")
        XCTAssertGreaterThan(try tilts(trailing, "gal/arm-left")[k], try tilts(still, "gal/arm-left")[k], "its hand, below its joint, lags")
        // A part whose own jaunt is 0 stands as it would.
        let props = scratch.appendingPathComponent("props")
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        var gal = try XCTUnwrap(BuiltInCastMembers.text("gal"))
        let headTable = try XCTUnwrap(gal.range(of: "[group.head]\n"))
        gal.insert(contentsOf: "jaunt = 0\n", at: headTable.upperBound)
        try gal.write(to: props.appendingPathComponent("gal.toml"), atomically: true, encoding: .utf8)
        let calm = try load(head() + sprite + "behave = \"trail\"\n")
        XCTAssertEqual(try tilts(calm, "gal/head"), try tilts(still, "gal/head"), "a part at jaunt 0")
        XCTAssertNotEqual(try tilts(calm, "gal/arm-left"), try tilts(still, "gal/arm-left"))
        XCTAssertThrowsError(try load(head() + disc(across + "\nbehave = \"trail\""))) { error in
            XCTAssertTrue("\(error)".contains("moves a sprite's parts: put it on a sprite"), "\(error)")
        }
    }

    /// Each part's `carry` reads 49 moments, each posing the parts above it, whose own `carry` reads 49 more: kept by
    /// moment for the scene, a person's whole rig trailing over 300 frames costs a few seconds and not minutes.
    func testTrailOnAWholeRigStaysCheap() throws {
        let text = head(end: 10) + "\n[[shape]]\ncast-member = \"gal\"\nid = \"gal\"\nat = [200, 700]\nsize = 400\n"
            + "move = [{ at = 0, dur = 4, to = [1200, 700], ease = \"in-out-cubic\" }, { at = 5, dur = 4, to = [200, 700], ease = \"in-out-cubic\" }]\n"
            + "behave = \"trail\"\n"
        let (d, seconds) = try cpuSeconds { try load(text) }
        XCTAssertNotNil(d.run(of: .named("gal/hand-left"), key: "tilt"))
        // About three seconds alone; the bound is set well over that, against a cost that grows by its order.
        XCTAssertLessThan(seconds, 20, "a whole rig trailing over 300 frames")
    }

    // MARK: - roll

    func testRollTurnsAsFarAsItRolls() throws {
        let rolling = "move = { at = 0, dur = 2, to = [\(400 + 100 * Double.pi), 500], ease = \"in-out-cubic\" }\nbehave = \"roll\""
        for jaunt in [1.0, 2.0] {
            let tilt = try tilts(try load(head(jaunt: jaunt) + disc(rolling, size: 100)))
            XCTAssertEqual(tilt[0], 0, accuracy: 1e-9)
            XCTAssertEqual(tilt[80], 360, accuracy: 1e-6, "a whole turn at jaunt \(jaunt)")
        }
    }

    // MARK: - face

    func testFaceTipsItsNoseByItsClimbAndEasesBack() throws {
        let rightDown = try tilts(try load(head() + disc("move = { at = 0, dur = 2, to = [1000, 800], ease = \"in-out-cubic\" }\nbehave = \"face\"", at: "[200, 200]")))
        let leftDown = try tilts(try load(head() + disc("move = { at = 0, dur = 2, to = [200, 800], ease = \"in-out-cubic\" }\nbehave = \"face\"", at: "[1000, 200]")))
        XCTAssertGreaterThan(rightDown[30], 0, "going right and down, its nose down")
        XCTAssertLessThan(leftDown[30], 0, "going left and down, its nose down the other way")
        XCTAssertTrue((rightDown + leftDown).allSatisfy { abs($0) <= 90 + 1e-9 }, "never past upright")
        XCTAssertEqual(rightDown[80], 0, "still, back to its own tilt")
        XCTAssertEqual(leftDown[80], 0)
    }

    // MARK: - A chain

    func testAChainOfCarriageStirsOnlyWhileItMovesAndSettles() throws {
        let text = head(end: 4) + "\n[group.cart]\nat = [400, 500]\nmaterial = \"jelly\"\n"
            + "move = { at = 0, dur = 2, to = [1300, 500], ease = \"in-out-cubic\" }\nbehave = [\"lean\", \"stretch\", \"settle\"]\n"
            + "\n[[shape]]\nkind = \"rect\"\nin = \"cart\"\ncolor = \"blue\"\nat = [0, -40]\nsize = [120, 80]\n"
        let d = try load(text)
        let keys = d.frameKeys
        XCTAssertEqual(keys.count, 121)
        let settled = Int((2.85 * 30).rounded(.up))
        XCTAssertEqual(Set(keys[settled...]).count, 1, "every frame past its settle is one quiet span")
        XCTAssertGreaterThan(Set(keys[..<60]).count, 30, "it moves before")
    }
}
