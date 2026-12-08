import XCTest
@testable import LivenKit

/// A thing with `floor` stands on that shape with one contact shadow: an ellipse as wide as the thing and a fifth of
/// that deep at the bottom of its box, leaning away from the light, laid on the floor in the floor's own shade, drawn
/// just before the thing and never under a use's label.
final class ContactShadowTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-contact-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func picture(_ s: Scene) throws -> LookBitmap {
        try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
    }

    func pixel(_ b: LookBitmap, _ p: (Double, Double)) -> [UInt8] {
        let i = (Int(p.1) * b.width + Int(p.0)) * 4
        return Array(b.bytes[i..<i + 4])
    }

    func near(_ a: [UInt8], _ hex: String) -> Bool {
        guard let (rgb, _) = Shade.parse(hex) else { return false }
        let want = [rgb.x, rgb.y, rgb.z].map { Int(($0 * 255).rounded()) }
        return zip(a.prefix(3), want).allSatisfy { abs(Int($0) - $1) <= 3 }
    }

    let head = "size = [600, 800]\n[style]\nname = \"neomod\"\n"
    let light = "[light]\nsky = \"#b9dfea\"\n"
    let floor = "[[shape]]\nkind = \"rect\"\nid = \"floor\"\nradius = 0\nat = [300, 600]\nsize = [600, 400]\ncolor = \"#e0b07a\"\n"

    func block(_ extra: String = "") -> String {
        "[[shape]]\nkind = \"rect\"\nid = \"block\"\nradius = 0\nat = [300, 400]\nsize = [100, 200]\ncolor = \"red\"\nfloor = \"floor\"\n" + extra
    }

    func testTheShadowIsAnEllipseAtTheBoxsFootLeaningAwayFromTheLight() throws {
        let s = try scene(head + light + floor + block())
        let shade = try Shade.of("#e0b07a", depth: 1, style: s.env.style)
        XCTAssertLessThanOrEqual(try XCTUnwrap(Shade.distance(shade, "#af895e")), 0.02)
        let c = try XCTUnwrap(s.contact(.shape(1), at: 0))
        let box = c.path.boundingBoxOfPath
        // A 100 by 200 block stands on all of its width: 100, and a fifth of its 200 more, a fifth of that deep,
        // leaning a quarter of it away from the light.
        XCTAssertEqual(box.width, 140, accuracy: 0.5)
        XCTAssertEqual(box.height, 28, accuracy: 0.5)
        XCTAssertEqual(box.midX, 300 + 0.894427 * 35, accuracy: 0.5)
        XCTAssertEqual(box.midY, 500, accuracy: 0.5)
        let b = try picture(s)
        XCTAssertTrue(near(pixel(b, (322, 505)), shade), "the ellipse's middle, below the block")
        XCTAssertTrue(near(pixel(b, (322, 520)), "#e0b07a"), "below the ellipse")
        XCTAssertTrue(near(pixel(b, (410, 505)), "#e0b07a"), "past its end")
        XCTAssertTrue(near(pixel(b, (322, 450)), try s.env.style.hex("red")), "the block over it")
    }

    func testItLeansAwayFromTheLightWhereverItComesFrom() throws {
        let s = try scene(head + "[light]\nsky = \"#b9dfea\"\nfrom = [0.3, 0.15, 0.8]\n" + floor + block())
        let box = try XCTUnwrap(s.contact(.shape(1), at: 0)).path.boundingBoxOfPath
        XCTAssertEqual(box.midX, 300 - 0.894427 * 35, accuracy: 0.5)
    }

    /// The use's group, by its cast member.
    func use(_ s: Scene) throws -> Int { try XCTUnwrap(s.groups.indices.first { s.groups[$0].castMember != nil && s.groups[$0].parent == nil }) }

    func testAUseHasOneShadowAtItsFeetAndNoneUnderItsLabel() throws {
        let lock = "[[shape]]\ncast-member = \"lock\"\nat = [300, 300]\nsize = 240\nlabel = true\nfloor = \"floor\"\n"
        let s = try scene(head + light + floor + lock)
        XCTAssertEqual(s.contactOwners.count, 1)
        XCTAssertEqual(s.contactStarts.values.map(\.count).reduce(0, +), 1)
        let g = try use(s)
        let label = try XCTUnwrap(s.actors.indices.first { s.actors[$0].isLabel && s.isUnder($0, group: g) })
        var feet = CGRect.null, boxes: [CGRect] = []
        for n in s.contactShapes(.group(g)) {
            var b = try XCTUnwrap(s.frameOutline(n, 0)).path.boundingBoxOfPath
            if let c = s.actors[n].clip { b = b.intersection(try XCTUnwrap(s.frameOutline(c, 0)).path.boundingBoxOfPath) }
            if b.isNull { continue }
            feet = feet.union(b); boxes.append(b)
        }
        // Its footprint, what it draws in its lowest quarter, and a fifth of its height more.
        let band = CGRect(x: feet.minX, y: feet.maxY - feet.height / 4, width: feet.width, height: feet.height / 4)
        let footprint = boxes.reduce(CGRect.null) { $0.union($1.intersection(band)) }
        XCTAssertFalse(s.contactShapes(.group(g)).contains(label))
        let shadow = try XCTUnwrap(s.contact(.group(g), at: 0)).path.boundingBoxOfPath
        // Its middle at the feet: the floor's edge may cut its top, so its bottom is read, half its depth below.
        let width = footprint.width + 0.2 * feet.height
        XCTAssertEqual(shadow.maxY, feet.maxY + 0.1 * min(width, feet.height), accuracy: 0.5)
        XCTAssertEqual(shadow.width, width, accuracy: 0.5)
        XCTAssertLessThan(shadow.midY, try XCTUnwrap(s.frameOutline(label, 0)).path.boundingBoxOfPath.minY)
    }

    /// A thing wide at its top stands on its foot: a pot under leaves casts the pot's shadow, and a shape drawn inside
    /// a clip counts as far as the clip reaches.
    func testTheShadowIsTheFootprintsNotTheLeaves() throws {
        let pot = "[[shape]]\nkind = \"rect\"\nin = \"plant\"\nradius = 0\nat = [0, 50]\nsize = [100, 100]\ncolor = \"orange\"\n"
        let leaves = "[[shape]]\nkind = \"disc\"\nin = \"plant\"\nat = [0, -100]\nsize = [400, 200]\ncolor = \"green\"\n"
        let plate = "[[shape]]\nkind = \"rect\"\nin = \"plant\"\nid = \"band\"\nradius = 0\nat = [0, 90]\nsize = [100, 20]\ncolor = \"black\"\n[[shape]]\nkind = \"rect\"\nin = \"plant\"\nclip = \"band\"\nradius = 0\nat = [0, 90]\nsize = [500, 20]\ncolor = \"red\"\n"
        let s = try scene(head + light + floor + "[group.plant]\nat = [300, 400]\nfloor = \"floor\"\n" + pot + leaves + plate)
        let g = try XCTUnwrap(s.groups.firstIndex { $0.name == "plant" })
        let shadow = try XCTUnwrap(s.contact(.group(g), at: 0)).path.boundingBoxOfPath
        // The plant stands from 200 to 500: 300 tall, on a foot 100 wide.
        XCTAssertEqual(shadow.width, 100 + 0.2 * 300, accuracy: 0.5)
        XCTAssertEqual(shadow.midY, 500, accuracy: 0.5)
    }

    func testAHiddenUseAndASmallOneHaveNone() throws {
        let hidden = try scene(head + light + floor + "[[shape]]\ncast-member = \"lock\"\nat = [300, 300]\nsize = 240\nhide = true\nfloor = \"floor\"\n")
        XCTAssertTrue(hidden.contactOwners.isEmpty)
        let small = try scene(head + light + floor + "[[shape]]\ncast-member = \"lock\"\nat = [300, 300]\nsize = 60\nfloor = \"floor\"\n")
        XCTAssertEqual(small.contactOwners.count, 1)
        XCTAssertNil(small.contact(.group(try use(small)), at: 0))
    }

    func testUnderAFrameZTheShadowStaysBehindItsThing() throws {
        let group = "[group.pair]\nat = [300, 400]\nfloor = \"floor\"\n"
        let first = "[[shape]]\nkind = \"rect\"\nid = \"front\"\nin = \"pair\"\nat = [0, 0]\nsize = [100, 200]\ncolor = \"red\"\n"
        let second = "[[shape]]\nkind = \"rect\"\nid = \"back\"\nin = \"pair\"\nat = [20, 0]\nsize = [100, 200]\ncolor = \"blue\"\nframe = { z = \"= if t < 5 then -1 else 1\" }\n"
        let s = try scene("end = 10\n" + head + light + floor + group + first + second)
        let order = try XCTUnwrap(s.drawOrder(at: 0))
        let back = 2, front = 1
        XCTAssertLessThan(order.firstIndex(of: back)!, order.firstIndex(of: front)!)
        let starts = s.frameStarts(order).contact
        XCTAssertEqual(starts.keys.sorted(), [back])
        // The shadow is under the block drawn first, so neither block lies under it.
        let b = try picture(s)
        XCTAssertTrue(near(pixel(b, (300, 450)), try s.env.style.hex("red")))
        XCTAssertTrue(near(pixel(b, (360, 450)), try s.env.style.hex("blue")))
    }

    func testTheRefusals() throws {
        func refusal(_ text: String) -> String {
            do { _ = try scene(text); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal(head + floor + block()).contains("under none"))
        XCTAssertTrue(refusal(head + light + floor + block().replacingOccurrences(of: "floor = \"floor\"", with: "floor = \"nope\"")).contains("no shape's `id`"))
        let gradient = floor.replacingOccurrences(of: "color = \"#e0b07a\"", with: "color = { from = \"#000000\", to = \"#ffffff\" }")
        XCTAssertTrue(refusal(head + light + gradient + block()).contains("in a gradient"))
    }

    /// A block that drops onto its floor and rests, having landed, given and stilled well before 2 s, and a disc
    /// resting on it from the start.
    var dropping: String {
        "end = 3\n" + head + light + floor + block("enter = { move = \"drop\", at = 0, dur = 0.5 }\n")
            + "[[shape]]\nkind = \"disc\"\nat = [100, 450]\nsize = [80, 80]\ncolor = \"blue\"\nfloor = \"floor\"\n"
    }

    func testARestingContactIsWorkedOutOnce() throws {
        let s = try scene(dropping)
        XCTAssertEqual(s.contactOwners.map { s.contactSettle($0).map { $0 < 2 } }, [true, true], "\(s.contactOwners.map { s.contactSettle($0) })")
        _ = try s.image(at: 2, scale: 1, ground: true)
        var warm: CGImage?
        let worked = try ContactCount.counting { warm = try s.image(at: 2.5, scale: 1, ground: true) }
        XCTAssertEqual(worked, 0, "a warm picture of resting things works no contact out")
        // While the block drops its contact follows it, worked out in the picture.
        let dropping = try ContactCount.counting { _ = try s.image(at: 0.2, scale: 1, ground: true) }
        XCTAssertGreaterThanOrEqual(dropping, 1)
        // And the kept picture is the one worked out afresh.
        let fresh = try scene(self.dropping)
        fresh.dropRestPoses()
        let afresh = try LookBitmap(try fresh.image(at: 2.5, scale: 1, ground: true))
        XCTAssertTrue(LookComparison.compare(try LookBitmap(try XCTUnwrap(warm)), afresh).passes)
    }

    func testABillboardsShadowStaysWhereItStandsAsTheCameraMoves() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples/camera-push.liven")
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let o = try XCTUnwrap(s.contactOwners.first)
        // Worked out afresh at two moments of the push, the shadow is the same outline on the floor.
        let a = try XCTUnwrap(s.workedContact(o, at: 1.2)), b = try XCTUnwrap(s.workedContact(o, at: 3.0))
        XCTAssertEqual(a.path, b.path)
        XCTAssertEqual(a.on, b.on)
    }
}
