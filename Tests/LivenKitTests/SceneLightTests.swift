import XCTest
@testable import LivenKit

/// A movie's `[light]` and a shot's `[shot.<name>.light]`: read once, with their refusals, and under a light the
/// style's shadow is off for every thing, a built-in cast member's and its label's included.
final class SceneLightTests: XCTestCase {
    var scratch: URL!
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-light-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func load(_ text: String) throws -> Drawing {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        return try loadDrawing(scene: at)
    }

    func scene(_ text: String) throws -> Scene {
        guard let s = try load(text) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ text: String) -> String {
        do { _ = try load(text); return "" } catch { return "\(error)" }
    }

    /// The frame at `t`, as its painter lays out its bytes.
    func bytes(_ s: Scene, _ t: Double, _ painter: Painter) throws -> Data {
        let image = try Painter.during(painter) { try s.image(at: t, scale: 1, ground: true) }
        return try XCTUnwrap(image.dataProvider?.data as Data?)
    }

    /// A copy of a carried look's `potted-plant` written beside the movie as `plant-flat`, every shape of it saying
    /// `shadow = false`, which is how a movie with no light would have to draw the plant shadowless.
    func flatPlant(look: String) throws {
        let carried = package.appendingPathComponent("Sources/LivenKit/Styles/\(look)/props/potted-plant.toml")
        var lines: [String] = []
        for line in try String(contentsOf: carried, encoding: .utf8).components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("shadow") && trimmed.dropFirst("shadow".count).trimmingCharacters(in: .whitespaces).hasPrefix("=") { continue }
            lines.append(line)
            if trimmed.hasPrefix("[["), trimmed.hasSuffix("shape]]") { lines.append("shadow = false") }
        }
        try Data(lines.joined(separator: "\n").utf8).write(to: scratch.appendingPathComponent("props/plant-flat.toml"))
    }

    func movie(look: String, light: Bool, member: String, rectShadow: Bool) -> String {
        let shadow = rectShadow ? "" : "shadow = false\n"
        return """
        size = [480, 360]
        fps = 10
        end = 1

        [style]
        name = "\(look)"
        \(light ? "\n[light]\nsky = \"#b9dfea\"\n" : "")
        [[shape]]
        kind = "rect"
        at = [120, 120]
        size = [120, 80]
        color = "red"
        \(shadow)
        [[shape]]
        kind = "rect"
        at = [360, 120]
        size = [120, 80]
        color = "blue"
        \(shadow)appear = { at = 0.2, dur = 0.4 }

        [[shape]]
        cast-member = "\(member)"
        at = [240, 250]
        size = 160
        """
    }

    func testALightDrawsAsShadowFalseWrittenOnEveryShape() throws {
        for look in ["neomod", "tooled"] {
            try flatPlant(look: look)
            let lit = try scene(movie(look: look, light: true, member: "potted-plant", rectShadow: true))
            let flat = try scene(movie(look: look, light: false, member: "plant-flat", rectShadow: false))
            let panel = try scene(movie(look: look, light: false, member: "potted-plant", rectShadow: true))
            XCTAssertFalse(lit.actors.contains { $0.shadow }, look)
            for painter in [Painter.coreGraphics, .gpu] {
                for t in [0.0, 0.4, 1.0] {
                    XCTAssertEqual(try bytes(lit, t, painter), try bytes(flat, t, painter), "\(look), \(painter), t = \(t)")
                }
            }
            if look == "neomod" {
                // The panel's shadow is there to be turned off: the same movie with no light draws it.
                XCTAssertNotEqual(try bytes(lit, 1, .coreGraphics), try bytes(panel, 1, .coreGraphics))
            }
        }
    }

    func testALabelCastsNoShadowUnderALight() throws {
        let text = { (light: Bool) in
            """
            size = [600, 600]
            [style]
            name = "neomod"
            \(light ? "[light]\nsky = \"#b9dfea\"" : "")

            [[shape]]
            cast-member = "potted-plant"
            at = [300, 280]
            size = 300
            label = true
            """
        }
        let panel = try scene(text(false))
        let labels = panel.actors.filter { $0.shape is Word && $0.ofCastMember }
        XCTAssertFalse(labels.isEmpty)
        XCTAssertTrue(labels.allSatisfy(\.shadow), "a panel's label casts the style's shadow")
        let lit = try scene(text(true))
        XCTAssertFalse(lit.actors.contains { $0.shape is Word && $0.ofCastMember && $0.shadow })
        XCTAssertFalse(lit.actors.contains(where: \.shadow))
        XCTAssertTrue(lit.actors.allSatisfy { $0.light?.isScene == true })
    }

    func testTheLightIsReadWithItsDefaults() throws {
        let s = try scene("""
        size = [200, 200]
        [style]
        name = "neomod"
        [light]
        sky = "cream"
        [[shape]]
        kind = "disc"
        at = [100, 100]
        size = 40
        """)
        let light = try XCTUnwrap(s.env.light)
        XCTAssertEqual(light.sky, try s.env.style.hex("cream"))
        XCTAssertEqual(light.amount, 1)
        XCTAssertEqual(light.shine, 0.5)
        XCTAssertEqual(light.from.x, -0.346, accuracy: 0.001)
        XCTAssertEqual(light.from.y, -0.173, accuracy: 0.001)
        XCTAssertEqual(light.from.z, 0.922, accuracy: 0.001)
        XCTAssertEqual(s.actors[0].light, light)
        XCTAssertNil(try scene("size = [200, 200]\n[[shape]]\nkind = \"disc\"\nat = [100, 100]\nsize = 40\n").actors[0].light)
    }

    func shotMovie(movieLight: String) -> String {
        """
        size = [400, 300]
        fps = 10
        \(movieLight)
        [style]
        name = "neomod"

        [shots]
        shoot = "voice-over"

        [shot.a]
        length = 1

        [shot.a.light]
        sky = "#ffffff"
        from = [0, 1, 0]

        [[shot.a.shape]]
        kind = "rect"
        id = "lit"
        at = [200, 150]
        size = [100, 60]

        [shot.b]
        length = 1

        [[shot.b.shape]]
        kind = "rect"
        id = "plain"
        at = [200, 150]
        size = [100, 60]
        """
    }

    func actor(_ s: Scene, _ name: String) throws -> Scene.Actor {
        guard case .shape(let n)? = s.named[name] else { throw LivenError("no shape \(name)") }
        return s.actors[n]
    }

    func testAShotsLightStandsOverTheMoviesForItsThingsAlone() throws {
        // No light in the movie: the lit shot's thing is shadowless, the other shot's casts the style's shadow.
        let alone = try scene(shotMovie(movieLight: ""))
        XCTAssertFalse(try actor(alone, "a/lit").shadow)
        XCTAssertEqual(try actor(alone, "a/lit").light?.from, SIMD3(0, 1, 0))
        XCTAssertEqual(try actor(alone, "a/lit").light?.sky, "#ffffff")
        XCTAssertTrue(try actor(alone, "b/plain").shadow)
        XCTAssertNil(try actor(alone, "b/plain").light)

        // A movie's light: a shot's own keys stand over it key by key, and a shot with none takes the movie's.
        let both = try scene(shotMovie(movieLight: "[light]\nsky = \"#b9dfea\"\namount = 0.5\n"))
        let a = try XCTUnwrap(try actor(both, "a/lit").light)
        XCTAssertEqual(a.from, SIMD3(0, 1, 0))
        XCTAssertEqual(a.sky, "#ffffff")
        XCTAssertEqual(a.amount, 0.5)
        let b = try XCTUnwrap(try actor(both, "b/plain").light)
        XCTAssertEqual(b.sky, "#b9dfea")
        XCTAssertEqual(b.from, SceneLight.defaultFrom)
        XCTAssertFalse(try actor(both, "b/plain").shadow)
    }

    func testALightsRefusals() throws {
        let head = "size = [200, 200]\n"
        let body = "\n[[shape]]\nkind = \"disc\"\nat = [100, 100]\nsize = 40\n"
        XCTAssertTrue(refusal(head + "[light]\namount = 1\n" + body).contains("`light.sky` is missing"))
        XCTAssertTrue(refusal(head + "[light]\nsky = \"#b9dfea\"\nfrom = [0, 0, 0]\n" + body).contains("`light.from`"))
        XCTAssertTrue(refusal(head + "[light]\nsky = \"#b9dfea\"\namount = 2\n" + body).contains("`light.amount`"))
        XCTAssertTrue(refusal(head + "[light]\nsky = \"#b9dfea\"\nshine = -1\n" + body).contains("`light.shine`"))
        XCTAssertTrue(refusal(head + "[light]\nsky = \"#b9dfea\"\nglow = 1\n" + body).contains("glow"))
        XCTAssertTrue(refusal(head + "[light]\nsky = \"#b9dfea\"\namount = \"= 0.5\"\n" + body).contains("fixed for the movie"))
        XCTAssertTrue(refusal(head + "light = 1\n" + body).contains("`light` is a table"))
        XCTAssertTrue(refusal(shotMovie(movieLight: "").replacingOccurrences(of: "from = [0, 1, 0]", with: "from = [0, 1, 0]\nreach = 3")).contains("reach"))
        XCTAssertFalse(refusal("choreography = \"pile\"\nsize = [200, 200]\n[light]\nsky = \"#b9dfea\"\n").isEmpty)
    }

    // MARK: The readers

    func value(_ formula: String, in s: Scene) throws -> Bingo.Value { try Bingo.evaluate("= " + formula, in: s.scope) }

    func testTheReadersGiveTheMoviesLight() throws {
        let s = try scene("""
        size = [200, 200]
        [style]
        name = "neomod"
        [light]
        sky = "#b9dfea"
        from = [0, 3, 4]
        amount = 0.5
        shine = 0.2
        [[shape]]
        kind = "disc"
        at = [100, 100]
        size = 40
        """)
        XCTAssertEqual(try value("light_from", in: s), .point3(0, 0.6, 0.8))
        XCTAssertEqual(try value("light_amount", in: s), .number(0.5))
        XCTAssertEqual(try value("light_sky", in: s), .word("#b9dfea"))
        XCTAssertEqual(try value("light_shine", in: s), .number(0.2))
    }

    func testOnAPanelTheReadersGiveTheMannersFixedLight() throws {
        let s = try scene("size = [200, 200]\n[style]\nname = \"neomod\"\n[[shape]]\nkind = \"disc\"\nat = [100, 100]\nsize = 40\n")
        guard case .point3(let x, let y, let z) = try value("light_from", in: s) else { return XCTFail("not a point in depth") }
        XCTAssertEqual(x, -0.346, accuracy: 0.001)
        XCTAssertEqual(y, -0.173, accuracy: 0.001)
        XCTAssertEqual(z, 0.922, accuracy: 0.001)
        XCTAssertEqual(try value("light_amount", in: s), .number(1))
        XCTAssertEqual(try value("light_sky", in: s), .word(try s.env.style.hex(s.env.style.ground.color)))
        XCTAssertEqual(try value("light_shine", in: s), .number(0.5))
        // A word: it lands on a key that takes one.
        XCTAssertEqual(try value("if 1 then light_sky else 'cream'", in: s), .word(try s.env.style.hex(s.env.style.ground.color)))
    }

    func testAShotsThingsReadItsLight() throws {
        let text = shotMovie(movieLight: "")
            .replacingOccurrences(of: "id = \"lit\"\nat = [200, 150]", with: "id = \"lit\"\nat = [\"= 100 + 100 * y(light_from)\", 150]")
            .replacingOccurrences(of: "id = \"plain\"\nat = [200, 150]", with: "id = \"plain\"\nat = [\"= 100 + 100 * y(light_from)\", 150]")
        let s = try scene(text)
        XCTAssertEqual(try actor(s, "a/lit").x, 200, accuracy: 1e-9)
        XCTAssertEqual(try actor(s, "b/plain").x, 100 + 100 * SceneLight.defaultFrom.y, accuracy: 1e-9)
    }

    func testALetThatReadsTheLightIsKept() throws {
        let program = try Bingo.Program(parsing: "let toward = light_from\nlet deep = light_amount * 2\nlet sky = light_sky\nlet now = t * light_shine\n", reserved: [], source: nil)
        let kept = try program.keepable(beats: [], frame: false)
        for name in ["toward", "deep", "sky"] { XCTAssertTrue(kept.contains(name), name) }
        XCTAssertFalse(kept.contains("now"))
        let s = try scene("""
        size = [200, 200]
        end = 1
        bingo = \"\"\"
        let deep = light_amount * 40
        \"\"\"
        [light]
        sky = "#b9dfea"
        amount = 0.5
        [[shape]]
        kind = "disc"
        at = [100, 100]
        size = 40
        frame.size = "= [deep, deep]"
        """)
        XCTAssertEqual(s.scope.kept[Bingo.Symbol("deep")], .number(20))
    }

    /// A member that stands a disc as far across as its light's `y` and as far down as its `shine`.
    let reader = """
    height = 100
    bingo = \"\"\"
    let across = 100 * y(light_from)
    \"\"\"
    [[shape]]
    kind = "disc"
    id = "dot"
    at = ["= across", "= 100 * light_shine"]
    size = 10
    """

    func testOneMemberInTwoShotsReadsEachShotsLight() throws {
        try Data(reader.utf8).write(to: scratch.appendingPathComponent("props/reader.toml"))
        let s = try scene("""
        size = [400, 300]
        fps = 10
        [light]
        sky = "#b9dfea"
        [shots]
        shoot = "voice-over"
        [shot.a]
        length = 1
        [shot.a.light]
        from = [0, 1, 0]
        [[shot.a.shape]]
        cast-member = "reader"
        id = "one"
        at = [100, 100]
        [shot.b]
        length = 1
        [[shot.b.shape]]
        cast-member = "reader"
        id = "two"
        at = [100, 100]
        shine = 0.2
        [[shot.b.shape]]
        cast-member = "reader"
        id = "three"
        at = [100, 100]
        """)
        let one = try actor(s, "a/one/dot"), two = try actor(s, "b/two/dot"), three = try actor(s, "b/three/dot")
        XCTAssertEqual(one.x, 100, accuracy: 1e-9)
        XCTAssertEqual(two.x, 100 * SceneLight.defaultFrom.y, accuracy: 1e-9)
        XCTAssertEqual(three.x, two.x, accuracy: 1e-9)
        XCTAssertEqual(two.y, 20, accuracy: 1e-9)
        XCTAssertEqual(three.y, 50, accuracy: 1e-9)
        XCTAssertEqual(one.y, 50, accuracy: 1e-9)
        XCTAssertTrue(refusal("size = [200, 200]\n[[shape]]\ncast-member = \"reader\"\nat = [100, 100]\nshine = 2\n").contains("shine"))
    }

    func testOneWorkerAndManyDrawTheLitMovieTheSame() throws {
        try flatPlant(look: "neomod")
        let text = movie(look: "neomod", light: true, member: "potted-plant", rectShadow: true)
        let one = try Cores.splitting(workers: 1, ignoringFloors: true) { try scene(text) }
        let many = try Cores.splitting(workers: 4, ignoringFloors: true) { try scene(text) }
        for t in [0.0, 0.5, 1.0] {
            XCTAssertEqual(try bytes(one, t, .coreGraphics), try bytes(many, t, .coreGraphics), "t = \(t)")
        }
    }
}
