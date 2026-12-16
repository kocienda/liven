import XCTest
import LivenEngine
@testable import LivenKit

/// A set: a cast member's marks a sprite stands on, its views a camera takes, and its haze, which gives far things
/// the sky's tone.
final class SetTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-sets-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        try Data(room().utf8).write(to: scratch.appendingPathComponent("props/room.toml"))
        try Data(room(haze: true).utf8).write(to: scratch.appendingPathComponent("props/hazy.toml"))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// A room with two marks and two views, written out of order so the file's order is not the names'.
    func room(haze: Bool = false) -> String {
        """
        about = "a room"

        [[shape]]
        kind = "rect"
        at = [0, 0]
        size = [40, 30]
        color = "blue"

        [mark.door]
        at = [-100, 50, -200]

        [mark.chair]
        at = [100, 0, 0]

        [view.wide]
        at = [0, 100, 1000]
        look = [0, 0, -200]
        lens = 35

        [view.close]
        at = [0, 50, 400]
        look = [-100, 50, -200]
        lens = 50

        """ + (haze ? "\n[haze]\nfrom = 100\nto = 1100\n" : "")
    }

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ text: String) -> String {
        do { _ = try scene(text); return "" } catch { return "\(error)" }
    }

    func shape(_ s: Scene, _ name: String) throws -> Scene.Actor {
        guard case .shape(let n)? = s.named[name] else { throw LivenError("no shape \(name)") }
        return s.actors[n]
    }

    let head = "size = [400, 400]\n[style]\nname = \"neomod\"\n"

    func ball(_ keys: String) -> String {
        "[[shape]]\nkind = \"rect\"\nid = \"ball\"\nsize = [20, 20]\ncolor = \"red\"\n\(keys)\n"
    }

    func testAMarkPlacesASprite() throws {
        // At scale 1 at [200, 200], the door is 100 left and 50 up, and 200 away from the viewer.
        let plain = try scene(head + "[[shape]]\ncast-member = \"room\"\nid = \"room\"\nat = [200, 200]\n" + ball("on = \"room.door\""))
        let a = try shape(plain, "ball")
        XCTAssertEqual(a.x, 100, accuracy: 1e-9)
        XCTAssertEqual(a.y, 150, accuracy: 1e-9)
        XCTAssertEqual(a.depth, 200, accuracy: 1e-9)
        // At half the size, moved and set back 100 itself: the mark comes in by half and lies behind the set; `at` is
        // an offset.
        let moved = try scene(head + "[[shape]]\ncast-member = \"room\"\nid = \"room\"\nat = [300, 250]\nscale = 0.5\ndepth = 100\n" + ball("on = \"room.door\"\nat = [10, 0]"))
        let b = try shape(moved, "ball")
        XCTAssertEqual(b.x, 260, accuracy: 1e-9)
        XCTAssertEqual(b.y, 225, accuracy: 1e-9)
        XCTAssertEqual(b.depth, 200, accuracy: 1e-9)
    }

    func testAMoveGoesToAMark() throws {
        let s = try scene("end = 3\n" + head + "[[shape]]\ncast-member = \"room\"\nid = \"room\"\nat = [200, 200]\n"
                          + ball("at = [300, 200]\nmove = { at = 1, dur = 1, on = \"room.door\" }"))
        let a = try shape(s, "ball")
        let (p, _) = try XCTUnwrap(s.pose(a, 2.5))
        XCTAssertEqual(p.x, 100, accuracy: 1e-9)
        XCTAssertEqual(p.y, 150, accuracy: 1e-9)
        XCTAssertEqual(p.depth, 200, accuracy: 1e-9)
        let (before, _) = try XCTUnwrap(s.pose(a, 0.5))
        XCTAssertEqual(before.depth, 0)
    }

    func testACameraTakesAView() throws {
        let use = "[[shape]]\ncast-member = \"room\"\nid = \"room\"\nat = [200, 200]\n"
        let s = try scene(head + "[camera]\nview = \"room.wide\"\n" + use)
        let c = try XCTUnwrap(s.camera(at: 0))
        // The view's points in the world: the set at [200, 200] is (200, 200, 0) in the world, y up.
        XCTAssertEqual(c.eye.x, 200, accuracy: 1e-9)
        XCTAssertEqual(c.eye.y, 300, accuracy: 1e-9)
        XCTAssertEqual(c.eye.z, 1000, accuracy: 1e-9)
        XCTAssertEqual(c.target.z, -200, accuracy: 1e-9)
        guard case .perspective(let field) = c.lens, case .perspective(let wide) = Lens.perspective(focalLength: 35, aspect: 1) else { return XCTFail("not a perspective lens") }
        XCTAssertEqual(field, wide, accuracy: 1e-12)
        // A key written beside the view wins.
        let own = try XCTUnwrap(try scene(head + "[camera]\nview = \"room.wide\"\nlens = 70\n" + use).camera(at: 0))
        guard case .perspective(let long) = own.lens, case .perspective(let seventy) = Lens.perspective(focalLength: 70, aspect: 1) else { return XCTFail("not a perspective lens") }
        XCTAssertEqual(long, seventy, accuracy: 1e-12)
        XCTAssertEqual(own.eye.z, 1000, accuracy: 1e-9)
    }

    func testAGoGoesToAView() throws {
        let s = try scene("end = 4\n" + head + "[camera]\nview = \"room.wide\"\n[[shape]]\ncast-member = \"room\"\nid = \"room\"\nat = [200, 200]\n"
                          + "[[go]]\nview = \"room.close\"\nat = 1\ndur = 1\n")
        let before = try XCTUnwrap(s.camera(at: 0.5))
        XCTAssertEqual(before.eye.z, 1000, accuracy: 1e-9)
        let after = try XCTUnwrap(s.camera(at: 3))
        XCTAssertEqual(after.eye.x, 200, accuracy: 1e-9)
        XCTAssertEqual(after.eye.y, 250, accuracy: 1e-9)
        XCTAssertEqual(after.eye.z, 400, accuracy: 1e-9)
        XCTAssertEqual(after.target.x, 100, accuracy: 1e-9)
        XCTAssertEqual(after.target.z, -200, accuracy: 1e-9)
        // A camera's move may name a view too, and a key beside it wins.
        let moved = try scene("end = 4\n" + head + "[camera]\nview = \"room.wide\"\nmove = { at = 1, dur = 1, view = \"room.close\", to = [0, 0, 900] }\n[[shape]]\ncast-member = \"room\"\nid = \"room\"\nat = [200, 200]\n")
        let there = try XCTUnwrap(moved.camera(at: 3))
        XCTAssertEqual(there.eye.z, 900, accuracy: 1e-9)
        XCTAssertEqual(there.target.x, 100, accuracy: 1e-9)
    }

    func testAMarkIsNamedInAShot() throws {
        let shots = head + """
        [shots]
        shoot = "camera"
        [shot.one]
        kind = "graphic"
        length = 2
        [[shot.one.shape]]
        cast-member = "room"
        id = "room"
        at = [200, 200]
        [[shot.one.shape]]
        kind = "rect"
        id = "ball"
        size = [20, 20]
        on = "room.door"
        [shot.two]
        kind = "split"
        side = "right"
        length = 2
        [[shot.two.shape]]
        cast-member = "room"
        id = "room"
        at = [100, 200]
        [[shot.two.shape]]
        kind = "rect"
        id = "ball"
        size = [20, 20]
        on = "room.door"

        """
        let s = try scene(shots)
        let one = try shape(s, "one/ball")
        XCTAssertEqual(one.x, 100, accuracy: 1e-9)
        XCTAssertEqual(one.y, 150, accuracy: 1e-9)
        XCTAssertEqual(one.depth, 200, accuracy: 1e-9)
        // In the right half, its group stands at the half's corner, so the mark is taken back by it.
        let two = try shape(s, "two/ball")
        XCTAssertEqual(two.x, 0, accuracy: 1e-9)
        XCTAssertEqual(two.y, 150, accuracy: 1e-9)
        XCTAssertEqual(two.depth, 200, accuracy: 1e-9)
        // `on` naming a shape's part in a shot is refused as it always was.
        let part = shots.replacingOccurrences(of: "[shot.two]", with: "[[shot.one.shape]]\nkind = \"rect\"\nid = \"box\"\nat = [50, 50]\nsize = [20, 20]\n[[shot.one.shape]]\nkind = \"rect\"\nid = \"tag\"\nsize = [5, 5]\non = \"box.top\"\n[shot.two]")
        XCTAssertTrue(refusal(part).contains("a shot's things are in the shot: place it with `at` in the shot's own space"), refusal(part))
        let outside = shots.replacingOccurrences(of: "on = \"room.door\"\n[shot.two]", with: "on = \"wall.top\"\n[shot.two]")
        XCTAssertTrue(refusal(outside).contains("a shot's things are in the shot"), refusal(outside))
    }

    func testRefusals() {
        let use = "[[shape]]\ncast-member = \"room\"\nid = \"room\"\nat = [200, 200]\n"
        let mark = refusal(head + use + ball("on = \"room.window\""))
        XCTAssertTrue(mark.contains("names the mark `window`, which `room` does not have (it has: chair, door)"), mark)
        let view = refusal(head + "[camera]\nview = \"room.far\"\n" + use)
        XCTAssertTrue(view.contains("names the view `far`, which `room` does not have (it has: close, wide)"), view)
        let noSprite = refusal(head + "[camera]\nview = \"hall.wide\"\n" + use)
        XCTAssertTrue(noSprite.contains("names `hall`, which is no sprite whose member is a set"), noSprite)
        let go = refusal(head + "[camera]\n" + use + "[[go]]\nview = \"room.close\"\nto = \"rest\"\nat = 1\n")
        XCTAssertTrue(go.contains("`go[0].to` beside `view`"), go)
        let noCamera = refusal(head + use + "[[go]]\nview = \"room.close\"\nat = 1\n")
        XCTAssertTrue(noCamera.contains("a go to a view moves the camera, and the movie states no `[camera]`"), noCamera)
        let hazy = "[[shape]]\ncast-member = \"hazy\"\nid = \"far\"\nat = [200, 200]\n"
        let dark = refusal(head + "[camera]\n" + hazy)
        XCTAssertTrue(dark.contains("stands under no light"), dark)
        let lit = head + "[light]\nsky = \"#b9dfea\"\n[camera]\n"
        let two = refusal(lit + hazy + hazy.replacingOccurrences(of: "\"far\"", with: "\"near\""))
        XCTAssertTrue(two.contains("both ask for haze in the movie"), two)
        let flat = refusal(head + "[light]\nsky = \"#b9dfea\"\n" + hazy)
        XCTAssertTrue(flat.contains("is measured from where the camera rests, and the movie states no `[camera]`"), flat)
    }

    func testHazePullsFarThings() throws {
        // A far wall 900 behind the picture, 1500 from the camera's eye: past `to`, so at `most`, half the sky.
        let lit = head + "[light]\nsky = \"#b9dfea\"\n[camera]\nat = [200, 200, 600]\n"
        let wall = "[[shape]]\nkind = \"rect\"\nid = \"wall\"\nat = [200, 200]\nsize = [4000, 4000]\ncolor = \"red\"\ndepth = 900\n"
        let set = "[[shape]]\ncast-member = \"hazy\"\nid = \"room\"\nat = [-2000, -2000]\n"
        let hazed = try scene(lit + set + wall)
        let written = try scene(lit + "[group.far]\nat = [0, 0]\ndistance = 0.5\n" + wall + "in = \"far\"\n")
        func center(_ s: Scene) throws -> [UInt8] {
            let b = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
            let i = (200 * b.width + 200) * 4
            return Array(b.bytes[i..<i + 3])
        }
        let a = try center(hazed), b = try center(written)
        XCTAssertTrue(zip(a, b).allSatisfy { abs(Int($0) - Int($1)) <= 2 }, "\(a) against \(b)")
        // Its color is not the wall's own red.
        let plain = try center(try scene(lit + wall))
        XCTAssertFalse(zip(a, plain).allSatisfy { abs(Int($0) - Int($1)) <= 2 })
        // A thing under a written `distance` keeps its own.
        let kept = try scene(lit + set + "[group.near]\nat = [0, 0]\ndistance = 0.1\n" + wall + "in = \"near\"\n")
        let own = try scene(lit + "[group.near]\nat = [0, 0]\ndistance = 0.1\n" + wall + "in = \"near\"\n")
        let k = try center(kept), o = try center(own)
        XCTAssertTrue(zip(k, o).allSatisfy { abs(Int($0) - Int($1)) <= 2 }, "\(k) against \(o)")
    }

    func testASetWithHazeIsDrawnAlone() throws {
        let s = try loadDrawing(castMember: scratch.appendingPathComponent("props/hazy.toml"))
        XCTAssertNotNil(s.env.light)
        _ = try s.image(at: 0, scale: 1, ground: true)
    }

    func testASetDrawnAloneIsSeenThroughItsView() throws {
        let url = scratch.appendingPathComponent("props/room.toml")
        let s = try loadDrawing(castMember: url)
        // Its first view in the file's order, `wide`, and not the first by name.
        let c = try XCTUnwrap(s.camera(at: 0))
        let close = try XCTUnwrap(try loadDrawing(castMember: url, view: "close").camera(at: 0))
        XCTAssertGreaterThan(c.eye.z - c.target.z, close.eye.z - close.target.z)
        XCTAssertThrowsError(try loadDrawing(castMember: url, view: "far"))
        let file = try CastMemberFile(name: "room", text: room())
        XCTAssertEqual(file.views, ["wide", "close"])
        XCTAssertEqual(file.setLine, "set: marks chair, door; views wide, close")
    }

    /// Writes the room with `light` after it as the member `name`.
    func member(_ name: String, light: String) throws {
        try Data((room() + "\n[light]\n" + light).utf8).write(to: scratch.appendingPathComponent("props/\(name).toml"))
    }

    func use(_ member: String, _ keys: String = "") -> String {
        "[[shape]]\ncast-member = \"\(member)\"\nid = \"room\"\nat = [200, 200]\n\(keys)"
    }

    func assertFrom(_ light: SceneLight?, _ v: SIMD3<Double>, file: StaticString = #filePath, line: UInt = #line) {
        guard let light else { return XCTFail("no light", file: file, line: line) }
        let want = SceneLight.unit(v)
        XCTAssertLessThan(((light.from - want) * (light.from - want)).sum().squareRoot(), 1e-9, "\(light.from) against \(want)", file: file, line: line)
    }

    func testAMovieSeenThroughASetsViewTakesItsLight() throws {
        try member("lit", light: "from = [-1, 2, 0.5]\namount = 0.6\nsoft = 3\n")
        let sky = "[light]\nsky = \"#b9dfea\"\n"
        let seen = "[camera]\nview = \"room.wide\"\n"
        // A key the movie does not write is the set's.
        let taken = try scene(head + sky + seen + use("lit"))
        assertFrom(taken.env.light, SIMD3(-1, 2, 0.5))
        XCTAssertEqual(taken.env.light?.amount, 0.6)
        XCTAssertEqual(taken.env.light?.shine, SceneLight.defaultShine)
        XCTAssertEqual(taken.env.light?.soft, 3)
        XCTAssertEqual(taken.env.light?.isScene, true)
        // A key the movie writes wins, key by key.
        let own = try scene(head + "[light]\nsky = \"#b9dfea\"\nfrom = [1, 1, 1]\n" + seen + use("lit"))
        assertFrom(own.env.light, SIMD3(1, 1, 1))
        XCTAssertEqual(own.env.light?.amount, 0.6)
        // A movie that names no view of the set takes nothing of it, though the set is in it.
        let unseen = try scene(head + sky + "[camera]\n" + use("lit"))
        XCTAssertEqual(unseen.env.light?.from, SceneLight.defaultFrom)
        XCTAssertEqual(unseen.env.light?.amount, SceneLight.defaultAmount)
        // Nor does a movie seen through the view of a set that states none.
        let plain = try scene(head + sky + seen + use("room"))
        XCTAssertEqual(plain.env.light?.from, SceneLight.defaultFrom)
        // Every thing of the movie stands under it.
        let ball = try shape(try scene(head + sky + seen + use("lit") + self.ball("at = [100, 100]")), "ball")
        assertFrom(ball.light, SIMD3(-1, 2, 0.5))
    }

    /// In a movie with shots each shot stands a room of its own under the view's name, as the view itself is found,
    /// so each shot takes the light of the set it holds, under the movie's keys and its own.
    func testAShotTakesTheLightOfTheSetItHolds() throws {
        try member("lit", light: "from = [-1, 2, 0.5]\namount = 0.6\n")
        func shot(_ name: String, _ member: String, _ light: String = "") -> String {
            "[shot.\(name)]\nkind = \"graphic\"\nlength = 2\n" + light
                + "[[shot.\(name).shape]]\ncast-member = \"\(member)\"\nid = \"room\"\nat = [200, 200]\n"
        }
        let s = try scene(head + "[light]\nsky = \"#b9dfea\"\n[camera]\nview = \"room.wide\"\n[shots]\n"
            + shot("plain", "room") + shot("lit", "lit") + shot("own", "lit", "[shot.own.light]\nfrom = [1, 1, 1]\n"))
        // The movie's own light names no set's, since no room is the movie's own.
        XCTAssertEqual(s.env.light?.from, SceneLight.defaultFrom)
        XCTAssertEqual(s.env.shotLights[0]?.from, SceneLight.defaultFrom)
        XCTAssertEqual(s.env.shotLights[0]?.amount, SceneLight.defaultAmount)
        assertFrom(s.env.shotLights[1], SIMD3(-1, 2, 0.5))
        XCTAssertEqual(s.env.shotLights[1]?.amount, 0.6)
        // A shot's own key wins, and it still takes the set's others.
        assertFrom(s.env.shotLights[2], SIMD3(1, 1, 1))
        XCTAssertEqual(s.env.shotLights[2]?.amount, 0.6)
    }

    func testASetsLightMakesASceneOnlyWithItsSky() throws {
        let seen = "[camera]\nview = \"room.wide\"\n"
        try member("lit", light: "from = [-1, 2, 0.5]\n")
        XCTAssertNil(try scene(head + seen + use("lit")).env.light)
        try member("skied", light: "sky = \"#b9dfea\"\nfrom = [-1, 2, 0.5]\n")
        let s = try scene(head + seen + use("skied"))
        XCTAssertEqual(s.env.light?.sky, "#b9dfea")
        assertFrom(s.env.light, SIMD3(-1, 2, 0.5))
    }

    func testASetsLightTurnsWithItsSprite() throws {
        try member("lit", light: "from = [1, 0, 0]\n")
        // A tilt of 90 turns the picture clockwise, so the member's right is the world's down.
        let s = try scene(head + "[light]\nsky = \"#b9dfea\"\n[camera]\nat = [200, 200, 900]\nlook = [200, 200, 0]\nview = \"room.wide\"\n" + use("lit", "tilt = 90\n"))
        assertFrom(s.env.light, SIMD3(0, -1, 0))
    }

    func testASetsLightRefusals() throws {
        let movie = head + "[light]\nsky = \"#b9dfea\"\n[camera]\nview = \"room.wide\"\n" + use("lit")
        func refused(_ light: String) throws -> String {
            try member("lit", light: light)
            return refusal(movie)
        }
        let lamp = try refused("[[light.lamp]]\nid = \"a\"\nat = [10, 10]\nreach = 40\n")
        XCTAssertTrue(lamp.contains("a set's light takes no lamp"), lamp)
        let unknown = try refused("glow = 2\n")
        XCTAssertTrue(unknown.contains("glow"), unknown)
        let formula = try refused("amount = \"= 0.5 + 0.1\"\n")
        XCTAssertTrue(formula.contains("a light is read before any formula is worked out"), formula)
        let param = try refused("sky = \"$sky\"\n")
        XCTAssertTrue(param.contains("read before a use's params are filled"), param)
        let flat = try refused("from = [0, 0, 0]\n")
        XCTAssertTrue(flat.contains("the direction toward the light"), flat)
        let deep = try refused("amount = 2\n")
        XCTAssertTrue(deep.contains("how deep its shade is"), deep)
        let soft = try refused("soft = -1\n")
        XCTAssertTrue(soft.contains("how wide a cast shade's edge is"), soft)
        // A set no camera sees the movie through is refused for the same slips, where the cast is read.
        try member("lit", light: "glow = 2\n")
        let unseen = refusal(head + use("lit"))
        XCTAssertTrue(unseen.contains("glow"), unseen)
    }

    func testASetsLightIsSaidAndDrawnAlone() throws {
        let light = "from = [-0.4, 0.85, 0.35]\namount = 0.5\nsoft = 2\n"
        try member("lit", light: light)
        let file = try CastMemberFile(name: "lit", text: room() + "\n[light]\n" + light)
        XCTAssertEqual(file.setLine, "set: marks chair, door; views wide, close; light from [-0.4, 0.85, 0.35] amount 0.5 soft 2")
        let alone = try loadDrawing(castMember: scratch.appendingPathComponent("props/lit.toml"))
        assertFrom(alone.env.light, SIMD3(-0.4, 0.85, 0.35))
        XCTAssertEqual(alone.env.light?.amount, 0.5)
        XCTAssertEqual(alone.env.light?.soft, 2)
        _ = try alone.image(at: 0, scale: 1, ground: true)
    }

    func testTheExampleRoomStatesItsLight() throws {
        let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Examples")
        let s = try XCTUnwrap(try loadDrawing(scene: examples.appendingPathComponent("box-set.liven")) as? Scene)
        assertFrom(s.env.light, SIMD3(-0.3, 0.9, -0.2))
        XCTAssertEqual(s.env.light?.sky, "#b9dfea")
    }
}
