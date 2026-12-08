import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// `floor` on a use of a member in depth: each form slid along the light onto the floor's plane, a limb with its
/// widths, a ball as the ellipse a sphere casts and a block as the hull of its corners, the light raised to no less
/// than 30° over the floor, filled in the floor's shade, cut to the floor, and kept while a camera moves.
final class FormShadowTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-form-shadow-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String, props: [String: String]) throws -> Scene {
        for (member, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(member).toml"))
        }
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        return try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
    }

    /// A use of `member` at the frame's middle standing on a floor that covers the frame (`floor` its place and size),
    /// under a light from `from` (none: the default).
    func movie(_ member: String, from: String?, floor: String = "at = [200, 200]\nsize = [400, 400]") -> String {
        """
        size = [400, 400]
        end = 1

        [style]
        name = "neomod"

        [light]
        sky = "#b9dfea"
        \(from.map { "from = \($0)" } ?? "")

        [[shape]]
        kind = "rect"
        id = "ground"
        radius = 0
        \(floor)
        color = "#e0b07a"

        [[shape]]
        cast-member = "\(member)"
        id = "f"
        at = [200, 200]
        floor = "ground"
        """
    }

    let ball = """
    about = "A ball in depth, 40 px before its use."

    [group.body]
    joint = [0, 0, 0]

    [[shape]]
    in = "body"
    id = "ball"
    kind = "ball"
    at = [0, 0, 40]
    radius = 30
    color = "#ff0000"
    """

    let block = """
    about = "A block in depth about its use."

    [group.body]
    joint = [0, 0, 0]

    [[shape]]
    in = "body"
    id = "box"
    kind = "block"
    size = [80, 40, 30]
    color = "blue"
    """

    /// An arm in depth whose lower joint is `lower`, a limb between its joints.
    func arm(_ lower: String) -> String {
        """
        about = "An arm in depth."

        [group.upper]
        joint = [0, 0, 0]

        [group.lower]
        in = "upper"
        joint = \(lower)

        [[shape]]
        in = "upper"
        id = "arm"
        kind = "limb"
        from = "upper"
        to = "lower"
        width = [20, 12]
        color = "blue"
        """
    }

    /// The box of the shadow `s`'s one owner casts at `t`.
    func shadowBox(_ s: Scene, at t: Double = 0, line: UInt = #line) throws -> CGRect {
        let o = try XCTUnwrap(s.contactOwners.first, line: line)
        return try XCTUnwrap(s.contact(o, at: t), "no shadow", line: line).path.boundingBoxOfPath
    }

    func assertBox(_ box: CGRect, _ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, line: UInt = #line) {
        for (got, want) in [(box.minX, x0), (box.minY, y0), (box.maxX, x1), (box.maxY, y1)] {
            XCTAssertEqual(Double(got), want, accuracy: 0.5, "\(box)", line: line)
        }
    }

    func testABallCastsTheEllipseASphereDoes() throws {
        // Straight on, its shadow is its own circle; at 45° it slides 40 px away from the light and is longer along
        // the light's way by one over the rise.
        assertBox(try shadowBox(try scene(movie("ball", from: "[0, 0, 1]"), props: ["ball": ball])), 170, 170, 230, 230)
        let long = 30 / sin(Double.pi / 4)
        assertBox(try shadowBox(try scene(movie("ball", from: "[1, 0, 1]"), props: ["ball": ball])), 160 - long, 170, 160 + long, 230)
    }

    func testABlockCastsTheHullOfItsCorners() throws {
        assertBox(try shadowBox(try scene(movie("block", from: "[0, 0, 1]"), props: ["block": block])), 160, 180, 240, 220)
        // Its front face slides 15 px from the light and its back face 15 px toward it.
        assertBox(try shadowBox(try scene(movie("block", from: "[1, 0, 1]"), props: ["block": block])), 145, 180, 255, 220)
    }

    func testALimbsShadowKeepsItsWidths() throws {
        // A limb leaning 30 px toward the viewer casts, at 45°, the very outline of the same limb leaning 30 px across.
        let leaning = try shadowBox(try scene(movie("arm", from: "[1, 0, 1]"), props: ["arm": arm("[0, -60, 30]")]))
        let across = try scene(movie("arm", from: "[0, 0, 1]"), props: ["arm": arm("[-30, -60, 0]")])
        let flat = try shadowBox(across)
        XCTAssertEqual(leaning.minX, flat.minX, accuracy: 0.5)
        XCTAssertEqual(leaning.maxX, flat.maxX, accuracy: 0.5)
        XCTAssertEqual(leaning.minY, flat.minY, accuracy: 0.5)
        XCTAssertEqual(leaning.maxY, flat.maxY, accuracy: 0.5)
        // And that is the limb as drawn, its widths kept: 20 px across at its upper end.
        let n = try XCTUnwrap(across.actors.indices.first { across.formPlaces[$0] != nil })
        let p = try XCTUnwrap(across.framePose(across.actors[n], 0)).0
        let drawn = try XCTUnwrap(across.formDrawn(n, p, at: 0, lens: across.formLens(at: 0)))
        var m = drawn.transform
        let outline = try XCTUnwrap((drawn.shape as? Outlined)?.outline(w: drawn.w, h: drawn.h).copy(using: &m)).boundingBoxOfPath
        XCTAssertEqual(flat.minX, outline.minX, accuracy: 0.5)
        XCTAssertEqual(flat.maxY, outline.maxY, accuracy: 0.5)
    }

    func testALowLightRisesTo30Degrees() throws {
        // A light 6° over the floor casts as one at 30° with its way across the floor kept.
        let low = try shadowBox(try scene(movie("ball", from: "[1, 0, 0.1]"), props: ["ball": ball]))
        let risen = try shadowBox(try scene(movie("ball", from: "[1, 0, \(tan(Double.pi / 6))]"), props: ["ball": ball]))
        XCTAssertEqual(low.minX, risen.minX, accuracy: 0.01)
        XCTAssertEqual(low.maxX, risen.maxX, accuracy: 0.01)
        // The default light over a level floor is raised to 30°, its way across the floor kept.
        let up = Direction3(0, 1, 0), from = Direction3(SceneLight.defaultFrom)
        let (light, normal) = try XCTUnwrap(Scene.castingLight(from, normal: up))
        XCTAssertEqual(light.dot(normal), sin(Double.pi / 6), accuracy: 1e-9)
        XCTAssertEqual(light.x / light.z, from.x / from.z, accuracy: 1e-9)
        // One higher than 30° is honored exactly, at 45° as at nearly overhead, and a floor's normal is taken on the
        // light's side.
        let raking = try shadowBox(try scene(movie("ball", from: "[1, 0, 1]"), props: ["ball": ball]))
        XCTAssertEqual(Double(raking.maxX - raking.minX), 2 * 30 / sin(Double.pi / 4), accuracy: 0.5)
        let high = try XCTUnwrap(Direction3(0.2, 0.9, 0.1).unit)
        let (kept, side) = try XCTUnwrap(Scene.castingLight(high, normal: Direction3(0, -1, 0)))
        XCTAssertEqual(kept.vector, high.vector)
        XCTAssertEqual(side.vector, up.vector)
    }

    func testTheShadowIsTheFloorsShadeOnTheFloorAndCutToIt() throws {
        let s = try scene(movie("ball", from: "[1, 0, 1]"), props: ["ball": ball])
        let image = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        func pixel(_ x: Int, _ y: Int) -> [UInt8] { let i = (y * image.width + x) * 4; return Array(image.bytes[i..<i + 3]) }
        func near(_ a: [UInt8], _ hex: String) -> Bool {
            guard let (rgb, _) = Shade.parse(hex) else { return false }
            return zip(a, [rgb.x, rgb.y, rgb.z].map { Int(($0 * 255).rounded()) }).allSatisfy { abs(Int($0) - $1) <= 3 }
        }
        let ink = try XCTUnwrap(s.groups.first { $0.floor != nil }?.contactInk)
        // Inside its shadow and clear of the ball, the floor's shade; past it, the floor.
        XCTAssertTrue(near(pixel(130, 200), ink), "\(pixel(130, 200)) is not \(ink)")
        XCTAssertTrue(near(pixel(110, 200), "#e0b07a"), "\(pixel(110, 200))")
        // On a floor that covers the frame's lower half alone, the shadow is cut at the floor's edge.
        let half = try scene(movie("ball", from: "[1, 0, 1]", floor: "at = [200, 300]\nsize = [400, 200]"), props: ["ball": ball])
        XCTAssertEqual(try shadowBox(half).minY, 200, accuracy: 0.5)
    }

    func testAFlatThingKeepsItsEllipse() throws {
        let s = try scene(movie("disc", from: "[1, 0, 1]"), props: ["disc": "about = \"A disc.\"\n\n[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [120, 120]\ncolor = \"blue\"\n"])
        let box = try shadowBox(s)
        // The contact ellipse: a fifth as deep as its width.
        XCTAssertLessThan(box.height, box.width / 3, "\(box)")
    }

    /// The mesh fixture's egg standing 100 px before a floor in the picture plane, in the middle of a frame 600 wide,
    /// under a light from `from`, its floor `floor`.
    func eggMovie(from: String, floor: String = "at = [300, 200]\nsize = [600, 400]") -> String {
        movie("egg", from: from, floor: floor)
            .replacingOccurrences(of: "size = [400, 400]\nend", with: "size = [600, 400]\nend")
            .replacingOccurrences(of: "at = [200, 200]\nfloor", with: "at = [300, 200]\ndepth = -100\nfloor")
    }

    var egg: String {
        get throws {
            let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/mesh/props")
            return try String(contentsOf: folder.appendingPathComponent("egg.toml"), encoding: .utf8)
        }
    }

    /// Every mesh's shadow of the scene's one owner at `t`, its vertices in the floor's frame coordinates and their
    /// height over the floor's plane, the picture plane.
    func meshShadowPoints(_ s: Scene, at t: Double = 0, line: UInt = #line) throws -> [(x: Double, y: Double, z: Double)] {
        let o = try XCTUnwrap(s.contactOwners.first, line: line)
        let m = try XCTUnwrap(s.meshShadows(o, at: t), "no mesh shadow", line: line)
        let toFrame = try XCTUnwrap(Transform3.frame(height: s.env.height).inverse)
        return m.shadows.flatMap { shadow in
            shadow.mesh.positions.map { v -> (x: Double, y: Double, z: Double) in
                let p = (toFrame * shadow.world).moved(Point3(Double(v.x), Double(v.y), Double(v.z)))
                return (p.x, p.y, p.vector.z)
            }
        }
    }

    func testAMeshCastsItselfOnTheFloor() throws {
        // Straight on, the egg, its locks among it, lies on the floor as its own outline: its widest ring 180 across
        // about its use, its foot 110 below it and its locks above its crown, every point a quarter px over the floor.
        let straight = try meshShadowPoints(try scene(eggMovie(from: "[0, 0, 1]"), props: ["egg": try egg]))
        XCTAssertEqual(straight.map(\.x).min()!, 210, accuracy: 1)
        XCTAssertEqual(straight.map(\.x).max()!, 390, accuracy: 1)
        XCTAssertEqual(straight.map(\.y).max()!, 310, accuracy: 0.5)
        XCTAssertLessThan(straight.map(\.y).min()!, 90)
        for p in straight { XCTAssertEqual(p.z, ContactShadow.meshLift, accuracy: 0.25) }
        // At 45° each point slides away from the light by its height over the floor, so its middle stands 100 to the
        // left and its widest ring, 180 across and 170 deep, reaches √(90² + 85²) either side of it.
        let raking = try meshShadowPoints(try scene(eggMovie(from: "[1, 0, 1]"), props: ["egg": try egg]))
        let reach = (90.0 * 90 + 85 * 85).squareRoot()
        XCTAssertEqual(raking.map(\.x).min()!, 200 - reach, accuracy: 3)
        XCTAssertEqual(raking.map(\.x).max()!, 200 + reach, accuracy: 3)
        XCTAssertEqual(raking.map(\.y).max()!, 310, accuracy: 0.5)
        for p in raking { XCTAssertEqual(p.z, ContactShadow.meshLift, accuracy: 0.25) }
    }

    func testAMeshsShadowIsTheFloorsShadeCutToTheFloor() throws {
        let s = try scene(eggMovie(from: "[1, 0, 1]"), props: ["egg": try egg])
        let ink = try XCTUnwrap(s.groups.first { $0.floor != nil }?.contactInk)
        func pixels(_ s: Scene) throws -> (Int, Int) -> [UInt8] {
            let image = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
            return { x, y in let i = (y * image.width + x) * 4; return Array(image.bytes[i..<i + 3]) }
        }
        func near(_ a: [UInt8], _ hex: String) -> Bool {
            guard let (rgb, _) = Shade.parse(hex) else { return false }
            return zip(a, [rgb.x, rgb.y, rgb.z].map { Int(($0 * 255).rounded()) }).allSatisfy { abs(Int($0) - $1) <= 3 }
        }
        // Left of the egg, inside its shadow, the floor's shade; farther left, past it, the floor.
        let whole = try pixels(s)
        XCTAssertTrue(near(whole(130, 200), ink), "\(whole(130, 200)) is not \(ink)")
        XCTAssertTrue(near(whole(40, 200), "#e0b07a"), "\(whole(40, 200))")
        // On a floor that covers the frame's lower half alone, the shadow stops at the floor's edge.
        let half = try pixels(try scene(eggMovie(from: "[1, 0, 1]", floor: "at = [300, 300]\nsize = [600, 200]"), props: ["egg": try egg]))
        XCTAssertTrue(near(half(130, 240), ink), "\(half(130, 240)) is not \(ink)")
        XCTAssertFalse(near(half(130, 170), ink), "\(half(130, 170)) is the shadow past the floor")
    }

    /// The depth mannequin standing on the box set's floor, still, as the camera pushes in and back.
    func testAStillFiguresShadowIsKeptAsTheCameraMoves() throws {
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/skeleton/props")
        var props: [String: String] = [:]
        for name in ["room", "skeleton-figure"] {
            props[name] = try String(contentsOf: fixture.appendingPathComponent("\(name).toml"), encoding: .utf8)
        }
        let s = try scene("""
            size = [640, 360]
            fps = 30
            end = 4

            [style]
            name = "neomod"

            [light]
            sky = "#b9dfea"

            [camera]
            view = "room.wide"

            [[shape]]
            cast-member = "room"
            id = "room"
            at = [320, 180]

            [[shape]]
            kind = "route"
            id = "walk"
            through = [[180, 0, -700], [620, 0, -700]]

            [[shape]]
            cast-member = "skeleton-figure"
            id = "man"
            route = "walk"
            travel = 100
            floor = "room/floor"

            [[go]]
            view = "room.close"
            at = 1
            dur = 2
            """, props: props)
        let o = try XCTUnwrap(s.contactOwners.first)
        let settle = try XCTUnwrap(s.contactSettle(o), "a still figure's shadow is kept")
        XCTAssertLessThan(settle, 1)
        // Worked out at two moments of the push, it is one outline on the floor.
        let a = try XCTUnwrap(s.workedContact(o, at: 1.2)), b = try XCTUnwrap(s.workedContact(o, at: 2.5))
        XCTAssertFalse(a.path.isEmpty)
        XCTAssertEqual(a.path.boundingBoxOfPath, b.path.boundingBoxOfPath)
        // And a warm picture as the camera moves works none out.
        _ = try s.image(at: 1.5, scale: 1, ground: true)
        let worked = try ContactCount.counting { _ = try s.image(at: 2.0, scale: 1, ground: true) }
        XCTAssertEqual(worked, 0)
    }
}
